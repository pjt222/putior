# Test suite for put_generate() and put_merge() functions
library(testthat)
library(putior)

# Tests for put_generate()
test_that("put_generate() generates annotation output", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c(
    "data <- read.csv('input.csv')",
    "write.csv(data, 'output.csv')"
  )
  create_test_file(r_content, "process.R", test_dir)

  # Capture output
  result <- put_generate(test_dir, output = "console")

  expect_type(result, "character")
  expect_true(length(result) > 0)
})

test_that("put_generate() produces valid PUT annotation syntax", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate_syntax")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c("data <- read.csv('input.csv')")
  create_test_file(r_content, "load.R", test_dir)

  result <- put_generate(test_dir, output = "console")

  # Check annotation contains expected parts
  combined <- paste(result, collapse = "\n")
  expect_true(grepl("#put", combined))
  expect_true(grepl('id:"', combined))
  expect_true(grepl('label:"', combined))
})

test_that("put_generate() supports single-line style", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate_single")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c("data <- read.csv('input.csv')")
  create_test_file(r_content, "load.R", test_dir)

  result <- put_generate(test_dir, output = "console", style = "single")

  combined <- paste(result, collapse = "\n")
  # Single line should not have backslash continuations
  expect_false(grepl("\\\\\n", combined))
})

test_that("put_generate() supports multiline style", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate_multi")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c(
    "data <- read.csv('input.csv')",
    "write.csv(data, 'output.csv')"
  )
  create_test_file(r_content, "process.R", test_dir)

  result <- put_generate(test_dir, output = "console", style = "multiline")

  combined <- paste(result, collapse = "\n")
  # Multiline should have backslash continuations
  expect_true(grepl("\\\\", combined))
})

test_that("put_generate() handles empty directory", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate_empty")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  expect_warning(result <- put_generate(test_dir), "No files matching")
  expect_equal(length(result), 0)
})

test_that("put_generate() defaults to recursive scanning", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate_default_recursive")
  subdir <- file.path(test_dir, "subdir")
  dir.create(subdir, recursive = TRUE, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  create_test_file(c("data <- read.csv('a.csv')"), "main.R", test_dir)
  create_test_file(c("x <- readRDS('b.rds')"), "sub.R", subdir)

  # Default (no explicit recursive arg) should find both files
  result <- put_generate(test_dir, output = "raw")
  combined <- paste(result, collapse = "\n")
  expect_true(grepl("main", combined))
  expect_true(grepl("sub", combined))
})

test_that("put_generate() handles non-existent path", {
  expect_error(put_generate("/path/that/does/not/exist"), "Path does not exist")
})

test_that("put_generate() validates output parameter", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate_invalid")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  create_test_file(c("x <- 1"), "test.R", test_dir)

  expect_error(
    put_generate(test_dir, output = "invalid"),
    "Invalid output"
  )
})

test_that("put_generate() validates style parameter", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_generate_style")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  create_test_file(c("x <- 1"), "test.R", test_dir)

  expect_error(
    put_generate(test_dir, style = "invalid"),
    "Invalid style"
  )
})

# Tests for put_merge()
test_that("put_merge() combines manual and auto-detected annotations", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  # File with manual annotation
  r_content_manual <- c(
    '#put id:"manual_node", label:"Manual Node", node_type:"process"',
    "data <- read.csv('input.csv')"
  )
  create_test_file(r_content_manual, "manual.R", test_dir)

  # File without annotation (will be auto-detected)
  r_content_auto <- c(
    "data <- read.csv('auto_input.csv')",
    "write.csv(data, 'auto_output.csv')"
  )
  create_test_file(r_content_auto, "auto.R", test_dir)

  result <- put_merge(test_dir)

  expect_s3_class(result, "data.frame")
  expect_equal(nrow(result), 2)

  # Check manual annotation is preserved
  manual_row <- result[result$id == "manual_node", ]
  expect_equal(nrow(manual_row), 1)
  expect_equal(manual_row$label, "Manual Node")
})

