# Stage 1 — Anycast

Brief: [`docs/work2/anycast_multicast_instructions.md`](../../docs/work2/anycast_multicast_instructions.md) §Anycast.
Report section: [`docs/report2/chapters/results/anycast.tex`](../../docs/report2/chapters/results/anycast.tex).

```mermaid
flowchart LR
    DNS1["dns1 (ISP#1)<br/>192.168.101.0/24<br/>anycast Lo1: 10.255.255.255/32"] --- R1
    R1["r1<br/>lo0: 172.16.0.1/32"] ---|172.16.12.0/24| R2["r2<br/>lo0: 172.16.0.2/32"]
    R2 --- DNS2["dns2 (ISP#2)<br/>192.168.102.0/24<br/>anycast Lo1: 10.255.255.255/32"]
    R1 --- Client["client (ISP#3)<br/>192.168.103.0/24"]
```

`dns1`/`dns2` each advertise the shared anycast loopback (`10.255.255.255/32`) into OSPF; `r1`
and `r2` pick whichever one is topologically closer based on OSPF cost. (The brief's "Lab
Network" link is omitted — it required a macvlan on a real host uplink, not needed for any
checklist item here; outbound internet for the containers comes from Containerlab's own
management network instead.)

## 1. Deploy the topology

```bash
cd anycast-multicast
./apply-config.sh   # pick "01-anycast"
```

## 2. Push device configuration

For each node, open its CLI and paste the matching file from `configs/`:

```bash
docker exec -it clab-anycast-r1   Cli
docker exec -it clab-anycast-r2   Cli
docker exec -it clab-anycast-dns1 Cli
docker exec -it clab-anycast-dns2 Cli
```

On `client` (a plain Linux container, no Arista CLI), add a default route to `r1`:

```bash
docker exec -it clab-anycast-client ip route add default via 192.168.103.254
```

## 3. Verify

```bash
# OSPF neighbours and loopbacks
docker exec clab-anycast-r1 Cli -c "show ip ospf neighbor"
docker exec clab-anycast-r1 Cli -c "show ip interface brief"
docker exec clab-anycast-dns1 Cli -c "show ip route 10.255.255.255"

# anycast reachability + which router answers from where
docker exec clab-anycast-client ping -c 4 10.255.255.255
docker exec clab-anycast-client traceroute 10.255.255.255
```

## 4. Test failover

```bash
# stop whichever DNS server is currently closest
docker stop clab-anycast-dns1
docker exec clab-anycast-client ping -c 4 10.255.255.255   # should now route via r2 -> dns2
docker exec clab-anycast-r1 Cli -c "show ip route 10.255.255.255"
docker start clab-anycast-dns1
```

## What to capture for the report

See the brief's "What to include on the report?" checklist (reproduced in
`anycast.tex`'s comment block): network diagram, OSPF/anycast config snippets, `show`
command output, connectivity + traceroute results, per-client latency/packet-loss metrics,
the failover sequence above, and the Anycast-vs-unicast / scalability / use-case analysis.

## Cleanup

```bash
cd anycast-multicast
./cluster.sh kill
```
