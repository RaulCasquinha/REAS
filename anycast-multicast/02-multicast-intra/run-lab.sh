#!/usr/bin/env bash
set -uo pipefail

# Deploys 02-multicast-intra's topology, pushes each node's configs/*.txt,
# starts a multicast stream and walks through the brief's PIM-SM
# verification/failover/tree-growth checks, logging everything to
# lab_output_<timestamp>.log. See 01-anycast/run-lab.sh's header for the
# CLAB/AUTO env vars.
#
# Brief's "What to include on the report?" checklist (IP Multicast
# Intra-Domain, docs/work2/anycast_multicast_instructions.md) and what
# covers it here:
#   - Network diagram of the PIM-SM topology             -> report only, not scriptable
#   - Config snippets enabling PIM-SM/IGMP                -> §2 (configs/*.txt pushed)
#   - show cmds: PIM neighbours                           -> §4
#   - show cmds: RP mapping                                -> §4 (rp-hash + rp mapping)
#   - show cmds: multicast routing table entries           -> §6
#   - show cmds: joined multicast groups                   -> §6 (show ip igmp groups)
#   - Timeline diagram of PIM messaging                    -> report only (this log's timestamps are the closest proxy)
#   - PIM state changes on relevant interfaces/routers      -> §4 (show ip pim interface)
#   - Growth of the multicast delivery tree                 -> §7 (second source/group joins)
#   - Performance metrics: latency/throughput/packet loss   -> §8 (captured iperf server/client logs)
#   - Failover process / routing changes on link failure    -> §9
#   - Shared vs. source-specific tree analysis               -> report only (built from §6/§9's show ip mroute output)
#   - Optimization recommendations (RP placement, DR, ...)  -> report only (built from §4's show ip pim interface DR data)
#   - PIM-SSM discussion                                     -> report only (this lab configures PIM-SM, not SSM)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CLAB="${CLAB:-containerlab}"
TOPO="multicast-intra.clab.yml"
LAB="multicast-intra"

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

log "=== REAS Multicast Intra-Domain Lab (02-multicast-intra) ==="
log "Date: $(date)"
log ""

# ─────────────────────────────────────────────────────────────────────────────
hdr "1 · DEPLOY TOPOLOGY"
run "sudo $CLAB deploy -t $TOPO"
run "sudo $CLAB inspect -t $TOPO"

# ─────────────────────────────────────────────────────────────────────────────
hdr "2 · PUSH DEVICE CONFIGURATION"
for node in r1 r2 r3; do
    note "configuring $node"
    run "docker exec clab-${LAB}-${node} Cli -p 15 -c \"\$(cat configs/${node}.txt)\""
done

note "letting OSPF/PIM adjacencies settle (PIM hello interval defaults to 30s)"
sleep 40

# client/source are plain Linux containers — their lab-facing interface
# (eth1) has no IPv4 by default, and need a route for multicast traffic out
# that interface specifically (their only other route is the default via
# Containerlab's management network, which would send 239.x.x.x the wrong way).
# NOTE: deliberately NOT .1 on either subnet — Docker's embedded DNS resolver
# records the *host's* real LAN gateway as an upstream forwarder, and on a
# typical home network that's 192.168.1.1; if the container's own interface
# claims that exact address too, DNS resolution inside it starts failing
# with SERVFAIL (confirmed on this host). Using .10 avoids the collision.
run "docker exec clab-${LAB}-client ip addr add 192.168.1.10/24 dev eth1"
run "docker exec clab-${LAB}-client ip route add 224.0.0.0/4 dev eth1"
run "docker exec clab-${LAB}-source ip addr add 192.168.2.10/24 dev eth1"
run "docker exec clab-${LAB}-source ip route add 224.0.0.0/4 dev eth1"

# ─────────────────────────────────────────────────────────────────────────────
hdr "3 · INSTALL IPERF2 ON CLIENT/SOURCE"
# `client`'s embedded Docker DNS resolver (127.0.0.11) reliably SERVFAILs on
# this host for reasons unrelated to our config (confirmed: same image,
# same subnet-collision fix as the apk repo mirror lookup still fails here
# while `source` succeeds) — so `apk add` on `source` only, then `docker cp`
# the resulting binary + its (already-present-on-both) shared libs across,
# rather than depend on `client`'s DNS at all.
run "docker exec clab-${LAB}-source apk add iperf"
run "docker cp clab-${LAB}-source:/usr/bin/iperf /tmp/iperf-${LAB}"
run "docker cp /tmp/iperf-${LAB} clab-${LAB}-client:/usr/bin/iperf"
run "docker exec clab-${LAB}-client chmod +x /usr/bin/iperf"