test_that("put_merge() uses manual_priority strategy correctly", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_priority")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  # File with manual annotation that differs from auto-detected
  r_content <- c(
    '#put id:"custom_id", label:"Custom Label", input:"manual_input.csv"',
    "data <- read.csv('auto_input.csv')"  # Different from manual annotation
  )
  create_test_file(r_content, "test.R", test_dir)

  result <- put_merge(test_dir, merge_strategy = "manual_priority")

  # Manual annotation should take priority
  expect_equal(result$id[1], "custom_id")
  expect_equal(result$input[1], "manual_input.csv")
})

test_that("put_merge() uses supplement strategy correctly", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_supplement")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  # File with manual annotation missing input
  r_content <- c(
    '#put id:"partial", label:"Partial Annotation"',
    "data <- read.csv('detected_input.csv')"
  )
  create_test_file(r_content, "test.R", test_dir)

  result <- put_merge(test_dir, merge_strategy = "supplement")

  # Should have manual id/label but supplemented input
  partial_row <- result[result$id == "partial", ]
  expect_equal(partial_row$label, "Partial Annotation")
  # Input should be supplemented from auto-detection
  expect_false(is.na(partial_row$input))
})

test_that("put_merge() uses union strategy correctly", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_union")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  # File with manual annotation specifying one input
  r_content <- c(
    '#put id:"union_test", label:"Union Test", input:"manual.csv"',
    "data <- read.csv('auto.csv')"  # Additional input
  )
  create_test_file(r_content, "test.R", test_dir)

  result <- put_merge(test_dir, merge_strategy = "union")

  union_row <- result[result$id == "union_test", ]
  inputs <- strsplit(union_row$input, ",")[[1]]
  # Should contain both manual and auto-detected inputs
  expect_true("manual.csv" %in% inputs || any(grepl("manual", inputs)))
})

test_that("put_merge() validates merge_strategy parameter", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_invalid")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  create_test_file(c("x <- 1"), "test.R", test_dir)

  expect_error(
    put_merge(test_dir, merge_strategy = "invalid"),
    "Invalid merge_strategy"
  )
})

test_that("put_merge() handles only manual annotations", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_manual_only")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c(
    '#put id:"manual", label:"Manual Only"',
    "x <- 1"  # No detectable I/O
  )
  create_test_file(r_content, "test.R", test_dir)

  result <- put_merge(test_dir)

  expect_equal(nrow(result), 1)
  expect_equal(result$id, "manual")
})

test_that("put_merge() handles only auto-detected annotations", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_auto_only")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  # No PUT annotations, only detectable code
  r_content <- c(
    "data <- read.csv('input.csv')",
    "write.csv(data, 'output.csv')"
  )
  create_test_file(r_content, "test.R", test_dir)

  result <- put_merge(test_dir)

  expect_equal(nrow(result), 1)
  expect_true(result$auto_detected)
})

test_that("put_merge() handles empty directory", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_empty")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  expect_warning(result <- put_merge(test_dir))
  expect_s3_class(result, "data.frame")
  expect_equal(nrow(result), 0)
})

test_that("put_merge() defaults to recursive scanning", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_default_recursive")
  subdir <- file.path(test_dir, "subdir")
  dir.create(subdir, recursive = TRUE, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  create_test_file(c(
    '#put id:"top", label:"Top"',
    "data <- read.csv('a.csv')"
  ), "main.R", test_dir)
  create_test_file(c("x <- readRDS('b.rds')"), "sub.R", subdir)

  # Default (no explicit recursive arg) should find files in both dirs
  result <- put_merge(test_dir)
  expect_gte(nrow(result), 2)
})

