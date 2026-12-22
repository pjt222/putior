# Test suite for run_sandbox()
library(testthat)
library(putior)

test_that("run_sandbox() app directory exists in installed package", {
  app_dir <- system.file("shiny", "putior-sandbox", package = "putior")
  expect_true(nzchar(app_dir))
  expect_true(dir.exists(app_dir))
})

test_that("run_sandbox() app directory contains app.R", {
  app_dir <- system.file("shiny", "putior-sandbox", package = "putior")
  expect_true(file.exists(file.path(app_dir, "app.R")))
})

test_that("run_sandbox() is an exported function", {
  expect_true(is.function(putior::run_sandbox))
})

test_that("run_sandbox() takes no required arguments", {
  args <- formals(putior::run_sandbox)
  expect_equal(length(args), 0)
})

# Evaluate selected top-level assignments from the sandbox app.R without
# running the app, so these tests need neither shiny nor a browser.
load_sandbox_definitions <- function(object_names) {
  app_file <- system.file("shiny", "putior-sandbox", "app.R", package = "putior")
  app_expressions <- parse(app_file, keep.source = FALSE)
  sandbox_env <- new.env(parent = baseenv())
  for (app_expression in app_expressions) {
    is_wanted_assignment <- is.call(app_expression) &&
      identical(app_expression[[1]], as.name("<-")) &&
      is.name(app_expression[[2]]) &&
      as.character(app_expression[[2]]) %in% object_names
    if (is_wanted_assignment) {
      eval(app_expression, sandbox_env)
    }
  }
  sandbox_env
}

file_field <- function(files, field_name) {
  vapply(files, function(file_entry) file_entry[[field_name]], character(1))
}

# The definitions that scan sandbox text, with put() bound next to them: the
# environment above sees only base R, and the app gets put() from
# library(putior).
load_sandbox_scan <- function(object_names = character()) {
  sandbox_env <- load_sandbox_definitions(
    c("parse_code_to_files", "scan_sandbox_files", object_names)
  )
  sandbox_env$put <- put
  sandbox_env$get_supported_extensions <- get_supported_extensions
  sandbox_env
}

test_that("sandbox parser is defined at the top level of app.R", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  expect_true(is.function(sandbox_env$parse_code_to_files))
})

test_that("sandbox parser keeps every file of the default multi-file example", {
  sandbox_env <- load_sandbox_definitions(
    c("parse_code_to_files", "sample_multi_file")
  )
  files <- sandbox_env$parse_code_to_files(sandbox_env$sample_multi_file)

  expect_equal(
    file_field(files, "name"),
    c("01_fetch.R", "02_clean.R", "03_analyze.R", "04_report.R")
  )
  file_contents <- file_field(files, "content")
  expect_match(file_contents[1], 'label:"Fetch Data"', fixed = TRUE)
  expect_match(file_contents[2], 'label:"Clean Data"', fixed = TRUE)
  expect_match(file_contents[3], 'label:"Analyze"', fixed = TRUE)
  expect_match(file_contents[4], 'label:"Generate Report"', fixed = TRUE)
})

test_that("sandbox parser ignores text before the first marker", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- paste0(
    "# preamble\n",
    "# ===== File: a.R =====\nfirst\n",
    "# ===== File: b.R =====\nsecond\n"
  )
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), c("a.R", "b.R"))
  expect_equal(file_field(files, "content"), c("first", "second"))
})

test_that("sandbox parser keeps files aligned around empty files", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- paste0(
    "# ===== File: a.R =====\n",
    "# ===== File: b.R =====\nsecond\n",
    "# ===== File: c.R ====="
  )
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), c("a.R", "b.R", "c.R"))
  expect_equal(file_field(files, "content"), c("", "second", ""))
})

test_that("sandbox parser treats code without markers as one script", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- "# put label:\"Only Step\"\nx <- 1\n"
  files <- sandbox_env$parse_code_to_files(code)

  expect_length(files, 1)
  expect_equal(files[[1]]$name, "script.R")
  expect_equal(files[[1]]$content, code)
})

test_that("sandbox parser keeps an unclosed marker to its own line (#53)", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- "# ===== File: a.R\nA\n# ===== File: b.R =====\nB"
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), c("a.R", "b.R"))
  expect_equal(file_field(files, "content"), c("A", "B"))
})

test_that("sandbox parser accepts = in a file name and longer closing runs (#53)", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- "# ===== File: a=b.R =====\nfirst\n# ===== File: c.R ======\nsecond"
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), c("a=b.R", "c.R"))
  expect_equal(file_field(files, "content"), c("first", "second"))
})

test_that("sandbox parser accepts extra spaces and tabs in markers (#53)", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- "#  ===== File:  a.R =====\nfirst\n#\t=====\tFile: b.R\t=====  \nsecond"
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), c("a.R", "b.R"))
  expect_equal(file_field(files, "content"), c("first", "second"))
})

