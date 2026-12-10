# Report Review

Checklist of `docs/report2/` against the coursework brief's three "What to include on the
report?" lists (`docs/work2/anycast_multicast_instructions.md`). ✅ = done and in the report.
❌ = not done. ⚠️ = partial.

Status: not started. Nothing has been implemented or written yet.

## Anycast — `chapters/results/anycast.tex`

- ❌ Network diagram showing routers, interfaces, servers, clients
- ❌ Configuration snippets for OSPF, assigning anycast addresses
- ❌ Output of show commands (OSPF neighbours, loopback interfaces, anycast IP, assigned IPs)
- ❌ Results of testing connectivity to the anycast IP from different clients
- ❌ Traceroute output demonstrating routing to the topologically closest router
- ❌ Metrics collected (latency, packet loss) per client
- ❌ Process of service monitoring and routing failover when the server goes down
- ❌ OSPF routing changes and verification of traffic shift to the alternate router
- ❌ Analysis of Anycast vs unicast addressing
- ❌ Scalability considerations when adding more anycast nodes
- ❌ Discussion of other possible use cases for Anycast

**0/11.**

## IP Multicast Intra-Domain — `chapters/results/multicast-intra.tex`

- ❌ Network diagram of the PIM-SM topology (routers, links, sources, receivers)
- ❌ Configuration snippets enabling PIM-SM and IGMP on routers and hosts
- ❌ Output of show commands (PIM neighbours, RP mapping, multicast routing table, joined groups)
- ❌ Timeline diagram of PIM protocol messaging as sources/receivers come online
- ❌ Details of PIM state changes on relevant interfaces/routers
- ❌ Growth of the multicast delivery tree as more sources activate
- ❌ Performance metrics (latency, throughput, packet loss)
- ❌ Observation of failover process and routing changes when links or routers fail
- ❌ Analysis of shared vs source-specific delivery trees
- ❌ Recommendations for optimization (RP placement, DR priorities, interface throughput)
- ❌ Discussion of PIM-SSM for one-to-many streaming

**0/11.**

## IP Multicast Inter-Domain — `chapters/results/multicast-inter.tex`

- ❌ Topology diagram (routers, links, multicast sources/receivers)
- ❌ Configuration snippets for PIM-SM, MSDP, Anycast RP
- ❌ Output of show commands (PIM neighbours, multicast routes, RP mapping, MSDP peer status, active streams/groups)
- ❌ Description of MSDP SA message flow when new sources activate
- ❌ Explanation of failover process when the active RP goes down
- ❌ Capture of routing table changes during RP failover
- ❌ Analysis of benefits of Anycast RP vs single RP designs
- ❌ Recommendations for scaling to larger multicast traffic volumes
- ❌ Discussion of other techniques (e.g. AutoRP)
- ❌ Comparison of complexity vs a standard single-domain setup

**0/10.**

## Verdict

Scaffolding only — no lab work or report content has been produced yet. Update this file as
each checklist item is completed.

## Structure

- `template.tex` — preamble, title page, table of contents, then `\input`s each chapter.
- `chapters/introduction.tex`, `chapters/results.tex`, `chapters/conclusion.tex` — top-level
  sections; `results.tex` pulls in `chapters/results/{anycast,multicast-intra,multicast-inter}.tex`
  in brief order.
- `chapters/results/screenshots/{anycast,multicast-intra,multicast-inter}/` — evidence
  screenshots (currently empty, `.gitkeep`-tracked).
- No bibliography — the report doesn't cite anything, so there's no bib machinery in the build.

## Building

```bash
cd docs/report2
latexmk -pdf template.tex
```
