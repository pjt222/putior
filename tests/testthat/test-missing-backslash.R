# put() warns when an annotation ended at a line without a continuation
# backslash and the next line that is not blank looks like one more of its
# property lines: the comment prefix, then key:"value" (cheatsheet review, E9)

# Writes one file into a folder of its own, scans it and returns the
# workflow and the warnings
scan_lines <- function(file_lines, file_name = "script.R", ...) {
  scan_dir <- tempfile("putior_missing_backslash_")
  dir.create(scan_dir)
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(file_lines, file.path(scan_dir, file_name))
  warnings_seen <- character()
  workflow <- withCallingHandlers(
    put(scan_dir, ...),
    warning = function(warning_condition) {
      warnings_seen <<- c(warnings_seen, conditionMessage(warning_condition))
      invokeRestart("muffleWarning")
    }
  )
  list(workflow = workflow, warnings = warnings_seen)
}

test_that("a property line after a line without a backslash warns", {
  scan <- scan_lines(c(
    '# put id:"a", \\',
    '#   label:"L"',
    '#   output:"o.csv"',
    "x <- 1"
  ))

  expect_equal(scan$warnings, paste0(
    "Validation issues in script.R line 1:\n",
    "Line 2 does not end with `\\`, so the annotation ends there, but line 3 ",
    "starts with `#` and a property (key:\"value\"): line 3 and the lines ",
    "after it are not read as part of the annotation. End line 2 with `\\` ",
    "if line 3 belongs to the annotation."
  ))
  # What the warning is about: the output on line 3 is not read
  expect_equal(nrow(scan$workflow), 1)
  expect_equal(scan$workflow$label, "L")
  expect_equal(scan$workflow$output, "script.R")
})

test_that("an annotation of one line warns about a property line after it", {
  scan <- scan_lines(c(
    "library(readr)",
    '# put id:"a", label:"L"',
    '#   output:"o.csv"'
  ))

  expect_equal(scan$warnings, paste0(
    "Validation issues in script.R line 2:\n",
    "Line 2 does not end with `\\`, so the annotation ends there, but line 3 ",
    "starts with `#` and a property (key:\"value\"): line 3 and the lines ",
    "after it are not read as part of the annotation. End line 2 with `\\` ",
    "if line 3 belongs to the annotation."
  ))
  expect_equal(scan$workflow$output, "script.R")
})

test_that("the missing-backslash check looks past blank lines", {
  one_blank <- scan_lines(c(
    '# put id:"a", label:"L"',
    "",
    '#   output:"o.csv"'
  ))
  expect_equal(one_blank$warnings, paste0(
    "Validation issues in script.R line 1:\n",
    "Line 1 does not end with `\\`, so the annotation ends there, but line 3 ",
    "starts with `#` and a property (key:\"value\"): line 3 and the lines ",
    "after it are not read as part of the annotation. End line 1 with `\\` ",
    "and remove the blank line between them if line 3 belongs to the annotation."
  ))

  # Whitespace-only lines are blank too
  three_blank <- scan_lines(c(
    '# put id:"a", \\',
    '#   label:"L"',
    "",
    "   ",
    "\t",
    '#   output:"o.csv"'
  ))
  expect_equal(three_blank$warnings, paste0(
    "Validation issues in script.R line 1:\n",
    "Line 2 does not end with `\\`, so the annotation ends there, but line 6 ",
    "starts with `#` and a property (key:\"value\"): line 6 and the lines ",
    "after it are not read as part of the annotation. End line 2 with `\\` ",
    "and remove the blank lines between them if line 6 belongs to the annotation."
  ))

  two_blank <- scan_lines(c(
    '# put id:"a", label:"L"',
    "",
    "",
    '#   output:"o.csv"'
  ))
  expect_match(two_blank$warnings, paste0(
    "End line 1 with `\\` and remove the blank lines between them if line 4 ",
    "belongs to the annotation."
  ), fixed = TRUE)
})

