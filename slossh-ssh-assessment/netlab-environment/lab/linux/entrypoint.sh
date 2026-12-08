#!/bin/bash
# Add route to the other lab network through the router, then run sshd.
if [[ -n ${ROUTE_NET:-} && -n ${ROUTE_GW:-} ]]; then
    ip route replace "$ROUTE_NET" via "$ROUTE_GW" || echo "WARNING: route not added"
fi
ssh-keygen -A >/dev/null
exec /usr/sbin/sshd -D -e