test_that("sandbox parser keeps repeated file names in copy folders (#53)", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- paste0(
    "# ===== File: a.R =====\nfirst\n",
    "# ===== File: a.R =====\nsecond\n",
    "# ===== File: sub/A.R =====\nthird\n",
    "# ===== File: Makefile =====\nfourth\n",
    "# ===== File: Makefile =====\nfifth"
  )
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), c("a.R", "a.R", "A.R", "Makefile", "Makefile"))
  expect_equal(file_field(files, "folder"), c("", "copy_2", "copy_3", "", "copy_2"))
  expect_equal(file_field(files, "content"), c("first", "second", "third", "fourth", "fifth"))
  expect_equal(
    attr(files, "notes"),
    c("Repeated file name a.R: the later file is kept as copy_2/a.R.",
      "Repeated file name A.R: the later file is kept as copy_3/A.R.",
      "Repeated file name Makefile: the later file is kept as copy_2/Makefile.")
  )
})

test_that("sandbox parser needs three = and a real name for a marker (#53)", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- paste0(
    "# ===== File: a.R =====\n",
    "x <- 1\n",
    "#= File: notes\n",
    "# ===== File: \n",
    "# ===== File: .. =====\n",
    "y <- 2"
  )
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), "a.R")
  expect_match(files[[1]]$content, "#= File: notes", fixed = TRUE)
  expect_match(files[[1]]$content, "y <- 2", fixed = TRUE)
  expect_length(attr(files, "notes"), 0)
})

test_that("sandbox parser makes file names safe to write on Windows", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- paste0(
    "# ===== File: a.R =====\none\n",
    "# ===== File: a.R. =====\ntwo\n",
    "# ===== File: C:x.R =====\nthree\n",
    "# ===== File: x<y?.R =====\nfour"
  )
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "name"), c("a.R", "a.R", "C_x.R", "x_y_.R"))
  expect_equal(file_field(files, "folder"), c("", "copy_2", "", ""))
  expect_true(any(grepl("C:x.R has characters", attr(files, "notes"), fixed = TRUE)))
  expect_true(any(grepl("used as x_y_.R", attr(files, "notes"), fixed = TRUE)))
})

test_that("sandbox copy folders never take the name of a file", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  code <- paste0(
    "# ===== File: copy_2 =====\nplain file\n",
    "# ===== File: a.R =====\none\n",
    "# ===== File: a.R =====\ntwo"
  )
  files <- sandbox_env$parse_code_to_files(code)

  expect_equal(file_field(files, "folder"), c("", "", "copy_2_"))
})

test_that("sandbox parser splits CR-only line endings", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  files <- sandbox_env$parse_code_to_files("# ===== File: a.R =====\rx <- 1\r# ===== File: b.R =====\ry <- 2")

  expect_equal(file_field(files, "name"), c("a.R", "b.R"))
  expect_equal(file_field(files, "content"), c("x <- 1", "y <- 2"))
})

test_that("sandbox parser notes text before the first marker", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")
  files <- sandbox_env$parse_code_to_files("x <- 1\n# ===== File: a.R =====\ny <- 2")

  expect_equal(file_field(files, "name"), "a.R")
  expect_equal(attr(files, "notes"), "Text before the first file marker is ignored.")
})

test_that("default multi-file example yields all four workflow nodes", {
  sandbox_env <- load_sandbox_scan("sample_multi_file")
  files <- sandbox_env$parse_code_to_files(sandbox_env$sample_multi_file)

  # The function the app's server calls: it writes the simulated files and
  # scans them
  sandbox_dir <- tempfile("putior_sandbox_test_")
  scan <- sandbox_env$scan_sandbox_files(files, sandbox_dir)

  expect_equal(nrow(scan$workflow), 4)
  expect_setequal(
    scan$workflow$label,
    c("Fetch Data", "Clean Data", "Analyze", "Generate Report")
  )
  expect_identical(scan$notes, character())
  expect_identical(scan$warnings, character())
  expect_false(dir.exists(sandbox_dir))
})

test_that("sandbox renders once on load and does not re-render while idle", {
  # Relies on swapping a method on shiny's MockShinySession, which is shiny
  # internals; keep it off CRAN so a shiny change cannot break CRAN checks.
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_file <- system.file("shiny", "putior-sandbox", "app.R", package = "putior")
  app_env <- new.env()
  sys.source(app_file, envir = app_env)
  render_counter <- new.env()
  render_counter$count <- 0

  shiny::testServer(app_env$server, {
    unlockBinding("sendCustomMessage", session)
    session$sendCustomMessage <- function(type, message) {
      if (identical(type, "renderMermaid")) {
        render_counter$count <- render_counter$count + 1
      }
      invisible(NULL)
    }

    session$setInputs(
      template = "multi", code = app_env$sample_multi_file,
      direction = "TD", theme = "github", show_artifacts = FALSE,
      show_files = FALSE, style_nodes = TRUE, show_boundaries = TRUE
    )
    session$elapse(1000)
    expect_equal(render_counter$count, 1)

    # Idle: the old invalidateLater(500) loop re-rendered twice per second.
    session$elapse(10000)
    expect_equal(render_counter$count, 1)

    # A settings change still updates the preview, once.
    session$setInputs(direction = "LR")
    session$elapse(1000)
    expect_equal(render_counter$count, 2)
  })
})

