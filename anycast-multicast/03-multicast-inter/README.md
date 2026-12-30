# Stage 3 — IP Multicast Inter-Domain

Brief: [`docs/work2/anycast_multicast_instructions.md`](../../docs/work2/anycast_multicast_instructions.md) §IP Multicast Inter-Domain.
Report section: [`docs/report2/chapters/results/multicast-inter.tex`](../../docs/report2/chapters/results/multicast-inter.tex).

Two PIM-SM domains (AS 65001: `r1`/`r3`; AS 65002: `r4`/`r6`), joined via an eBGP + MSDP link
between the two domains' border routers (`r3` and `r6`). **Trimmed from the brief's original
6-router design** (dropping the `r2`/`r5` transit routers; `client`/`client2` attach to `r1`/`r4`,
`source`/`source2` attach to the border routers `r3`/`r6`) to fit this host's RAM — see
`multicast-inter.clab.yml`'s header comment for the measured per-node footprint this was based
on. Both candidate-RP-per-domain Anycast-RP redundancy and the MSDP/eBGP inter-domain mechanics
are unaffected by the trim.

```mermaid
flowchart LR
    subgraph D1["Domain 1 — AS 65001"]
        Client["client<br/>192.168.1.0/24"] --- R1["r1<br/>lo0 172.16.0.1/32<br/>anycast RP candidate"]
        R1 ---|172.16.13.0/24| R3["r3<br/>lo0 172.16.0.3/32<br/>anycast RP candidate<br/>Lo1 172.16.100.1/32"]
        R3 --- Source["source<br/>192.168.2.0/24"]
    end

    subgraph D2["Domain 2 — AS 65002"]
        Client2["client2<br/>192.168.21.0/24"] --- R4["r4<br/>lo0 172.17.0.1/32<br/>anycast RP candidate"]
        R4 ---|172.17.13.0/24| R6["r6<br/>lo0 172.17.0.3/32<br/>anycast RP candidate<br/>Lo1 172.17.100.1/32"]
        R6 --- Source2["source2<br/>192.168.22.0/24"]
    end

    R3 ---|eBGP + MSDP<br/>172.16.99.0/30| R6
```

`source`/`source2` attach to the border routers (`r3`/`r6`), not `r1`/`r4`, deliberately: when a
source's designated router is also the currently-active anycast RP, the PIM Register is purely
local and this cEOS build never triggers its MSDP SA-origination hook (confirmed; see
`configs/r3.txt` and `docs/report2/chapters/results/multicast-inter.tex`).

Within each domain, the RP address (`172.16.100.1` / `172.17.100.1`) is an **Anycast RP**
shared by both routers, kept in sync by an intra-domain MSDP mesh — this gives intra-domain
RP redundancy. `r3`/`r6` additionally peer via **inter-domain MSDP** (using their unique,
non-anycast loopbacks) to exchange active-source (SA) information between the two otherwise-
independent PIM-SM domains, and via **eBGP** to advertise reachability of each other's RP
loopbacks.

## 1. Deploy the topology

```bash
cd anycast-multicast
./apply-config.sh   # pick "03-multicast-inter"
```

## 2. Push device configuration

```bash
for n in r1 r3 r4 r6; do
  echo "== $n =="
  docker exec -it clab-multicast-inter-$n Cli
done
```
Paste the matching file from `configs/` into each.

## 3. Start a cross-domain stream

```bash
docker exec -it clab-multicast-inter-client2 apk add iperf
docker exec -it clab-multicast-inter-source  apk add iperf

# receiver in domain 2
docker exec -it clab-multicast-inter-client2 iperf -s -u -B 239.2.2.2 -i 1

# source in domain 1
docker exec -it clab-multicast-inter-source iperf -c 239.2.2.2 -u -T 32 -t 60 -i 1
```

## 4. Verify

```bash
docker exec clab-multicast-inter-r3 Cli -c "show ip bgp summary"
docker exec clab-multicast-inter-r3 Cli -c "show ip msdp peer"
docker exec clab-multicast-inter-r3 Cli -c "show ip msdp sa-cache"
docker exec clab-multicast-inter-r6 Cli -c "show ip mroute"
docker exec clab-multicast-inter-r6 Cli -c "show ip pim rp-hash 239.2.2.2"
```

## 5. RP failover test

```bash
# domain 1: shut down the active anycast-RP candidate and confirm r3 takes over
docker exec clab-multicast-inter-r1 Cli -c "configure terminal
interface Loopback1
shutdown"
docker exec clab-multicast-inter-r3 Cli -c "show ip pim rp-hash 239.2.2.2"
```

Check from `r3`, domain 1's *other* anycast-RP candidate — not `r4`, which is in domain 2 and
unaffected by `r1` going down.

Add a second source/group pair and inspect the `(S,G)` states that populate in `show ip
mroute` / `show ip msdp sa-cache` on both border routers.

## What to capture for the report

See the brief's checklist (reproduced in `multicast-inter.tex`'s comment block): topology
diagram, PIM-SM/MSDP/Anycast-RP config snippets, `show` command output, MSDP SA message flow
description, RP failover explanation + routing-table capture, Anycast-RP-vs-single-RP
analysis, scaling recommendations, AutoRP discussion, and a complexity comparison against the
single-domain setup from stage 2. Also disclose the 6→4 router trim and why.

## Cleanup

```bash
cd anycast-multicast
./cluster.sh kill
```
