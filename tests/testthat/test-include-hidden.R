# Tests for include_hidden: files and folders whose names start with a dot

make_hidden_dir <- function(env = parent.frame()) {
  scan_dir <- tempfile("putior_hidden_")
  dir.create(file.path(scan_dir, ".config", "deep"), recursive = TRUE)
  file_ids <- c("plain.R" = "plain", ".dotfile.R" = "dotfile", ".config/inner.R" = "inner",
                ".config/deep/.both.R" = "both")
  for (file_name in names(file_ids)) {
    writeLines(c(
      sprintf('# put id:"%s", label:"L"', file_ids[[file_name]]),
      sprintf('x <- read.csv("%s.csv")', file_ids[[file_name]])
    ), file.path(scan_dir, file_name))
  }
  do.call(on.exit, list(substitute(unlink(d, recursive = TRUE), list(d = scan_dir)), add = TRUE), envir = env)
  scan_dir
}

all_names <- c("plain.R", ".dotfile.R", "inner.R", ".both.R")

test_that("the scan functions leave hidden files out unless include_hidden is TRUE", {
  scan_dir <- make_hidden_dir()
  for (scan_function in list(put, put_auto, put_merge)) {
    expect_identical(scan_function(scan_dir)$file_name, "plain.R")
    expect_setequal(scan_function(scan_dir, include_hidden = TRUE)$file_name, all_names)
  }

  # put_generate() reports files without annotations of their own
  expect_length(put_generate(scan_dir, output = "raw"), 1)
  expect_length(put_generate(scan_dir, output = "raw", include_hidden = TRUE), 4)
})

test_that("include_hidden works with recursive and exclude", {
  scan_dir <- make_hidden_dir()
  expect_setequal(put(scan_dir, recursive = FALSE, include_hidden = TRUE)$id, c("plain", "dotfile"))
  expect_setequal(put(scan_dir, exclude = "/\\.config/", include_hidden = TRUE)$id,
                  c("plain", "dotfile"))

  # "." and ".." are never listed, even when the pattern matches every name
  listed <- putior:::list_scan_files(scan_dir, recursive = FALSE, include_hidden = TRUE)
  expect_setequal(basename(listed), c("plain.R", ".dotfile.R", ".config"))
})

test_that("a hidden file or folder given as the path is scanned either way", {
  scan_dir <- make_hidden_dir()
  expect_identical(put(file.path(scan_dir, ".dotfile.R"))$id, "dotfile")
  expect_identical(put(file.path(scan_dir, ".config"))$id, "inner")
})

test_that("include_hidden is the last argument, so calls by position keep working", {
  for (scan_function in list(put, put_auto, put_generate, put_merge)) {
    expect_identical(utils::tail(names(formals(scan_function)), 2), c("log_level", "include_hidden"))
    expect_false(formals(scan_function)$include_hidden)
  }
})

test_that("the MCP scan tools pass include_hidden on", {
  skip_if_not_installed("ellmer")
  skip_if_not_installed("jsonlite")
  scan_dir <- make_hidden_dir()
  tools <- putior_mcp_tools(include = c("put", "put_auto", "put_merge", "put_generate", "put_diagram"))
  for (tool in tools) {
    expect_no_match(paste(unlist(tool(path = scan_dir)), collapse = "\n"), "dotfile", fixed = TRUE)
    expect_match(paste(unlist(tool(path = scan_dir, include_hidden = TRUE)), collapse = "\n"),
                 "dotfile", fixed = TRUE)
  }
})

test_that("put_merge() and put_diagram's auto and merge sources find hidden files by their code", {
  scan_dir <- make_hidden_dir()
  # No annotation, so only the auto-detection can find it
  writeLines('x <- read.csv("only.csv")', file.path(scan_dir, ".config", "unannotated.R"))
  expect_false("unannotated.R" %in% put_merge(scan_dir)$file_name)
  merged <- put_merge(scan_dir, include_hidden = TRUE)
  expect_setequal(merged$file_name, c(all_names, "unannotated.R"))
  # The manual annotations of hidden files are read as well
  expect_true(all(c("plain", "dotfile", "inner", "both") %in% merged$id))

  skip_if_not_installed("ellmer")
  put_diagram_tool <- putior_mcp_tools(include = "put_diagram")[[1]]
  for (source in c("auto", "merge")) {
    diagram_text <- function(...) {
      paste(unlist(put_diagram_tool(path = scan_dir, source = source, ...)), collapse = "\n")
    }
    expect_no_match(diagram_text(), "unannotated", fixed = TRUE)
    expect_match(diagram_text(include_hidden = TRUE), "unannotated", fixed = TRUE)
  }
})

test_that("the link check covers hidden links whenever the scan does", {
  skip_on_cran()
  outside <- tempfile("putior_hidden_outside_")
  dir.create(outside)
  on.exit(unlink(outside, recursive = TRUE), add = TRUE)
  writeLines('# put id:"secret", label:"S"', file.path(outside, "secret.R"))
  scan_dir <- make_hidden_dir()
  linked <- if (.Platform$OS.type == "windows") {
    Sys.junction(outside, file.path(scan_dir, ".link"))
  } else {
    file.symlink(outside, file.path(scan_dir, ".link"))
  }
  skip_if_not(isTRUE(linked), "cannot make links")
  # A link to a file; Windows needs a privilege to make one
  if (.Platform$OS.type != "windows") {
    file.symlink(file.path(outside, "secret.R"), file.path(scan_dir, ".filelink.R"))
  }
  .mcp_state$root <- normalizePath(scan_dir, winslash = "/")
  on.exit(.mcp_state$root <- NULL, add = TRUE)

  # The scan itself would follow the link
  expect_true("secret" %in% put(scan_dir, validate = FALSE, include_hidden = TRUE)$id)

  expect_warning(scan <- mcp_confine_scan(".", TRUE, NULL, include_hidden = TRUE), "file(s)? reached")
  ids <- put(scan$path, exclude = scan$exclude, include_hidden = TRUE)$id
  expect_setequal(ids, c("plain", "dotfile", "inner", "both"))

  # Without hidden files there is nothing to leave out
  expect_no_warning(scan <- mcp_confine_scan(".", TRUE, NULL))
  expect_null(scan$exclude)

  # Each tool hands include_hidden to the link check
  skip_if_not_installed("ellmer")
  skip_if_not_installed("jsonlite")
  tools <- putior_mcp_tools(include = c("put", "put_auto", "put_merge", "put_generate"))
  calls <- lapply(tools, function(tool) function() tool(path = ".", include_hidden = TRUE))
  put_diagram_tool <- putior_mcp_tools(include = "put_diagram")[[1]]
  for (source in c("annotations", "auto", "merge")) {
    calls[[source]] <- local({
      diagram_source <- source
      function() put_diagram_tool(path = ".", include_hidden = TRUE, source = diagram_source)
    })
  }
  for (call_name in names(calls)) {
    reply <- calls[[call_name]]()
    texts <- if (is.list(reply)) vapply(reply, function(item) item@text, character(1)) else reply
    # The first item is the result; the second, the warnings, names the link
    expect_match(texts[1], "dotfile", fixed = TRUE, info = call_name)
    expect_no_match(texts[1], "secret", fixed = TRUE, info = call_name)
  }
})