test_that("sandbox status shows why a diagram could not be drawn (#58)", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_file <- system.file("shiny", "putior-sandbox", "app.R", package = "putior")
  app_env <- new.env()
  sys.source(app_file, envir = app_env)
  # The server finds put_diagram() through app_env first, so this stand-in
  # makes every diagram fail the way a real error would.
  app_env$put_diagram <- function(...) {
    stop("stand-in diagram failure", call. = FALSE)
  }

  shiny::testServer(app_env$server, {
    session$setInputs(
      template = "multi", code = app_env$sample_multi_file,
      direction = "TD", theme = "github", show_artifacts = FALSE,
      show_files = FALSE, style_nodes = TRUE, show_boundaries = TRUE
    )

    expect_match(output$status, "Found 4 workflow node(s)", fixed = TRUE)
    expect_match(output$status, "stand-in diagram failure", fixed = TRUE)
    expect_null(mermaid_code())
  })
})

test_that("sandbox status has no error when the diagram is drawn", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_file <- system.file("shiny", "putior-sandbox", "app.R", package = "putior")
  app_env <- new.env()
  sys.source(app_file, envir = app_env)

  shiny::testServer(app_env$server, {
    session$setInputs(
      template = "multi", code = app_env$sample_multi_file,
      direction = "TD", theme = "github", show_artifacts = FALSE,
      show_files = FALSE, style_nodes = TRUE, show_boundaries = TRUE
    )

    expect_equal(output$status, "Found 4 workflow node(s)")
    expect_match(mermaid_code(), "flowchart TD", fixed = TRUE)
  })
})

test_that("sandbox status lists repeated file names and keeps both files", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_file <- system.file("shiny", "putior-sandbox", "app.R", package = "putior")
  app_env <- new.env()
  sys.source(app_file, envir = app_env)

  shiny::testServer(app_env$server, {
    session$setInputs(
      template = "multi",
      code = paste0(
        "# ===== File: a.R =====\n# put id:\"one\", label:\"One\", output:\"x.csv\"\n",
        "# ===== File: a.R =====\n# put id:\"two\", label:\"Two\", input:\"x.csv\"\n"
      ),
      direction = "TD", theme = "github", show_artifacts = FALSE,
      show_files = FALSE, style_nodes = TRUE, show_boundaries = TRUE
    )

    expect_match(output$status, "Found 2 workflow node(s)", fixed = TRUE)
    expect_match(output$status, "Repeated file name a.R: the later file is kept as copy_2/a.R.",
                 fixed = TRUE)
  })
})

test_that("sandbox leaves out a file it cannot write and keeps the others", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_file <- system.file("shiny", "putior-sandbox", "app.R", package = "putior")
  app_env <- new.env()
  sys.source(app_file, envir = app_env)
  long_name <- paste0(strrep("x", 300), ".R")

  shiny::testServer(app_env$server, {
    session$setInputs(
      template = "multi",
      code = paste0(
        "# ===== File: a.R =====\n# put id:\"one\", label:\"One\"\n",
        "# ===== File: ", long_name, " =====\n# put id:\"two\", label:\"Two\"\n"
      ),
      direction = "TD", theme = "github", show_artifacts = FALSE,
      show_files = FALSE, style_nodes = TRUE, show_boundaries = TRUE
    )

    expect_match(output$status, "Found 1 workflow node(s)", fixed = TRUE)
    expect_match(output$status, "could not be written and is left out", fixed = TRUE)
  })
})

# Validation warnings in the status line (E10) --------------------------------

# The app's objects, as sys.source() defines them, for shiny::testServer()
load_sandbox_app <- function() {
  app_file <- system.file("shiny", "putior-sandbox", "app.R", package = "putior")
  app_env <- new.env()
  sys.source(app_file, envir = app_env)
  app_env
}

# Settings every server test sets, with the text to scan
set_sandbox_inputs <- function(session, code) {
  session$setInputs(
    template = "multi", code = code,
    direction = "TD", theme = "github", show_artifacts = FALSE,
    show_files = FALSE, style_nodes = TRUE, show_boundaries = TRUE
  )
}

# Two files; the annotation on line 8 of the text continues onto line 9, which
# has lost its comment prefix
broken_second_file <- paste0(
  "# ===== File: one.R =====\n",
  "# put id:\"a\", label:\"A\", output:\"x.csv\"\n",
  "\n",
  "# ===== File: two.R =====\n",
  "\n",
  "\n",
  "# comment\n",
  "# put id:\"b\", label:\"B\", \\\n",
  "   input:\"x.csv\"\n"
)

