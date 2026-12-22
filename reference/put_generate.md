# Generate PUT Annotation Comments

Analyzes source code files and generates suggested PUT annotation
comments based on detected inputs, outputs, and dependencies. This is
similar to how roxygen2 generates documentation skeletons.

## Usage

``` r
put_generate(
  path,
  pattern = NULL,
  recursive = TRUE,
  output = "console",
  insert = FALSE,
  style = "multiline",
  exclude = NULL,
  log_level = NULL,
  include_hidden = FALSE
)
```

## Arguments

- path:

  Character string specifying the path to a file or directory

- pattern:

  Regex pattern for filtering files (e.g., `\\.R$` for R files only).
  The default, `NULL`, scans the file types with auto-detection,
  ignoring case (`APP.PY` and `makefile` too). A pattern you pass is
  matched as written, case included.

- recursive:

  Logical. Should subdirectories be searched recursively? Default: TRUE

- output:

  Character string specifying output destination:

  - "console" - Print to console (default)

  - "raw" - Return as string without printing

  - "clipboard" - Copy to clipboard (requires clipr package)

  - "file" - Write to files with .put suffix

- insert:

  Logical. If TRUE, insert each suggested annotation into its source
  file, after the file's header lines (a shebang, roxygen lines, and
  comment lines among its first three lines), and skip a file that
  already has a PUT annotation. The whole file is written again. Use
  with caution. Default: FALSE

- style:

  Character string specifying annotation style:

  - "single" - Single-line annotations

  - "multiline" - Multiline annotations with backslash continuation

  Default: "multiline"

- exclude:

  Character vector of regex patterns. Files whose full path matches any
  pattern are excluded. Default: NULL (no exclusion).

- log_level:

  Character string specifying log verbosity for this call. Overrides the
  global option `putior.log_level` when specified. Options: "DEBUG",
  "INFO", "WARN", "ERROR". See
  [`set_putior_log_level`](https://pjt222.github.io/putior/reference/set_putior_log_level.md).

- include_hidden:

  Logical. Should a folder scan include files and folders whose names
  start with a dot, such as `.config/`? They are left out by default, as
  in [`list.files()`](https://rdrr.io/r/base/list.files.html). With
  `TRUE`, folders such as `.git`, `.venv` and `.claude` are searched
  too, which can take long. `exclude`, for example
  `exclude = c("/\\.git/", "/\\.venv/")`, keeps their files from being
  read, but the folders are still searched. To scan one hidden folder
  only, give it as `path`. A path to a single file is read either way.
  With `insert = TRUE`, annotations are inserted into these files too,
  and `output = "file"` writes its `.put` files next to them. Default:
  FALSE

## Value

Invisibly returns a character vector of generated annotations. Side
effects depend on the `output` parameter.

## See also

[`put_auto`](https://pjt222.github.io/putior/reference/put_auto.md) for
direct workflow detection,
[`put`](https://pjt222.github.io/putior/reference/put.md) for extracting
existing annotations

Other auto-annotation:
[`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
[`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)

## Examples

``` r
if (FALSE) { # \dontrun{
# Print suggested annotations to console
put_generate("./analysis.R")

# Copy to clipboard for easy pasting
put_generate("./scripts/", output = "clipboard")

# Generate multiline style annotations
put_generate("./src/", style = "multiline")

# Insert annotations directly into files (use with caution)
put_generate("./new_script.R", insert = TRUE)
} # }
```