test_that("put_merge() handles node ID collision across strategies", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_collision")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  # File where manual annotation ID overlaps with auto-generated ID
  r_content <- c(
    '#put id:"test", label:"Manual Version", input:"manual.csv"',
    "data <- read.csv('auto.csv')",
    "write.csv(data, 'result.csv')"
  )
  create_test_file(r_content, "test.R", test_dir)

  # manual_priority: manual annotation wins for the file
  result_mp <- put_merge(test_dir, merge_strategy = "manual_priority")
  test_rows <- result_mp[result_mp$file_name == "test.R", ]
  expect_equal(nrow(test_rows), 1)
  expect_equal(test_rows$id, "test")

  # supplement: retains manual ID but may supplement I/O

  result_sup <- put_merge(test_dir, merge_strategy = "supplement")
  sup_rows <- result_sup[result_sup$id == "test", ]
  expect_equal(nrow(sup_rows), 1)
  expect_equal(sup_rows$label, "Manual Version")

  # union: retains manual ID and unions I/O
  result_un <- put_merge(test_dir, merge_strategy = "union")
  union_rows <- result_un[result_un$id == "test", ]
  expect_equal(nrow(union_rows), 1)
})

test_that("put_merge() result works with put_diagram()", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_diagram")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c(
    '#put id:"load", label:"Load Data", output:"data.csv"',
    "data <- read.csv('input.csv')",
    "write.csv(data, 'data.csv')"
  )
  create_test_file(r_content, "pipeline.R", test_dir)

  merged <- put_merge(test_dir)
  expect_s3_class(merged, "putior_workflow")

  # Should produce valid Mermaid code
  diagram <- put_diagram(merged, output = "raw")
  expect_true(is.character(diagram))
  expect_true(nchar(diagram) > 0)
  expect_true(grepl("graph|flowchart", diagram))
})

test_that("put_merge() returns putior_workflow class for all strategies", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_class")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c(
    '#put id:"node1", label:"Step 1"',
    "data <- read.csv('input.csv')"
  )
  create_test_file(r_content, "test.R", test_dir)

  for (strategy in c("manual_priority", "supplement", "union")) {
    result <- put_merge(test_dir, merge_strategy = strategy)
    expect_s3_class(result, "putior_workflow")
  }
})

test_that("put_merge() handles directory with no detectable I/O and no annotations", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_merge_noio")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  r_content <- c(
    "x <- 1 + 2",
    "y <- x * 3"
  )
  create_test_file(r_content, "empty.R", test_dir)

  # put_auto() creates a node for every scanned file, even without I/O
  result <- put_merge(test_dir)
  expect_s3_class(result, "data.frame")
  expect_equal(nrow(result), 1)
  expect_true(result$auto_detected[1])
})

# Tests for get_detection_patterns()
test_that("get_detection_patterns() returns patterns for R", {
  patterns <- get_detection_patterns("r")

  expect_type(patterns, "list")
  expect_true("input" %in% names(patterns))
  expect_true("output" %in% names(patterns))
  expect_true("dependency" %in% names(patterns))

  # Check input patterns include common functions
  input_funcs <- vapply(patterns$input, function(p) p$func, character(1))
  expect_true("read.csv" %in% input_funcs)
  expect_true("readRDS" %in% input_funcs)
})

test_that("get_detection_patterns() returns patterns for Python", {
  patterns <- get_detection_patterns("python")

  expect_type(patterns, "list")

  # Check Python patterns include pandas
  input_funcs <- vapply(patterns$input, function(p) p$func, character(1))
  expect_true(any(grepl("pd.read_csv|pandas", input_funcs)))
})

test_that("get_detection_patterns() filters by type", {
  input_patterns <- get_detection_patterns("r", type = "input")

  # Should return list of patterns, not a list with input/output/dependency
  expect_type(input_patterns, "list")
  # Each element should have regex and func
  expect_true(all(vapply(input_patterns, function(p) "regex" %in% names(p), logical(1))))
})

test_that("get_detection_patterns() validates language", {
  expect_error(
    get_detection_patterns("invalid_language"),
    "Unsupported language"
  )
})

test_that("get_detection_patterns() validates type", {
  expect_error(
    get_detection_patterns("r", type = "invalid_type"),
    "Invalid pattern type"
  )
})

# Tests for list_supported_languages()
test_that("list_supported_languages() returns expected languages", {
  languages <- list_supported_languages()

  expect_type(languages, "character")
  expect_true("r" %in% languages)
  expect_true("python" %in% languages)
  expect_true("sql" %in% languages)
  expect_true("shell" %in% languages)
  expect_true("julia" %in% languages)
})