test_that("sandbox parser records the editor line each file's content starts on", {
  sandbox_env <- load_sandbox_definitions("parse_code_to_files")

  single_file <- sandbox_env$parse_code_to_files("\n\n# put id:\"a\"\n")
  expect_equal(single_file[[1]]$first_line, 1L)

  code_lines <- c(
    "ignored",
    "# ===== File: one.R =====",
    "x <- 1",
    "# ===== File: two.R =====",
    "",
    "   ",
    "\t",
    "  y <- 2",
    "z <- 3",
    "# ===== File: empty.R =====",
    "",
    "# ===== File: feed.R =====",
    "\f",
    "w <- 4",
    "# ===== File: last.R ====="
  )
  first_lines <- function(files) {
    vapply(files, function(file_entry) as.integer(file_entry$first_line), integer(1))
  }
  files <- sandbox_env$parse_code_to_files(paste(code_lines, collapse = "\n"))

  expect_equal(file_field(files, "name"), c("one.R", "two.R", "empty.R", "feed.R", "last.R"))
  # two.R starts after an empty line, a line of spaces and a line with a tab.
  # empty.R and last.R have no content. A form feed is content: trimws()
  # keeps it.
  expect_equal(first_lines(files), c(3L, 8L, 11L, 13L, 16L))

  # Every line of a file's content is the line of the text that first_line
  # counts to
  for (file_entry in files[nzchar(file_field(files, "content"))]) {
    content_lines <- strsplit(file_entry$content, "\n", fixed = TRUE)[[1]]
    text_lines <- code_lines[file_entry$first_line + seq_along(content_lines) - 1L]
    expect_equal(trimws(content_lines), trimws(text_lines))
  }

  # Other line endings count the same lines
  for (line_ending in c("\r\n", "\r")) {
    other_files <- sandbox_env$parse_code_to_files(paste(code_lines, collapse = line_ending))
    expect_equal(first_lines(other_files), first_lines(files))
  }
})

test_that("sandbox scan returns put()'s warnings with the editor's line numbers", {
  sandbox_env <- load_sandbox_scan()
  sandbox_dir <- tempfile("putior_sandbox_test_")

  # No warning may pass the scan: it holds them back for the status line
  expect_no_warning(
    scan <- sandbox_env$scan_sandbox_files(
      sandbox_env$parse_code_to_files(broken_second_file), sandbox_dir
    )
  )

  expect_equal(scan$workflow$id, c("a", "b"))
  expect_identical(scan$notes, character())
  expect_length(scan$warnings, 1)
  expect_match(scan$warnings, "^Validation issues in two\\.R line 8:")
  expect_match(scan$warnings, "at the end of line 8 ", fixed = TRUE)
  expect_match(scan$warnings, " line 9 ", fixed = TRUE)
  expect_false(dir.exists(sandbox_dir))
})

test_that("sandbox scan numbers lines as the editor does for CRLF and CR text", {
  sandbox_env <- load_sandbox_scan()
  # Without a marker the text is written as typed, line endings included. The
  # annotation on line 3 continues onto line 4, which has lost its prefix.
  text_lines <- c("# one", "# two", "# put id:\"a\", \\", "label:\"A\"")

  for (line_ending in c("\n", "\r\n", "\r")) {
    scan <- sandbox_env$scan_sandbox_files(
      sandbox_env$parse_code_to_files(paste(text_lines, collapse = line_ending)),
      tempfile("putior_sandbox_test_")
    )

    expect_equal(nrow(scan$workflow), 1)
    expect_length(scan$warnings, 1)
    expect_match(scan$warnings, "^Validation issues in script\\.R line 3:")
  }
})

test_that("sandbox scan returns every warning, as put() worded it", {
  sandbox_env <- load_sandbox_scan()
  code <- paste0(
    "# put id:\"a\", label:\"A\", input:data.csv\n",
    "# put id:\"a\", label:\"B\", node_type:\"banana\"\n",
    "# put id:oops\n"
  )
  files <- sandbox_env$parse_code_to_files(code)
  scan <- sandbox_env$scan_sandbox_files(files, tempfile("putior_sandbox_test_"))

  # What put() says about the same file
  plain_dir <- tempfile("putior_sandbox_plain_")
  dir.create(plain_dir)
  on.exit(unlink(plain_dir, recursive = TRUE), add = TRUE)
  writeLines(code, file.path(plain_dir, "script.R"))
  put_warnings <- character()
  withCallingHandlers(
    put(plain_dir),
    warning = function(warning_condition) {
      put_warnings <<- c(put_warnings, conditionMessage(warning_condition))
      invokeRestart("muffleWarning")
    }
  )

  expect_equal(nrow(scan$workflow), 2)
  expect_length(put_warnings, 4)
  expect_identical(scan$warnings, put_warnings)
  expect_match(scan$warnings[1], "Ignored `input:data.csv`", fixed = TRUE)
  expect_match(scan$warnings[2], "^Validation issues in script\\.R line 2:")
  expect_match(scan$warnings[3], "^Invalid PUT annotation syntax in script\\.R line 3:")
  expect_match(scan$warnings[4], "^Duplicate node IDs found: a")
})

