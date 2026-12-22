# put()'s warnings name a file by its path below the scanned folder, so that
# files with the same name in different folders can be told apart (E16)

# Every warning that `code` raises, in order
collect_scan_warnings <- function(code) {
  warning_messages <- character()
  withCallingHandlers(
    code,
    warning = function(warning_condition) {
      warning_messages <<- c(warning_messages, conditionMessage(warning_condition))
      invokeRestart("muffleWarning")
    }
  )
  warning_messages
}

# A new, empty folder for one test, with the sub-folders given
make_paths_dir <- function(dir_name, sub_folders = character()) {
  scan_dir <- file.path(tempdir(), dir_name)
  unlink(scan_dir, recursive = TRUE)
  dir.create(scan_dir)
  for (sub_folder in sub_folders) {
    dir.create(file.path(scan_dir, sub_folder), recursive = TRUE)
  }
  scan_dir
}

banana_line <- function(id) paste0('# put id:"', id, '", label:"Step", node_type:"banana"')

test_that("validation warnings name a file by its path below the scanned folder", {
  scan_dir <- make_paths_dir("putior_paths_validation", c("R", "tests"))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(banana_line("top"), file.path(scan_dir, "utils.R"))
  writeLines(c("x <- 1", banana_line("in_r")), file.path(scan_dir, "R", "utils.R"))
  writeLines(c("", "", banana_line("in_tests")), file.path(scan_dir, "tests", "utils.R"))

  scan_warnings <- collect_scan_warnings(put(scan_dir))
  headings <- sub("\n.*", "", scan_warnings)
  expect_setequal(headings, c(
    "Validation issues in utils.R line 1:",
    "Validation issues in R/utils.R line 2:",
    "Validation issues in tests/utils.R line 3:"
  ))
  expect_false(any(grepl("putior_paths_validation", scan_warnings, fixed = TRUE)))
})

test_that("invalid-syntax warnings name a file by its path below the scanned folder", {
  scan_dir <- make_paths_dir("putior_paths_syntax", "deep/er")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(c('# put id:"ok", label:"OK"', "# put id:oops"),
             file.path(scan_dir, "deep", "er", "step.R"))

  scan_warnings <- collect_scan_warnings(put(scan_dir))
  expect_length(scan_warnings, 1)
  expect_match(scan_warnings, "^Invalid PUT annotation syntax in deep/er/step\\.R line 2:\n")
})

test_that("a single scanned file and a file in the scanned folder keep their base name", {
  scan_dir <- make_paths_dir("putior_paths_single", "sub")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(banana_line("a"), file.path(scan_dir, "sub", "step.R"))

  expect_match(
    collect_scan_warnings(put(file.path(scan_dir, "sub", "step.R"))),
    "^Validation issues in step\\.R line 1:\n"
  )
  # Scanning the sub-folder itself names the file from there
  expect_match(
    collect_scan_warnings(put(file.path(scan_dir, "sub"))),
    "^Validation issues in step\\.R line 1:\n"
  )
  # A trailing separator on the folder changes nothing
  expect_match(
    collect_scan_warnings(put(paste0(scan_dir, "/"))),
    "^Validation issues in sub/step\\.R line 1:\n"
  )
})

test_that("process_single_file() names a file by the label it is given", {
  scan_dir <- make_paths_dir("putior_paths_label")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  file_path <- file.path(scan_dir, "step.R")
  writeLines(banana_line("a"), file_path)

  expect_match(
    collect_scan_warnings(process_single_file(file_path, FALSE, TRUE, file_label = "sub/step.R")),
    "^Validation issues in sub/step\\.R line 1:\n"
  )
  # Without a label, by its base name, as before
  expect_match(
    collect_scan_warnings(process_single_file(file_path, FALSE, TRUE)),
    "^Validation issues in step\\.R line 1:\n"
  )

  # A folder with a file's name cannot be read
  dir.create(file.path(scan_dir, "folder.R"))
  read_error <- suppressWarnings(
    process_single_file(file.path(scan_dir, "folder.R"), FALSE, TRUE, file_label = "sub/folder.R")
  )
  skip_if_not(is.character(read_error), "reading a folder as a file gave no error")
  expect_match(read_error, "^Error processing sub/folder\\.R :")
})

