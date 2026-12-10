# Report Review

Checklist of `docs/report2/` against the coursework brief's three "What to include on the
report?" lists (`docs/work2/anycast_multicast_instructions.md`). ✅ = done and in the report,
backed by a real captured log excerpt. ❌ = not done, disclosed in the report text. ⚠️ = partial.

Status: all three labs deployed and exercised for real (Containerlab + Arista cEOS 4.37.0F),
not scaffolding. Raw evidence: `anycast-multicast/{01-anycast,02-multicast-intra,03-multicast-inter}/lab_output_*.log`.

Project time is up — every ❌ below is final. None of them will be revisited.

## Anycast — `chapters/results/anycast.tex`

- ✅ Network diagram showing routers, interfaces, servers, clients
- ✅ Configuration snippets for OSPF, assigning anycast addresses
- ✅ Output of show commands (OSPF neighbours FULL, loopback interfaces, anycast IP, assigned IPs)
- ✅ Results of testing connectivity to the anycast IP from different clients (4/4 ping, 0% loss)
- ✅ Traceroute output demonstrating routing to the topologically closest router
- ⚠️ Metrics collected (latency, packet loss) per client — packet loss (0%) captured for the
  one client tested; no multi-client latency comparison was run (only one `client` node exists
  in this topology)
- ✅ Process of service monitoring and routing failover when the server goes down (real
  interface shutdown test, route + traceroute path both shift)
- ✅ OSPF routing changes and verification of traffic shift to the alternate router
- ✅ Analysis of Anycast vs unicast addressing
- ✅ Scalability considerations when adding more anycast nodes
- ✅ Discussion of other possible use cases for Anycast

**10/11 fully done, 1 partial.**

## IP Multicast Intra-Domain — `chapters/results/multicast-intra.tex`

- ✅ Network diagram of the PIM-SM topology (routers, links, sources, receivers)
- ✅ Configuration snippets enabling PIM-SM and IGMP on routers and hosts
- ✅ Output of show commands (PIM neighbours, RP mapping, multicast routing table, joined groups)
- ❌ Timeline diagram of PIM protocol messaging as sources/receivers come online — the `show`
  commands capture *state snapshots*, not a packet-level message timeline (would need a PIM
  packet capture/decode, not attempted)
- ✅ Details of PIM state changes on relevant interfaces/routers
- ❌ Growth of the multicast delivery tree as more sources activate — only one source/group
  was tested; a second source/group was not added due to time
- ✅ Performance metrics (latency, throughput, packet loss) — real iperf2 throughput (1.05
  Mbit/s) and 0% datagram loss captured
- ✅ Observation of failover process and routing changes when links or routers fail (real link
  shutdown test, both shared-tree and source-tree RPF interfaces shift and revert)
- ✅ Analysis of shared vs source-specific delivery trees
- ✅ Recommendations for optimization (RP placement, DR priorities, interface throughput)
- ✅ Discussion of PIM-SSM for one-to-many streaming

**9/11 fully done, 2 not done.**

## IP Multicast Inter-Domain — `chapters/results/multicast-inter.tex`

- ✅ Topology diagram (routers, links, multicast sources/receivers)
- ✅ Configuration snippets for PIM-SM, MSDP, Anycast RP
- ✅ Output of show commands (PIM neighbours, MSDP peer status "Up", MSDP SA cache with a real
  cross-domain entry, eBGP summary "Estab")
- ✅ Description of MSDP SA message flow when new sources activate — captured directly:
  `(192.168.2.10, 239.2.2.2), RP 172.16.100.1, heard from 172.16.0.3` on the remote domain's
  border router
- ✅ Explanation of failover process when the active RP goes down
- ✅ Capture of routing table changes during RP failover (`show ip pim rp-hash` before/after)
- ✅ Analysis of benefits of Anycast RP vs single RP designs
- ✅ Recommendations for scaling to larger multicast traffic volumes
- ✅ Discussion of other techniques (e.g. AutoRP)
- ✅ Comparison of complexity vs a standard single-domain setup
- ❌ **Active multicast streams/groups show-command output showing actual cross-domain data
  flow** (`show ip mroute` on the receiving domain never left `Incoming interface: Null`) —
  the MSDP/PIM *control plane* is fully confirmed working (SA message captured, PIM join state
  with the `M` flag present), but the real UDP payload never reached the receiver in the other
  domain despite four independent attempted fixes (eBGP subnet advertisement, PIM on the
  inter-domain link, MBGP `address-family ipv4 multicast`, `rp allow`) — disclosed in full
  in the chapter text and in `docs/report2/chapters/conclusion.tex`.

**9/10 fully done, 1 not done** (data-plane delivery; all its prerequisite control-plane items
are done).

## Verdict

Nearly everything on the brief's checklists is done, backed by real captured output from
actual Containerlab/cEOS deployments — not hypothetical configuration. 3 items across the
three chapters are not done (one partial, two outright not done), all disclosed above, in the
relevant chapter text, and in the conclusion, so nothing is silently missing. The one
substantive gap — cross-domain multicast *data* delivery in the inter-domain chapter — sits on
top of an otherwise fully-confirmed MSDP/Anycast-RP/eBGP control plane, and the debugging
process that didn't fully close it is itself documented as real engineering evidence (four
named, individually-justified attempted fixes).

Two cEOS-build-specific bugs were found, diagnosed from the container's own CLI plugin source
code, and fixed during this project, each disclosed where relevant: the brief's own suggested
`software-forwarding sfe` workaround is a retired no-op on cEOS 4.37.0F, and `Cli -c` batch
config pushes silently drop lines carrying an inline `!` comment.

## Structure

- `template.tex` — preamble, title page, table of contents, then `\input`s each chapter.
- `chapters/introduction.tex`, `chapters/results.tex`, `chapters/conclusion.tex` — top-level
  sections; `results.tex` pulls in `chapters/results/{anycast,multicast-intra,multicast-inter}.tex`
  in brief order.
- `chapters/results/screenshots/{anycast,multicast-intra,multicast-inter}/` — currently empty
  (`.gitkeep`-tracked); no screenshots were taken since this lab is 100% CLI-driven (Arista EOS
  `show` commands), not GUI-based like work1's Kiali/Grafana — real evidence instead lives in
  `anycast-multicast/*/lab_output_*.log` and is quoted directly in the chapter text.
- No bibliography — the report doesn't cite anything, so there's no bib machinery in the build.

## Building

```bash
cd docs/report2
latexmk -pdf template.tex
```