test_that("sandbox scan reads the same workflow as put() on the files as typed", {
  sandbox_env <- load_sandbox_scan()
  code <- paste0(
    "# ===== File: one.R =====\n",
    "\n",
    "# put id:\"a\", label:\"A\", \\\n",
    "#   output:\"x.csv\"\n",
    "# ===== File: two.py =====\n",
    "\n",
    "\n",
    "# put id:\"b\", label:\"B\", input:\"x.csv\"\n"
  )
  files <- sandbox_env$parse_code_to_files(code)
  scan <- sandbox_env$scan_sandbox_files(files, tempfile("putior_sandbox_test_"))

  # The same files without the blank lines that put the content on its
  # editor line
  plain_dir <- tempfile("putior_sandbox_plain_")
  dir.create(plain_dir)
  on.exit(unlink(plain_dir, recursive = TRUE), add = TRUE)
  for (file_entry in files) {
    writeLines(file_entry$content, file.path(plain_dir, file_entry$name))
  }
  plain_workflow <- put(plain_dir)

  workflow_columns <- c("file_name", "id", "label", "input", "output")
  expect_equal(nrow(scan$workflow), 2)
  expect_equal(
    as.data.frame(scan$workflow)[workflow_columns],
    as.data.frame(plain_workflow)[workflow_columns]
  )
  expect_identical(scan$warnings, character())
})

test_that("sandbox scan gives no warning for the templates", {
  sandbox_env <- load_sandbox_scan(
    c("sample_empty", "sample_r_code", "sample_python_code", "sample_multi_file")
  )
  templates <- list(
    list(code = sandbox_env$sample_empty, nodes = 1),
    list(code = sandbox_env$sample_r_code, nodes = 1),
    list(code = sandbox_env$sample_python_code, nodes = 1),
    list(code = sandbox_env$sample_multi_file, nodes = 4)
  )
  for (template in templates) {
    scan <- sandbox_env$scan_sandbox_files(
      sandbox_env$parse_code_to_files(template$code), tempfile("putior_sandbox_test_")
    )
    expect_equal(nrow(scan$workflow), template$nodes)
    expect_identical(scan$notes, character())
    expect_identical(scan$warnings, character())
  }
})

test_that("sandbox scan keeps repeated file names apart", {
  sandbox_env <- load_sandbox_scan()
  code <- paste0(
    "# ===== File: a.R =====\n# put id:\"one\", label:\"One\", node_type:\"banana\"\n",
    "# ===== File: a.R =====\n# put id:\"two\", label:\"Two\", node_type:\"banana\"\n"
  )
  scan <- sandbox_env$scan_sandbox_files(
    sandbox_env$parse_code_to_files(code), tempfile("putior_sandbox_test_")
  )

  expect_setequal(scan$workflow$id, c("one", "two"))
  expect_length(scan$warnings, 2)
  expect_match(scan$warnings[1], "^Validation issues in a\\.R line 2:")
  # The later a.R is kept as copy_2/a.R, and the warning names it so (E16)
  expect_match(scan$warnings[2], "^Validation issues in copy_2/a\\.R line 4:")
})

test_that("sandbox scan names repeated ids by the editor's lines and the copy folder (E12)", {
  sandbox_env <- load_sandbox_scan()
  sandbox_dir <- tempfile("putior_sandbox_test_")
  code <- paste0(
    "# ===== File: a.R =====\n# put id:\"one\", label:\"One\"\n",
    "# ===== File: a.R =====\nx <- 1\n# put id:\"one\", label:\"Again\"\n"
  )
  scan <- sandbox_env$scan_sandbox_files(sandbox_env$parse_code_to_files(code), sandbox_dir)

  expect_length(scan$warnings, 1)
  # Lines 2 and 5 of the editor text; the later a.R is kept as copy_2/a.R
  expect_match(scan$warnings, "^Duplicate node IDs found: one\n  one: a\\.R line 2, copy_2/a\\.R line 5\n")
  # The places start below the scratch folder, so there is nothing to replace
  expect_false(grepl("<sandbox>", scan$warnings, fixed = TRUE))
  expect_false(grepl(basename(sandbox_dir), scan$warnings, fixed = TRUE))
})