test_that("put() gives each file its own label, also after a file without annotations", {
  scan_dir <- make_paths_dir("putior_paths_order", c("a", "b", "c"))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(banana_line("first"), file.path(scan_dir, "a", "step.R"))
  writeLines("x <- 1", file.path(scan_dir, "b", "step.R"))
  writeLines(banana_line("third"), file.path(scan_dir, "c", "step.R"))

  scan_warnings <- collect_scan_warnings(put(scan_dir))
  expect_identical(sub("\n.*", "", scan_warnings), c(
    "Validation issues in a/step.R line 1:",
    "Validation issues in c/step.R line 1:"
  ))
})

test_that("relative_scan_paths() gives the base name when a path is not valid UTF-8", {
  skip_if_not(l10n_info()[["UTF-8"]], "the session's encoding is not UTF-8")
  shown <- relative_scan_paths(c("/x/root/d\xe4r/step.R", "/x/root/sub/ok.R"), "/x/root", windows = FALSE)
  expect_identical(shown, c("step.R", "sub/ok.R"))
  # A scanned folder whose own name is not valid UTF-8
  expect_identical(relative_scan_paths("/x/r\xf6\xf6t/sub/a.R", "/x/r\xf6\xf6t", windows = FALSE), "a.R")
  expect_identical(relative_scan_paths("/x/d\xe4r/a.R", windows = TRUE), "a.R")
  # Bytes above U+10FFFF: the C library may count them as a character,
  # but they are not valid UTF-8 and break the ACP reply
  shown <- relative_scan_paths("/x/root/d\xf4\x90\x80\x80r/step.R", "/x/root", windows = FALSE)
  expect_identical(shown, "step.R")
  expect_identical(relative_scan_paths("/x/d\xf4\x90\x80\x80r/sub/a.R", "/x/d\xf4\x90\x80\x80r",
                                       windows = FALSE), "a.R")
})

test_that("put() scans on when a folder's name is not valid UTF-8", {
  skip_on_os("windows") # file names are UTF-16 there
  scan_dir <- make_paths_dir("putior_paths_bytes")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  # Not file.path(): in R 4.1 it stops on such a name
  odd_dir <- paste0(scan_dir, "/d\xe4r")
  skip_if_not(suppressWarnings(dir.create(odd_dir)), "the file system refused the name")
  writeLines(banana_line("a"), file.path(odd_dir, "step.R"))
  writeLines(banana_line("b"), file.path(scan_dir, "ok.R"))

  scan_warnings <- collect_scan_warnings(workflow <- put(scan_dir))
  expect_true("b" %in% workflow$id)
  expect_true(any(startsWith(scan_warnings, "Validation issues in ok.R line 1:\n")))
})

test_that("labels follow the files that are left after exclude", {
  scan_dir <- make_paths_dir("putior_paths_exclude", c("R", "aaa", "tests"))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  # The excluded file sorts first, so labels worked out before exclude
  # would be one place off
  writeLines(banana_line("skipped"), file.path(scan_dir, "aaa", "skip.R"))
  writeLines(banana_line("in_r"), file.path(scan_dir, "R", "utils.R"))
  writeLines(c("", banana_line("in_tests")), file.path(scan_dir, "tests", "utils.R"))

  scan_warnings <- collect_scan_warnings(put(scan_dir, exclude = "/aaa/"))
  expect_identical(sub("\n.*", "", scan_warnings), c(
    "Validation issues in R/utils.R line 1:",
    "Validation issues in tests/utils.R line 2:"
  ))
})

# put_auto() and put_generate() name files the same way

# Every message (message()) that `code` raises, in order
collect_scan_messages <- function(code) {
  messages <- character()
  withCallingHandlers(
    code,
    message = function(message_condition) {
      messages <<- c(messages, conditionMessage(message_condition))
      invokeRestart("muffleMessage")
    }
  )
  messages
}

