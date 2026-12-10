# Stage 2 — IP Multicast Intra-Domain

Brief: [`docs/work2/anycast_multicast_instructions.md`](../../docs/work2/anycast_multicast_instructions.md) §IP Multicast Intra-Domain.
Report section: [`docs/report2/chapters/results/multicast-intra.tex`](../../docs/report2/chapters/results/multicast-intra.tex).

```mermaid
flowchart LR
    Client["client<br/>192.168.1.0/24<br/>(IGMP receiver)"] --- R1["r1<br/>lo0: 172.16.0.1/32"]
    R1 ---|172.16.12.0/24| R2["r2<br/>lo0: 172.16.0.2/32"]
    R2 --- Source["source<br/>192.168.2.0/24<br/>(multicast source)"]
    R1 ---|172.16.13.0/24| R3["r3 — RP<br/>lo0: 172.16.0.3/32"]
    R2 ---|172.16.23.0/24| R3
```

`r3` is the static Rendezvous Point for PIM-SM. Prerequisite: Containerlab + the `ceos` image —
see `anycast-multicast/README.md`.

## 1. Deploy the topology

```bash
cd anycast-multicast
./apply-config.sh   # pick "02-multicast-intra"
```

## 2. Push device configuration

```bash
docker exec -it clab-multicast-intra-r1 Cli
docker exec -it clab-multicast-intra-r2 Cli
docker exec -it clab-multicast-intra-r3 Cli
```
Paste the matching file from `configs/` into each.

## 3. Install iperf2 on client/source

IPerf3 has issues with multicast; use iperf2 (per the brief):

```bash
docker exec -it clab-multicast-intra-client apk add iperf
docker exec -it clab-multicast-intra-source apk add iperf
```

## 4. Start the stream and join

```bash
# receiver
docker exec -it clab-multicast-intra-client iperf -s -u -B 239.1.1.1 -i 1

# source
docker exec -it clab-multicast-intra-source iperf -c 239.1.1.1 -u -T 32 -t 60 -i 1
```

## 5. Verify

```bash
docker exec clab-multicast-intra-r1 Cli -c "show ip pim neighbor"
docker exec clab-multicast-intra-r1 Cli -c "show ip pim rp-hash 239.1.1.1"
docker exec clab-multicast-intra-r1 Cli -c "show ip mroute"
docker exec clab-multicast-intra-r1 Cli -c "show ip igmp interface Ethernet2"
```

## 6. Failure / redundancy tests

- Bring `r1:eth3`/`r2:eth3` up and down (`docker exec clab-multicast-intra-r1 Cli -c "configure terminal\ninterface Ethernet3\nshutdown"`) and watch `show ip mroute` reconverge.
- Configure a second router as an Anycast RP alongside `r3` (same `rp address` loopback
  anycast'd across two routers, as in stage 1) and kill the active one to test RP failover.
- Add a second source/group and compare the resulting shared tree (`(*,G)`) vs
  source-specific tree (`(S,G)`) entries in `show ip mroute`.

## What to capture for the report

See the brief's checklist (reproduced in `multicast-intra.tex`'s comment block): PIM-SM
topology diagram, PIM/IGMP config snippets, `show` command output, a PIM messaging timeline,
tree-growth/performance/failover observations, shared-vs-source-tree analysis, optimization
recommendations, and a PIM-SSM discussion.

## Cleanup

```bash
cd anycast-multicast
./cluster.sh kill
```
