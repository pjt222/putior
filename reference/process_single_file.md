# Process a single file for PUT annotations

Process a single file for PUT annotations

## Usage

``` r
process_single_file(
  file,
  include_line_numbers,
  validate,
  file_label = basename(file)
)
```

## Arguments

- file:

  Path to file

- include_line_numbers:

  Whether to include line numbers

- validate:

  Whether to validate annotations

- file_label:

  How the warnings and the log name the file: put() gives its path below
  the scanned folder

## Value

List of annotation results or error message
