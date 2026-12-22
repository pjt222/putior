# Merge Manual and Auto-Detected Annotations

Combines manually written PUT annotations with auto-detected workflow
elements, allowing flexible strategies for handling conflicts and
supplementing information.

## Usage

``` r
put_merge(
  path,
  pattern = NULL,
  recursive = TRUE,
  merge_strategy = "manual_priority",
  include_line_numbers = FALSE,
  validate = TRUE,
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

- merge_strategy:

  Character string specifying how to merge:

  - "manual_priority" - Manual annotations override auto-detected
    (default)

  - "supplement" - Auto fills in missing input/output fields only

  - "union" - Combine all detected I/O from both sources

- include_line_numbers:

  Logical. Should line numbers be included? Default: FALSE

- validate:

  Logical. Should the manual annotations be validated for common issues,
  with the warnings that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) gives for
  them? Auto-detected nodes are not validated. Default: TRUE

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
  Default: FALSE

## Value

A data frame in the same format as
[`put()`](https://pjt222.github.io/putior/reference/put.md), containing
merged workflow information from both manual and auto-detected sources.

## See also

[`put`](https://pjt222.github.io/putior/reference/put.md) for manual
annotation extraction,
[`put_auto`](https://pjt222.github.io/putior/reference/put_auto.md) for
auto-detection

Other auto-annotation:
[`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
[`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)

## Examples

``` r
if (FALSE) { # \dontrun{
# Merge with manual annotations taking priority
workflow <- put_merge("./src/")
put_diagram(workflow)

# Supplement manual annotations with auto-detected I/O
workflow <- put_merge("./scripts/", merge_strategy = "supplement")

# Combine all inputs/outputs from both sources
workflow <- put_merge("./analysis/", merge_strategy = "union")
} # }
```
