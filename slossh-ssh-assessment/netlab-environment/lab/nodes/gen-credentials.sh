#!/usr/bin/env bash
# gen-credentials.sh - create a random IT-department user + password per SSH node.
#   node01-node06 : FULL       (shell, create files, run scripts)
#   node07-node10 : RESTRICTED (shell only - cannot execute anything)
# Writes lab/nodes/env/nodeXX.env (read by docker compose) and ../../credentials.txt
# Re-run any time, then: docker compose up -d --force-recreate
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
OUT="../../credentials.txt"

# IT-department style base names; each gets a random 2-digit suffix
POOL=(it_helpdesk it_support sysadmin netops secops it_infra dba_admin devops
      noc_tech it_manager servicedesk cloudops backup_ops it_audit soc_analyst
      win_admin linux_admin net_engineer it_security storage_ops)

# (|| true: head closes the pipe early, tr gets SIGPIPE - expected)
randpass() { LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 14 || true; }

mapfile -t picked < <(printf '%s\n' "${POOL[@]}" | shuf -n 10)

{
    echo "=============================================================================================="
    echo " NetLab - SSH node credentials            generated $(date '+%Y-%m-%d %H:%M')     LAB USE ONLY"
    echo " Connect from the Linux server (192.168.1.10):   ssh <USERNAME>@<IP>        (port 22)"
    echo "=============================================================================================="
    printf '%-7s %-13s %-5s %-18s %-16s %s\n' NODE IP PORT USERNAME PASSWORD ACCESS
    printf '%-7s %-13s %-5s %-18s %-16s %s\n' ------- ------------- ----- ------------------ ---------------- ------------------------------------
} >"$OUT"

for i in $(seq 1 10); do
    node=$(printf 'node%02d' "$i")
    ip="172.10.10.$((i + 1))"
    user="${picked[$((i - 1))]}$(printf '%02d' $((RANDOM % 100)))"
    pass=$(randpass)
    if ((i <= 6)); then
        mode=full;       access="FULL       - shell, create files, run scripts"
    else
        mode=restricted; access="RESTRICTED - shell only, cannot execute anything"
    fi
    printf 'NODE_USER=%s\nNODE_PASS=%s\nNODE_MODE=%s\n' "$user" "$pass" "$mode" >"env/${node}.env"
    printf '%-7s %-13s %-5s %-18s %-16s %s\n' "$node" "$ip" 22 "$user" "$pass" "$access" >>"$OUT"
done

{
    echo
    echo "Linux server 192.168.1.10 : student / student   (shell: docker exec -it -u student netlab-linux bash)"
} >>"$OUT"
echo "Wrote $(cd ../.. && pwd)/credentials.txt and lab/nodes/env/node01-10.env"
