#!/usr/bin/env bash
set -uo pipefail

# Deploys 03-multicast-inter's (trimmed, 4-router) topology, pushes each
# node's configs/*.txt, starts a cross-domain multicast stream and walks
# through the brief's MSDP/eBGP/Anycast-RP verification + RP-failover
# checks, logging everything to lab_output_<timestamp>.log. See
# 01-anycast/run-lab.sh's header for the CLAB/AUTO env vars.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CLAB="${CLAB:-containerlab}"
TOPO="multicast-inter.clab.yml"
LAB="multicast-inter"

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

if [[ -z "${AUTO:-}" ]]; then
    printf "${Y}Auto mode — run everything without prompts? (y/N): ${N}"
    read -r auto_in
    AUTO=false
    [[ "${auto_in,,}" == "y" ]] && AUTO=true
else
    [[ "${AUTO,,}" == "true" ]] && AUTO=true || AUTO=false
fi

log "=== REAS Multicast Inter-Domain Lab (03-multicast-inter) ==="
log "Date: $(date)"
log ""

# ─────────────────────────────────────────────────────────────────────────────
hdr "1 · DEPLOY TOPOLOGY"
run "sudo $CLAB deploy -t $TOPO"
run "sudo $CLAB inspect -t $TOPO"

# ─────────────────────────────────────────────────────────────────────────────
hdr "2 · PUSH DEVICE CONFIGURATION"
for node in r1 r3 r4 r6; do
    note "configuring $node"
    run "docker exec clab-${LAB}-${node} Cli -p 15 -c \"\$(cat configs/${node}.txt)\""
done

note "letting OSPF/eBGP/PIM/MSDP sessions settle"
sleep 40

# client/source/client2/source2 are plain Linux containers — their lab-facing
# interface (eth1) has no IPv4 by default, and need a route for multicast
# traffic out that interface specifically. Deliberately NOT .1 on any subnet:
# see 02-multicast-intra/run-lab.sh's comment for why (Docker's embedded DNS
# resolver collides with a host LAN gateway at that exact address).
run "docker exec clab-${LAB}-client ip addr add 192.168.1.10/24 dev eth1"
run "docker exec clab-${LAB}-client ip route add 224.0.0.0/4 dev eth1"
run "docker exec clab-${LAB}-source ip addr add 192.168.2.10/24 dev eth1"
run "docker exec clab-${LAB}-source ip route add 224.0.0.0/4 dev eth1"
run "docker exec clab-${LAB}-client2 ip addr add 192.168.21.10/24 dev eth1"
run "docker exec clab-${LAB}-client2 ip route add 224.0.0.0/4 dev eth1"
run "docker exec clab-${LAB}-source2 ip addr add 192.168.22.10/24 dev eth1"
run "docker exec clab-${LAB}-source2 ip route add 224.0.0.0/4 dev eth1"

# ─────────────────────────────────────────────────────────────────────────────
hdr "3 · VERIFY OSPF / EBGP / MSDP SESSIONS"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip ospf neighbor'"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip ospf neighbor'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip bgp summary'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip bgp summary'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip msdp peer'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip msdp peer'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "4 · INSTALL IPERF2 ON SOURCE/CLIENT2"
# apk install on one node only, then docker cp the binary across — see
# 02-multicast-intra/run-lab.sh's comment: this host's embedded Docker DNS
# resolver unpredictably SERVFAILs on some (but not all) of these plain
# Linux containers, for reasons unrelated to our config.
run "docker exec clab-${LAB}-source apk add iperf"
run "docker cp clab-${LAB}-source:/usr/bin/iperf /tmp/iperf-${LAB}"
run "docker cp /tmp/iperf-${LAB} clab-${LAB}-client2:/usr/bin/iperf"
run "docker exec clab-${LAB}-client2 chmod +x /usr/bin/iperf"

# ─────────────────────────────────────────────────────────────────────────────
hdr "5 · START CROSS-DOMAIN MULTICAST STREAM"
run "docker exec -d clab-${LAB}-client2 iperf -s -u -B 239.2.2.2 -i 1"
sleep 2
run "docker exec -d clab-${LAB}-source iperf -c 239.2.2.2 -u -T 32 -t 120 -i 1"
note "letting the stream run for 30s before inspecting state (MSDP SA propagation)"
sleep 30

# ─────────────────────────────────────────────────────────────────────────────
hdr "6 · VERIFY CROSS-DOMAIN STATE"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip msdp sa-cache'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip msdp sa-cache'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "7 · RP FAILOVER TEST — DOMAIN 1"
# Check from r3 (domain 1's OTHER anycast-RP candidate), not r4 (domain 2) —
# shutting down r1's RP loopback only affects domain 1's own RP election.
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"
note "shutting down r1's anycast-RP loopback"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'configure terminal
interface Loopback1
shutdown'"
sleep 10
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip mroute'"
note "restoring r1's anycast-RP loopback"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'configure terminal
interface Loopback1
no shutdown'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "DONE"
printf "\n${G}All sections complete.${N}\n"
printf "Log saved to: ${C}%s${N}\n\n" "$LOG"
