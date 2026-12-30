#!/usr/bin/env bash
set -uo pipefail

# Deploys 03-multicast-inter's (trimmed, 4-router) topology, pushes each
# node's configs/*.txt, starts a cross-domain multicast stream and walks
# through the brief's MSDP/eBGP/Anycast-RP verification + RP-failover
# checks, logging everything to lab_output_<timestamp>.log. See
# 01-anycast/run-lab.sh's header for the CLAB/AUTO env vars.
#
# Brief's "What to include on the report?" checklist (IP Multicast
# Inter-Domain, docs/work2/anycast_multicast_instructions.md) and what
# covers it here:
#   - Topology diagram (routers, links, sources/receivers)   -> report only, not scriptable
#   - Config snippets for PIM-SM/MSDP/Anycast RP               -> §2 (configs/*.txt pushed)
#   - show cmds: PIM neighbours                                 -> §4
#   - show cmds: multicast route entries                        -> §7 (and §8's growth step)
#   - show cmds: RP mapping information                         -> §4 (show ip pim rp mapping)
#   - show cmds: MSDP peer status                               -> §3 (peer) + §4 (summary)
#   - show cmds: active multicast streams/groups                -> §7 (show ip igmp groups)
#   - Description of MSDP SA message flow on source activation  -> report only (built from §6/§8's sa-cache output)
#   - Explanation of RP failover process                        -> report only (built from §10/§11's output)
#   - Capture of routing table changes during RP failover       -> §10/§11 (show ip route <anycast-RP>)
#   - Anycast RP vs. single-RP analysis                         -> report only
#   - Scaling recommendations for larger multicast volumes      -> report only
#   - AutoRP/other-automation discussion                        -> report only (this lab uses static RP, not AutoRP/BSR)
#   - Complexity comparison vs. the single-domain setup (§2)    -> report only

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
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip bgp'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip bgp'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip msdp peer'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip msdp peer'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "4 · VERIFY PIM NEIGHBOURS / RP MAPPING / MSDP SUMMARY"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip pim neighbor'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim neighbor'"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip pim neighbor'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip pim neighbor'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim rp mapping'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip pim rp mapping'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip msdp summary'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip msdp summary'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "5 · INSTALL IPERF2 ON ALL FOUR HOSTS"
# apk install on one node only, then docker cp the binary across — see
# 02-multicast-intra/run-lab.sh's comment: this host's embedded Docker DNS
# resolver unpredictably SERVFAILs on some (but not all) of these plain
# Linux containers, for reasons unrelated to our config. client/source2 also
# need iperf for §8's reverse-direction stream.
run "docker exec clab-${LAB}-source apk add iperf"
run "docker cp clab-${LAB}-source:/usr/bin/iperf /tmp/iperf-${LAB}"
run "docker cp /tmp/iperf-${LAB} clab-${LAB}-client2:/usr/bin/iperf"
run "docker exec clab-${LAB}-client2 chmod +x /usr/bin/iperf"
run "docker cp /tmp/iperf-${LAB} clab-${LAB}-client:/usr/bin/iperf"
run "docker exec clab-${LAB}-client chmod +x /usr/bin/iperf"
run "docker cp /tmp/iperf-${LAB} clab-${LAB}-source2:/usr/bin/iperf"
run "docker exec clab-${LAB}-source2 chmod +x /usr/bin/iperf"

# ─────────────────────────────────────────────────────────────────────────────
hdr "6 · START CROSS-DOMAIN MULTICAST STREAM (239.2.2.2, domain1 -> domain2)"
# Both ends are long-running and started detached (-d): without redirecting
# their own stdout to a file *inside* the container, docker exec -d's output
# is simply discarded — losing the throughput/loss numbers the brief asks
# for, and specifically the direct evidence for this chapter's disclosed
# "payload never reached client2" finding. Captured back out in §9.
run "docker exec -d clab-${LAB}-client2 sh -c 'iperf -s -u -B 239.2.2.2 -i 1 > /tmp/iperf-recv-239.2.2.2.log 2>&1'"
sleep 2
run "docker exec -d clab-${LAB}-source sh -c 'iperf -c 239.2.2.2 -u -T 32 -t 120 -i 1 > /tmp/iperf-send-239.2.2.2.log 2>&1'"
note "letting the stream run for 30s before inspecting state (MSDP SA propagation)"
sleep 30

# ─────────────────────────────────────────────────────────────────────────────
hdr "7 · VERIFY CROSS-DOMAIN STATE"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip msdp sa-cache'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip msdp sa-cache'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip igmp groups'"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip igmp groups'"
note "documenting the known RPF gap (see multicast-inter.tex) with the actual show ip rpf output"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'show ip rpf 192.168.2.10'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip rpf 192.168.2.10'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "8 · TREE GROWTH — SECOND SOURCE, REVERSE DIRECTION (239.3.3.3, domain2 -> domain1)"
note "r1's mroute above has one (S,G) for 239.2.2.2; starting a second, independent stream in the OTHER direction (source2 -> client) to populate a second (S,G) and exercise MSDP SA origination from r6 instead of r3"
run "docker exec -d clab-${LAB}-client sh -c 'iperf -s -u -B 239.3.3.3 -i 1 > /tmp/iperf-recv-239.3.3.3.log 2>&1'"
sleep 2
run "docker exec -d clab-${LAB}-source2 sh -c 'iperf -c 239.3.3.3 -u -T 32 -t 60 -i 1 > /tmp/iperf-send-239.3.3.3.log 2>&1'"
note "letting the second stream's SA propagate before inspecting state again"
sleep 30
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip msdp sa-cache'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip msdp sa-cache'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip mroute'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "9 · PERFORMANCE METRICS (IPERF LOGS)"
note "waiting for the 239.3.3.3 stream (60s, started in §8) to finish so its summary line is in the log"
sleep 50
run "docker exec clab-${LAB}-client2 cat /tmp/iperf-recv-239.2.2.2.log"
run "docker exec clab-${LAB}-source cat /tmp/iperf-send-239.2.2.2.log"
run "docker exec clab-${LAB}-client cat /tmp/iperf-recv-239.3.3.3.log"
run "docker exec clab-${LAB}-source2 cat /tmp/iperf-send-239.3.3.3.log"

# ─────────────────────────────────────────────────────────────────────────────
hdr "10 · RP FAILOVER TEST — DOMAIN 1"
# Check from r3 (domain 1's OTHER anycast-RP candidate), not r4 (domain 2) —
# shutting down r1's RP loopback only affects domain 1's own RP election.
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip route 172.16.100.1'"
note "shutting down r1's anycast-RP loopback"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'configure terminal
interface Loopback1
shutdown'"
sleep 10
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip route 172.16.100.1'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip mroute'"
note "restoring r1's anycast-RP loopback"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'configure terminal
interface Loopback1
no shutdown'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "11 · RP FAILOVER TEST — DOMAIN 2"
# Mirrors §10: check from r6 (domain 2's OTHER anycast-RP candidate), not r3.
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip route 172.17.100.1'"
note "shutting down r4's anycast-RP loopback"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'configure terminal
interface Loopback1
shutdown'"
sleep 10
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip pim rp-hash 239.2.2.2'"
run "docker exec clab-${LAB}-r6 Cli -p 15 -c 'show ip route 172.17.100.1'"
note "restoring r4's anycast-RP loopback"
run "docker exec clab-${LAB}-r4 Cli -p 15 -c 'configure terminal
interface Loopback1
no shutdown'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "DONE"
printf "\n${G}All sections complete.${N}\n"
printf "Log saved to: ${C}%s${N}\n\n" "$LOG"
