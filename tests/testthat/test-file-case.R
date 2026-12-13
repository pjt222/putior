# A scan without `pattern` matches its default file-name pattern ignoring
# case, so APP.PY, query.SQL and makefile are scanned; a pattern the user
# passes, even a copy of the default, is matched as written (E14). Each
# folder holds one spelling only: by default, Windows and macOS file systems
# do not tell app.py and APP.PY apart.

# Every warning that `code` raises, in order, and the value of `code`
collect_case_warnings <- function(code) {
  warning_messages <- character()
  value <- withCallingHandlers(
    code,
    warning = function(warning_condition) {
      warning_messages <<- c(warning_messages, conditionMessage(warning_condition))
      invokeRestart("muffleWarning")
    }
  )
  list(value = value, warnings = warning_messages)
}

# A new folder for one test that holds the files given, by name and lines
make_case_dir <- function(dir_name, files) {
  scan_dir <- file.path(tempdir(), dir_name)
  unlink(scan_dir, recursive = TRUE)
  dir.create(scan_dir)
  for (file_name in names(files)) {
    writeLines(files[[file_name]], file.path(scan_dir, file_name))
  }
  scan_dir
}

python_lines <- c('# put id:"py", label:"Load", output:"out.csv"', 'x = pd.read_csv("data.csv")')

test_that("pattern_ignores_case() is TRUE only for a default that putior built", {
  expect_true(pattern_ignores_case(default_file_pattern(detection_only = FALSE)))
  expect_true(pattern_ignores_case(default_file_pattern(detection_only = TRUE)))
  # The same strings passed by hand are matched as written
  expect_false(pattern_ignores_case(build_file_pattern(detection_only = FALSE)))
  expect_false(pattern_ignores_case(build_file_pattern(detection_only = TRUE)))
  expect_false(pattern_ignores_case("\\.py$"))
  expect_false(pattern_ignores_case(NULL))
  expect_false(pattern_ignores_case(NA_character_))
  # The string itself is the one that build_file_pattern() gives
  expect_identical(as.vector(default_file_pattern(detection_only = FALSE)),
                   build_file_pattern(detection_only = FALSE))
  expect_identical(as.vector(default_file_pattern(detection_only = TRUE)),
                   build_file_pattern(detection_only = TRUE))
})

test_that("a copy of the default pattern passed by hand is matched as written", {
  scan_dir <- make_case_dir("putior_case_copy", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)

  for (scan_function in list(
    function(pattern) put(scan_dir, pattern = pattern),
    function(pattern) put_auto(scan_dir, pattern = pattern),
    function(pattern) put_generate(scan_dir, pattern = pattern, output = "raw"),
    function(pattern) put_merge(scan_dir, pattern = pattern)
  )) {
    expect_match(
      collect_case_warnings(scan_function(build_file_pattern(detection_only = TRUE)))$warnings,
      "^No files matching pattern", all = FALSE
    )
  }
  expect_match(
    collect_case_warnings(put(scan_dir, pattern = build_file_pattern(detection_only = FALSE)))$warnings,
    "^No files matching pattern", all = FALSE
  )
  # put_merge() warns when either of its scans finds nothing, so check its result
  expect_equal(nrow(collect_case_warnings(
    put_merge(scan_dir, pattern = build_file_pattern(detection_only = TRUE))
  )$value), 0)
})

test_that("put() scans upper-case extensions and lower-case makefile and dockerfile by default", {
  scan_dir <- make_case_dir("putior_case_put", list(
    "APP.PY" = python_lines,
    "query.SQL" = '-- put id:"sql", label:"Query"',
    "conf.YAML" = '# put id:"yaml", label:"Config"',
    "makefile" = '# put id:"make", label:"Build"',
    "dockerfile" = '# put id:"docker", label:"Image"',
    "notes.TXT" = '# put id:"txt", label:"Not scanned"'
  ))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)

  workflow <- put(scan_dir)
  expect_setequal(workflow$id, c("py", "sql", "yaml", "make", "docker"))
})

test_that("put() scans conf.yaml by default, but the functions limited to auto-detection do not", {
  # In lower case, so that the scope of each default is tested apart from case
  scan_dir <- make_case_dir("putior_case_yaml", list("conf.yaml" = '# put id:"yaml", label:"Config"'))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)

  expect_identical(put(scan_dir)$id, "yaml")
  # YAML has no auto-detection patterns, so it is outside their default
  expect_match(collect_case_warnings(put_auto(scan_dir))$warnings,
               "^No files matching pattern", all = FALSE)
  expect_match(collect_case_warnings(put_generate(scan_dir, output = "raw"))$warnings,
               "^No files matching pattern", all = FALSE)
  # put_merge() warns when either of its scans finds nothing, so check its result
  expect_equal(nrow(collect_case_warnings(put_merge(scan_dir))$value), 0)
})