# Integration test: full workflow with put_auto
test_that("put_auto() to put_diagram() integration works", {
  temp_dir <- tempdir()
  test_dir <- file.path(temp_dir, "putior_test_integration")
  dir.create(test_dir, showWarnings = FALSE)
  on.exit(unlink(test_dir, recursive = TRUE))

  # Create a mini pipeline
  create_test_file(
    c("raw_data <- read.csv('raw.csv')", "write.csv(raw_data, 'clean.csv')"),
    "01_clean.R",
    test_dir
  )
  create_test_file(
    c("clean <- read.csv('clean.csv')", "write.csv(analysis, 'results.csv')"),
    "02_analyze.R",
    test_dir
  )
  create_test_file(
    c("results <- read.csv('results.csv')", "ggsave('report.png')"),
    "03_report.R",
    test_dir
  )

  # Auto-detect workflow
  workflow <- put_auto(test_dir)

  expect_equal(nrow(workflow), 3)

  # Generate diagram
  diagram <- put_diagram(workflow, output = "raw")

  expect_type(diagram, "character")
  expect_true(grepl("flowchart", diagram))
  expect_true(grepl("01_clean", diagram))
})

test_that("put_generate(output = 'file') writes each annotation next to its own file", {
  generate_dir <- tempfile("putior_generate_files_")
  dir.create(generate_dir)
  on.exit(unlink(generate_dir, recursive = TRUE), add = TRUE)
  # a.txt sorts first and gives no annotation; b.R gives one
  writeLines("plain text", file.path(generate_dir, "a.txt"))
  writeLines('d <- read.csv("in.csv")', file.path(generate_dir, "b.R"))

  suppressMessages(put_generate(generate_dir, pattern = "\\.(R|txt)$", output = "file"))

  expect_false(file.exists(file.path(generate_dir, "a.txt.put")))
  expect_true(file.exists(file.path(generate_dir, "b.R.put")))
  expect_match(paste(readLines(file.path(generate_dir, "b.R.put")), collapse = "\n"), 'id:"b"', fixed = TRUE)
})

test_that("put_generate() writes annotations that put() reads back (#91)", {
  source_dir <- tempfile("putior_generate_quotes_")
  dir.create(source_dir)
  on.exit(unlink(source_dir, recursive = TRUE), add = TRUE)
  # The label comes from the file name
  create_test_file('d <- read.csv("data.csv")', "O'Brien.R", source_dir)

  for (style in c("single", "multiline")) {
    annotation <- put_generate(source_dir, output = "raw", style = style)
    expect_match(annotation, "label:\"O'Brien\"", fixed = TRUE, label = style)

    # The suggestion, pasted into a file, gives back the same values
    annotated_dir <- tempfile(paste0("putior_generate_copy_", style, "_"))
    dir.create(annotated_dir)
    on.exit(unlink(annotated_dir, recursive = TRUE), add = TRUE)
    create_test_file(strsplit(annotation, "\n", fixed = TRUE)[[1]], "copy.R", annotated_dir)
    workflow <- put(annotated_dir)
    expect_equal(workflow$label, "O'Brien", label = style)
    expect_equal(workflow$input, "data.csv", label = style)
  }
})

test_that("a suggested value with a double quote reads back unchanged (#91)", {
  source_dir <- tempfile("putior_generate_dq_")
  dir.create(source_dir)
  on.exit(unlink(source_dir, recursive = TRUE), add = TRUE)
  source_file <- create_test_file('d <- read.csv("data.csv")', "load.R", source_dir)

  # File names cannot hold a double quote on Windows, so set the value
  elements <- detect_workflow_elements(source_file)
  elements$input <- 'say "hi".csv'
  for (style in c("single", "multiline")) {
    annotation <- generate_annotation_for_file(source_file, style = style, elements = elements)
    annotated_dir <- tempfile(paste0("putior_generate_dq_copy_", style, "_"))
    dir.create(annotated_dir)
    on.exit(unlink(annotated_dir, recursive = TRUE), add = TRUE)
    create_test_file(strsplit(annotation, "\n", fixed = TRUE)[[1]], "copy.R", annotated_dir)
    expect_equal(put(annotated_dir)$input, 'say "hi".csv', label = style)
  }
})