test_that("detect_workflow_elements() names a file by the label it is given", {
  missing_file <- file.path(tempdir(), "putior_paths_missing", "gone.R")
  read_warnings <- collect_scan_warnings(
    detect_workflow_elements(missing_file, file_label = "sub/gone.R")
  )
  expect_true(any(startsWith(read_warnings, "Error processing sub/gone.R: ")))
  # Without a label, by its base name, as before
  read_warnings <- collect_scan_warnings(detect_workflow_elements(missing_file))
  expect_true(any(startsWith(read_warnings, "Error processing gone.R: ")))
})

test_that("insert_annotation_into_file() names a file by the label it is given", {
  missing_file <- file.path(tempdir(), "putior_paths_missing", "gone.R")
  insert_warnings <- collect_scan_warnings(
    insert_annotation_into_file(missing_file, '# put id:"a"', file_label = "sub/gone.R")
  )
  expect_true(any(startsWith(insert_warnings, "Failed to insert annotation into sub/gone.R: ")))
  insert_warnings <- collect_scan_warnings(insert_annotation_into_file(missing_file, '# put id:"a"'))
  expect_true(any(startsWith(insert_warnings, "Failed to insert annotation into gone.R: ")))
})

test_that("put_auto(), put_generate() and put_merge() name a file they cannot read by its path below the folder", {
  scan_dir <- make_paths_dir("putior_paths_auto", "sub")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines('y <- read.csv("other.csv")', file.path(scan_dir, "ok.R"))
  writeLines('x <- read.csv("data.csv")', file.path(scan_dir, "sub", "broken.R"))
  # Reading sub/broken.R fails, in every function that scans it
  real_resolve <- resolve_language_from_file
  local_mocked_bindings(resolve_language_from_file = function(file_path) {
    if (basename(file_path) == "broken.R") stop("cannot read it", call. = FALSE)
    real_resolve(file_path)
  })

  expect_identical(collect_scan_warnings(put_auto(scan_dir)),
                   "Error processing sub/broken.R: cannot read it")
  expect_identical(collect_scan_warnings(put_generate(scan_dir, output = "raw")),
                   "Error processing sub/broken.R: cannot read it")
  # put_merge() scans with put() and put_auto(): both name the file the same way
  merge_warnings <- collect_scan_warnings(put_merge(scan_dir))
  expect_true("Error processing sub/broken.R: cannot read it" %in% merge_warnings)
  expect_true("Errors processing files:\nError processing sub/broken.R : cannot read it" %in% merge_warnings)
  expect_false(any(grepl("(^|\n)Error processing broken\\.R", merge_warnings)))
})

test_that("put_generate(insert = TRUE) names the files it changes by their path below the folder", {
  scan_dir <- make_paths_dir("putior_paths_insert", "sub")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(c('# put id:"done", label:"Done"', 'y <- read.csv("other.csv")'),
             file.path(scan_dir, "sub", "done.R"))
  writeLines('x <- read.csv("data.csv")', file.path(scan_dir, "sub", "new.R"))
  # A file that cannot be read sorts first and gives no annotation, so a
  # label taken by the count of annotated files would be one place off
  writeLines('z <- read.csv("lost.csv")', file.path(scan_dir, "sub", "aaa_broken.R"))
  real_resolve <- resolve_language_from_file
  local_mocked_bindings(resolve_language_from_file = function(file_path) {
    if (basename(file_path) == "aaa_broken.R") stop("cannot read it", call. = FALSE)
    real_resolve(file_path)
  })

  insert_warnings <- collect_scan_warnings(
    insert_messages <- collect_scan_messages(put_generate(scan_dir, output = "raw", insert = TRUE))
  )
  expect_identical(insert_warnings, "Error processing sub/aaa_broken.R: cannot read it")
  expect_identical(insert_messages, c(
    "Skipping sub/done.R - already has PUT annotation\n",
    "Inserted annotation into: sub/new.R\n"
  ))
  # The header written into the file names it too, also after the file that
  # gave no annotation
  expect_true("# Suggested annotations for: sub/new.R" %in% readLines(file.path(scan_dir, "sub", "new.R")))
  # A single file keeps its base name
  writeLines('z <- read.csv("more.csv")', file.path(scan_dir, "sub", "single.R"))
  expect_identical(
    collect_scan_messages(put_generate(file.path(scan_dir, "sub", "single.R"), output = "raw", insert = TRUE)),
    "Inserted annotation into: single.R\n"
  )
})

