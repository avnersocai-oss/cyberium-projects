#!/bin/bash
# ==============================================================================
# Project: HDD & Memory Forensics Automation - Final Project
# Module: NX212 - Windows Forensics
# Institution: Cyberium Simulator
# Student Name: Avner Mori
# Student ID: s10
# Lecturer Name: Natali
# ==============================================================================
# What it does (all automatic after the file name is given):
#   01  carve data from a disk/memory image, pull network traffic, find
#       human-readable data (executables, usernames, passwords).
#   02  analyse a memory image with Volatility 3 (OS, processes, network,
#       registry).
#   03  show statistics, save a report, and zip everything together.
#
# LAB / EDUCATIONAL USE ONLY - run it on evidence you are allowed to analyse.
# Usage:  sudo ./forensics.sh <image_file>
#         sudo ./forensics.sh -h
# ==============================================================================

# ------------------------------ Settings -------------------------------------
TOOLS=(foremost binwalk tcpflow tcpdump strings zip vol)   # tools we rely on
CARVE_OUT="carved"                                          # carver output dir
STAMP="$(date +%Y%m%d_%H%M%S)"
CASE_DIR="forensics_case_${STAMP}"                         # everything goes here
REPORT="${CASE_DIR}/report_${STAMP}.txt"

# ------------------------------ Helpers --------------------------------------

# show_help: print usage (-h)
show_help() {
    echo "=================================================="
    echo " HDD & Memory Forensics Automation"
    echo "=================================================="
    echo " Usage: sudo ./forensics.sh <image_file>"
    echo " Example: sudo ./forensics.sh memory.raw"
    echo "   -h   show this help and exit"
    echo "=================================================="
    exit 0
}

# log: print to screen and append to the report file
log() { echo "$*" | tee -a "$REPORT"; }

# ------------------------- 01 Checks and input -------------------------------

# check_root: the carvers and Volatility need root; stop if we are not (1.1)
check_root() {
    if [[ $EUID -ne 0 ]]; then
        echo "[-] This script must be run as root. Try: sudo $0 $*"
        exit 1
    fi
}

# get_file: take the image name from the argument, make sure it exists (1.2)
get_file() {
    IMAGE="$1"
    if [[ -z $IMAGE ]]; then
        read -r -p "Enter the image file to analyse: " IMAGE
    fi
    if [[ ! -f $IMAGE ]]; then
        echo "[-] File '$IMAGE' not found."
        exit 1
    fi
    IMAGE="$(readlink -f "$IMAGE")"
}

