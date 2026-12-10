#!/usr/bin/env bash
set -uo pipefail
# Deliberately not -e: individual `run` failures are caught/logged, not fatal.

# Deploys 01-anycast's topology, pushes each node's configs/*.txt, then walks
# through the brief's verification/connectivity/traceroute/failover checks,
# logging everything to lab_output_<timestamp>.log (same convention as
# kuber/run-lab.sh and servicemesh/run-lab.sh).
#
# CLAB env var: path/name of the containerlab binary to `sudo` (default:
# plain "containerlab", correct on a stock Ubuntu install with it on PATH).
# On this project's NixOS dev machine, sudo matches the literal resolved
# path, so: export CLAB=$(readlink -f $(which containerlab))
#
# AUTO=true env var skips the "run everything without prompts?" question
# (useful for unattended runs); otherwise you're asked once at startup.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CLAB="${CLAB:-containerlab}"
TOPO="anycast.clab.yml"
LAB="anycast"

C='\033[0;36m'
Y='\033[1;33m'
G='\033[0;32m'
R='\033[0;31m'
N='\033[0m'

LOG="lab_output_$(date +%Y%m%d_%H%M%S).log"

log()  { printf '%s\n' "$*" | tee -a "$LOG"; }
hdr()  { printf "\n${G}═══ %s ═══${N}\n" "$*" | tee -a "$LOG"; }
note() { printf "${Y}    ↳ %s${N}\n" "$*"; }

run() {
    local cmd="$1"
    local timeout_secs="${2:-0}"

    printf "\n${C}\$ %s${N}\n" "$cmd"
    printf "\n\$ %s\n" "$cmd" >> "$LOG"

    if ! $AUTO; then
        printf "${Y}  Enter=run  s=skip  q=quit > ${N}"
        read -r choice
        case "${choice,,}" in
            q) log ""; log "=== session ended by user ==="; exit 0 ;;
            s) log "  (skipped)"; return ;;
        esac
    fi

    if [[ $timeout_secs -gt 0 ]]; then
        timeout "$timeout_secs" bash -c "$cmd" 2>&1 | tee -a "$LOG" || true
    else
        eval "$cmd" 2>&1 | tee -a "$LOG" || true
    fi
}

# ── startup ──────────────────────────────────────────────────────────────────
if [[ -z "${AUTO:-}" ]]; then
    printf "${Y}Auto mode — run everything without prompts? (y/N): ${N}"
    read -r auto_in
    AUTO=false
    [[ "${auto_in,,}" == "y" ]] && AUTO=true
else
    [[ "${AUTO,,}" == "true" ]] && AUTO=true || AUTO=false
fi

log "=== REAS Anycast Lab (01-anycast) ==="
log "Date: $(date)"
log ""

# ─────────────────────────────────────────────────────────────────────────────
hdr "1 · DEPLOY TOPOLOGY"
run "sudo $CLAB deploy -t $TOPO"
run "sudo $CLAB inspect -t $TOPO"

# ─────────────────────────────────────────────────────────────────────────────
hdr "2 · PUSH DEVICE CONFIGURATION"
for node in r1 r2 dns1 dns2; do
    note "configuring $node"
    run "docker exec clab-${LAB}-${node} Cli -p 15 -c \"\$(cat configs/${node}.txt)\""
done
# client is a plain Linux container (wbitt/network-multitool) — its lab-facing
# interface (eth1) has no IPv4 by default, and it already has its own default
# route via Containerlab's management network (eth0), so a *targeted* route
# to just the anycast address is added instead of replacing that default.
run "docker exec clab-${LAB}-client ip addr add 192.168.103.1/24 dev eth1"
run "docker exec clab-${LAB}-client ip route add 10.255.255.255/32 via 192.168.103.254 dev eth1"
note "letting OSPF adjacencies settle (point-to-point, fast converge)"
sleep 25

# ─────────────────────────────────────────────────────────────────────────────
hdr "3 · VERIFY OSPF / ANYCAST STATE"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip ospf neighbor'"
run "docker exec clab-${LAB}-r2 Cli -p 15 -c 'show ip ospf neighbor'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip interface brief'"
run "docker exec clab-${LAB}-dns1 Cli -p 15 -c 'show ip route 10.255.255.255'"
run "docker exec clab-${LAB}-dns2 Cli -p 15 -c 'show ip route 10.255.255.255'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip route 10.255.255.255'"
run "docker exec clab-${LAB}-r2 Cli -p 15 -c 'show ip route 10.255.255.255'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "4 · CONNECTIVITY + TRACEROUTE"
run "docker exec clab-${LAB}-client ping -c 4 10.255.255.255"
run "docker exec clab-${LAB}-client traceroute -m 8 10.255.255.255"

# ─────────────────────────────────────────────────────────────────────────────
hdr "5 · FAILOVER TEST — TAKE THE CLOSEST ANYCAST ENDPOINT OFFLINE"
# Simulates "the server goes down" by shutting down dns1's anycast loopback
# from within EOS (withdraws its OSPF route), NOT `docker stop`: stopping/
# restarting a cEOS container breaks Containerlab's veth wiring (its init
# waits forever for "interfaces to connect" since they're attached to the
# netns at deploy time) — shutting the interface is also the more realistic
# simulation of a service failure anyway.
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip route 10.255.255.255'"
note "shutting down dns1's anycast loopback"
run "docker exec clab-${LAB}-dns1 Cli -p 15 -c 'configure terminal
interface Loopback1
shutdown'"
note "waiting for OSPF to reconverge"
sleep 15
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip route 10.255.255.255'"
run "docker exec clab-${LAB}-client ping -c 4 10.255.255.255"
run "docker exec clab-${LAB}-client traceroute -m 8 10.255.255.255"
note "restoring dns1's anycast loopback"
run "docker exec clab-${LAB}-dns1 Cli -p 15 -c 'configure terminal
interface Loopback1
no shutdown'"
note "waiting for OSPF to reconverge back"
sleep 15
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip route 10.255.255.255'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "DONE"
printf "\n${G}All sections complete.${N}\n"
printf "Log saved to: ${C}%s${N}\n\n" "$LOG"
