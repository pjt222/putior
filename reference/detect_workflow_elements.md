# Detect workflow elements in a single file

Detect workflow elements in a single file

## Usage

``` r
detect_workflow_elements(
  file,
  detect_inputs = TRUE,
  detect_outputs = TRUE,
  detect_dependencies = TRUE,
  include_line_numbers = FALSE,
  file_label = basename(file)
)
```

## Arguments

- file:

  Path to source file

- detect_inputs:

  Whether to detect inputs

- detect_outputs:

  Whether to detect outputs

- detect_dependencies:

  Whether to detect dependencies

- include_line_numbers:

  Whether to include line numbers

- file_label:

  How the warning and the log name the file: put_auto() and
  put_generate() give its path below the scanned folder

## Value

Named list with workflow elements