# install_tools: install any forensics tool that is missing (1.3)
install_tools() {
    local missing=()
    for t in "${TOOLS[@]}"; do
        command -v "$t" >/dev/null 2>&1 || missing+=("$t")
    done
    if [[ ${#missing[@]} -eq 0 ]]; then
        log "[*] All forensics tools are already installed."
        return
    fi
    log "[*] Installing missing tools: ${missing[*]}"
    apt-get update -y >/dev/null 2>&1
    # map the "vol" command to its package name
    local pkgs=("${missing[@]/vol/volatility3}")
    apt-get install -y "${pkgs[@]}" >/dev/null 2>&1 \
        || log "[!] Some tools could not be installed automatically."
}

# ------------------------- 01 Carving & artifacts ----------------------------

# run_carvers: use two different carvers to extract data into the case (1.4,1.5)
run_carvers() {
    mkdir -p "${CASE_DIR}/${CARVE_OUT}"
    # carver 1: foremost - rebuilds files from their header/footer signatures
    log "[*] Carving with foremost ..."
    foremost -i "$IMAGE" -o "${CASE_DIR}/${CARVE_OUT}/foremost" >/dev/null 2>&1

    # carver 2: photorec - signature carver, run in batch (non-interactive) mode
    log "[*] Carving with photorec ..."
    mkdir -p "${CASE_DIR}/${CARVE_OUT}/photorec"
    photorec /d "${CASE_DIR}/${CARVE_OUT}/photorec/recup" /cmd "$IMAGE" \
        wholespace,fileopt,everything,enable,search >/dev/null 2>&1

    CARVED_COUNT=$(find "${CASE_DIR}/${CARVE_OUT}" -type f ! -name 'audit.txt' ! -name 'report.xml' 2>/dev/null | wc -l)
    log "[+] Carving done. Files extracted: ${CARVED_COUNT}"
}

# extract_network: look for captured network traffic (pcap) in the image (1.6)
extract_network() {
    log "[*] Searching for network traffic (pcap) ..."
    local pcap_dir="${CASE_DIR}/network"
    mkdir -p "$pcap_dir"
    # fast signature search for capture-file markers inside the image
    grep -a -o -m 50 -E 'tcpdump|libpcap|\.pcap[a-z]*' "$IMAGE" 2>/dev/null | sort | uniq -c \
        > "${pcap_dir}/network_signatures.txt"
    # collect any pcap files the carvers pulled out
    mapfile -t pcaps < <(find "$CASE_DIR" -type f \( -iname '*.pcap' -o -iname '*.pcapng' \) 2>/dev/null)
    if [[ ${#pcaps[@]} -gt 0 ]]; then
        for p in "${pcaps[@]}"; do
            local size; size=$(du -h "$p" | cut -f1)
            log "[+] Network capture found: $p  (size: $size)"
        done
    else
        log "[-] No network capture (pcap) found in the image."
    fi
}

# find_readable: look for human-readable data - executables, users, passwords (1.7)
find_readable() {
    log "[*] Extracting human-readable strings ..."
    local str="${CASE_DIR}/strings.txt"
    strings -n 6 "$IMAGE" > "$str" 2>/dev/null

    local creds="${CASE_DIR}/interesting.txt"
    # grep for words that often sit next to secrets and accounts
    grep -niE 'password|passwd|pwd|username|user name|login|administrator|root:' "$str" \
        | head -n 200 > "$creds"
    local exe="${CASE_DIR}/executables.txt"
    # MZ = Windows PE header, ELF = Linux executable
    grep -naE 'MZ|ELF|\.exe|\.dll' "$str" | head -n 200 > "$exe"

    log "[+] Possible credentials/users: $(wc -l < "$creds") lines  -> $creds"
    log "[+] Possible executables     : $(wc -l < "$exe") lines  -> $exe"
}

# ------------------------- 02 Volatility 3 -----------------------------------

# vol_run: check the image is analysable, then run the Volatility plugins (02)
vol_run() {
    log ""
    log "===== 02 MEMORY ANALYSIS (Volatility 3) ====="
    # 2.1 / 2.4 - can Volatility read it? windows.info also identifies the OS
    log "[*] Checking the image with Volatility (windows.info) ..."
    if ! vol -q -f "$IMAGE" windows.info > "${CASE_DIR}/vol_info.txt" 2>/dev/null; then
        log "[-] Volatility cannot analyse this file as a Windows memory image."
        log "    (It may be a disk image or an unsupported OS - carving above still ran.)"
        VOL_OK=0
        return
    fi
    VOL_OK=1
    # save the detected OS in a variable (2.4)
    OS_DETECTED=$(grep -iE 'NtSystemRoot|NtMajorVersion|NtProductType|Is64Bit' "${CASE_DIR}/vol_info.txt" | head -4 | tr '\n' ' ')
    log "[+] Image is analysable. OS: ${OS_DETECTED:-Windows (see vol_info.txt)}"

    log "[*] Running processes (windows.pslist) ..."
    vol -q -f "$IMAGE" windows.pslist > "${CASE_DIR}/processes.txt" 2>/dev/null
    log "    -> $(grep -c . "${CASE_DIR}/processes.txt") lines saved to processes.txt"

    log "[*] Network connections (windows.netscan) ..."
    vol -q -f "$IMAGE" windows.netscan > "${CASE_DIR}/network_connections.txt" 2>/dev/null
    log "    -> $(grep -c . "${CASE_DIR}/network_connections.txt") lines saved to network_connections.txt"

    log "[*] Registry hives (windows.registry.hivelist) ..."
    vol -q -f "$IMAGE" windows.registry.hivelist > "${CASE_DIR}/registry.txt" 2>/dev/null
    log "    -> $(grep -c . "${CASE_DIR}/registry.txt") lines saved to registry.txt"
}

# ------------------------- 03 Results ----------------------------------------

# make_report: statistics, a saved report, and a zip of everything (03)
make_report() {
    local end_time; end_time=$(date '+%Y-%m-%d %H:%M:%S')
    local files_total; files_total=$(find "$CASE_DIR" -type f | wc -l)
    {
        echo "=================================================="
        echo "            FORENSICS CASE REPORT"
        echo "=================================================="
        echo " Image analysed    : $IMAGE"
        echo " Image size        : $(du -h "$IMAGE" | cut -f1)"
        echo " Analysis started  : $START_TIME"
        echo " Analysis finished : $end_time"
        echo " Carved files      : ${CARVED_COUNT:-0}"
        echo " Files in case dir : $files_total"
        echo " Volatility usable : $([[ ${VOL_OK:-0} -eq 1 ]] && echo yes || echo no)"
        echo " Case directory    : $CASE_DIR"
        echo "=================================================="
    } | tee -a "$REPORT"

    # 3.3 - zip the extracted files together with the report
    local zipfile="${CASE_DIR}.zip"
    zip -r -q "$zipfile" "$CASE_DIR"
    log "[*] Everything zipped to: $zipfile"
}

# -------------------------------- Main ---------------------------------------
main() {
    [[ "$1" == "-h" || "$1" == "--help" ]] && show_help
    check_root "$@"
    mkdir -p "$CASE_DIR"
    START_TIME=$(date '+%Y-%m-%d %H:%M:%S')

    echo "=================================================="
    echo "   HDD & MEMORY FORENSICS AUTOMATION (lab use)"
    echo "=================================================="
    get_file "$1"
    log "[*] Target image: $IMAGE"
    install_tools

    log ""
    log "===== 01 HDD / MEMORY ANALYSIS ====="
    run_carvers
    extract_network
    find_readable

    vol_run          # 02

    log ""
    log "===== 03 RESULTS ====="
    make_report
    log "[*] Done."
}

main "$@"