test_that("sandbox scan says in its own words that put() found no file", {
  sandbox_env <- load_sandbox_scan()
  no_file_note <- paste0(
    "put() found no file to scan. Name each file with a supported extension, ",
    "as in script.R, query.sql or app.py (get_supported_extensions() lists ",
    "them), or call it Dockerfile or Makefile."
  )

  # put() scans none of these names. Its own warning quotes the scratch
  # folder and the file-name pattern. It does not list a name that starts
  # with a dot, whatever its extension, and a note of its own says so.
  expected_notes <- list(
    "notes.txt" = no_file_note,
    ".hidden.py" = c(
      no_file_note, "File .hidden.py is not scanned, because its name starts with a dot."
    ),
    ".gitlab-ci.yml" = c(
      no_file_note, "File .gitlab-ci.yml is not scanned, because its name starts with a dot."
    )
  )
  for (file_name in names(expected_notes)) {
    code <- paste0("# ===== File: ", file_name, " =====\n# put id:\"a\", label:\"A\"\n")
    scan <- sandbox_env$scan_sandbox_files(
      sandbox_env$parse_code_to_files(code), tempfile("putior_sandbox_test_")
    )

    expect_equal(nrow(scan$workflow), 0)
    expect_identical(scan$notes, expected_notes[[file_name]])
    expect_identical(scan$warnings, character())
  }

  # Two names with a dot next to one without: each gets its note
  mixed_code <- paste0(
    "# ===== File: notes.txt =====\n# put id:\"a\"\n",
    "# ===== File: .first.py =====\n# put id:\"b\"\n",
    "# ===== File: .second.R =====\n# put id:\"c\"\n"
  )
  scan <- sandbox_env$scan_sandbox_files(
    sandbox_env$parse_code_to_files(mixed_code), tempfile("putior_sandbox_test_")
  )
  expect_equal(nrow(scan$workflow), 0)
  expect_identical(scan$notes, c(
    no_file_note,
    "File .first.py is not scanned, because its name starts with a dot.",
    "File .second.R is not scanned, because its name starts with a dot."
  ))
  expect_identical(scan$warnings, character())

  # A dot name next to a file that put() scans: a note if the extension is
  # supported; none otherwise, as for any other name that put() leaves out
  scanned_code <- paste0(
    "# ===== File: a.R =====\n# put id:\"a\", label:\"A\"\n",
    "# ===== File: .hidden.py =====\n# put id:\"b\", label:\"B\"\n",
    "# ===== File: .notes.txt =====\n# put id:\"c\", label:\"C\"\n"
  )
  scan <- sandbox_env$scan_sandbox_files(
    sandbox_env$parse_code_to_files(scanned_code), tempfile("putior_sandbox_test_")
  )
  expect_identical(scan$workflow$id, "a")
  expect_identical(scan$notes, "File .hidden.py is not scanned, because its name starts with a dot.")
  expect_identical(scan$warnings, character())

  # Names that are only an extension, and a repeated name with its folder
  odd_code <- paste0(
    "# ===== File: a.R =====\n# put id:\"a\", label:\"A\"\n",
    paste0("# ===== File: ", c(".R", ".Dockerfile", ".b.R", ".b.R"),
           " =====\n# put id:\"b\"\n", collapse = "")
  )
  odd_files <- sandbox_env$parse_code_to_files(odd_code)
  scan <- sandbox_env$scan_sandbox_files(odd_files, tempfile("putior_sandbox_test_"))
  expect_identical(scan$notes, sprintf(
    "File %s is not scanned, because its name starts with a dot.",
    c(".R", ".Dockerfile", ".b.R", "copy_2/.b.R")
  ))

  # A name that put() scans gives neither the note nor a warning
  for (file_name in c("a.R", "Dockerfile", "Makefile")) {
    code <- paste0("# ===== File: ", file_name, " =====\n# put id:\"a\", label:\"A\"\n")
    scan <- sandbox_env$scan_sandbox_files(
      sandbox_env$parse_code_to_files(code), tempfile("putior_sandbox_test_")
    )

    expect_equal(nrow(scan$workflow), 1)
    expect_identical(scan$notes, character())
    expect_identical(scan$warnings, character())
  }
})

test_that("sandbox scan gives no advice on file names when no file could be written", {
  # Whether a name is too long depends on the file system
  skip_on_cran()
  sandbox_env <- load_sandbox_scan()
  long_name <- paste0(strrep("x", 300), ".R")
  write_note <- paste0("File ", long_name, " could not be written and is left out.")

  only_unwritable <- paste0("# ===== File: ", long_name, " =====\n# put id:\"a\", label:\"A\"\n")
  scan <- sandbox_env$scan_sandbox_files(
    sandbox_env$parse_code_to_files(only_unwritable), tempfile("putior_sandbox_test_")
  )
  expect_equal(nrow(scan$workflow), 0)
  expect_identical(scan$notes, write_note)
  expect_identical(scan$warnings, character())

  # With a second file that was written but is not scanned, the advice
  # applies to that file
  with_unscanned <- paste0(only_unwritable, "# ===== File: notes.txt =====\n# put id:\"b\"\n")
  scan <- sandbox_env$scan_sandbox_files(
    sandbox_env$parse_code_to_files(with_unscanned), tempfile("putior_sandbox_test_")
  )
  expect_equal(nrow(scan$workflow), 0)
  expect_length(scan$notes, 2)
  expect_identical(scan$notes[1], write_note)
  expect_match(scan$notes[2], "^put\\(\\) found no file to scan\\.")
  expect_identical(scan$warnings, character())

  # A dot name that could not be written gets no second note
  dot_long_name <- paste0(".", long_name)
  with_dot_unwritable <- paste0(
    "# ===== File: ", dot_long_name, " =====\n# put id:\"a\"\n",
    "# ===== File: notes.txt =====\n# put id:\"b\"\n"
  )
  scan <- sandbox_env$scan_sandbox_files(
    sandbox_env$parse_code_to_files(with_dot_unwritable), tempfile("putior_sandbox_test_")
  )
  expect_length(scan$notes, 2)
  expect_identical(
    scan$notes[1], paste0("File ", dot_long_name, " could not be written and is left out.")
  )
  expect_match(scan$notes[2], "^put\\(\\) found no file to scan\\.")
  expect_no_match(scan$notes, "starts with a dot", fixed = TRUE)
})