test_that("put() matches a pattern the user passes as written", {
  scan_dir <- make_case_dir("putior_case_put_pattern", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)

  scan <- collect_case_warnings(put(scan_dir, pattern = "\\.py$"))
  expect_equal(nrow(scan$value), 0)
  expect_match(scan$warnings, "^No files matching pattern '\\\\\\.py\\$'", all = FALSE)
  # A pattern that names both cases finds it
  expect_identical(put(scan_dir, pattern = "\\.(py|PY)$")$id, "py")
})

test_that("describe_file_pattern() marks only a default that putior built", {
  expect_identical(describe_file_pattern("\\.py$"), "'\\.py$'")
  expect_identical(describe_file_pattern(build_file_pattern(detection_only = FALSE)),
                   paste0("'", build_file_pattern(detection_only = FALSE), "'"))
  expect_identical(describe_file_pattern(default_file_pattern(detection_only = FALSE)),
                   paste0("'", build_file_pattern(detection_only = FALSE), "' (ignoring case)"))
  expect_identical(describe_file_pattern(default_file_pattern(detection_only = TRUE)),
                   paste0("'", build_file_pattern(detection_only = TRUE), "' (ignoring case)"))
})

test_that("a warning that shows the default pattern says that it ignores case", {
  scan_dir <- make_case_dir("putior_case_warning", list("notes.TXT" = "no annotations"))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  single_file <- file.path(scan_dir, "notes.TXT")
  folder_default <- "^No files matching pattern '.+' \\(ignoring case\\) found in: "
  file_default <- "^File does not match pattern '.+' \\(ignoring case\\): "

  scan_functions <- list(
    put = function(target, ...) put(target, ...),
    put_auto = function(target, ...) put_auto(target, ...),
    put_generate = function(target, ...) put_generate(target, output = "raw", ...)
  )
  for (function_name in names(scan_functions)) {
    scan_function <- scan_functions[[function_name]]
    # A folder without a matching file, and a single file that does not match
    expect_match(collect_case_warnings(scan_function(scan_dir))$warnings, folder_default,
                 all = FALSE, label = paste(function_name, "on a folder"))
    expect_match(collect_case_warnings(scan_function(single_file))$warnings, file_default,
                 all = FALSE, label = paste(function_name, "on a file"))
    # A pattern the user passes, even a copy of the default, is quoted alone
    for (passed_pattern in c("\\.py$", build_file_pattern(detection_only = TRUE))) {
      passed_warnings <- c(
        collect_case_warnings(scan_function(scan_dir, pattern = passed_pattern))$warnings,
        collect_case_warnings(scan_function(single_file, pattern = passed_pattern))$warnings
      )
      expect_length(passed_warnings, 2)
      expect_false(any(grepl("ignoring case", passed_warnings, fixed = TRUE)),
                   label = paste(function_name, "with a passed pattern"))
    }
  }
  # put_merge() hands its default on to both of its scans, and each says so
  merge_warnings <- collect_case_warnings(put_merge(scan_dir))$warnings
  expect_equal(sum(grepl(folder_default, merge_warnings)), 2)
})

test_that("exclude patterns are matched as written, case included", {
  scan_dir <- make_case_dir("putior_case_exclude", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)

  # A lower-case exclude leaves APP.PY in the scan; the upper-case one drops it
  expect_identical(put(scan_dir, exclude = "app\\.py$")$id, "py")
  expect_equal(nrow(collect_case_warnings(put(scan_dir, exclude = "APP\\.PY$"))$value), 0)
})

