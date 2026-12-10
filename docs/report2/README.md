# docs/report2/

The written report deliverable for the work2 coursework (Anycast and Multicast).

- `template.tex` — main file: preamble, title page, table of contents, then `\input`s each chapter.
- `chapters/` — the report content:
  - `introduction.tex` — `\section{Introduction}`, overview of the three lab chapters.
  - `results.tex` — `\section{Results}`, which `\input`s one file per lab chapter from
    `chapters/results/`, in brief order: `anycast.tex`, `multicast-intra.tex`, `multicast-inter.tex`.
  - `conclusion.tex` — `\section{Conclusion}`, one paragraph per lab summarizing findings and
    naming anything that was not done.
- `template.pdf` — compiled output (`latexmk -pdf template.tex`), not yet generated.

Mirrors `docs/report/`'s structure and conventions, built for the
`docs/work2/anycast_multicast_instructions.md` brief instead of `docs/work/work_instructions.md`.

## Building

```bash
latexmk -pdf template.tex
```

## Report status

| Chapter | Report section | Status |
|---|---|---|
| Anycast | `chapters/results/anycast.tex` | Complete, backed by real Containerlab/cEOS deployment data (`anycast-multicast/01-anycast/lab_output_*.log`) |
| IP Multicast Intra-Domain | `chapters/results/multicast-intra.tex` | Complete, backed by real data (`anycast-multicast/02-multicast-intra/lab_output_*.log`). Disclosed gaps: no PIM message timeline capture, only one source/group tested |
| IP Multicast Inter-Domain | `chapters/results/multicast-inter.tex` | Complete, backed by real data (`anycast-multicast/03-multicast-inter/lab_output_*.log`). Disclosed gap: cross-domain MSDP/PIM control plane fully confirmed working, but actual cross-domain multicast data delivery was not achieved — see the chapter and `REVIEW.md` for the four attempted fixes |

See `REVIEW.md` for the full per-checklist-item breakdown.