test_that("sandbox scan keeps the warnings put() gave before it failed", {
  sandbox_env <- load_sandbox_scan()
  sandbox_env$put <- function(...) {
    warning("stand-in warning before the failure", call. = FALSE)
    stop("stand-in scan failure")
  }
  scan_dir <- tempfile("putior_sandbox_test_")

  expect_no_warning(
    scan <- sandbox_env$scan_sandbox_files(
      sandbox_env$parse_code_to_files("# put id:\"a\", label:\"A\"\n"), scan_dir
    )
  )
  expect_null(scan$workflow)
  expect_identical(scan$notes, character())
  expect_identical(scan$warnings, "stand-in warning before the failure")
  expect_false(dir.exists(scan_dir))
})

test_that("sandbox scan does not list a warning about its scratch folder as put()'s", {
  # How a folder is refused where a file is depends on the file system
  skip_on_cran()
  sandbox_env <- load_sandbox_scan()
  # A file where the scratch folder should be: the folder cannot be made, and
  # R warns about that before put() runs. The message is in the session's
  # language, so the test does not read it.
  blocked_path <- tempfile("putior_sandbox_test_")
  file.create(blocked_path)
  on.exit(unlink(blocked_path), add = TRUE)

  outside_warnings <- character()
  scan <- withCallingHandlers(
    sandbox_env$scan_sandbox_files(
      sandbox_env$parse_code_to_files("# put id:\"a\", label:\"A\"\n"), blocked_path
    ),
    warning = function(warning_condition) {
      outside_warnings <<- c(outside_warnings, conditionMessage(warning_condition))
      invokeRestart("muffleWarning")
    }
  )

  expect_length(outside_warnings, 1)
  expect_false(any(outside_warnings %in% scan$warnings))

  # put() is given that file instead of a folder and names it in its warning;
  # the warning shows it as <sandbox>. The sandbox scans with put()'s default
  # pattern, so the warning says that it ignores case
  expect_length(scan$warnings, 1)
  expect_match(scan$warnings, "^File does not match pattern '.+' \\(ignoring case\\): <sandbox>$")
  expect_false(grepl(blocked_path, scan$warnings, fixed = TRUE))
})

test_that("sandbox scan shows its scratch folder as <sandbox> in the warnings", {
  sandbox_env <- load_sandbox_scan()
  # put() and R name a file by the path put() was given
  sandbox_env$put <- function(path, ...) {
    warning("stand-in warning about ", path, call. = FALSE)
    warning(
      "cannot open file '", file.path(path, "script.R"), "' or '",
      file.path(path, "copy_2", "script.R"), "'",
      call. = FALSE
    )
    warning("stand-in warning without a path", call. = FALSE)
    NULL
  }
  scan_dir <- tempfile("putior_sandbox_test_")

  scan <- sandbox_env$scan_sandbox_files(
    sandbox_env$parse_code_to_files("# put id:\"a\", label:\"A\"\n"), scan_dir
  )

  expect_identical(scan$warnings, c(
    "stand-in warning about <sandbox>",
    "cannot open file '<sandbox>/script.R' or '<sandbox>/copy_2/script.R'",
    "stand-in warning without a path"
  ))
})

test_that("sandbox lists warnings under a heading, with further lines indented", {
  sandbox_env <- load_sandbox_definitions("format_scan_warnings")

  expect_identical(sandbox_env$format_scan_warnings(character()), character())
  expect_identical(
    sandbox_env$format_scan_warnings(c("first\nsecond line\n  third line", "only line")),
    c(
      "Warnings from put() (2), with the editor's line numbers:",
      "- first",
      "  second line",
      "    third line",
      "- only line"
    )
  )
  # A warning without a message still gets its item
  expect_identical(
    sandbox_env$format_scan_warnings(""),
    c("Warnings from put() (1), with the editor's line numbers:", "- (no message)")
  )
})

test_that("sandbox lists at most ten warnings and counts the others", {
  sandbox_env <- load_sandbox_definitions("format_scan_warnings")
  numbered_warnings <- function(warning_count) paste("warning", seq_len(warning_count))

  ten_lines <- sandbox_env$format_scan_warnings(numbered_warnings(10))
  expect_identical(ten_lines, c(
    "Warnings from put() (10), with the editor's line numbers:",
    paste("- warning", 1:10)
  ))

  eleven_lines <- sandbox_env$format_scan_warnings(numbered_warnings(11))
  expect_identical(eleven_lines, c(
    "Warnings from put() (11), with the editor's line numbers:",
    paste("- warning", 1:10),
    "- ... and 1 more"
  ))

  many_lines <- sandbox_env$format_scan_warnings(numbered_warnings(25))
  expect_identical(many_lines[c(1, 12)], c(
    "Warnings from put() (25), with the editor's line numbers:",
    "- ... and 15 more"
  ))
  expect_length(many_lines, 12)
})

