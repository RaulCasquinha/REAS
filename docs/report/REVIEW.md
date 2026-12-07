# Report Review

Checklist of `docs/report/` against the coursework brief's three "What to include in the report?"
lists (`docs/work/work_instructions.pdf`). ✅ = done and in the report. ❌ = not done, disclosed in
the report text and the conclusion. The report builds cleanly end to end
(`latexmk -pdf template.tex`, 29 pages, no undefined references).

Project time is up — every ❌ below is final. None of them will be revisited.

## WordPress / Load Balancing — `chapters/results/wordpress.tex`

- ✅ Topology diagram (load generator, Nginx, WordPress containers)
- ✅ Nginx config snippets + Docker Compose files
- ✅ JMeter test plan and parameters
- ✅ Performance metrics for all five scenarios (single container, multi-container, DB clustering, LB strategies, caching)
- ✅ Comparative analysis: req/s, avg response time, error %, resource usage
- ✅ Load-balancing algorithm evaluation
- ✅ Benefits of horizontal scaling / load balancing
- ✅ Optimization recommendations
- ✅ Health checks, SSL termination, sticky sessions discussion
- ✅ Production considerations (security, reliability, zero-downtime updates)

**10/10.** Nothing outstanding in this chapter.

## Kubernetes — `chapters/results/kubernetes.tex`

- ✅ Architecture diagram, all 11 services
- ✅ Manifests (Deployment/Service/resources) with explanation
- ✅ Baseline performance metrics
- ✅ HPA scaling behavior and timeline
- ❌ JMeter user-journey tests (browse/cart/checkout) — not run; only the built-in Locust load generator was used
- ❌ Resource-constraints scenario (apply lower-than-default CPU/memory limits and observe behavior) — not run
- ⚠️ Manual scaling 1/3/5 replicas — scale events themselves confirmed, but steady-state throughput per replica count was not measured (metrics-server lag made the snapshots unusable for that purpose)
- ❌ Scale-down timing — not observed; the run ended before the 300 s scale-down window elapsed
- ❌ Explicit pod-kill test for self-healing — not run; self-healing is instead evidenced by probe failures recovering naturally at start-up and a node-restart-triggered recreation
- ✅ Rolling update with zero-downtime verification
- ✅ Rollback demonstration
- ✅ Health check configuration and effectiveness
- ✅ Kubernetes vs Docker Compose comparison
- ✅ Bottleneck identification (currencyservice)

**9/14 fully done, 1 partial, 4 not done.** All four ❌/⚠️ items are named in the chapter text and the conclusion.

## Service Mesh (Istio) — `chapters/results/service-mesh.tex`

- ✅ Architecture diagram (istiod, ingress gateway, Envoy sidecars)
- ✅ Installation/configuration documentation (install, sidecar injection, gateway/VirtualService, observability deployment)
- ✅ Load-balancing algorithm comparison (round-robin vs least-request)
- ❌ Circuit breaker failure simulation result — configuration applied and explained, but its effect was not observed (Minikube single-node, low-latency environment recovers too fast)
- ✅ Canary deployment with traffic splitting (90/10, 50/50, plus 0/100) and Kiali/Grafana screenshots
- ✅ mTLS configuration (PERMISSIVE/STRICT/Auto-mTLS) explained
- ✅ Authorization policy testing (allow + default-deny)
- ✅ PERMISSIVE vs STRICT mTLS performance comparison
- ❌ Evidence of encrypted service-to-service communication — no Kiali security-badge screenshot or mTLS-connections Prometheus query result was captured
- ✅ Jaeger distributed tracing examples
- ✅ Kiali service dependency graph
- ✅ Grafana performance dashboards
- ✅ Fault injection: delay, abort, and cascading-failure demonstration with Kiali/Grafana evidence
- ✅ Traffic-management overhead measurement
- ✅ mTLS latency/CPU overhead measurement
- ❌ Sidecar resource overhead (per-pod CPU/memory, `istio-proxy` vs application container) — not measured
- ❌ Control plane resource consumption (`kubectl top pods -n istio-system`) — not measured
- ❌ Total Istio overhead calculation — not computed; traffic-management and mTLS overhead are reported separately, not combined
- ✅ Critical analysis (mesh justified vs overkill, complexity vs benefit, Minikube vs production, learning curve)

**13/19 fully done, 6 not done.** All six ❌ items are named in the chapter text and the conclusion.

## Verdict

Not everything on the brief's checklists is done. 11 items across the Kubernetes and Service Mesh
chapters are not done, and will not be done — they are disclosed above, in the chapter text, and
in the conclusion, so nothing is silently missing. Everything else — all of WordPress, and the
large majority of Kubernetes and Service Mesh — is complete, backed by real data, and the
document is internally consistent (every cross-reference resolves, no undefined labels, no
leftover drafts or stale status claims).

Whether this is "ready to deliver" is a judgment call for the team given the deadline: the gaps
are in secondary/bonus-style measurements (resource-overhead breakdowns, a few operational
edge-case tests), not in the core comparative analysis the brief centers on for either chapter.

## Structure

- `template.tex` — preamble, title page, table of contents, then `\input`s each chapter.
- `chapters/introduction.tex`, `chapters/results.tex`, `chapters/conclusion.tex` — top-level
  sections; `results.tex` pulls in `chapters/results/{wordpress,kubernetes,service-mesh}.tex` in
  brief order.
- `chapters/results/screenshots/{wordpress,service-mesh}/` — evidence screenshots, named for what
  they show (e.g. `cpu-mem-galera-cluster.png`, `kiali-denied-requests.png`). The Kubernetes
  chapter has no screenshots since none were taken during that lab session; it instead includes
  two verbatim transcripts from the real captured log as evidence.
- No bibliography — the report doesn't cite anything, so there's no bib machinery in the build.

## Building

```bash
cd docs/report
latexmk -pdf template.tex
```