test_that("the missing-backslash warning names the file's own comment prefix", {
  sql_scan <- scan_lines(c(
    '-- put id:"q", label:"Query"',
    '--   output:"rows"'
  ), "query.sql")
  expect_length(sql_scan$warnings, 1)
  expect_match(sql_scan$warnings, "query.sql line 1:\nLine 1 does not end with `\\`", fixed = TRUE)
  expect_match(sql_scan$warnings, "line 2 starts with `--` and a property", fixed = TRUE)

  js_scan <- scan_lines(c(
    '// put id:"h", label:"Handler"',
    '//   output:"response.json"'
  ), "handler.js")
  expect_length(js_scan$warnings, 1)
  expect_match(js_scan$warnings, "line 2 starts with `//` and a property", fixed = TRUE)

  matlab_scan <- scan_lines(c(
    '% put id:"m", label:"Compute"',
    '%   output:"results.mat"'
  ), "compute.m")
  expect_length(matlab_scan$warnings, 1)
  expect_match(matlab_scan$warnings, "line 2 starts with `%` and a property", fixed = TRUE)
})

test_that("the forms of a property line all count after a finished annotation", {
  property_lines <- c(
    '#output:"o.csv"',
    '# output:"o.csv"',
    "#   output:'o.csv'",
    '#   , output:"o.csv"',
    '#   output : "o.csv"',
    '   #   output:"o.csv", input:"i.csv"',
    '#   output:"o.csv" \\'
  )
  for (property_line in property_lines) {
    scan <- scan_lines(c('# put id:"a", label:"L"', property_line))
    expect_length(scan$warnings, 1)
    expect_match(scan$warnings[1], "line 2 starts with `#` and a property", fixed = TRUE,
                 info = property_line)
  }
})

test_that("a finished annotation is silent unless a property line follows", {
  scan <- scan_lines(c(
    # Code
    '# put id:"a", label:"A"',
    "x <- 1",
    # The next annotation, in both forms
    '# put id:"b", label:"B"',
    '# put id:"c", label:"C"',
    '#put|id:"d", label:"D"',
    # A comment in prose
    '# put id:"e", label:"E"',
    "# This step loads the data",
    # A phrase before the colon
    '# put id:"f", label:"F"',
    '# Next step: "clean" the data',
    # A roxygen line
    '# put id:"g", label:"G"',
    "#' label:\"not a property line\"",
    # A commented-out annotation
    '# put id:"h", label:"H"',
    '## put id:"old", label:"Old"',
    # Blank lines, then code
    '# put id:"i", label:"I"',
    "",
    "",
    "y <- 2",
    # A line shaped like a property, without the comment prefix: code or data
    '# put id:"j", label:"J"',
    'name: "value"',
    # An empty comment line before the property line
    '# put id:"k", label:"K"',
    "#",
    '#   output:"o.csv"',
    # The end of the file
    '# put id:"l", label:"L"'
  ))

  expect_equal(scan$warnings, character())
  expect_equal(scan$workflow$label, LETTERS[1:12])
})

test_that("a comment shaped like a property after an annotation warns too", {
  # The cost of the rule: put() cannot tell this comment from a property line
  scan <- scan_lines(c(
    '# put id:"a", label:"A"',
    '# Note: "x" is the raw table'
  ))
  expect_length(scan$warnings, 1)
  expect_match(scan$warnings, "line 2 starts with `#` and a property", fixed = TRUE)
})

test_that("an annotation ended by a comment line warns about a property line after it", {
  scan <- scan_lines(c(
    '# put id:"a", \\',
    "#   # a note that ends the annotation",
    '#   label:"L"'
  ))
  expect_length(scan$warnings, 1)
  expect_match(scan$warnings, paste0(
    "Line 2 does not end with `\\`, so the annotation ends there, but line 3 ",
    "starts with `#` and a property"
  ), fixed = TRUE)
})

test_that("an empty comment line passes the continuation on to the line that ends it", {
  scan <- scan_lines(c(
    '# put id:"a", \\',
    "#",
    '#   label:"L"',
    '#   output:"o.csv"'
  ))
  expect_length(scan$warnings, 1)
  expect_match(scan$warnings, paste0(
    "Line 3 does not end with `\\`, so the annotation ends there, but line 4 ",
    "starts with `#` and a property"
  ), fixed = TRUE)
  expect_equal(scan$workflow$label, "L")
})

