# Forensics Automation — HDD & Memory Analysis

`forensics.sh` automates a digital-forensics workflow over a disk or memory image:
it carves files with **two** carvers (`foremost` + `photorec`), searches for network
captures, extracts human-readable data (users, passwords, executables) with `strings`,
analyses memory with **Volatility 3** (OS, processes, network, registry), then produces
statistics, a saved report, and a ZIP of all evidence.

> Final Project · Avner Mori (s10) · Lecturer: Natali · Cyberium Simulator

## Run it (in Docker)

```bash
docker build -t forensics-lab .
docker run --rm -v "$PWD:/cases" -w /cases forensics-lab ./forensics.sh memory.img
cat forensics_case_*/report_*.txt
```

## Layout

- `forensics.sh` — the tool (functions, commented, shellcheck-clean)
- `Dockerfile` — Debian image with the forensics tools + Volatility 3
- `docs/Forensics_HE.pdf` — full Hebrew write-up with real output from a Windows XP
  memory image (NIST public sample): 3,954 carved files, process tree, registry hives

The carving output (`forensics_case_*/`, hundreds of MB) is **not** committed — see
`.gitignore`. It is regenerated on every run.

**Lab / educational use only** — run it on evidence you are allowed to analyse.
