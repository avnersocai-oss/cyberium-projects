#!/bin/bash
# =============================================================================
#  test-access.sh - run on the Linux server (192.168.1.10)
#  Logs in to every node with the accounts from ~/credentials.txt and checks:
#    - can we get a shell?
#    - can we create a text file?
#    - can we run an executable script?
#  FULL nodes should pass all three, RESTRICTED nodes only the first.
# =============================================================================
set -o nounset
CREDS="${1:-$HOME/credentials.txt}"
SSH_OPTS=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5)

# Commands sent to the node: make a text file, make a script, run it
PROBE='echo hello > note.txt && cat note.txt >/dev/null && echo FILE_OK
printf "#!/bin/sh\necho ran\n" > run.sh && chmod +x run.sh && ./run.sh >/dev/null && echo EXEC_OK
echo SHELL_OK'

printf '%-7s %-13s %-16s %-11s %-6s %-6s %-6s %s\n' NODE IP USER EXPECTED SHELL FILE EXEC RESULT
while read -r node ip _port user pass mode _; do
    out=$(printf '%s\n' "$PROBE" | sshpass -p "$pass" ssh -T "${SSH_OPTS[@]}" "$user@$ip" 2>&1)
    sh=no; fi=no; ex=no
    [[ $out == *SHELL_OK* ]] && sh=yes
    [[ $out == *FILE_OK* ]]  && fi=yes
    [[ $out == *EXEC_OK* ]]  && ex=yes
    if [[ $mode == FULL && $sh$fi$ex == yesyesyes ]] || [[ $mode == RESTRICTED && $sh$fi$ex == yesnono ]]; then
        result="PASS"
    else
        result="FAIL"
    fi
    printf '%-7s %-13s %-16s %-11s %-6s %-6s %-6s %s\n' "$node" "$ip" "$user" "$mode" "$sh" "$fi" "$ex" "$result"
done < <(awk '$1 ~ /^node[0-9]+$/' "$CREDS")
