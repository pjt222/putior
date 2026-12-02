# The putior cheatsheet

`putior-cheatsheet.pdf` is the two-page cheatsheet (US Letter, landscape) that
ships with the package; `putior_help("cheatsheet")` prints where it is
installed. Everything else in this folder builds it and is left out of the
package (`.Rbuildignore`), except `mermaid-config.json`, which the demo GIF
script uses too.

| File | What it is |
|------|------------|
| `putior-cheatsheet.qmd` | The source: a Quarto document rendered through Quarto's `typst` format |
| `examples/` | The annotated files the sheet shows; each diagram is drawn from them |
| `examples.R` | The list of diagrams (folder, `put_diagram()` arguments, edge count) and helpers |
| `generate-diagrams.R` | Draws `diagrams/*.png` with the pinned Mermaid CLI and saves the Mermaid code of each as `.mmd` |
| `diagrams/` | The drawn diagrams, their `.mmd` code, and a copy of the hex logo |
| `mermaid-config.json` | Mermaid 11's classic drawing on Mermaid 12 (shared with `inst/examples/create-demo-gif.R`) |

## Build

1. **Diagrams**, needed after a change to `examples/`, to what `put_diagram()`
   writes, or to the Mermaid pin. From the package root:

   ```sh
   Rscript inst/cheatsheet/generate-diagrams.R
   ```

   This needs Node.js 22.13 or later with `npx`. The first run downloads the
   Mermaid CLI and a Chrome for it (about 1.4 GB). From Windows R, the CLI runs
   inside WSL (through nvm); `PUTIOR_MMDC` overrides the command. The script
   stops if an example makes `put()` warn, if a diagram has another number of
   edges than `examples.R` lists, or if a drawing fails.

2. **PDF**. From this folder:

   ```sh
   quarto render putior-cheatsheet.qmd
   ```

   or RStudio's Render button. Tested with Quarto 1.10.19, the one bundled
   with RStudio (on Windows,
   `C:/Program Files/RStudio/resources/app/bin/quarto/bin/quarto.exe`), whose
   Typst writes the PDF; no LaTeX is needed. The R chunks need knitr and
   rmarkdown, and pkgload to load putior from this source tree (otherwise the
   installed putior must have the same version as `DESCRIPTION`).

   The fonts are Segoe UI and Consolas, as on Windows. Elsewhere Typst warns
   and uses Arial or its own fonts, which changes the line breaks: check the
   result before committing it.

## What the render checks

The render loads putior from the source tree and stops when the sheet would
be wrong:

- a default the sheet states for an argument, or an argument's name, has
  changed;
- an argument value the sheet names warns. The render sets `warning: false`,
  so it runs each value itself and turns a warning into an error: every
  direction, theme, `node_labels`, `source_info_style`, `click_protocol`,
  `mermaid_config` and `output` value (except `output = "clipboard"`, which
  would replace the clipboard of whoever renders), the switches in the
  options table and `title`, `put_theme()`, `log_level = "DEBUG"`,
  `style = "single"`, the three merge strategies, and the calls of the
  sheet's own snippets and of `putior_help()` and `putior_guide()`;
- the property values the sheet names (`label:'Say "hi"'`,
  `input:"a.csv, b.csv"`) do not scan as written, or a node type in its
  table makes `validate` warn;
- the comment-prefix table, which is generated from the language registry,
  meets a language without a display name;
- an example makes `put()` or `put_diagram()` warn or draws another number
  of edges;
- a diagram no longer matches its example: the render draws each example again
  and compares the Mermaid code with `diagrams/<name>.mmd`, with `put()`'s
  random node ids normalised. If this fails, run step 1 again.

The R code on the sheet runs during the render, in a temporary folder whose
`scripts/` holds the files of `examples/linear/`, so `put("scripts/")` on the
sheet scans the files printed under it. `install.packages()`, `vignette()` and
the Quarto recipe are shown but not run (the render checks that the
quick-start vignette exists). The servers and `run_sandbox()` are not started,
and the Properties table's "If left out" column is not checked.

`tests/mermaid/generate-corpus.R` sources `examples.R` too, so the example
diagrams are checked on every Mermaid version the package is tested with.

## Check the PDF

Readers copy code from the PDF, so check its text after each render. From
the package root:

```sh
Rscript dev/cheatsheet/check-pdf-text.R
```

Without an argument the script runs `pdftotext -raw` itself, writing to a
temporary file; that needs `pdftotext` (part of poppler-utils) where R can
find it. Otherwise extract the text first and pass the file, which should lie
outside the repository:

```sh
sheet_text=$(mktemp)
pdftotext -raw inst/cheatsheet/putior-cheatsheet.pdf "$sheet_text"
Rscript dev/cheatsheet/check-pdf-text.R "$sheet_text"
```

Windows R started from WSL cannot open a WSL path, so there the last line
passes the file as a Windows path (with `Rscript` standing for the Windows R
of the project's renv):

```sh
Rscript dev/cheatsheet/check-pdf-text.R "$(wslpath -m "$sheet_text")"
```

The script (in the repository, not in the package) checks that every example
file is in the text as written, that the examples copied from it draw the
diagrams on the sheet, that every annotation on the sheet scans without
warnings to one node that keeps every property it writes, that no property
line is left outside an annotation, and that no opening or double
typographic quote is in the text.

## Layout

The sheet follows Posit's cheatsheet guide
(<https://github.com/rstudio/cheatsheets>): one highlight colour (from the hex
sticker), basic material on page 1, reference on page 2, a hex sticker and a
Creative Commons licence. Prose is 8 pt and code 7.5 pt, and every diagram is
placed at one scale (7.5 pt labels), computed from the PNG widths. The review
that led to this layout is in `dev/cheatsheet/` in the repository.

## Licence

The cheatsheet is licensed CC BY 4.0; see `LICENSE.note` in the package root.