test_that("annotation_property() picks quotes that put() can read (#91)", {
  expect_equal(annotation_property("label", "Plain", "a.R"), 'label:"Plain"')
  expect_equal(annotation_property("label", "Don't", "a.R"), 'label:"Don\'t"')
  expect_equal(annotation_property("label", 'Say "hi"', "a.R"), "label:'Say \"hi\"'")
  expect_warning(
    expect_null(annotation_property("label", 'Don\'t say "hi"', "a.R")),
    "both kinds of quote"
  )
})

# Validation warnings for the manual annotations (cheatsheet review, E11)
test_that("put_merge() gives put()'s validation warnings for the manual annotations", {
  merge_dir <- create_merge_validation_project("putior_merge_validate")
  on.exit(unlink(merge_dir, recursive = TRUE), add = TRUE)
  scan_pattern <- "\\.R$"

  # The fixture makes put() warn about a node type, a lost comment prefix and
  # a repeated id, and gives put_auto() nothing to warn about
  put_warnings <- raised_warnings(put(merge_dir, pattern = scan_pattern))
  expect_length(put_warnings, 3)
  expect_no_warning(put_auto(merge_dir, pattern = scan_pattern))

  expect_identical(raised_warnings(put_merge(merge_dir, pattern = scan_pattern)), put_warnings)
  # The default pattern reads the same files here
  expect_identical(raised_warnings(put_merge(merge_dir)), put_warnings)
  expect_identical(raised_warnings(put_merge(merge_dir, validate = TRUE)), put_warnings)
  for (merge_strategy in c("manual_priority", "supplement", "union")) {
    expect_identical(
      raised_warnings(put_merge(merge_dir, merge_strategy = merge_strategy)),
      put_warnings,
      label = merge_strategy
    )
  }
})

test_that("put_merge(validate = FALSE) gives no validation warning and the same workflow", {
  merge_dir <- create_merge_validation_project("putior_merge_no_validate")
  on.exit(unlink(merge_dir, recursive = TRUE), add = TRUE)

  expect_no_warning(quiet_workflow <- put_merge(merge_dir, validate = FALSE))
  expect_identical(suppressWarnings(put_merge(merge_dir)), quiet_workflow)
  expect_setequal(basename(quiet_workflow$file_name), c("again.R", "clean.R", "load.R", "plain.R"))
})

test_that("put_merge() has put()'s validate argument, in put()'s place", {
  expect_identical(formals(put_merge)$validate, formals(put)$validate)
  expect_identical(
    names(formals(put_merge)),
    c("path", "pattern", "recursive", "merge_strategy", "include_line_numbers",
      "validate", "exclude", "log_level")
  )
})

test_that("put_merge() gives no warning for annotations without issues", {
  merge_dir <- file.path(tempdir(), "putior_merge_clean")
  unlink(merge_dir, recursive = TRUE)
  dir.create(merge_dir)
  on.exit(unlink(merge_dir, recursive = TRUE), add = TRUE)
  create_test_file(c(
    '# put id:"load", label:"Load", output:"data.csv"',
    'write.csv(read.csv("source.csv"), "data.csv")'
  ), "load.R", merge_dir)
  create_test_file('model <- readRDS("model.rds")', "plain.R", merge_dir)

  expect_no_warning(merged <- put_merge(merge_dir))
  expect_equal(nrow(merged), 2)
})

