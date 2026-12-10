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
| Anycast | `chapters/results/anycast.tex` | Not started |
| IP Multicast Intra-Domain | `chapters/results/multicast-intra.tex` | Not started |
| IP Multicast Inter-Domain | `chapters/results/multicast-inter.tex` | Not started |
