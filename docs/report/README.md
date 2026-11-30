# docs/report/

The written report deliverable for this coursework.

- `template.tex` — main file: preamble, title page, table of contents, then `\input`s each chapter.
- `chapters/` — the report content, one file per section:
  - `01-abstract.tex`, `02-introduction.tex`, `03-state-of-the-art.tex`, `04-methodology.tex`
  - `05-results.tex` — `\section{Results}`, which `\input`s one file per lab chapter from
    `chapters/results/` (`kubernetes.tex`, `service-mesh.tex`; add `wordpress.tex` here when written)
  - `06-discussion.tex`, `07-conclusion.tex`
- `template.pdf` — compiled output (`latexmk -pdf template.tex`).
- `bibliography/` — `references.bib` for citations (currently empty; `\addbibresource` is
  commented out in `template.tex` until there's something to cite).
- `ref.tex` — **not part of this report.** It's a leftover Software Requirements Specification for
  an unrelated "Plan-Scales" project from a different course. Not included/referenced by
  `template.tex`; safe to ignore or remove.

## Building

```bash
latexmk -pdf template.tex
```

## Report status

| Chapter | Report section | Status |
|---|---|---|
| WordPress / Load Balancing | — (`chapters/results/wordpress.tex` to be added) | Not written yet (chapter itself not benchmarked) |
| Kubernetes | `chapters/results/kubernetes.tex` | Complete, backed by real log data |
| Service Mesh | `chapters/results/service-mesh.tex` | Marked pending — script written, not yet executed |
