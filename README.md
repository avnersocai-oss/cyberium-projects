# Cyberium Simulator — Course Projects

Security automation projects built for the **Cyberium Simulator** program (John Bryce).
Each project is a self-contained Bash automation tool, built and proven inside an isolated
Docker lab, with full documentation.

| Project | What it does | Docs |
|---|---|---|
| [`slossh-ssh-assessment/`](slossh-ssh-assessment/) | **SLOSSH** — automated SSH exposure & access assessment (discover → test creds → verify execution → report) | EN + HE PDF |
| [`forensics-automation/`](forensics-automation/) | **forensics.sh** — HDD & memory forensics automation (carving + Volatility 3) | HE PDF |

## Author

- **Avner Mori** — student ID `s10`
- Module: **NX201 — Network Research** (SLOSSH) · Digital Forensics (forensics project)
- Institution: Cyberium Simulator
- Lecturer: Natali

## Important notes

- **Lab use only.** Everything here was built and run against an **isolated** Docker lab
  (internal networks, no internet, throwaway accounts) or public NIST sample images.
  Never use these tools against systems you do not own or have written permission to test.
- **Secrets are redacted.** Real lab passwords were replaced with placeholders
  (`<lab_password>`, `changeme_lab_password`). Generate your own with the included
  `gen-credentials.sh` before running.
- **AI use declared.** An AI assistant helped review drafts, refine logic, build the Docker
  labs and write the documentation. All code was run and verified by the author, who
  understands and can explain every part. See each project's PDF for the full declaration.
