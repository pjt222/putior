# A comment that starts with "put" is an annotation only when a property
# (key:) comes first after put and its separator, or when a property with a
# quoted value follows a comma (#137)

# put() on one file with the given lines: its node count, ids and warnings
scan_one_file <- function(file_name, file_lines, validate = TRUE) {
  scan_dir <- tempfile("putior_prose_")
  dir.create(scan_dir)
  on.exit(unlink(scan_dir, recursive = TRUE))
  file_path <- file.path(scan_dir, file_name)
  writeLines(file_lines, file_path)
  scan_warnings <- character()
  workflow <- withCallingHandlers(
    put(file_path, validate = validate),
    warning = function(w) {
      scan_warnings <<- c(scan_warnings, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  list(nodes = nrow(workflow), ids = workflow$id, warnings = scan_warnings)
}

test_that("a comment that starts with put but has no property is no annotation (#137)", {
  swagger_block <- c(
    "/**", " * @openapi", " * /items/{id}:", " *   put:",
    " *     summary: Update an item", " * /users/{id}:", " *   put:",
    " *     summary: Update a user", " */",
    "router.put('/items/:id', updateItem);"
  )
  prose_files <- list(
    prose.R = c("# put the results in a list", "results <- list()"),
    query.sql = c("-- put the rows into staging", "SELECT 1;"),
    app.js = c("// put the data aside", "const x = 1;"),
    calc.m = c("% put the values in a matrix", "x = 1;"),
    routes.js = swagger_block,
    one_line_block.js = c("/* put the cache here */", "const x = 1;"),
    colon_prose.R = c("# put: see below for the details", "x <- 1"),
    # A phrase before the colon is no key: no node with a generated id
    phrase_colon.R = c('# put the output in: "results.csv"', "x <- 1"),
    # After the comma comes a value, not a property
    phrase_colon_list.R = c('# put the files in: "a.csv", "b.csv"', "x <- 1"),
    # After the comma comes a property without a quoted value, or a key
    # with spaces: prose, not a property with a quoted value
    then_prose.R = c('# put the file in: "a.csv", then: run it', "x <- 1"),
    then_prose.js = c('// put the payload in: "body", then: send it', "x = 1;"),
    comma_unquoted.R = c("# put x, y: z", "# put the config in config.yaml, key: value", "x <- 1"),
    comma_spaced_key.R = c('# put the output in: "a.csv", and then in: "b.csv"', "x <- 1"),
    flow_map.js = c("/**", ' *   put: { summary: "Update", tags: [users] }', " */", "x = 1;"),
    # No key and colon first, and no property after a comma
    mistyped_only.R = c('# put id "x"', "x <- 1"),
    # A property line without the comment prefix gives no missing-backslash
    # warning, so YAML keys after a prose comment do not make it an annotation
    config.yaml = c("# put the defaults below", 'name: "app"')
  )
  for (file_name in names(prose_files)) {
    scan <- scan_one_file(file_name, prose_files[[file_name]])
    expect_identical(scan$nodes, 0L, label = file_name)
    expect_identical(scan$warnings, character(), label = file_name)
  }
})

test_that("an annotation whose first property cannot be read still warns (#137)", {
  # The three WRONG examples of the troubleshooting vignette, a value
  # without quotes (also after a comma right after put), and a colon as
  # separator after a space
  unreadable_lines <- c(
    "# put id:my_node, label:My Process",
    "# put id:\"my_node', label:\"My Process\"",
    "# put id:\"my_node, label:\"My Process\"",
    "# put id:x",
    "# put , id:x",
    "# put : id:\"a\""
  )
  for (annotation_line in unreadable_lines) {
    scan <- scan_one_file("wrong.R", c(annotation_line, "x <- 1"))
    expect_identical(scan$nodes, 0L, label = annotation_line)
    expect_length(scan$warnings, 1)
    expect_match(scan$warnings, "^Invalid PUT annotation syntax in wrong\\.R line 1:\n",
                 label = annotation_line)
  }
})

test_that("a first property with a quoted key or an = still gives put()'s warning (#137)", {
  # Common mistakes (JSON keys, = from other languages): put() still takes
  # the line for an annotation, reads what it can and warns about the rest
  mistyped_lines <- list(
    list('# put id="load", label:"Load"', 1L),
    list('# put "id":"load", label:"Load"', 1L),
    list("# put 'id':'load', label:'Load'", 1L),
    list('# put id = "load", label:"Load"', 1L),
    list('# put id="load"', 0L),
    list('# put "id":"load"', 0L)
  )
  for (mistyped in mistyped_lines) {
    scan <- scan_one_file("typo.R", c(mistyped[[1]], "x <- 1"))
    expect_identical(scan$nodes, mistyped[[2]], label = mistyped[[1]])
    expect_length(scan$warnings, 1)
  }
})

test_that("a property with a quoted value after a comma counts, as before (#137)", {
  # A mistyped first property followed by a readable one: put() still takes
  # the line, reads the rest and warns about the first, as it did before
  comma_lines <- list(
    list("a.R", '# put node type:process, id:"a"', "a", 1L),
    list("a.R", '# put "node type":"process", id:"a"', "a", 1L),
    list("a.R", '# put node type="process", id:"a"', "a", 1L),
    list("a.R", '# put :"a", id:"b"', "b", 1L),
    list("a.R", '# put node type:"process", input file:"in.csv", id:"a"', "a", 0L),
    list("a.js", c("/**", ' * put node type:process, id:"a"', " */"), "a", 1L)
  )
  for (comma_line in comma_lines) {
    scan <- scan_one_file(comma_line[[1]], c(comma_line[[2]], "x <- 1"))
    shown <- paste(comma_line[[2]], collapse = " / ")
    expect_identical(scan$ids, comma_line[[3]], label = shown)
    expect_length(scan$warnings, comma_line[[4]])
  }
  # After the comma also a property with = or a quoted key, as the first
  # property may have: put() takes the line and warns, as before
  for (comma_line in c('# put node type:process, id="a"', '# put node type:process, "id":"a"')) {
    scan <- scan_one_file("a.R", c(comma_line, "x <- 1"))
    expect_identical(scan$nodes, 0L, label = comma_line)
    expect_length(scan$warnings, 1)
  }
  # No property first, but one after the comma: one node with a generated
  # id, and the warning about id "x"
  scan <- scan_one_file("a.R", c('# put id "x", label:"Load"', "x <- 1"))
  expect_identical(scan$nodes, 1L)
  expect_length(scan$warnings, 1)
  # put_generate(insert = TRUE) leaves such a file alone, as it did before
  insert_dir <- tempfile("putior_comma_insert_")
  dir.create(insert_dir)
  on.exit(unlink(insert_dir, recursive = TRUE), add = TRUE)
  insert_file <- file.path(insert_dir, "load.R")
  insert_lines <- c('# put node type:process, id:"load"', "x <- read.csv('data.csv')")
  writeLines(insert_lines, insert_file)
  insert_messages <- character()
  withCallingHandlers(
    suppressWarnings(put_generate(insert_file, output = "raw", insert = TRUE)),
    message = function(m) {
      insert_messages <<- c(insert_messages, conditionMessage(m))
      invokeRestart("muffleMessage")
    }
  )
  expect_true(any(grepl("^Skipping", insert_messages)))
  expect_identical(readLines(insert_file), insert_lines)
})

test_that("the annotation forms that put() read before keep their node (#137)", {
  annotated_files <- list(
    list("a.R", '#put id:"a"'),
    list("a.R", '# put id:"a"'),
    list("a.R", '# put| id:"a"'),
    list("a.R", '#put|id:"a"'),
    list("a.R", '#put: id:"a"'),
    list("a.R", '# put:id:"a"'),
    list("a.R", "# put id:'a'"),
    list("a.R", "# put id:\"a\", label:'It\"s'"),
    list("a.R", '# put id : "a", label : "A"'),
    list("a.R", '# put , id:"a"'),
    # A first key with spaces, followed by a property with a quoted value
    list("a.R", '# put node type:"process", id:"a"'),
    list("a.R", "# put input file:'in.csv', id:'a'"),
    list("a.R", c("# put \\", '#   id:"a", label:"A"')),
    list("a.R", c('# put id:"a", \\', '#   label:"A"')),
    list("a.sql", '--put id:"a"'),
    list("a.sql", '-- put id:"a"'),
    list("a.js", '//put id:"a"'),
    list("a.m", '% put id:"a"'),
    list("a.js", c("/**", ' * put id:"a", label:"A"', " */")),
    list("a.js", '/* put id:"a" */'),
    list("a.js", '/** put id:"a" */')
  )
  for (annotated in annotated_files) {
    scan <- scan_one_file(annotated[[1]], c(annotated[[2]], "x <- 1"))
    expect_identical(scan$ids, "a", label = paste(annotated[[2]], collapse = " / "))
    expect_identical(scan$warnings, character(), label = paste(annotated[[2]], collapse = " / "))
  }
  # Only a label: one node, with a generated id
  label_only <- scan_one_file("a.R", c('# put label:"Load"', "x <- 1"))
  expect_identical(label_only$nodes, 1L)
})

test_that("is_valid_put_annotation() rejects the lines put() does not take for annotations (#137)", {
  # Readable pairs, but no property first: put() reads no node from them
  expect_false(is_valid_put_annotation('# put the output in: "results.csv"'))
  expect_false(is_valid_put_annotation('# put my key:"v"'))
  expect_false(is_valid_put_annotation("# put the results in a list"))
  expect_true(is_valid_put_annotation('# put id:"a", label:"A"'))
  expect_true(is_valid_put_annotation(' * put id:"a"'))
  # A property with a quoted value after a comma counts, as for put()
  expect_true(is_valid_put_annotation('# put node type:"process", id:"a"'))
  # A line without put is no annotation on its own, also when a word in it
  # contains put, and nor is a put comment after code
  expect_false(is_valid_put_annotation('#   label:"x"'))
  expect_false(is_valid_put_annotation('#   input:"raw.csv", output:"clean.csv"'))
  expect_false(is_valid_put_annotation('x <- 1  # put id:"a"'))
  # put() reads put in lower case only
  expect_false(is_valid_put_annotation('# PUT id:"a"'))
  expect_false(is_valid_put_annotation('# Put id:"a"'))
})

test_that("put_generate(insert = TRUE) annotates a file whose put comments are prose (#137)", {
  insert_dir <- tempfile("putior_prose_insert_")
  dir.create(insert_dir)
  on.exit(unlink(insert_dir, recursive = TRUE), add = TRUE)
  prose_files <- list(
    prose.R = c("# put the results in a list", "x <- read.csv('data.csv')"),
    routes.js = c(
      "/**", " * @openapi", " * /items/{id}:", " *   put:",
      " *     summary: Update an item", " */",
      "const data = fs.readFileSync('data.json');"
    )
  )
  for (file_name in names(prose_files)) {
    file_path <- file.path(insert_dir, file_name)
    writeLines(prose_files[[file_name]], file_path)
    insert_messages <- character()
    withCallingHandlers(
      put_generate(file_path, output = "raw", insert = TRUE),
      message = function(m) {
        insert_messages <<- c(insert_messages, conditionMessage(m))
        invokeRestart("muffleMessage")
      }
    )
    expect_false(any(grepl("^Skipping", insert_messages)), label = file_name)
    expect_true(any(grepl("^Inserted", insert_messages)), label = file_name)
    # The prose lines stay, and put() reads the one inserted annotation
    expect_true(all(prose_files[[file_name]] %in% readLines(file_path)), label = file_name)
    expect_identical(nrow(put(file_path)), 1L, label = file_name)
  }
})

test_that("a Unicode space after put counts as it does when put() finds the line (#137)", {
  # In a UTF-8 locale the patterns that find annotation lines and the parser
  # read U+3000 (ideographic space) and U+2003 (em space) as spaces; in
  # the C locale they find no annotation on such a line, before and now
  skip_if_not(isTRUE(l10n_info()[["UTF-8"]]), "needs a UTF-8 locale")
  for (code_point in c(0x3000, 0x2003)) {
    scan <- scan_one_file("a.R", c(paste0("# put", intToUtf8(code_point), 'id:"a"'), "x <- 1"))
    expect_identical(scan$ids, "a", label = sprintf("U+%04X", code_point))
    expect_identical(scan$warnings, character(), label = sprintf("U+%04X", code_point))
  }
  # The same for a Unicode space after the backslash that continues a line;
  # put() warns that it ignores the unquoted label:L, as before
  scan <- scan_one_file("b.R", c(
    paste0("# put \\", intToUtf8(0x3000)), "#   label:L, \\", '#   id:"a"', "x <- 1"
  ))
  expect_identical(scan$ids, "a")
  expect_length(scan$warnings, 1)
})

test_that("a comment that starts with put still says that a backslash is missing (#122, #137)", {
  # No property after put, but the next line starts with # and a property:
  # the backslash was probably forgotten, so the line stays an annotation
  scan <- scan_one_file("step.R", c("# put the step below", '#   id:"a", label:"L"'))
  expect_identical(scan$nodes, 0L)
  expect_length(scan$warnings, 1)
  expect_match(scan$warnings, "Line 1 does not end with `\\`", fixed = TRUE)
})

test_that("the expected format in the warning uses the line's comment prefix (#137)", {
  prefix_cases <- list(
    list("wrong.R", "# put id:x", "# put"),
    list("wrong.sql", "-- put id:x", "-- put"),
    list("wrong.js", "// put id:x", "// put"),
    list("wrong.m", "% put id:x", "% put"),
    list("wrong.js", c("/**", " * put id:x", " */"), "* put"),
    list("wrong.js", "/** put id:x */", "/* put"),
    list("wrong.js", "/* put id:x */", "/* put"),
    list("wrong.js", c("/** put id:x", " */"), "/* put"),
    list("wrong.js", "\f/* put id:x */", "/* put")
  )
  for (prefix_case in prefix_cases) {
    scan <- scan_one_file(prefix_case[[1]], c(prefix_case[[2]], "x = 1;"))
    expect_length(scan$warnings, 1)
    expect_match(
      scan$warnings,
      paste0("\nExpected format: ", prefix_case[[3]], " id:\"node_id\", label:\"Description\"\n"),
      fixed = TRUE, label = prefix_case[[1]]
    )
  }
})