test_that("put_generate(insert = TRUE) adds blank lines only between the annotation and other lines", {
  insert_dir <- file.path(tempdir(), "putior_insert_lines")
  unlink(insert_dir, recursive = TRUE)
  dir.create(insert_dir)
  on.exit(unlink(insert_dir, recursive = TRUE), add = TRUE)

  # The file's lines after insert = TRUE, and the lines of the suggestion
  insert_into <- function(file_name, lines) {
    file_path <- file.path(insert_dir, file_name)
    writeLines(lines, file_path)
    suggestion <- suppressMessages(put_generate(file_path, output = "raw", insert = TRUE))
    list(lines = readLines(file_path), suggestion = strsplit(suggestion, "\n", fixed = TRUE)[[1]])
  }

  # Code on the first line: the file starts with the annotation
  code_lines <- c('x <- read.csv("data.csv")', "y <- 1")
  code_first <- insert_into("code_first.R", code_lines)
  expect_identical(code_first$suggestion[1], "# Suggested annotations for: code_first.R")
  expect_identical(code_first$lines, c(code_first$suggestion, "", code_lines))

  # A shebang stays first, apart from the annotation by a blank line
  shebang <- insert_into("shebang.R", c("#!/usr/bin/env Rscript", code_lines[1]))
  expect_identical(shebang$lines,
                   c("#!/usr/bin/env Rscript", "", shebang$suggestion, "", code_lines[1]))

  # Header lines that make up the whole file: each kept once, no "NA" line,
  # and no blank line at the end
  header_lines <- c("#!/usr/bin/env Rscript", "#' x <- read.csv('data.csv')")
  header_only <- insert_into("header_only.R", header_lines)
  expect_identical(header_only$lines, c(header_lines, "", header_only$suggestion))
  roxygen_only <- insert_into("roxygen_only.R", header_lines[2])
  expect_identical(roxygen_only$lines, c(header_lines[2], "", roxygen_only$suggestion))

  # An empty file gets the annotation alone
  empty_file <- insert_into("empty.R", character())
  expect_identical(empty_file$lines, empty_file$suggestion)

  # A blank line already after the header, or at the top, is not doubled
  header_blank <- insert_into("header_blank.R", c("# Title", "", code_lines[1]))
  expect_identical(header_blank$lines, c("# Title", "", header_blank$suggestion, "", code_lines[1]))
  blank_first <- insert_into("blank_first.R", c("", code_lines[1]))
  expect_identical(blank_first$lines, c(blank_first$suggestion, "", code_lines[1]))
  # A line of spaces and tabs counts as blank
  spaces_first <- insert_into("spaces_first.R", c(" \t ", code_lines[1]))
  expect_identical(spaces_first$lines, c(spaces_first$suggestion, " \t ", code_lines[1]))
})

test_that("put_generate(insert = TRUE) finds an existing annotation as put() does", {
  insert_dir <- file.path(tempdir(), "putior_insert_existing")
  unlink(insert_dir, recursive = TRUE)
  dir.create(insert_dir)
  on.exit(unlink(insert_dir, recursive = TRUE), add = TRUE)

  # The file's lines after insert = TRUE, and the messages it gave
  insert_into <- function(file_name, lines) {
    file_path <- file.path(insert_dir, file_name)
    writeLines(lines, file_path)
    insert_messages <- character()
    withCallingHandlers(
      put_generate(file_path, output = "raw", insert = TRUE),
      message = function(m) {
        insert_messages <<- c(insert_messages, conditionMessage(m))
        invokeRestart("muffleMessage")
      }
    )
    list(lines = readLines(file_path), messages = insert_messages,
         nodes = nrow(put(file_path, validate = FALSE)))
  }

  # An annotation inside a block comment: on a line of the block, on the
  # line that opens it, or in a block of one line. put() reads each, so the
  # file is skipped and keeps one node
  js_code <- "const data = fs.readFileSync('data.json');"
  block_files <- list(
    block_body.js = c("/**", ' * put id:"load", label:"Load"', " */", js_code),
    block_open.js = c('/** put id:"load", label:"Load" */', js_code),
    block_one_line.js = c('/* put id:"load", label:"Load" */', js_code)
  )
  for (file_name in names(block_files)) {
    result <- insert_into(file_name, block_files[[file_name]])
    expect_identical(result$lines, block_files[[file_name]])
    expect_true(any(grepl(paste("Skipping", file_name), result$messages, fixed = TRUE)))
    expect_identical(result$nodes, 1L)
  }

  # A comment that starts with "put" but is no annotation, as put() reads
  # it: the file gets one, below the header
  putative_lines <- c("# putative outlier filter", "x <- read.csv('data.csv')")
  putative <- insert_into("putative.R", putative_lines)
  expect_true(any(grepl("Inserted annotation into: putative.R", putative$messages, fixed = TRUE)))
  expect_identical(putative$lines[1:2], c(putative_lines[1], ""))
  expect_identical(putative$nodes, 1L)
})

