#!/bin/bash
# Boot script for each SSH node.
#   NODE_MODE=full       normal bash: create files, run scripts
#   NODE_MODE=restricted forced restricted shell (rbash), empty PATH, no redirection:
#                        the user gets a shell prompt but cannot execute anything
set -euo pipefail
: "${NODE_USER:?NODE_USER missing}" "${NODE_PASS:?NODE_PASS missing}"
NODE_MODE=${NODE_MODE:-full}
home="/home/${NODE_USER}"

# 1) user + password
id "$NODE_USER" >/dev/null 2>&1 || adduser -D -s /bin/bash -g "NetLab ${NODE_MODE} user" "$NODE_USER"
echo "${NODE_USER}:${NODE_PASS}" | chpasswd >/dev/null 2>&1

# 2) sshd configuration
cat >/etc/ssh/sshd_config <<CFG
Port 22
PermitRootLogin no
PasswordAuthentication yes
KbdInteractiveAuthentication no
AllowTcpForwarding no
X11Forwarding no
Subsystem sftp internal-sftp
CFG

if [[ $NODE_MODE == restricted ]]; then
    # Home owned by root -> the user cannot change their own startup files
    mkdir -p "${home}/.rbin"
    cat >"${home}/.bash_profile" <<'PROFILE'
# Restricted NetLab account: PATH points to an empty folder, so no program can run.
PATH="$HOME/.rbin"; export PATH; readonly PATH
HISTFILE=/dev/null
enable -n source . command exec builtin enable     # close builtin escape hatches
echo "Restricted shell: you are connected, but executing programs is disabled."
PROFILE
    chown -R root:root "$home"; chmod 755 "$home" "${home}/.rbin"; chmod 644 "${home}/.bash_profile"
    # Ignore any command sent over ssh (also blocks scp/sftp) - always start rbash
    printf 'Match User %s\n    ForceCommand /bin/rbash -l\n' "$NODE_USER" >>/etc/ssh/sshd_config
else
    chown -R "${NODE_USER}:${NODE_USER}" "$home"; chmod 755 "$home"
fi

# 3) route to the other lab network through the router
if [[ -n ${ROUTE_NET:-} && -n ${ROUTE_GW:-} ]]; then
    ip route replace "$ROUTE_NET" via "$ROUTE_GW" || echo "[netlab] WARNING: route not added"
fi

# 4) start sshd in the foreground
ssh-keygen -A >/dev/null
echo "[netlab] $(hostname): user ${NODE_USER} (${NODE_MODE}) ready on port 22"
exec /usr/sbin/sshd -D -e