test_that("put() takes a single upper-case file by default, but not against a passed pattern", {
  scan_dir <- make_case_dir("putior_case_single", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  single_file <- file.path(scan_dir, "APP.PY")

  expect_identical(put(single_file)$id, "py")
  scan <- collect_case_warnings(put(single_file, pattern = "\\.py$"))
  expect_equal(nrow(scan$value), 0)
  expect_match(scan$warnings, "^File does not match pattern", all = FALSE)
  # put_auto() and put_generate() do the same
  expect_true(nrow(put_auto(single_file)) > 0)
  expect_match(put_generate(single_file, output = "raw"), "APP.PY", fixed = TRUE)
  expect_match(
    collect_case_warnings(put_auto(single_file, pattern = "\\.py$"))$warnings,
    "^File does not match pattern", all = FALSE
  )
  expect_match(
    collect_case_warnings(put_generate(single_file, pattern = "\\.py$", output = "raw"))$warnings,
    "^File does not match pattern", all = FALSE
  )
})

# The result of `scan_function` on a folder with one file named `file_name`,
# without the file's path, and in lower case: labels and default outputs are
# taken from the file name, so they differ only in case
scan_one_spelling <- function(scan_function, dir_name, file_name, lines) {
  scan_dir <- make_case_dir(dir_name, stats::setNames(list(lines), file_name))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  result <- scan_function(scan_dir)
  if (is.character(result)) {
    return(tolower(result))
  }
  result <- as.data.frame(result)
  result$file_path <- NULL
  for (column_name in names(result)) {
    if (is.character(result[[column_name]])) result[[column_name]] <- tolower(result[[column_name]])
  }
  rownames(result) <- NULL
  result
}

test_that("each spelling gives the same result as the usual one in put(), put_auto(), put_generate() and put_merge()", {
  makefile_lines <- c(
    '# put id:"build", label:"Build", input:"src.c", output:"app.o"',
    "include config.mk",
    "app: src.c"
  )
  scan_functions <- list(
    put = function(scan_dir) put(scan_dir),
    put_auto = function(scan_dir) put_auto(scan_dir),
    put_generate = function(scan_dir) put_generate(scan_dir, output = "raw"),
    put_merge = function(scan_dir) put_merge(scan_dir)
  )
  for (function_name in names(scan_functions)) {
    scan_function <- scan_functions[[function_name]]
    usual_python <- scan_one_spelling(scan_function, "putior_case_py_usual", "app.py", python_lines)
    upper_python <- scan_one_spelling(scan_function, "putior_case_py_upper", "APP.PY", python_lines)
    expect_true(NROW(usual_python) > 0, label = paste(function_name, "finds app.py"))
    expect_identical(upper_python, usual_python, label = paste(function_name, "on APP.PY"))

    usual_make <- scan_one_spelling(scan_function, "putior_case_make_usual", "Makefile", makefile_lines)
    lower_make <- scan_one_spelling(scan_function, "putior_case_make_lower", "makefile", makefile_lines)
    expect_true(NROW(usual_make) > 0, label = paste(function_name, "finds Makefile"))
    expect_identical(lower_make, usual_make, label = paste(function_name, "on makefile"))
  }
})

test_that("put_auto(), put_generate() and put_merge() match a pattern the user passes as written", {
  scan_dir <- make_case_dir("putior_case_auto_pattern", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)

  expect_match(
    collect_case_warnings(put_auto(scan_dir, pattern = "\\.py$"))$warnings,
    "^No files matching pattern", all = FALSE
  )
  expect_match(
    collect_case_warnings(put_generate(scan_dir, pattern = "\\.py$", output = "raw"))$warnings,
    "^No files matching pattern", all = FALSE
  )
  # put_merge() passes its pattern on to put() and put_auto(): both skip the file
  merge_scan <- collect_case_warnings(put_merge(scan_dir, pattern = "\\.py$"))
  expect_equal(nrow(merge_scan$value), 0)
  expect_equal(sum(startsWith(merge_scan$warnings, "No files matching pattern")), 2)
})

test_that("put_merge() hands its default on, so both of its scans find an upper-case file", {
  scan_dir <- make_case_dir("putior_case_merge_both", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)

  # The id comes from put()'s annotation and the input from put_auto()'s
  # detection. With the default "manual_priority" the merged row does not
  # take put_auto()'s input, so only "supplement" shows in the values that
  # put_auto() found the file.
  merged <- put_merge(scan_dir, merge_strategy = "supplement")
  expect_identical(merged$id, "py")
  expect_identical(merged$input, "data.csv")
})

test_that("put_merge() takes a single upper-case file by default, but not against a passed pattern", {
  scan_dir <- make_case_dir("putior_case_merge_single", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  single_file <- file.path(scan_dir, "APP.PY")

  merged <- put_merge(single_file, merge_strategy = "supplement")
  expect_identical(merged$id, "py")
  expect_identical(merged$input, "data.csv")
  # put() and put_auto() each skip the file
  merge_scan <- collect_case_warnings(put_merge(single_file, pattern = "\\.py$"))
  expect_equal(nrow(merge_scan$value), 0)
  expect_equal(sum(startsWith(merge_scan$warnings, "File does not match pattern")), 2)
})

test_that("the MCP tools scan an upper-case file with their default pattern", {
  skip_if_not_installed("ellmer")
  skip_if_not_installed("jsonlite")
  scan_dir <- make_case_dir("putior_case_mcp", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  tools <- putior_mcp_tools()

  expect_match(tools$put(path = scan_dir), '"id":"py"', fixed = TRUE)
  expect_match(tools$put_auto(path = scan_dir), '"input":"data.csv"', fixed = TRUE)
  expect_match(tools$put_generate(path = scan_dir), "APP.PY", fixed = TRUE)
  expect_match(tools$put_merge(path = scan_dir, merge_strategy = "supplement"),
               '"id":"py".*"input":"data.csv"')
  expect_match(tools$put_diagram(path = scan_dir, source = "merge"), 'py["Load"]', fixed = TRUE)
  expect_match(tools$put_diagram(path = scan_dir), 'py["Load"]', fixed = TRUE)
  expect_match(tools$put_diagram(path = scan_dir, source = "auto"), 'app[["APP"]]', fixed = TRUE)
})

test_that("the ACP operations scan an upper-case file with their default pattern", {
  scan_dir <- make_case_dir("putior_case_acp", list("APP.PY" = python_lines))
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  # The server scans only below its root (#111)
  previous_root <- .acp_state$root
  .acp_state$root <- scan_dir
  on.exit(.acp_state$root <- previous_root, add = TRUE)
  acp_run <- function(request) {
    execute_acp_request(list(list(role = "user", parts = list(
      list(content = paste0(request, ' "', scan_dir, '"'), content_type = "text/plain")
    ))))
  }

  expect_identical(acp_run("scan")$id, "py")
  expect_identical(acp_run("auto-detect workflow in")$input, "data.csv")
  expect_match(acp_run("generate annotation suggestions for"), "APP.PY", fixed = TRUE)
  expect_identical(acp_run("merge annotations in")$id, "py")
  expect_match(acp_run("generate a diagram for"), 'py["Load"]', fixed = TRUE)
})

test_that("an extensionless file in .FILENAME_MAP is known ignoring case", {
  expect_identical(resolve_language_from_file("dir/makefile")$language, "makefile")
  expect_identical(resolve_language_from_file("MAKEFILE")$language, "makefile")
  expect_identical(resolve_language_from_file("gnumakefile")$language, "makefile")
  expect_identical(resolve_language_from_file("dockerfile")$language, "dockerfile")
  expect_null(resolve_language_from_file("README")$language)
  expect_identical(is_mapped_filename(c("makefile", "Dockerfile", "README")), c(TRUE, TRUE, FALSE))
  expect_identical(filename_map_language("DOCKERFILE"), "dockerfile")
  expect_null(filename_map_language("LICENSE"))
})

test_that("a reference to a lower-case makefile is neither missing an extension nor ignored", {
  # validate_annotation() does not ask for an extension on a makefile
  expect_false(any(grepl(
    "missing extension",
    validate_annotation(list(id = "a", input = "makefile, dockerfile"), "")
  )))
  expect_true(any(grepl(
    "missing extension: notes",
    validate_annotation(list(id = "a", input = "notes"), "")
  )))
  # put_auto() reads a string naming a makefile as a file
  expect_true(is_likely_file_path("makefile"))
  expect_true(is_likely_file_path("build/dockerfile"))
  expect_false(is_likely_file_path("readme"))
})

test_that("upper-case .C and .H are C++, lower-case .c and .h are C", {
  # gcc reads x.C and x.H as C++ (answer to Q7 of the E14 review)
  expect_identical(ext_to_language("C"), "cpp")
  expect_identical(ext_to_language("H"), "cpp")
  expect_identical(ext_to_language("c"), "c")
  expect_identical(ext_to_language("h"), "c")
  expect_identical(ext_to_language("CPP"), "cpp")
  # .M stays MATLAB: putior knows no Objective-C
  expect_identical(ext_to_language("M"), "matlab")

  # The extension and the comment syntax are taken in lower case
  upper_source <- resolve_language_from_file(file.path("src", "main.C"))
  expect_identical(upper_source[c("language", "ext", "comment_prefix")],
                   list(language = "cpp", ext = "c", comment_prefix = "//"))
  expect_identical(resolve_language_from_file("x.H")[c("language", "ext")],
                   list(language = "cpp", ext = "h"))
  expect_identical(resolve_language_from_file("main.c")$language, "c")
  expect_identical(resolve_language_from_file("x.h")$language, "c")
})

test_that("put_auto() applies C++'s patterns to main.C and C's to main.c", {
  # std::ifstream is one of C++'s input patterns, not one of C's
  cpp_lines <- c("#include <fstream>", 'std::ifstream in("data.txt");')
  for (file_name in c("main.C", "main.c")) {
    scan_dir <- make_case_dir("putior_case_cpp", stats::setNames(list(cpp_lines), file_name))
    workflow <- put_auto(scan_dir)
    single_file_workflow <- put_auto(file.path(scan_dir, file_name), pattern = "\\.[Cc]$")
    unlink(scan_dir, recursive = TRUE)
    expected_input <- if (file_name == "main.C") "data.txt" else NA_character_
    expect_identical(workflow$input, expected_input, label = paste(file_name, "by default"))
    expect_identical(single_file_workflow$input, expected_input,
                     label = paste(file_name, "with a passed pattern"))
    expect_identical(workflow$file_type, "c", label = paste(file_name, "file_type"))
  }
})