test_that("put_generate(insert = TRUE) skips a file with a line put() takes for an annotation but cannot read", {
  insert_dir <- file.path(tempdir(), "putior_insert_unreadable")
  unlink(insert_dir, recursive = TRUE)
  dir.create(insert_dir)
  on.exit(unlink(insert_dir, recursive = TRUE), add = TRUE)

  # A prose comment that starts with "put " and a swagger-jsdoc "put:" key
  # in a block comment. put() takes each for an annotation and warns that it
  # cannot read it; insert = TRUE uses the same rule, so it skips the file
  unreadable_files <- list(
    prose.R = c("# put the results in a list", "x <- read.csv('data.csv')"),
    swagger.js = c(
      "/**", " * @openapi", " * /items/{id}:", " *   put:",
      " *     summary: Update an item", " */",
      "const data = fs.readFileSync('data.json');"
    )
  )
  annotation_lines <- c(prose.R = 1L, swagger.js = 4L)
  for (file_name in names(unreadable_files)) {
    file_path <- file.path(insert_dir, file_name)
    writeLines(unreadable_files[[file_name]], file_path)
    insert_messages <- character()
    withCallingHandlers(
      put_generate(file_path, output = "raw", insert = TRUE),
      message = function(m) {
        insert_messages <<- c(insert_messages, conditionMessage(m))
        invokeRestart("muffleMessage")
      }
    )
    expect_identical(readLines(file_path), unreadable_files[[file_name]])
    expect_true(any(grepl(paste("Skipping", file_name), insert_messages, fixed = TRUE)))

    put_warnings <- character()
    workflow <- withCallingHandlers(
      put(file_path),
      warning = function(w) {
        put_warnings <<- c(put_warnings, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    )
    expect_identical(nrow(workflow), 0L)
    expect_true(any(grepl(
      paste0("Invalid PUT annotation syntax in ", file_name, " line ", annotation_lines[[file_name]], ":"),
      put_warnings, fixed = TRUE
    )))
  }
})

test_that("put_generate(insert = TRUE) inserts above a line that is not valid UTF-8", {
  insert_dir <- file.path(tempdir(), "putior_insert_latin1")
  unlink(insert_dir, recursive = TRUE)
  dir.create(insert_dir)
  on.exit(unlink(insert_dir, recursive = TRUE), add = TRUE)

  # A latin1 byte (0xE9) on the first line after the header
  latin1_path <- file.path(insert_dir, "latin1.R")
  writeBin(c(charToRaw("# Title\ny <- 'caf"), as.raw(0xe9),
             charToRaw("'\nx <- read.csv('data.csv')\n")), latin1_path)

  # Detection warns about the invalid bytes; collect the conditions rather
  # than fail on them, and check that the insert itself went through
  insert_messages <- character()
  insert_warnings <- character()
  suggestion <- withCallingHandlers(
    put_generate(latin1_path, output = "raw", insert = TRUE),
    message = function(m) {
      insert_messages <<- c(insert_messages, conditionMessage(m))
      invokeRestart("muffleMessage")
    },
    warning = function(w) {
      insert_warnings <<- c(insert_warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_true(any(grepl("^Inserted annotation into: latin1.R", insert_messages)))
  expect_false(any(grepl("^Failed to insert", insert_warnings)))

  # The header, a blank line, the annotation, a blank line, then the two
  # lines of code; the latin1 line itself is not compared, since a C locale
  # writes its byte as text
  suggestion_lines <- strsplit(suggestion, "\n", fixed = TRUE)[[1]]
  file_lines <- readLines(latin1_path, warn = FALSE)
  annotation_end <- 2 + length(suggestion_lines)
  expect_length(file_lines, annotation_end + 3)
  expect_identical(file_lines[seq_len(annotation_end)], c("# Title", "", suggestion_lines))
  expect_identical(file_lines[annotation_end + 1], "")
  expect_identical(file_lines[annotation_end + 3], "x <- read.csv('data.csv')")
})