test_that("an annotation that ended another way gets no missing-backslash warning", {
  # Ended by the next annotation, with a property line after that one's end:
  # the warning is about the next annotation, which ended at line 2, not
  # about the first
  next_annotation <- scan_lines(c(
    '# put id:"a", label:"A" \\',
    '# put id:"b", label:"B"',
    '#   output:"o.csv"'
  ))
  expect_length(next_annotation$warnings, 1)
  expect_match(next_annotation$warnings, paste0(
    "^Validation issues in script\\.R line 2:\n",
    "Line 2 does not end with `\\\\`, so the annotation ends there, but line 3 "
  ))

  # Ended by a line without the comment prefix: one warning, about that line
  lost_prefix <- scan_lines(c(
    '# put id:"a", \\',
    '    label:"L"',
    '#   output:"o.csv"'
  ))
  expect_length(lost_prefix$warnings, 1)
  expect_match(lost_prefix$warnings, "but line 2 does not start with `#`", fixed = TRUE)
  expect_false(grepl("does not end with", lost_prefix$warnings, fixed = TRUE))

  # Ended by a blank line after a backslash: one warning, about the blank line
  blank_line <- scan_lines(c(
    '# put id:"a", \\',
    "",
    '#   label:"L"'
  ))
  expect_length(blank_line$warnings, 1)
  expect_match(blank_line$warnings, "but line 2 is blank", fixed = TRUE)
  expect_false(grepl("does not end with", blank_line$warnings, fixed = TRUE))

  # The same after a continued line that was read
  blank_after_two <- scan_lines(c(
    '# put id:"a", \\',
    '#   label:"L", \\',
    "",
    '#   output:"o.csv"'
  ))
  expect_length(blank_after_two$warnings, 1)
  expect_match(blank_after_two$warnings, "but line 3 is blank", fixed = TRUE)
  expect_false(grepl("does not end with", blank_after_two$warnings, fixed = TRUE))

  # Ended by the end of the file
  end_of_file <- scan_lines(c(
    '# put id:"a", label:"A" \\'
  ))
  expect_equal(end_of_file$warnings, character())
})

test_that("each annotation gets its own missing-backslash check", {
  scan <- scan_lines(c(
    '# put id:"a", label:"A"',
    '#   output:"a.csv"',
    "x <- 1",
    '# put id:"b", label:"B"',
    "y <- 2",
    '# put id:"c", \\',
    '#   label:"C"',
    "",
    '#   input:"a.csv"'
  ), include_line_numbers = TRUE)

  expect_length(scan$warnings, 2)
  expect_match(scan$warnings[1], paste0(
    "script.R line 1:\nLine 1 does not end with `\\`, so the annotation ends ",
    "there, but line 2 starts with"
  ), fixed = TRUE)
  expect_match(scan$warnings[2], paste0(
    "script.R line 6:\nLine 7 does not end with `\\`, so the annotation ends ",
    "there, but line 9 starts with"
  ), fixed = TRUE)
  expect_equal(scan$workflow$line_number, c(1L, 4L, 6L))
})

test_that("the missing-backslash issue joins the annotation's other issues", {
  scan <- scan_lines(c(
    '# put id:"a", label:"L", node_type:"oops"',
    '#   output:"o.csv"'
  ))
  expect_length(scan$warnings, 1)
  issue_lines <- strsplit(scan$warnings, "\n", fixed = TRUE)[[1]]
  expect_length(issue_lines, 3)
  expect_equal(issue_lines[1], "Validation issues in script.R line 1:")
  expect_match(issue_lines[2], "Unusual node_type: oops", fixed = TRUE)
  expect_match(issue_lines[3], "^Line 1 does not end with `\\\\`, so the annotation ends there")
})

