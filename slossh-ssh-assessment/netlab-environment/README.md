# NetLab: Network Automation in an Isolated Lab

A bash networking toolkit that runs in a GNU/Linux (Debian) Docker container from
VS Code. It scans only an isolated ("sterilized") Docker network that has no internet
access. Course project for John Bryce, Networking / Cyber.

> **Educational use only.** The script refuses any target outside `172.10.10.0/28`
> and `192.168.1.0/24`. Scanning systems you don't own or have no written permission to
> test is illegal.

## Lab layout (two networks + router)

```
  net_nodes 172.10.10.0/28  (internal)          net_lan 192.168.1.0/24  (internal)
 ┌──────────────────────────────────┐          ┌──────────────────────────────────┐
 │ node01 .2   node06 .7            │          │ linux  .10  Ubuntu: bash, SSH :22, │
 │ node02 .3   node07 .8            │  router  │             users, file system   │
 │ node03 .4   node08 .9            ├──────────┤ tools  .20  Debian + netlab.sh   │
 │ node04 .5   node09 .10           │ .14  .254│ dns    .53  CoreDNS lab.local    │
 │ node05 .6   node10 .11           │ ip_fwd=1 │                                  │
 │ Alpine, OpenSSH only (:22)       │          │                                  │
 │ 01-06 FULL   07-10 RESTRICTED    │          │                                  │
 └──────────────────────────────────┘          └──────────────────────────────────┘
```

- **10 SSH nodes** run a tiny Alpine Linux image with only OpenSSH on **port 22**
  (`lab/nodes/Dockerfile`), defined once with a YAML anchor (`x-node`).
  Each node has **one random IT-department user with a random password**.
  - **node01–node06: FULL.** Normal bash: the user can create files and run scripts.
  - **node07–node10: RESTRICTED.** The user can log in and gets a shell, but sshd forces
    `rbash` with an empty, read-only `PATH`. No program can run, output can't be redirected
    to files, `cd` is blocked, and commands sent with `ssh user@ip 'cmd'` as well as scp/sftp
    are ignored. Only shell builtins such as `echo` and `pwd` work.
- **linux (192.168.1.10)** is a full Ubuntu 24.04 with bash, OpenSSH on port 22, sudo, sshpass,
  nc, nmap, and sample files in `/home/student` and `/srv/share`. Login: `student` / `student`.
- **router** is an Alpine container attached to both networks with `net.ipv4.ip_forward=1`.
  Each host gets a static route to the other network through it.

### Credentials

All node accounts are listed in **`credentials.txt`** (node, IP, port, user, password, access).
Generate new random users and passwords any time:

```bash
bash lab/nodes/gen-credentials.sh
docker compose up -d --force-recreate
```

### Working on the Linux server (192.168.1.10)

```bash
docker exec -it -u student -w /home/student netlab-linux bash   # open a shell on it
```

- **Put bash scripts on it:** drop them into `lab/linux/scripts/` on Windows. They appear
  instantly in `/home/student/scripts/` on the server, in both directions.
  `docker cp myscript.sh netlab-linux:/home/student/` works too.
- Ready-made scripts in `~/scripts`:
  - `check-nodes.sh` pings every node and tests whether **port 22** is open
  - `test-access.sh` logs in to every node with `credentials.txt` and checks shell / create file / execute

```bash
ping -c 3 172.10.10.2          # 192.168.1.10 -> node01 through the router
bash scripts/check-nodes.sh    # ping + port 22 on all 10 nodes
bash scripts/test-access.sh    # FULL nodes: shell+file+exec, RESTRICTED: shell only
ssh <user>@172.10.10.2         # log in to a node (see credentials.txt)
```

> Note: `172.10.10.0/28` is public address space, not a private (RFC 1918) range.
> It's safe here because the networks are `internal`, but in a real network use
> `172.16.0.0/12`, `10.0.0.0/8` or `192.168.0.0/16`.

## Project structure

```
netlab/
├── .devcontainer/
│   ├── devcontainer.json   # VS Code "Reopen in Container" config
│   └── Dockerfile          # Debian + nmap, tcpdump, dig, arp-scan, shellcheck ...
├── docker-compose.yml      # 2 isolated networks, router, 10 nodes, linux, tools, dns
├── lab/
│   ├── dns/Corefile        # DNS records for lab.local
│   ├── linux/              # Dockerfile + entrypoint for the Ubuntu server
│   │   └── scripts/        # shared folder -> /home/student/scripts on 192.168.1.10
│   └── nodes/
│       ├── Dockerfile      # Alpine + OpenSSH node image
│       ├── entrypoint.sh   # creates the user, FULL or RESTRICTED mode, route, sshd
│       ├── gen-credentials.sh  # random IT users + passwords
│       └── env/nodeXX.env  # per-node user / password / mode (generated)
├── credentials.txt         # all node logins in one table (generated)
├── netlab.sh               # main automation script (menu + --auto)
├── reports/                # timestamped reports and .pcap captures
└── README.md
```

## Setup (Windows 11)

1. Install WSL2 from an admin PowerShell, then reboot: `wsl --install`
2. Install **Docker Desktop** (https://www.docker.com/products/docker-desktop/) and
   keep "Use the WSL 2 based engine" ticked. Start it.
3. In VS Code, install the **Dev Containers** extension (`ms-vscode-remote.remote-containers`).
4. Open the `netlab` folder in VS Code, press `F1`, and run **Dev Containers: Reopen in Container**.
   The first build takes a few minutes. The build step needs internet; the running lab does not.

## Run it (3 demo commands)

From the VS Code terminal inside the container:

```bash
./netlab.sh --auto            # full scan of the lab -> reports/report_<timestamp>.txt
./netlab.sh                   # interactive menu (option 7 shows the scope guard refusing 8.8.8.8)
cat reports/report_*.txt      # show the report
```

Without VS Code, from PowerShell in the `netlab` folder:

```bash
docker compose up -d --build
docker exec -it netlab-tools bash -c "./netlab.sh --auto"
docker compose down
```

## Modules

| # | Module | Tools |
|---|--------|-------|
| 1 | Host discovery (both networks) | `nmap -sn`, `arp-scan` |
| 2 | Port and service scan | `nmap -sV -p 1-1024,8080` |
| 3 | DNS lookup (forward + reverse) | `dig @192.168.1.53` |
| 4 | Ping and traceroute | `ping`, `traceroute` |
| 5 | Packet capture (.pcap) | `tcpdump` |
| 6 | Full automatic run | all of the above |

## Safety design (scope and ethics)

- **Network isolation:** both networks are `internal: true` **macvlan** networks: no route to
  the internet or your home/college LAN. Macvlan (not bridge) is used so Docker's bridge
  firewall does not block the router; the only path between the networks is the router container.
- **Scope guard:** `in_lab()` turns IPs to integers and checks that every host or CIDR
  falls inside one of `LAB_CIDRS` (`172.10.10.0/28`, `192.168.1.0/24`). Hostnames are resolved first and the IP is checked.
  Refused targets are logged in the report.
- **Credentials** (`credentials.txt`, `student/student`) are random, lab-only accounts. Never reuse them.
- Lint the script with `shellcheck netlab.sh` (installed in the container).
