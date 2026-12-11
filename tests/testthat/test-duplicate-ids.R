# put()'s warning about repeated ids says where they are (E12)

# Every warning that `code` raises, in order
collect_put_warnings <- function(code) {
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

# A new, empty folder for one test; the test removes it when it ends
make_scan_dir <- function(dir_name) {
  scan_dir <- file.path(tempdir(), dir_name)
  unlink(scan_dir, recursive = TRUE)
  dir.create(scan_dir)
  scan_dir
}

annotation_line <- function(id) paste0('# put id:"', id, '", label:"Step"')

duplicate_id_advice <- c(
  "Each node must have a unique ID within the workflow.",
  "Solutions:",
  "- Use unique 'id' values in your PUT annotations",
  "- Omit 'id' to have one generated automatically"
)

test_that("put() names the file and line of each repeated id", {
  scan_dir <- make_scan_dir("putior_duplicate_one_file")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(
    c(annotation_line("b"), annotation_line("a"), annotation_line("a"), annotation_line("b"),
      annotation_line("only_once")),
    "one.R", scan_dir
  )

  # The ids come in the order in which each is seen a second time
  expect_identical(
    collect_put_warnings(put(scan_dir)),
    paste(c(
      "Duplicate node IDs found: a, b",
      "  a: one.R line 2, one.R line 3",
      "  b: one.R line 1, one.R line 4",
      duplicate_id_advice
    ), collapse = "\n")
  )
})

test_that("put() names an id once however often it repeats, with all its places", {
  scan_dir <- make_scan_dir("putior_duplicate_many_uses")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(rep(annotation_line("a"), 3), "one.R", scan_dir)

  expect_identical(
    collect_put_warnings(put(scan_dir)),
    paste(c(
      "Duplicate node IDs found: a",
      "  a: one.R line 1, one.R line 2, one.R line 3",
      duplicate_id_advice
    ), collapse = "\n")
  )

  # Of six places the first five are listed
  create_test_file(rep(annotation_line("a"), 6), "one.R", scan_dir)
  expect_identical(
    collect_put_warnings(put(scan_dir)),
    paste(c(
      "Duplicate node IDs found: a",
      paste0("  a: ", paste("one.R line", 1:5, collapse = ", "), ", and 1 more place"),
      duplicate_id_advice
    ), collapse = "\n")
  )
})

test_that("put() names both files of an id that two files use", {
  scan_dir <- make_scan_dir("putior_duplicate_two_files")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(c("x <- 1", annotation_line("a")), "one.R", scan_dir)
  create_test_file(c(rep("y <- 2", 9), annotation_line("a"), annotation_line("z")), "two.R", scan_dir)

  expect_identical(
    collect_put_warnings(put(scan_dir)),
    paste(c(
      "Duplicate node IDs found: a",
      "  a: one.R line 2, two.R line 10",
      duplicate_id_advice
    ), collapse = "\n")
  )
})

test_that("put() names files in sub-folders by their path below the scanned folder", {
  scan_dir <- make_scan_dir("putior_duplicate_folders")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  dir.create(file.path(scan_dir, "first"))
  dir.create(file.path(scan_dir, "second", "deep"), recursive = TRUE)
  create_test_file(annotation_line("a"), "step.R", file.path(scan_dir, "first"))
  create_test_file(annotation_line("a"), "step.R", file.path(scan_dir, "second", "deep"))
  create_test_file(c(annotation_line("top"), "", annotation_line("top")), "top.R", scan_dir)

  expected_recursive <- paste(c(
    "Duplicate node IDs found: a, top",
    "  a: first/step.R line 1, second/deep/step.R line 1",
    "  top: top.R line 1, top.R line 3",
    duplicate_id_advice
  ), collapse = "\n")
  expect_identical(collect_put_warnings(put(scan_dir)), expected_recursive)

  # The same names however the folder is written
  expect_identical(collect_put_warnings(put(paste0(scan_dir, "/"))), expected_recursive)
  expect_identical(collect_put_warnings(put(paste0(scan_dir, "//"))), expected_recursive)

  # Without the sub-folders only the files in the folder itself are read
  expect_identical(
    collect_put_warnings(put(scan_dir, recursive = FALSE)),
    paste(c(
      "Duplicate node IDs found: top",
      "  top: top.R line 1, top.R line 3",
      duplicate_id_advice
    ), collapse = "\n")
  )

  # Paths relative to the working directory
  old_wd <- setwd(scan_dir)
  on.exit(setwd(old_wd), add = TRUE, after = FALSE)
  expect_identical(collect_put_warnings(put(".")), expected_recursive)
  expect_identical(collect_put_warnings(put("./")), expected_recursive)
  setwd(dirname(scan_dir))
  expect_identical(
    collect_put_warnings(put(file.path(".", basename(scan_dir)))), expected_recursive
  )
})

test_that("put() names a single scanned file by its base name", {
  scan_dir <- make_scan_dir("putior_duplicate_single_file")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  dir.create(file.path(scan_dir, "sub"))
  file_path <- create_test_file(
    c(annotation_line("a"), annotation_line("a")), "single.R", file.path(scan_dir, "sub")
  )

  expect_identical(
    collect_put_warnings(put(file_path)),
    paste(c(
      "Duplicate node IDs found: a",
      "  a: single.R line 1, single.R line 2",
      duplicate_id_advice
    ), collapse = "\n")
  )
})

test_that("put() gives the line an annotation starts on, also in a block comment", {
  scan_dir <- make_scan_dir("putior_duplicate_kinds")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(
    c(
      "/**",
      ' * put id:"a", label:"In a block comment"',
      " */",
      "const x = 1;",
      '// put id:"a", \\',
      '//   label:"Over two lines"'
    ),
    "one.js", scan_dir
  )

  expect_identical(
    collect_put_warnings(put(scan_dir)),
    paste(c(
      "Duplicate node IDs found: a",
      "  a: one.js line 2, one.js line 5",
      duplicate_id_advice
    ), collapse = "\n")
  )
})

test_that("put() locates repeated ids with and without include_line_numbers", {
  scan_dir <- make_scan_dir("putior_duplicate_line_numbers")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(c(annotation_line("a"), annotation_line("a")), "one.R", scan_dir)

  without_numbers <- collect_put_warnings(put(scan_dir))
  with_numbers <- collect_put_warnings(put(scan_dir, include_line_numbers = TRUE))
  expect_length(without_numbers, 1)
  expect_match(without_numbers, "\n  a: one.R line 1, one.R line 2\n", fixed = TRUE)
  expect_identical(with_numbers, without_numbers)

  # The hint that sent the user to scan again is gone
  expect_no_match(without_numbers, "include_line_numbers", fixed = TRUE)
})

test_that("put() returns the same data frame whether or not it locates repeated ids", {
  scan_dir <- make_scan_dir("putior_duplicate_same_result")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(
    c(annotation_line("a"), annotation_line("a"), '# put id:"b", line_number:"7"'),
    "one.R", scan_dir
  )

  validated <- suppressWarnings(put(scan_dir))
  expect_identical(validated, put(scan_dir, validate = FALSE))
  # The line each annotation starts on is no column and no attribute; a
  # property of the user's that is called line_number stays theirs
  expect_identical(
    names(validated),
    c("file_name", "file_path", "file_type", "id", "label", "line_number", "output")
  )
  expect_identical(validated$line_number, c(NA, NA, "7"))
  expect_identical(names(attributes(validated)), c("names", "row.names", "class"))
  expect_true(all(vapply(validated, function(column) is.null(attributes(column)), logical(1))))

  with_numbers <- suppressWarnings(put(scan_dir, include_line_numbers = TRUE))
  expect_identical(with_numbers, put(scan_dir, include_line_numbers = TRUE, validate = FALSE))
})

test_that("put() gives no warning about ids that do not repeat, or without validation", {
  scan_dir <- make_scan_dir("putior_duplicate_none")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(c(annotation_line("a"), annotation_line("b")), "one.R", scan_dir)
  expect_identical(collect_put_warnings(put(scan_dir)), character())

  create_test_file(c(annotation_line("a"), annotation_line("c")), "two.R", scan_dir)
  expect_length(collect_put_warnings(put(scan_dir)), 1)
  expect_identical(collect_put_warnings(put(scan_dir, validate = FALSE)), character())
})

test_that("put() compares ids exactly and prints them as written", {
  scan_dir <- make_scan_dir("putior_duplicate_exact")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  create_test_file(
    c(annotation_line("x,y"), annotation_line("x,y"), annotation_line("A"), annotation_line("a"),
      annotation_line("a "), annotation_line("node-1"), annotation_line("node_1")),
    "one.R", scan_dir
  )

  expect_identical(
    collect_put_warnings(put(scan_dir)),
    paste(c(
      "Duplicate node IDs found: x,y",
      "  x,y: one.R line 1, one.R line 2",
      duplicate_id_advice
    ), collapse = "\n")
  )
})

test_that("put() leaves empty ids out of the warning about repeated ids", {
  scan_dir <- make_scan_dir("putior_duplicate_empty")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  empty_id_warning <- function(line) {
    paste0(
      "Validation issues in one.R line ", line, ":\n",
      "Empty 'id' property - either omit id for auto-generation or provide a valid value"
    )
  }
  create_test_file(
    c('# put id:"", label:"One"', '# put id:"", label:"Two"'),
    "one.R", scan_dir
  )

  # Each empty id has its own warning already
  expect_identical(collect_put_warnings(put(scan_dir)), c(empty_id_warning(1), empty_id_warning(2)))

  create_test_file(
    c('# put id:"", label:"One"', '# put id:"", label:"Two"', annotation_line("a"), annotation_line("a")),
    "one.R", scan_dir
  )
  expect_identical(
    collect_put_warnings(put(scan_dir)),
    c(
      empty_id_warning(1), empty_id_warning(2),
      paste(c(
        "Duplicate node IDs found: a",
        "  a: one.R line 3, one.R line 4",
        duplicate_id_advice
      ), collapse = "\n")
    )
  )
})

test_that("a file that cannot be read does not shift the places of the files after it", {
  scan_dir <- make_scan_dir("putior_duplicate_ids_unreadable")
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(c("x <- 1", annotation_line("a")), file.path(scan_dir, "a.R"))
  # A folder with a file's name: put() lists it when it does not scan
  # sub-folders, and reading it fails
  dir.create(file.path(scan_dir, "b.R"))
  writeLines(c(annotation_line("z"), "y <- 2", "", annotation_line("a")), file.path(scan_dir, "c.R"))

  # R's own warnings about the folder differ between platforms
  put_warnings <- collect_put_warnings(put(scan_dir, recursive = FALSE))
  skip_if_not(any(startsWith(put_warnings, "Errors processing files:\nError processing b.R")),
              "reading a folder as a file gave no error")
  duplicate_warning <- put_warnings[startsWith(put_warnings, "Duplicate node IDs found")]
  expect_identical(duplicate_warning, paste(c(
    "Duplicate node IDs found: a",
    "  a: a.R line 2, c.R line 4",
    duplicate_id_advice
  ), collapse = "\n"))
})

# relative_scan_paths() --------------------------------------------------------

test_that("relative_scan_paths() gives the path below the scanned folder", {
  # As list.files(full.names = TRUE) writes its results: the folder as given,
  # a separator unless the folder ends in one, then the path below it
  for (windows in c(FALSE, TRUE)) {
    expect_identical(
      relative_scan_paths(c("proj/top.R", "proj/sub/step.R", "proj/sub/deep/x.py"), "proj", windows),
      c("top.R", "sub/step.R", "sub/deep/x.py")
    )
    expect_identical(relative_scan_paths("proj/sub/step.R", "proj/", windows), "sub/step.R")
    expect_identical(relative_scan_paths("proj//sub/step.R", "proj//", windows), "sub/step.R")
    expect_identical(relative_scan_paths("./proj/sub/step.R", "./proj", windows), "sub/step.R")
    expect_identical(relative_scan_paths("../proj/sub/step.R", "../proj", windows), "sub/step.R")
    expect_identical(relative_scan_paths(c("./top.R", "./sub/step.R"), ".", windows), c("top.R", "sub/step.R"))
    expect_identical(relative_scan_paths("./sub/step.R", "./", windows), "sub/step.R")
    expect_identical(relative_scan_paths("/srv/proj/sub/step.R", "/srv/proj", windows), "sub/step.R")
    expect_identical(relative_scan_paths("/top.R", "/", windows), "top.R")
    expect_identical(relative_scan_paths("C:/proj/sub/step.R", "C:/proj", windows), "sub/step.R")
    expect_identical(relative_scan_paths("C:/top.R", "C:/", windows), "top.R")
    expect_identical(relative_scan_paths(character(), "proj", windows), character())
  }
})

test_that("relative_scan_paths() expands a leading tilde as list.files() does", {
  home_dir <- path.expand("~")
  skip_if(identical(home_dir, "~"), "no home folder to expand")
  below_home <- paste0(home_dir, "/proj/sub/step.R")
  for (windows in c(FALSE, TRUE)) {
    expect_identical(relative_scan_paths(below_home, "~/proj", windows), "sub/step.R")
    expect_identical(relative_scan_paths(below_home, "~", windows), "proj/sub/step.R")
  }
})

test_that("relative_scan_paths() reads backslashes as separators on Windows only", {
  expect_identical(relative_scan_paths("proj\\sub/step.R", "proj\\", windows = TRUE), "sub/step.R")
  expect_identical(
    relative_scan_paths("C:\\Users\\me\\proj/sub\\deep/step.R", "C:\\Users\\me\\proj", windows = TRUE),
    "sub/deep/step.R"
  )
  # Elsewhere a backslash is a character of the name
  expect_identical(relative_scan_paths("proj/odd\\name.R", "proj", windows = FALSE), "odd\\name.R")
  expect_identical(relative_scan_paths("proj\\/step.R", "proj\\", windows = FALSE), "step.R")
  expect_identical(relative_scan_paths("some/odd\\name.R", NULL, windows = FALSE), "odd\\name.R")

  # By default as the platform does: a single file given with backslashes is
  # named by its base name on Windows
  on_windows <- .Platform$OS.type == "windows"
  expect_identical(
    relative_scan_paths("C:\\Users\\me\\single.R"),
    if (on_windows) "single.R" else "C:\\Users\\me\\single.R"
  )
  expect_identical(
    relative_scan_paths("proj\\sub\\step.R", "proj"),
    if (on_windows) "sub/step.R" else "proj\\sub\\step.R"
  )
})

test_that("relative_scan_paths() falls back to the base name", {
  for (windows in c(FALSE, TRUE)) {
    # A single-file scan has no scanned folder
    expect_identical(relative_scan_paths("some/where/single.R", NULL, windows), "single.R")
    # A file that is not below the folder, or only shares its first letters
    expect_identical(relative_scan_paths("other/sub/step.R", "proj", windows), "step.R")
    expect_identical(relative_scan_paths("proj2/sub/step.R", "proj", windows), "step.R")
    # A folder with another name of the same length
    expect_identical(relative_scan_paths("else/sub/step.R", "proj", windows), "step.R")
  }
  expect_identical(relative_scan_paths("some\\where\\single.R", NULL, windows = TRUE), "single.R")
})

# format_duplicate_id_warning() --------------------------------------------------

test_that("format_duplicate_id_warning() lists at most five places of an id", {
  places <- paste("one.R line", 1:12)

  expect_identical(
    format_duplicate_id_warning("a", list(places[1:5])),
    paste(c(
      "Duplicate node IDs found: a",
      "  a: one.R line 1, one.R line 2, one.R line 3, one.R line 4, one.R line 5",
      duplicate_id_advice
    ), collapse = "\n")
  )
  expect_match(
    format_duplicate_id_warning("a", list(places[1:6])),
    "\n  a: one.R line 1, one.R line 2, one.R line 3, one.R line 4, one.R line 5, and 1 more place\n",
    fixed = TRUE
  )
  expect_match(
    format_duplicate_id_warning("a", list(places)),
    "\n  a: one.R line 1, one.R line 2, one.R line 3, one.R line 4, one.R line 5, and 7 more places\n",
    fixed = TRUE
  )
})

test_that("format_duplicate_id_warning() stays within its size and keeps the advice", {
  # A project copied into a sub-folder: every id twice
  ids <- sprintf("process_customer_data_%02d", 1:60)
  places_by_id <- lapply(1:60, function(id_index) {
    sprintf(c("R/pipeline/step_%02d.R line 3", "old/R/pipeline/step_%02d.R line 3"), id_index)
  })
  message_text <- format_duplicate_id_warning(ids, places_by_id)
  message_lines <- strsplit(message_text, "\n", fixed = TRUE)[[1]]
  place_lines <- message_lines[startsWith(message_lines, "  ")]
  shown_count <- length(place_lines)

  expect_lte(nchar(message_text, type = "bytes"), 900)
  expect_gte(shown_count, 3)
  expect_lt(shown_count, 60)
  # The first line names the ids whose places follow, and counts the others
  expect_identical(
    message_lines[1],
    paste0(
      "Duplicate node IDs found: ", paste(ids[seq_len(shown_count)], collapse = ", "),
      ", and ", 60 - shown_count, " more"
    )
  )
  expect_identical(
    place_lines,
    paste0(
      "  ", ids[seq_len(shown_count)], ": ",
      vapply(places_by_id[seq_len(shown_count)], paste, character(1), collapse = ", ")
    )
  )
  expect_identical(utils::tail(message_lines, 4), duplicate_id_advice)
  # One more id would not fit
  one_more <- shown_count + 1L
  expect_gt(
    nchar(message_text, type = "bytes") + nchar(ids[one_more], type = "bytes") + 2L +
      nchar(paste0("  ", ids[one_more], ": ", paste(places_by_id[[one_more]], collapse = ", ")),
            type = "bytes") + 1L,
    900
  )

  # Ten ids with five places each do not fit either (1,255 bytes in full)
  ids <- sprintf("step_%02d", 1:10)
  places_by_id <- rep(list(paste("script.R line", 1:5)), 10)
  message_text <- format_duplicate_id_warning(ids, places_by_id)
  expect_lte(nchar(message_text, type = "bytes"), 900)
  expect_match(message_text, "^Duplicate node IDs found: step_01, .*, and [0-9]+ more\n")
  expect_identical(utils::tail(strsplit(message_text, "\n", fixed = TRUE)[[1]], 4), duplicate_id_advice)
})

test_that("format_duplicate_id_warning() counts bytes, not characters", {
  ids <- sprintf("schritt_%02d", 1:30)
  places_by_id <- lapply(1:30, function(id_index) {
    sprintf(c("pr\u00fcfung/\u00fcbersicht_%02d.R line 1", "\u00e4lter/\u00fcbersicht_%02d.R line 1"), id_index)
  })
  message_text <- format_duplicate_id_warning(ids, places_by_id)

  expect_lte(nchar(message_text, type = "bytes"), 900)
  expect_gt(nchar(message_text, type = "bytes"), nchar(message_text, type = "chars"))
  expect_match(message_text, ", and [0-9]+ more\n")
})

test_that("format_duplicate_id_warning() shows fewer places of a first id that is too long", {
  # Five places of 150 bytes each do not fit, four do
  long_places <- paste0(strrep("d", 139), "/a.R line ", 1:5)
  message_text <- format_duplicate_id_warning(c("a", "b"), list(long_places, c("b.R line 1", "b.R line 2")))
  message_lines <- strsplit(message_text, "\n", fixed = TRUE)[[1]]

  expect_lte(nchar(message_text, type = "bytes"), 900)
  # With four places of the first id, the second id still fits
  expect_identical(message_lines[1], "Duplicate node IDs found: a, b")
  expect_identical(
    message_lines[2],
    paste0("  a: ", paste(long_places[1:4], collapse = ", "), ", and 1 more place")
  )
  expect_identical(message_lines[3], "  b: b.R line 1, b.R line 2")
  expect_identical(utils::tail(message_lines, 4), duplicate_id_advice)

  # A third id that does not fit is counted
  message_text <- format_duplicate_id_warning(
    c("a", "b", "c"),
    list(long_places, c("b.R line 1", "b.R line 2"), paste0(strrep("c", 60), ".R line ", 1:2))
  )
  message_lines <- strsplit(message_text, "\n", fixed = TRUE)[[1]]
  expect_lte(nchar(message_text, type = "bytes"), 900)
  expect_identical(message_lines[1], "Duplicate node IDs found: a, b, and 1 more")
  expect_identical(message_lines[3], "  b: b.R line 1, b.R line 2")
})

test_that("format_duplicate_id_warning() always shows two places of the first id", {
  # Nothing can be left out of this one: it is longer than the size it aims at
  huge_places <- paste0(strrep("d", 600), "/a.R line ", 1:3)
  message_text <- format_duplicate_id_warning("a", list(huge_places))
  message_lines <- strsplit(message_text, "\n", fixed = TRUE)[[1]]

  expect_gt(nchar(message_text, type = "bytes"), 900)
  expect_identical(
    message_lines[2],
    paste0("  a: ", paste(huge_places[1:2], collapse = ", "), ", and 1 more place")
  )
  expect_identical(utils::tail(message_lines, 4), duplicate_id_advice)
})