# ─────────────────────────────────────────────────────────────────────────────
hdr "4 · VERIFY PIM NEIGHBOURS / RP / INTERFACE STATE"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip pim neighbor'"
run "docker exec clab-${LAB}-r2 Cli -p 15 -c 'show ip pim neighbor'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim neighbor'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip pim rp-hash 239.1.1.1'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip pim rp mapping'"
note "PIM state per interface (DR, hello/join-prune timers) — also feeds the report's DR-priority/optimization discussion"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip pim interface'"
run "docker exec clab-${LAB}-r2 Cli -p 15 -c 'show ip pim interface'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip pim interface'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "5 · START MULTICAST STREAM (239.1.1.1)"
# Both ends are long-running and started detached (-d): without redirecting
# their own stdout to a file *inside* the container, `docker exec -d`'s
# output is simply discarded, losing the per-second throughput/loss/jitter
# numbers the brief asks for as "performance metrics" — captured back out
# in §8 instead of trying to tee a detached process live.
run "docker exec -d clab-${LAB}-client sh -c 'iperf -s -u -B 239.1.1.1 -i 1 > /tmp/iperf-recv-239.1.1.1.log 2>&1'"
sleep 2
run "docker exec -d clab-${LAB}-source sh -c 'iperf -c 239.1.1.1 -u -T 32 -t 120 -i 1 > /tmp/iperf-send-239.1.1.1.log 2>&1'"
note "letting the stream run for 15s before inspecting state"
sleep 15

# ─────────────────────────────────────────────────────────────────────────────
hdr "6 · VERIFY MULTICAST TREE / IGMP GROUPS"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip igmp interface Ethernet2'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip igmp groups'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r2 Cli -p 15 -c 'show ip mroute'"
run "docker exec clab-${LAB}-r3 Cli -p 15 -c 'show ip mroute'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "7 · TREE GROWTH — SECOND SOURCE/GROUP ACTIVATES"
note "r1's mroute table above has one (*,G)/(S,G) pair for 239.1.1.1; starting a second, independent stream (239.1.1.2) to show the delivery tree grow"
run "docker exec -d clab-${LAB}-client sh -c 'iperf -s -u -B 239.1.1.2 -i 1 > /tmp/iperf-recv-239.1.1.2.log 2>&1'"
sleep 2
run "docker exec -d clab-${LAB}-source sh -c 'iperf -c 239.1.1.2 -u -T 32 -t 60 -i 1 > /tmp/iperf-send-239.1.1.2.log 2>&1'"
note "letting the second stream join before inspecting state again"
sleep 15
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip igmp groups'"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip mroute'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "8 · PERFORMANCE METRICS (IPERF LOGS)"
note "waiting for the 239.1.1.2 stream (60s, started in §7) to finish so its summary line is in the log"
sleep 50
run "docker exec clab-${LAB}-client cat /tmp/iperf-recv-239.1.1.1.log"
run "docker exec clab-${LAB}-source cat /tmp/iperf-send-239.1.1.1.log"
run "docker exec clab-${LAB}-client cat /tmp/iperf-recv-239.1.1.2.log"
run "docker exec clab-${LAB}-source cat /tmp/iperf-send-239.1.1.2.log"

# ─────────────────────────────────────────────────────────────────────────────
hdr "9 · FAILURE / RECONVERGENCE TEST"
note "shutting down r1<->r3 link"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'configure terminal
interface Ethernet3
shutdown'"
sleep 10
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip mroute'"
note "restoring r1<->r3 link"
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'configure terminal
interface Ethernet3
no shutdown'"
sleep 10
run "docker exec clab-${LAB}-r1 Cli -p 15 -c 'show ip mroute'"

# ─────────────────────────────────────────────────────────────────────────────
hdr "DONE"
printf "\n${G}All sections complete.${N}\n"
printf "Log saved to: ${C}%s${N}\n\n" "$LOG"