test_that("the log names a file by its path below the folder too", {
  skip_if_not_installed("logger", minimum_version = "0.3.0")
  set_putior_log_level("WARN")
  on.exit(set_putior_log_level("WARN"), add = TRUE)
  scan_dir <- make_paths_dir("putior_paths_log", "sub")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(c('# put id:"load", label:"Load", \\', '#   output:"data.csv"', 'x <- read.csv("in.csv")'),
             file.path(scan_dir, "sub", "load.R"))

  logged <- utils::capture.output(invisible(put(scan_dir, log_level = "DEBUG")), type = "message")
  for (log_text in c("Files: sub/load.R", "Processing file: sub/load.R", "Read 3 lines from sub/load.R",
                     "Found 1 PUT annotation(s) in sub/load.R",
                     "Multiline annotation detected at line 1 in sub/load.R")) {
    expect_true(any(grepl(log_text, logged, fixed = TRUE)), label = log_text)
  }
  logged <- utils::capture.output(invisible(put_auto(scan_dir, log_level = "DEBUG")), type = "message")
  for (log_text in c("Auto-detecting workflow elements in: sub/load.R",
                     "Detected language 'r' for sub/load.R")) {
    expect_true(any(grepl(log_text, logged, fixed = TRUE)), label = log_text)
  }
})

test_that("put_auto() gives each file that cannot be read its own label", {
  scan_dir <- make_paths_dir("putior_paths_auto_two", c("a", "b"))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines('x <- read.csv("one.csv")', file.path(scan_dir, "a", "broken.R"))
  writeLines('x <- read.csv("two.csv")', file.path(scan_dir, "b", "broken.R"))
  real_resolve <- resolve_language_from_file
  local_mocked_bindings(resolve_language_from_file = function(file_path) {
    if (basename(file_path) == "broken.R") stop("cannot read it", call. = FALSE)
    real_resolve(file_path)
  })
  # Neither gives a result, so a label taken by the count of results would
  # name a/broken.R twice
  expect_identical(collect_scan_warnings(put_auto(scan_dir)), c(
    "Error processing a/broken.R: cannot read it",
    "Error processing b/broken.R: cannot read it"
  ))
})

test_that("generate_annotation_for_file() names a file by the label it is given", {
  scan_dir <- make_paths_dir("putior_paths_generate_label")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  source_file <- file.path(scan_dir, "load.R")
  writeLines('d <- read.csv("data.csv")', source_file)
  elements <- detect_workflow_elements(source_file)

  expect_match(generate_annotation_for_file(source_file, "multiline", elements = elements,
                                            file_label = "sub/load.R"),
               "^# Suggested annotations for: sub/load\\.R\n")
  # Without a label, by its base name, as before
  expect_match(generate_annotation_for_file(source_file, "multiline", elements = elements),
               "^# Suggested annotations for: load\\.R\n")
  # A value with both kinds of quote is left out, with a warning that names the file
  elements$label <- 'Don\'t say "hi"'
  expect_warning(
    generate_annotation_for_file(source_file, "single", elements = elements, file_label = "sub/load.R"),
    "^The suggested annotation for sub/load\\.R leaves out its label"
  )
})

test_that("put_generate() heads each suggested annotation with the file's path below the folder", {
  scan_dir <- make_paths_dir("putior_paths_generate", c("R", "tests"))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines('d <- read.csv("data.csv")', file.path(scan_dir, "R", "utils.R"))
  writeLines('e <- read.csv("more.csv")', file.path(scan_dir, "tests", "utils.R"))

  annotations <- put_generate(scan_dir, output = "raw")
  expect_identical(sub("\n.*", "", annotations), c(
    "# Suggested annotations for: R/utils.R",
    "# Suggested annotations for: tests/utils.R"
  ))
  # The output defaults to the file's base name and is left out as before:
  # the label does not take part in that comparison
  expect_false(any(grepl('output:"utils.R"', annotations, fixed = TRUE)))
  # A single file keeps its base name
  expect_match(put_generate(file.path(scan_dir, "R", "utils.R"), output = "raw"),
               "^# Suggested annotations for: utils\\.R\n")
})
