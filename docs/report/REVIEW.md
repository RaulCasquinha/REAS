# Report Review

Status snapshot of `docs/report/` (the written deliverable), for anyone on the team picking this
up. All three lab chapters are complete and backed by real measured data. The report builds
cleanly (`latexmk -pdf template.tex`, 29 pages, no undefined references).

## Chapter status

| Chapter | Section | Status |
|---|---|---|
| WordPress / Load Balancing | `chapters/results/wordpress.tex` | Complete — JMeter + `docker stats` data across single container, 3-replica Nginx LB, Nginx caching, Galera cluster |
| Kubernetes | `chapters/results/kubernetes.tex` | Complete — real log data from `kuber/lab_output_20261102_170604.log` |
| Service Mesh (Istio) | `chapters/results/service-mesh.tex` | Complete — Istio/Prometheus/Kiali/Grafana/Jaeger data |

## Known open items

These are intentionally disclosed in the report itself (chapter text + conclusion), not hidden
gaps — listed here so the team knows what's left if there's time to close them:

- **Kubernetes — resource-constraints scenario.** The brief asks to apply lower-than-default
  CPU/memory limits and observe behavior; not yet run.
- **Kubernetes — JMeter user journeys.** Browse/add-to-cart/checkout JMeter test plans were not
  executed (only the built-in Locust load generator was used).
- **Kubernetes — explicit pod-kill test, scale-down timing, 1/3/5-replica steady-state
  throughput.** Noted as remaining in the conclusion.
- **Service Mesh — circuit breaker.** The `DestinationRule`/outlier-detection config is applied
  and explained, but its effect could not be observed: Minikube's single-node, low-latency
  environment ejects and recovers hosts too fast to see in practice.

All four require running more experiments against the live Minikube/Istio cluster — whoever picks
this up next will need lab access to close them out.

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
