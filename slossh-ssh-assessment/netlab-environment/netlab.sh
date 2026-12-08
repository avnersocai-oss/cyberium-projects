#!/usr/bin/env bash
# =============================================================================
#  netlab.sh - Network automation toolkit for an ISOLATED training lab
#  Course project - John Bryce, Networking / Cyber
#
#  EDUCATIONAL USE ONLY. Every target is checked against LAB_CIDRS and the
#  script refuses anything outside the lab's Docker network.
#
#  Usage:
#     ./netlab.sh            interactive menu
#     ./netlab.sh --auto     run every module against the lab and write a report
#     ./netlab.sh --help
# =============================================================================

set -o nounset
set -o pipefail

# ----------------------------- Configuration ---------------------------------
readonly LAB_NODES_CIDR="172.10.10.0/28"   # 10 SSH nodes  (docker-compose.yml)
readonly LAB_LAN_CIDR="192.168.1.0/24"    # Ubuntu + tools (docker-compose.yml)
readonly LAB_CIDRS=("$LAB_NODES_CIDR" "$LAB_LAN_CIDR")
readonly LAB_SCOPE="${LAB_CIDRS[*]}"
readonly DEFAULT_HOST="192.168.1.10"      # the full Linux server
readonly NODE_HOST="172.10.10.2"          # node01, behind the router
readonly LAB_DNS="192.168.1.53"           # CoreDNS container
readonly LAB_DOMAIN="lab.local"
readonly LAB_TARGETS=("$DEFAULT_HOST" "$LAB_NODES_CIDR")
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
readonly SCRIPT_DIR TIMESTAMP
readonly REPORT_DIR="${SCRIPT_DIR}/reports"
readonly REPORT_FILE="${REPORT_DIR}/report_${TIMESTAMP}.txt"
IFACE="$(ip -o -4 route show to default 2>/dev/null | awk '{print $5; exit}')"
IFACE="${IFACE:-eth0}"

# Colours (disabled when output is not a terminal)
if [[ -t 1 ]]; then
    RED=$'\e[31m'; GRN=$'\e[32m'; YLW=$'\e[33m'; BLU=$'\e[34m'; BLD=$'\e[1m'; RST=$'\e[0m'
else
    RED=""; GRN=""; YLW=""; BLU=""; BLD=""; RST=""
fi

# ------------------------------- Helpers -------------------------------------

