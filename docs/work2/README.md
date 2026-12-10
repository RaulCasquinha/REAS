# docs/work2/

The second assignment brief ("Application and Services Delivery Networks — Anycast and
Multicast").

- `2-Anycast Multicast.pdf` — original document, as handed out.
- `anycast_multicast_instructions.md` — Markdown conversion (text-extracted + hand-cleaned), used
  as the working reference throughout this repo since it's easy to `grep`/link into READMEs and the
  report. Each chapter ends with a **"What to include on the report?"** checklist — those are the
  direct spec for what `docs/report/template.tex` needs to cover.

```mermaid
flowchart LR
    PDF["2-Anycast Multicast.pdf<br/>(original)"] -->|pdftotext + cleanup| MD["anycast_multicast_instructions.md<br/>(working reference)"]
    MD --> R["docs/report/template.tex"]
```

If the brief ever gets revised, re-run the extraction and re-apply the same structure (one
`##`/`###` heading per chapter/sub-section, checklists kept as bullet lists verbatim) so the links
above stay accurate.
