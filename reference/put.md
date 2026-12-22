# Scan Source Files for PUT Annotations

Scans source files in a directory for PUT annotations that define
workflow nodes, inputs, outputs, and metadata. Supports multiple
programming languages with their native comment syntax, including
single-line and multiline formats.

## Usage

``` r
put(
  path,
  pattern = NULL,
  recursive = TRUE,
  include_line_numbers = FALSE,
  validate = TRUE,
  exclude = NULL,
  log_level = NULL,
  include_hidden = FALSE
)
```

## Arguments

- path:

  Character string specifying the path to the folder containing files,
  or path to a single file

- pattern:

  Regex pattern for filtering files (e.g., `\\.R$` for R files only).
  The default, `NULL`, scans every supported file type, ignoring case
  (`APP.PY`, `query.SQL` and `makefile` too). A pattern you pass is
  matched as written, case included.

- recursive:

  Logical. Should subdirectories be searched recursively? Default: TRUE

- include_line_numbers:

  Logical. Should line numbers be included in output? Default: FALSE

- validate:

  Logical. Should annotations be validated for common issues? Default:
  TRUE

- exclude:

  Character vector of regex patterns. Files whose full path matches any
  pattern are excluded from scanning. Default: NULL (no exclusion).
  Example: `exclude = c("_meta\\.R$", "deprecated/")`

- log_level:

  Character string specifying log verbosity for this call. Overrides the
  global option `putior.log_level` when specified. Options: "DEBUG",
  "INFO", "WARN", "ERROR". See
  [`set_putior_log_level`](https://pjt222.github.io/putior/reference/set_putior_log_level.md).

- include_hidden:

  Logical. Should a folder scan include files and folders whose names
  start with a dot, such as `.github/`? They are left out by default, as
  in [`list.files()`](https://rdrr.io/r/base/list.files.html). With
  `TRUE`, folders such as `.git`, `.venv` and `.claude` are searched
  too, which can take long. `exclude`, for example
  `exclude = c("/\\.git/", "/\\.venv/")`, keeps their files from being
  read, but the folders are still searched. To scan one hidden folder
  only, give it as `path`. A path to a single file is read either way.
  Default: FALSE

## Value

A data frame containing file names and all properties found in
annotations. Always includes columns: file_name, file_type, and any
properties found in PUT annotations (typically: id, label, node_type,
input, output). Annotations without an `id` get one: a UUID when the
uuid package is installed, otherwise `node_1`, `node_2`, and so on.
Valid `node_type` values: `"input"`, `"process"` (default), `"output"`,
`"decision"`, `"start"`, `"end"`. An additional type `"artifact"` is
used internally by
[`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
for data file nodes and should not be set manually. If
include_line_numbers is TRUE, also includes line_number. Note: If output
is not specified in an annotation, it defaults to the file name.

## Supported Languages

PUT annotations work with any language by using the appropriate comment
prefix:

- **Hash (#)**: R, Python, Shell, Julia, Ruby, Perl, YAML

- **Dash (–)**: SQL, Lua, Haskell

- **Slash (//)**: JavaScript, TypeScript, C/C++, Java, Go, Rust, Swift,
  Kotlin, C#

- **Percent (%)**: MATLAB, LaTeX

## PUT Annotation Syntax

PUT annotations can be written in single-line or multiline format. The
comment prefix is determined automatically by file extension.

**Single-line format (various languages):**


    # put id:"node1", label:"Process"       # R/Python
    --put id:"node1", label:"Query"        -- SQL
    //put id:"node1", label:"Handler"      // JavaScript

**Multiline format:** Use backslash (\\ for line continuation


    # put id:"node1", label:"Process Data", \
    #    input:"data.csv", \
    #    output:"result.csv"

**Benefits of multiline format:**

- Compliance with code style guidelines (styler, lintr)

- Improved readability for complex workflows

- Easier maintenance of long file lists

- Better code organization and documentation

**Syntax rules:**

- End lines with backslash (\\ to continue. A line without one (other
  than an empty comment line) ends the annotation, and `put()` warns
  (with `validate = TRUE`) when the next non-blank line has the comment
  marker and starts with a property (key:"value"): that line is not read
  as part of the annotation

- Each continuation line must start with the appropriate comment marker;
  a line without it ends the annotation, and `put()` warns (with
  `validate = TRUE`). A blank line ends it too, with a warning only when
  the next non-blank line starts with a property (key:"value"), with or
  without the marker

- Properties are automatically joined with proper comma separation

- Works with all PUT formats: prefix+put, prefix + put, prefix+put\|,
  prefix+put:

## See also

Other core-workflow:
[`print.putior_theme()`](https://pjt222.github.io/putior/reference/print.putior_theme.md),
[`print.putior_workflow()`](https://pjt222.github.io/putior/reference/print.putior_workflow.md),
[`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md),
[`put_theme()`](https://pjt222.github.io/putior/reference/put_theme.md),
[`summary.putior_workflow()`](https://pjt222.github.io/putior/reference/summary.putior_workflow.md)

## Examples

``` r
if (FALSE) { # \dontrun{
# Scan a directory for workflow annotations (recursive by default)
workflow <- put("./src/")

# Scan top-level only (opt out of recursion)
workflow <- put("./project/", recursive = FALSE)

# Scan a single file
workflow <- put("./script.R")

# Include line numbers for debugging
workflow <- put("./src/", include_line_numbers = TRUE)

# Scan JavaScript/TypeScript files
workflow <- put("./frontend/", pattern = "\\.(js|ts|jsx|tsx)$")

# Scan SQL files
workflow <- put("./sql/", pattern = "\\.sql$")

# Single-line PUT annotations (various languages):
# R/Python: # put id:"load_data", label:"Load Dataset"
# SQL:      --put id:"query", label:"Execute Query"
# JS/TS:    //put id:"handler", label:"API Handler"
# MATLAB:   %put id:"compute", label:"Compute Results"
#
# Multiline PUT annotations work the same across languages:
# # put id:"complex_process", label:"Complex Processing", \
# #    input:"file1.csv,file2.csv", \
# #    output:"results.csv"
#
# --put id:"etl_job", label:"ETL Process", \
# --    input:"source_table", \
# --    output:"target_table"
} # }
```
