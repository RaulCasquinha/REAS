# docs/report/

The written report deliverable for this coursework.

- `template.tex` — main file: preamble, title page, table of contents, then `\input`s each chapter.
- `chapters/` — the report content:
  - `introduction.tex` — `\section{Introduction}`, overview of the three lab chapters.
  - `results.tex` — `\section{Results}`, which `\input`s one file per lab chapter from
    `chapters/results/`, in brief order: `wordpress.tex`, `kubernetes.tex`, `service-mesh.tex`.
  - `conclusion.tex` — `\section{Conclusion}`, one paragraph per lab summarizing findings and
    naming anything that was not done.
- `template.pdf` — compiled output (`latexmk -pdf template.tex`).

## Building

```bash
latexmk -pdf template.tex
```

## Report status

| Chapter | Report section | Status |
|---|---|---|
| WordPress / Load Balancing | `chapters/results/wordpress.tex` | Complete, backed by real JMeter/`docker stats` data |
| Kubernetes | `chapters/results/kubernetes.tex` | Complete, backed by real log data (`kuber/lab_output_20261102_170604.log`). Disclosed gaps: JMeter user-journey tests and the brief's resource-constraints scenario were not run; see Section "Scaling experiments" and the conclusion. |
| Service Mesh | `chapters/results/service-mesh.tex` | Complete, backed by real Istio/Prometheus/Kiali/Grafana/Jaeger data. Disclosed gap: the circuit breaker was configured but its effect could not be observed on single-node Minikube; see the "Traffic management" subsection and the conclusion. |
