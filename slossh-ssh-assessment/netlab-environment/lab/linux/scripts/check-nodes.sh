#!/bin/bash
# =============================================================================
#  check-nodes.sh - run on the Linux server (192.168.1.10)
#  For every SSH node in 172.10.10.0/28: ping it and test whether TCP port 22
#  is open. Educational use only - lab networks.
# =============================================================================
set -o nounset

NODES_NET="172.10.10"
FIRST=2 LAST=11          # node01 = .2 ... node10 = .11
PORT=22

# port_open IP PORT -> 0 when a TCP connection succeeds (bash /dev/tcp, no nc needed)
port_open() {
    timeout 2 bash -c "exec 3<>/dev/tcp/$1/$2" 2>/dev/null
}

printf '%-8s %-14s %-6s %s\n' NODE IP PING "PORT $PORT"
printf '%-8s %-14s %-6s %s\n' -------- -------------- ------ -------
up=0 open=0
for ((i = FIRST; i <= LAST; i++)); do
    ip="${NODES_NET}.${i}"
    name=$(printf 'node%02d' $((i - 1)))
    if ping -c 1 -W 1 "$ip" >/dev/null 2>&1; then p="up"; ((up++)); else p="DOWN"; fi
    if port_open "$ip" "$PORT"; then s="open"; ((open++)); else s="CLOSED"; fi
    printf '%-8s %-14s %-6s %s\n' "$name" "$ip" "$p" "$s"
done
echo
echo "Summary: $up/$((LAST - FIRST + 1)) nodes answer ping, $open have port $PORT open."