test_that("sandbox status lists the count, the notes, then the warnings", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_env <- load_sandbox_app()
  # The server finds put() through app_env first. This stand-in adds two
  # warnings with known texts to the real scan.
  app_env$put <- function(...) {
    warning("stand-in warning one\nwith a second line", call. = FALSE)
    warning("stand-in warning two", call. = FALSE)
    putior::put(...)
  }

  shiny::testServer(app_env$server, {
    set_sandbox_inputs(session, paste0(
      "ignored text\n",
      "# ===== File: a.R =====\n# put id:\"one\", label:\"One\", output:\"x.csv\"\n",
      "# ===== File: b.R =====\n# put id:\"two\", label:\"Two\", input:\"x.csv\"\n"
    ))

    expect_equal(output$status, paste(
      "Found 2 workflow node(s)",
      "Text before the first file marker is ignored.",
      "Warnings from put() (2), with the editor's line numbers:",
      "- stand-in warning one",
      "  with a second line",
      "- stand-in warning two",
      sep = "\n"
    ))
  })
})

test_that("sandbox status shows put()'s warnings and drops them once the text is fixed", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_env <- load_sandbox_app()

  shiny::testServer(app_env$server, {
    # The warnings go to the status line, not past the server
    expect_no_warning(set_sandbox_inputs(session, broken_second_file))

    expect_match(output$status, "^Found 2 workflow node\\(s\\)\n")
    expect_match(
      output$status,
      "\nWarnings from put() (1), with the editor's line numbers:\n- Validation issues in two.R line 8:\n  The `",
      fixed = TRUE
    )
    expect_match(output$status, " line 9 ", fixed = TRUE)

    session$setInputs(code = sub("   input:", "#   input:", broken_second_file, fixed = TRUE))
    expect_equal(output$status, "Found 2 workflow node(s)")
  })
})

test_that("sandbox status shows the warning for an annotation it cannot read", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_env <- load_sandbox_app()

  shiny::testServer(app_env$server, {
    set_sandbox_inputs(session, "# put id:oops")

    expect_match(output$status, "^Found 0 workflow node\\(s\\)\n")
    expect_match(output$status, "- Invalid PUT annotation syntax in script.R line 1:", fixed = TRUE)
  })
})

test_that("sandbox status shows the duplicate id and the unreadable pair warnings", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_env <- load_sandbox_app()

  shiny::testServer(app_env$server, {
    set_sandbox_inputs(session, paste0(
      "# put id:\"a\", label:\"A\", input:data.csv\n",
      "# put id:\"a\", label:\"B\"\n"
    ))

    expect_match(output$status, "^Found 2 workflow node\\(s\\)\n")
    expect_match(output$status, "Warnings from put() (2)", fixed = TRUE)
    expect_match(output$status, "\n  Ignored `input:data.csv`", fixed = TRUE)
    expect_match(output$status, "\n- Duplicate node IDs found: a\n", fixed = TRUE)
  })
})

test_that("sandbox status says that put() found no file, without the scratch folder", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_env <- load_sandbox_app()

  shiny::testServer(app_env$server, {
    expect_no_warning(
      set_sandbox_inputs(session, "# ===== File: notes.txt =====\n# put id:\"a\", label:\"A\"\n")
    )

    expect_equal(output$status, paste0(
      "Found 0 workflow node(s)\n",
      "put() found no file to scan. Name each file with a supported extension, ",
      "as in script.R, query.sql or app.py (get_supported_extensions() lists ",
      "them), or call it Dockerfile or Makefile."
    ))
  })
})

test_that("sandbox status has no warning for the templates", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_env <- load_sandbox_app()
  templates <- list(
    list(code = app_env$sample_empty, status = "Found 1 workflow node(s)"),
    list(code = app_env$sample_r_code, status = "Found 1 workflow node(s)"),
    list(code = app_env$sample_python_code, status = "Found 1 workflow node(s)"),
    list(code = app_env$sample_multi_file, status = "Found 4 workflow node(s)")
  )

  for (template in templates) {
    shiny::testServer(app_env$server, {
      set_sandbox_inputs(session, template$code)

      expect_equal(output$status, template$status)
    })
  }
})

test_that("sandbox status line wraps, so that a long warning stays in view", {
  skip_on_cran()
  skip_if_not_installed("shiny")

  app_env <- load_sandbox_app()
  # Every string of the page, among them its style rules
  page_strings <- paste(unlist(app_env$ui, use.names = FALSE), collapse = "\n")

  expect_match(
    page_strings,
    "#status \\{\\s*white-space: pre-wrap;\\s*word-break: normal;\\s*overflow-wrap: anywhere;\\s*\\}"
  )
})