test_that("an annotation with nothing readable says that a property line follows", {
  scan <- scan_lines(c(
    "# put this is not an annotation",
    '#   id:"a", label:"L"'
  ))
  expect_length(scan$warnings, 1)
  expect_match(scan$warnings, "^Invalid PUT annotation syntax in script.R line 1:\n")
  expect_match(scan$warnings, paste0(
    "\nLine 1 does not end with `\\`, so the annotation ends there, but line 2 ",
    "starts with `#` and a property (key:\"value\"): line 2 and the lines after ",
    "it are not read as part of the annotation. End line 1 with `\\` if line 2 ",
    "belongs to the annotation.\nSee putior_help(\"annotation\") for syntax details."
  ), fixed = TRUE)
})

test_that("validate = FALSE silences the missing-backslash warning", {
  scan <- scan_lines(c(
    '# put id:"a", label:"L"',
    '#   output:"o.csv"'
  ), validate = FALSE)
  expect_equal(scan$warnings, character())
  expect_equal(scan$workflow$output, "script.R")
})

test_that("a block comment annotation gets no missing-backslash check", {
  # Annotations in block comments are read line by line, without
  # continuation, so there is no backslash to miss
  scan <- scan_lines(c(
    "/**",
    ' * put id:"a", label:"A"',
    ' * output:"o.json"',
    " */",
    "const x = 1;"
  ), "block.js")
  expect_equal(scan$warnings, character())
  expect_equal(scan$workflow$id, "a")
})

test_that("a property line that is not valid UTF-8 does not break the missing-backslash check", {
  scan_dir <- tempfile("putior_missing_backslash_bytes_")
  dir.create(scan_dir)
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  newline <- charToRaw("\n")
  # A Latin-1 "é" (byte E9) is not valid UTF-8
  latin1_property <- c(charToRaw('#   label:"caf'), as.raw(0xe9), charToRaw('"'))
  latin1_code <- c(charToRaw('x <- "caf'), as.raw(0xe9), charToRaw('"'))
  writeBin(c(charToRaw('# put id:"a", output:"a.csv"'), newline, latin1_property, newline,
             charToRaw('# put id:"b", label:"B"'), newline, latin1_code, newline),
           file.path(scan_dir, "latin1.R"))

  warnings_seen <- character()
  workflow <- withCallingHandlers(
    put(scan_dir),
    warning = function(warning_condition) {
      warnings_seen <<- c(warnings_seen, conditionMessage(warning_condition))
      invokeRestart("muffleWarning")
    }
  )
  expect_equal(workflow$id, c("a", "b"))
  expect_false(any(grepl("Error", warnings_seen, fixed = TRUE)))
  # R's own warnings about the invalid bytes are not counted: their number
  # depends on the locale
  missing_warnings <- warnings_seen[grepl("does not end with", warnings_seen, fixed = TRUE)]
  expect_length(missing_warnings, 1)
  expect_match(missing_warnings, "latin1.R line 1:\nLine 1 does not end with `\\`", fixed = TRUE)
  expect_match(missing_warnings, "but line 2 starts with `#` and a property", fixed = TRUE)
})

test_that("the missing-backslash warning shows the comment prefix as written, not as the pattern escapes it", {
  # No registered prefix (#, --, //, %) has a character that the pattern
  # escapes, so a scan cannot tell the two apart; "*" has one
  issue <- missing_backslash_issue(
    lines = c('* put id:"a", label:"A"', '*   output:"a.csv"'),
    closing_line = 1L,
    escaped_prefix = "\\*",
    put_pattern = "^\\s*\\*\\s*put(\\||\\s+|:)",
    comment_prefix = "*"
  )
  expect_length(issue, 1)
  expect_match(issue, "but line 2 starts with `*` and a property", fixed = TRUE)
})

test_that("line numbers in the continuation warnings are written in full", {
  filler <- rep("x <- 1", 99998)
  # The annotation closes at line 100000, which R would print as 1e+05 if
  # it were not a whole number
  closed <- scan_lines(c(filler, '# put id:"a", \\', '#   label:"L"', '#   output:"o.csv"'))
  expect_length(closed$warnings, 1)
  expect_match(closed$warnings, "Line 100000 does not end with", fixed = TRUE)

  lost <- scan_lines(c(filler, '# put id:"a", \\', '    label:"L"'))
  expect_length(lost$warnings, 1)
  expect_match(lost$warnings, "but line 100000 does not start with `#`", fixed = TRUE)
})