# banner: print the educational-use banner
banner() {
    cat <<EOF
${BLU}${BLD}
 _   _      _   _           _
| \\ | | ___| |_| |    __ _ | |__
|  \\| |/ _ \\ __| |   / _\` || '_ \\
| |\\  |  __/ |_| |__| (_| || |_) |
|_| \\_|\\___|\\__|_____\\__,_||_.__/
${RST}
${YLW}${BLD}  *** EDUCATIONAL USE ONLY - ISOLATED LAB: ${LAB_SCOPE} ***${RST}
${YLW}  Scanning networks you do not own or have no written permission
  to test is illegal. This tool refuses targets outside the lab.${RST}

EOF
}

info()  { printf '%s[*]%s %s\n' "$GRN" "$RST" "$*"; }
warn()  { printf '%s[!]%s %s\n' "$YLW" "$RST" "$*" >&2; }
error() { printf '%s[x]%s %s\n' "$RED" "$RST" "$*" >&2; }

# section TITLE: write a header to screen and report
section() {
    local line="=================================================================="
    printf '\n%s\n== %s\n%s\n' "$line" "$*" "$line" | tee -a "$REPORT_FILE"
}

# run_logged CMD...: show the command, run it, copy output into the report
run_logged() {
    printf '$ %s\n' "$*" | tee -a "$REPORT_FILE"
    "$@" 2>&1 | tee -a "$REPORT_FILE"
    return "${PIPESTATUS[0]}"
}

# require_tools: make sure the binaries we need exist
require_tools() {
    local missing=() t
    for t in nmap dig ping traceroute tcpdump ip; do
        command -v "$t" >/dev/null 2>&1 || missing+=("$t")
    done
    if ((${#missing[@]})); then
        error "Missing tools: ${missing[*]} - run this inside the dev container."
        exit 1
    fi
}

# --------------------------- Scope guard (safety) ----------------------------

# ip_to_int A.B.C.D -> prints the 32-bit integer, returns 1 if invalid
ip_to_int() {
    local ip=$1 a b c d
    [[ $ip =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]] || return 1
    a=${BASH_REMATCH[1]} b=${BASH_REMATCH[2]} c=${BASH_REMATCH[3]} d=${BASH_REMATCH[4]}
    ((a <= 255 && b <= 255 && c <= 255 && d <= 255)) || return 1
    echo $(((a << 24) | (b << 16) | (c << 8) | d))
}

# resolve_target NAME -> prints an IPv4 address (hostnames resolved via lab DNS)
resolve_target() {
    local t=$1 addr
    if ip_to_int "$t" >/dev/null; then echo "$t"; return 0; fi
    addr=$(getent ahostsv4 "$t" 2>/dev/null | awk 'NR==1{print $1}')
    [[ -z $addr ]] && addr=$(dig +short "@${LAB_DNS}" "$t" A 2>/dev/null | head -n1)
    [[ -n $addr ]] || return 1
    echo "$addr"
}

# in_cidr TARGET CIDR -> 0 if TARGET (IP, hostname or CIDR) lies fully inside CIDR
in_cidr() {
    local target=$1 cidr=$2 lab_net lab_bits net bits ip lab_mask
    lab_net=${cidr%/*}; lab_bits=${cidr#*/}

    if [[ $target == */* ]]; then          # CIDR target, e.g. 172.10.10.0/28
        net=${target%/*}; bits=${target#*/}
        [[ $bits =~ ^[0-9]+$ ]] && ((bits >= lab_bits && bits <= 32)) || return 1
    else                                    # single host
        net=$(resolve_target "$target") || return 1
        bits=32
    fi

    ip=$(ip_to_int "$net") || return 1
    # A target is in scope when its network part equals the lab network
    # (the prefix check above already guarantees it is not wider than the lab).
    lab_mask=$(((0xFFFFFFFF << (32 - lab_bits)) & 0xFFFFFFFF))
    (((ip & lab_mask) == ($(ip_to_int "$lab_net") & lab_mask)))
}

# in_lab TARGET -> 0 if TARGET is inside ANY of the lab networks (LAB_CIDRS)
in_lab() {
    local cidr
    for cidr in "${LAB_CIDRS[@]}"; do
        in_cidr "$1" "$cidr" && return 0
    done
    return 1
}

# guard_target TARGET -> exits the action (returns 1) when out of scope
guard_target() {
    if in_lab "$1"; then
        return 0
    fi
    error "REFUSED: '$1' is outside the lab scope ${LAB_SCOPE}."
    echo "REFUSED out-of-scope target: $1" >>"$REPORT_FILE"
    return 1
}

# ask PROMPT DEFAULT -> read a value (default when empty)
ask() {
    local reply
    read -r -p "$1 [$2]: " reply
    echo "${reply:-$2}"
}

# ------------------------------- Modules -------------------------------------

# 1) Host discovery: ping sweep + ARP table of the lab subnet
host_discovery() {
    local target=${1:-$LAB_LAN_CIDR}
    guard_target "$target" || return 1
    section "HOST DISCOVERY - $target"
    run_logged nmap -sn -n "$target"
    if command -v arp-scan >/dev/null 2>&1 && [[ $target == "$LAB_LAN_CIDR" ]]; then
        run_logged arp-scan --interface="$IFACE" "$LAB_LAN_CIDR" || warn "arp-scan needs NET_RAW"
    fi
}

# 2) Port + service/version scan
port_scan() {
    local target=${1:-$DEFAULT_HOST}
    guard_target "$target" || return 1
    section "PORT & SERVICE SCAN - $target"
    local pn=()                              # skip ping only for single hosts;
    [[ $target == */* ]] || pn=(-Pn)         # subnets: scan live hosts only (faster)
    run_logged nmap -sV -n "${pn[@]}" -p 1-1024,8080 --open "$target"
}

# 3) DNS lookups against the lab DNS server
dns_lookup() {
    local name=${1:-linux.${LAB_DOMAIN}} ip
    section "DNS LOOKUP - $name (server ${LAB_DNS})"
    run_logged dig "@${LAB_DNS}" "$name" A +noall +answer +stats
    ip=$(dig +short "@${LAB_DNS}" "$name" A | head -n1)
    if [[ -n $ip ]]; then
        run_logged dig "@${LAB_DNS}" -x "$ip" +short
    else
        warn "No A record for $name"
    fi
}

# 4) Ping + traceroute
ping_trace() {
    local target=${1:-$DEFAULT_HOST}
    guard_target "$target" || return 1
    section "PING & TRACEROUTE - $target"
    run_logged ping -c 4 "$target"
    run_logged traceroute -n -m 5 "$target"
}

# 5) Packet capture: N packets on the lab interface, saved as .pcap
packet_capture() {
    local count=${1:-20} host=${2:-$NODE_HOST}
    local pcap="${REPORT_DIR}/capture_${TIMESTAMP}.pcap"
    guard_target "$host" || return 1
    section "PACKET CAPTURE - ${count} packets, host ${host}, iface ${IFACE}"
    # generate some traffic in the background so the capture is not empty
    ( sleep 1; ping -c 3 "$host" >/dev/null 2>&1; nc -z -w 2 "$host" 22 >/dev/null 2>&1 ) &
    run_logged timeout 15 tcpdump -n -i "$IFACE" -c "$count" -w "$pcap" host "$host"
    info "Saved capture: $pcap"
    run_logged tcpdump -n -r "$pcap" -c 10
}

# 6) Full automatic run (the demo)
full_auto() {
    local t
    for t in "${LAB_CIDRS[@]}"; do host_discovery "$t"; done
    for t in "${LAB_TARGETS[@]}"; do port_scan "$t"; done
    dns_lookup "linux.${LAB_DOMAIN}"
    dns_lookup "node01.${LAB_DOMAIN}"
    ping_trace "$DEFAULT_HOST"
    ping_trace "$NODE_HOST"           # shows the hop through the router
    packet_capture 20 "$NODE_HOST"
}

# --------------------------------- Menu --------------------------------------

menu() {
    local choice
    while true; do
        cat <<EOF

${BLD}Lab scope: ${LAB_SCOPE}   Report: ${REPORT_FILE#"$SCRIPT_DIR"/}${RST}
  1) Host discovery
  2) Port & service scan
  3) DNS lookup
  4) Ping & traceroute
  5) Packet capture
  6) Full automatic scan (all of the above)
  7) Test the scope guard (try 8.8.8.8)
  0) Exit
EOF
        read -r -p "Choose: " choice
        case $choice in
            1) host_discovery "$(ask 'Target subnet/host' "$LAB_NODES_CIDR")" ;;
            2) port_scan "$(ask 'Target host' "$DEFAULT_HOST")" ;;
            3) dns_lookup "$(ask 'Name to resolve' "linux.${LAB_DOMAIN}")" ;;
            4) ping_trace "$(ask 'Target host' "$DEFAULT_HOST")" ;;
            5) packet_capture "$(ask 'Packets' 20)" "$(ask 'Host filter' "$NODE_HOST")" ;;
            6) full_auto ;;
            7) port_scan 8.8.8.8 ;;
            0) break ;;
            *) warn "Invalid choice" ;;
        esac
    done
}

usage() {
    cat <<EOF
Usage: $0 [--auto | --help]
  (no args)  interactive menu
  --auto     run every module against the lab, write report to reports/
EOF
}

# --------------------------------- Main --------------------------------------

main() {
    case ${1:-} in
        -h|--help) usage; exit 0 ;;
    esac
    banner
    require_tools
    mkdir -p "$REPORT_DIR"
    {
        echo "NetLab report - $(date '+%Y-%m-%d %H:%M:%S')"
        echo "Host: $(hostname)   Interface: $IFACE   Scope: $LAB_SCOPE"
        echo "EDUCATIONAL USE ONLY - isolated lab network"
    } >"$REPORT_FILE"

    case ${1:-} in
        --auto) full_auto ;;
        "")     menu ;;
        *)      usage; exit 1 ;;
    esac
    info "Report written to: $REPORT_FILE"
}

# Allow "source netlab.sh" for testing without running main
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
