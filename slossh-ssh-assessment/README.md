# SLOSSH — Automated SSH Exposure & Access Assessment

**SLOSSH** is a Bash tool that automates what a security tester would otherwise do by hand:
it finds machines with SSH open, tries a list of credentials, and — on a successful login —
runs **one** command (no interactive shell) and **verifies it actually ran**, classifying
each host as `FULL` (command executed) or `LIMITED` (login only, e.g. a restricted shell).

> NX201 — Network Research · Final Project · Avner Mori (s10) · Cyberium Simulator

## The five steps

1. **VALIDATE** — reject anything that is not a valid IPv4 range/subnet (`validate_ipv4()`)
2. **DISCOVER** — `nmap -p 22 --open` finds hosts exposing SSH
3. **TEST CREDS** — try each `user:pass` with `sshpass`
4. **VERIFY ACCESS** — run one command, no shell; check a unique marker came back
5. **REPORT** — on-screen summary + a timestamped report file

## Run it

```bash
# on the lab workstation (inside the Docker lab)
./Slossh.sh 172.10.10.0/28
cat slossh_report_*.txt
```

## Layout

- `Slossh.sh` — the tool (credential passwords redacted → `<lab_password>`)
- `docs/SLOSSH_NX201_EN.pdf` · `docs/SLOSSH_NX201_HE.pdf` — full write-ups with proof
- `netlab-environment/` — the isolated Docker lab SLOSSH runs against
  (Docker Compose, node images, DNS, management script). Env passwords are placeholders;
  regenerate with `lab/nodes/gen-credentials.sh`.

## Proof

`netlab-environment/lab/linux/scripts/slossh_report_*.txt` are real run reports:
10 SSH logins, 6 `FULL`, 4 `LIMITED` — matching a direct check of the proof file on each node.

**Lab use only.** Both lab networks are `internal` (no internet). Scanning or testing
credentials against systems you do not own or are not authorised to test is illegal.
