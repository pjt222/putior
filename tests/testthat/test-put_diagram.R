# Test suite for put_diagram() function
library(testthat)

# Helper function to create test workflow data
create_test_workflow <- function() {
  data.frame(
    file_name = c("01_load.R", "02_process.py", "03_analyze.R"),
    file_type = c("r", "py", "r"),
    id = c("load_data", "process_data", "analyze_results"),
    label = c("Load Raw Data", "Process Data", "Analyze Results"),
    node_type = c("input", "process", "output"),
    input = c(NA, "raw_data.csv", "processed_data.csv"),
    output = c("raw_data.csv", "processed_data.csv", "final_report.html"),
    stringsAsFactors = FALSE
  )
}

# Helper function to create test workflow with terminal outputs
create_test_workflow_with_terminal <- function() {
  data.frame(
    file_name = c("load.R", "process.R"),
    file_type = c("r", "r"),
    id = c("load", "process"),
    label = c("Load Data", "Process Data"),
    node_type = c("input", "process"),
    input = c(NA, "data.csv"),
    output = c("data.csv", "final_results.csv"),  # final_results.csv is terminal
    stringsAsFactors = FALSE
  )
}

test_that("put_diagram() creates basic mermaid diagram", {
  workflow <- create_test_workflow()

  # Capture output
  result <- capture.output({
    diagram_code <- put_diagram(workflow)
  })

  # Check that mermaid code block is created
  expect_true(any(grepl("```mermaid", result)))
  expect_true(any(grepl("flowchart TD", result)))
  expect_true(any(grepl("```", result)))

  # Check that diagram code is returned invisibly
  expect_true(is.character(diagram_code))
  expect_true(grepl("flowchart TD", diagram_code))
})

test_that("put_diagram() handles different directions", {
  workflow <- create_test_workflow()

  # Test different directions
  directions <- c("TD", "LR", "BT", "RL")

  for (dir in directions) {
    diagram_code <- put_diagram(workflow, direction = dir, output = "raw")
    expect_true(grepl(paste0("flowchart ", dir), diagram_code))
  }
})

test_that("put_diagram() handles different node label options", {
  workflow <- create_test_workflow()

  # Test ID labels (node_labels = "name" shows IDs)
  diagram_id <- put_diagram(workflow, node_labels = "name", output = "raw")
  expect_true(grepl("load_data", diagram_id))

  # Test description labels
  diagram_label <- put_diagram(workflow, node_labels = "label", output = "raw")
  expect_true(grepl("Load Raw Data", diagram_label))

  # Test both labels
  diagram_both <- put_diagram(workflow, node_labels = "both", output = "raw")
  expect_true(grepl("load_data: Load Raw Data", diagram_both))
})

test_that("put_diagram() generates correct node shapes", {
  workflow <- create_test_workflow()
  diagram_code <- put_diagram(workflow, output = "raw")

  # Check shapes for different node types
  expect_true(grepl("\\(\\[.*\\]\\)", diagram_code)) # Stadium shape for input
  expect_true(grepl("\\[.*\\]", diagram_code)) # Rectangle for process
  expect_true(grepl("\\[\\[.*\\]\\]", diagram_code)) # Subroutine for output
})

test_that("put_diagram() creates connections based on file flow", {
  workflow <- create_test_workflow()
  diagram_code <- put_diagram(workflow, output = "raw")

  # Should have connections between nodes that share files
  expect_true(grepl("load_data --> process_data", diagram_code))
  expect_true(grepl("process_data --> analyze_results", diagram_code))
})

test_that("put_diagram() shows file names on connections when requested", {
  workflow <- create_test_workflow()

  # Without file names
  diagram_no_files <- put_diagram(workflow, show_files = FALSE, output = "raw")
  expect_true(grepl("load_data --> process_data", diagram_no_files))
  expect_false(grepl("raw_data.csv", diagram_no_files))

  # With file names
  diagram_with_files <- put_diagram(workflow, show_files = TRUE, output = "raw")
  expect_match(diagram_with_files, '|"raw_data.csv"|', fixed = TRUE)
  expect_match(diagram_with_files, '|"processed_data.csv"|', fixed = TRUE)
})

test_that("put_diagram() adds styling when requested", {
  workflow <- create_test_workflow()

  # With styling
  diagram_styled <- put_diagram(workflow, style_nodes = TRUE, output = "raw")
  expect_true(grepl("classDef inputStyle", diagram_styled))
  expect_true(grepl("classDef processStyle", diagram_styled))
  expect_true(grepl("classDef outputStyle", diagram_styled))

  # Without styling
  diagram_unstyled <- put_diagram(workflow, style_nodes = FALSE, output = "raw")
  expect_false(grepl("classDef", diagram_unstyled))
})

test_that("put_diagram() includes title when provided", {
  workflow <- create_test_workflow()

  diagram_with_title <- put_diagram(workflow, title = "My Workflow", output = "raw")
  expect_match(diagram_with_title, 'title: "My Workflow"', fixed = TRUE)

  diagram_no_title <- put_diagram(workflow, title = NULL, output = "raw")
  expect_false(grepl("title:", diagram_no_title))
})

test_that("put_diagram() handles file output", {
  workflow <- create_test_workflow()
  temp_file <- tempfile(fileext = ".md")

  # Test file output
  expect_message(
    {
      put_diagram(workflow, output = "file", file = temp_file)
    },
    "Diagram saved to"
  )

  # Check file was created and has correct content
  expect_true(file.exists(temp_file))

  content <- readLines(temp_file)
  expect_true(any(grepl("```mermaid", content)))
  expect_true(any(grepl("flowchart TD", content)))

  # Clean up
  unlink(temp_file)
})

test_that("put_diagram() validates input", {
  # Empty workflow
  expect_error(put_diagram(data.frame()), "empty.*0 rows")

  # Missing required columns
  bad_workflow <- data.frame(x = 1, y = 2)
  expect_error(put_diagram(bad_workflow), "missing required column")

  # All IDs missing
  workflow_no_ids <- data.frame(
    id = c(NA, "", NA),
    file_name = c("a.R", "b.py", "c.R"),
    stringsAsFactors = FALSE
  )
  expect_error(put_diagram(workflow_no_ids), "No valid workflow nodes found")
})

test_that("sanitize_node_id() works correctly", {
  # Test normal names
  expect_equal(sanitize_node_id("load_data"), "load_data")
  expect_equal(sanitize_node_id("process-data"), "process_data")
  expect_equal(sanitize_node_id("analyze.results"), "analyze_results")

  # Test names starting with numbers
  expect_equal(sanitize_node_id("1_load_data"), "node_1_load_data")

  # Test special characters
  expect_equal(sanitize_node_id("load@data#1"), "load_data_1")

  # Mermaid keywords get a prefix; other spellings are left alone (#45)
  for (keyword in c("end", "graph", "flowchart", "subgraph", "style", "class",
                    "classDef", "click", "linkStyle", "call", "href", "interpolate",
                    "_self", "_blank", "_parent", "_top")) {
    expect_equal(sanitize_node_id(keyword), paste0("node_", keyword))
  }
  # Ids that only become a link target after sanitizing
  expect_equal(sanitize_node_id("-top"), "node__top")
  expect_equal(sanitize_node_id("__blank"), "node__blank")
  expect_equal(sanitize_node_id("_selfie"), "_selfie")
  expect_equal(sanitize_node_id("End"), "End")
  expect_equal(sanitize_node_id("END"), "END")
  expect_equal(sanitize_node_id("direction"), "direction")
  expect_equal(sanitize_node_id("endpoint"), "endpoint")
})

test_that("split_file_list() handles various inputs", {
  # Single file
  expect_equal(split_file_list("file.csv"), "file.csv")

  # Multiple files
  expect_equal(split_file_list("file1.csv,file2.json"), c("file1.csv", "file2.json"))

  # With spaces
  expect_equal(
    split_file_list("file1.csv, file2.json, file3.txt"),
    c("file1.csv", "file2.json", "file3.txt")
  )

  # Empty string
  expect_equal(split_file_list(""), character(0))
  expect_equal(split_file_list(NA), character(0))
})

test_that("get_node_shape() returns correct shapes", {
  expect_equal(get_node_shape("input"), c("([", "])"))
  expect_equal(get_node_shape("process"), c("[", "]"))
  expect_equal(get_node_shape("output"), c("[[", "]]"))
  expect_equal(get_node_shape("decision"), c("{", "}"))
  expect_equal(get_node_shape(NA), c("[", "]"))
  expect_equal(get_node_shape("unknown"), c("[", "]"))
})

test_that("put_diagram() handles complex workflows", {
  # Create workflow with multiple inputs/outputs and various node types
  complex_workflow <- data.frame(
    file_name = c("collect.py", "clean.R", "analyze.R", "report.R", "decide.R"),
    id = c("collect", "clean", "analyze", "report", "decide"),
    label = c("Collect Data", "Clean Data", "Analyze", "Generate Report", "Make Decision"),
    node_type = c("input", "process", "process", "output", "decision"),
    input = c(NA, "raw.csv", "clean.csv", "analysis.rds", "analysis.rds"),
    output = c("raw.csv", "clean.csv", "analysis.rds", "report.html", "decision.json"),
    stringsAsFactors = FALSE
  )

  diagram_code <- put_diagram(complex_workflow, output = "raw")

  # Should handle all node types
  expect_true(grepl("collect", diagram_code))
  expect_true(grepl("clean", diagram_code))
  expect_true(grepl("analyze", diagram_code))
  expect_true(grepl("report", diagram_code))
  expect_true(grepl("decide", diagram_code))

  # Should have appropriate connections
  expect_true(grepl("collect --> clean", diagram_code))
  expect_true(grepl("clean --> analyze", diagram_code))
})

test_that("put_diagram() handles workflows with no connections", {
  # Independent nodes with no shared files
  independent_workflow <- data.frame(
    file_name = c("task1.R", "task2.R", "task3.R"),
    id = c("task1", "task2", "task3"),
    label = c("Task 1", "Task 2", "Task 3"),
    node_type = c("process", "process", "process"),
    input = c("file1.csv", "file2.csv", "file3.csv"),
    output = c("out1.csv", "out2.csv", "out3.csv"),
    stringsAsFactors = FALSE
  )

  diagram_code <- put_diagram(independent_workflow, output = "raw")

  # Should still create valid diagram with nodes
  expect_true(grepl("flowchart TD", diagram_code))
  expect_true(grepl("task1", diagram_code))
  expect_true(grepl("task2", diagram_code))
  expect_true(grepl("task3", diagram_code))

  # Should not have connections
  expect_false(grepl("-->", diagram_code))
})

test_that("clipboard output is copied when clipr is available", {
  # putior's own functions are mocked, so no real clipboard is touched
  # (CRAN and CI machines may have clipr but no clipboard)
  written <- NULL
  local_mocked_bindings(
    has_clipr = function() TRUE,
    write_clipboard = function(content) written <<- content
  )
  expect_message(
    put_diagram(create_test_workflow(), output = "clipboard"),
    "copied to clipboard"
  )
  expect_match(written, "^```mermaid\n")
  expect_match(written, "flowchart TD", fixed = TRUE)
})

test_that("has_clipr() and write_clipboard() reach clipr itself", {
  expect_identical(putior:::has_clipr(), requireNamespace("clipr", quietly = TRUE))
  skip_if_not_installed("clipr")
  # With CLIPR_ALLOW=FALSE clipr refuses before it touches the clipboard, so
  # its error shows that the call arrives
  old_setting <- Sys.getenv("CLIPR_ALLOW", unset = NA)
  Sys.setenv(CLIPR_ALLOW = "FALSE")
  on.exit(if (is.na(old_setting)) Sys.unsetenv("CLIPR_ALLOW") else Sys.setenv(CLIPR_ALLOW = old_setting))
  expect_error(putior:::write_clipboard("text"), "write_clip", fixed = TRUE)
})

test_that("clipboard output is printed with a warning when clipr is missing", {
  local_mocked_bindings(
    has_clipr = function() FALSE,
    write_clipboard = function(content) stop("must not be called")
  )
  expect_warning(
    printed <- capture.output(put_diagram(create_test_workflow(), output = "clipboard")),
    "clipr package not available"
  )
  expect_true(any(grepl("```mermaid", printed, fixed = TRUE)))
})

test_that("output = \"clipboard_raw\" copies the code without the fence (E8)", {
  workflow <- create_test_workflow()
  # Mock putior's own copy_to_clipboard(), so that no real clipboard and no
  # other package's namespace is touched
  copied <- list()
  local_mocked_bindings(
    copy_to_clipboard = function(content, success_msg, fallback_content = NULL) {
      copied[[length(copied) + 1]] <<- list(content = content, fallback = fallback_content)
      message(success_msg)
      invisible(NULL)
    }
  )
  raw_code <- put_diagram(workflow, output = "raw")
  expect_message(
    returned <- put_diagram(workflow, output = "clipboard_raw"),
    "Diagram copied to clipboard (without the ```mermaid fence)",
    fixed = TRUE
  )
  expect_length(copied, 1)
  expect_identical(copied[[1]]$content, raw_code)
  expect_null(copied[[1]]$fallback)
  expect_identical(returned, raw_code)
  expect_no_match(copied[[1]]$content, "```", fixed = TRUE)

  # The fenced clipboard default is unchanged
  expect_message(put_diagram(workflow, output = "clipboard"), "copied to clipboard", fixed = TRUE)
  expect_identical(copied[[2]]$content, paste0("```mermaid\n", raw_code, "\n```"))
})

test_that("an unknown output value names clipboard_raw among the valid ones (E8)", {
  workflow <- create_test_workflow()
  expect_warning(
    capture.output(put_diagram(workflow, output = "clipbord_raw")),
    "\"clipboard_raw\"",
    fixed = TRUE
  )
  expect_warning(
    capture.output(put_diagram(workflow, output = "file_rw")),
    "\"file_raw\"",
    fixed = TRUE
  )
})

test_that("an output value that is not one string stops (E8)", {
  workflow <- create_test_workflow()
  # In a scratch folder: switch() read a number as a position, and 3 wrote
  # workflow_diagram.md
  scratch_dir <- tempfile("putior_output_type_")
  dir.create(scratch_dir)
  old_dir <- setwd(scratch_dir)
  on.exit({
    setwd(old_dir)
    unlink(scratch_dir, recursive = TRUE)
  }, add = TRUE)

  not_one_string <- list(3, 0L, NA, NA_character_, TRUE, factor("raw"), c("console", "raw"),
                         character(0), NULL)
  for (output_value in not_one_string) {
    expect_error(
      capture.output(put_diagram(workflow, output = output_value)),
      "output must be one string",
      fixed = TRUE
    )
  }
  expect_identical(list.files(), character(0))
  # The error lists the valid values
  expect_error(put_diagram(workflow, output = 3), "\"file_raw\", \"clipboard\", \"clipboard_raw\", \"raw\"",
               fixed = TRUE)
})

test_that("an unknown output value that looks like a file name gets a hint (E8)", {
  workflow <- create_test_workflow()
  output_warning <- function(output) {
    warning_text <- NULL
    withCallingHandlers(
      capture.output(put_diagram(workflow, output = output)),
      warning = function(w) {
        warning_text <<- conditionMessage(w)
        invokeRestart("muffleWarning")
      }
    )
    warning_text
  }
  # A .mmd file renders only without the fence
  expect_match(output_warning("workflow.mmd"),
               "Did you mean: put_diagram(workflow, output = \"file_raw\", file = \"workflow.mmd\")?",
               fixed = TRUE)
  expect_match(output_warning("out/workflow.md"),
               "Did you mean: put_diagram(workflow, output = \"file\", file = \"out/workflow.md\")?",
               fixed = TRUE)
  # A value without a dot, a slash or a backslash gets only the valid values
  typo_warning <- output_warning("file_rw")
  expect_match(typo_warning, "\"file_raw\", \"clipboard\"", fixed = TRUE)
  expect_no_match(typo_warning, "Did you mean", fixed = TRUE)
  # Each part of the rule: any case, a dot, a slash or a backslash alone, the end of the name
  expect_match(output_warning("workflow.MMD"), "output = \"file_raw\"", fixed = TRUE)
  expect_match(output_warning("workflow.mermaid"), "output = \"file_raw\"", fixed = TRUE)
  expect_match(output_warning("workflow.mermaid.md"), "output = \"file\", file = ", fixed = TRUE)
  expect_match(output_warning("workflow.md"), "output = \"file\", file = ", fixed = TRUE)
  expect_match(output_warning("out/workflow"), "output = \"file\", file = ", fixed = TRUE)
  expect_match(output_warning("out\\workflow"), "output = \"file\", file = ", fixed = TRUE)
  expect_match(output_warning("workflow.mmd.md"), "output = \"file\", file = ", fixed = TRUE)
  expect_no_match(output_warning("mmd"), "Did you mean", fixed = TRUE)
  # The suggested call is R code that can be pasted, also for a Windows path
  windows_hint <- output_warning("C:\\Users\\me\\workflow.mmd")
  expect_match(windows_hint, "file = \"C:\\\\Users\\\\me\\\\workflow.mmd\")?", fixed = TRUE)
  expect_no_error(parse(text = sub("^.*Did you mean: (.*)\\?$", "\\1", windows_hint)))
  # A value that is not valid UTF-8 still gets its hint: the rule reads
  # bytes. The warning quotes the value as given, so it is matched by bytes
  latin1_value <- rawToChar(as.raw(c(0x63, 0x61, 0x66, 0xe9, 0x2e, 0x6d, 0x6d, 0x64)))
  latin1_warning <- output_warning(latin1_value)
  expect_true(grepl("output = \"file_raw\"", latin1_warning, fixed = TRUE, useBytes = TRUE))
  latin1_md_value <- rawToChar(as.raw(c(0x63, 0x61, 0x66, 0xe9, 0x2e, 0x6d, 0x64)))
  latin1_md_warning <- output_warning(latin1_md_value)
  expect_true(grepl("output = \"file\", file = ", latin1_md_warning, fixed = TRUE, useBytes = TRUE))
})

test_that("output = \"file_raw\" writes the code without the fence (E8)", {
  workflow <- create_test_workflow()
  raw_code <- put_diagram(workflow, output = "raw", title = "Raw file test")
  raw_file <- tempfile(fileext = ".mmd")
  on.exit(unlink(raw_file), add = TRUE)

  expect_message(
    returned <- put_diagram(workflow, output = "file_raw", file = raw_file,
                            title = "Raw file test"),
    paste0("Diagram saved to: ", raw_file, " (without the ```mermaid fence)"),
    fixed = TRUE
  )
  expect_identical(returned, raw_code)
  # Exactly the code that output = "raw" returns, title in its frontmatter,
  # with no fence and no Markdown heading
  expect_identical(readLines(raw_file), strsplit(raw_code, "\n", fixed = TRUE)[[1]])
  expect_false(any(grepl("```", readLines(raw_file), fixed = TRUE)))

  # output = "file" still writes the fence
  fenced_file <- tempfile(fileext = ".md")
  on.exit(unlink(fenced_file), add = TRUE)
  expect_message(put_diagram(workflow, output = "file", file = fenced_file), "Diagram saved to: ",
                 fixed = TRUE)
  expect_true("```mermaid" %in% readLines(fenced_file))
})

test_that("output = \"file_raw\" without a file writes workflow_diagram.mmd (E8)", {
  workflow <- create_test_workflow()
  scratch_dir <- tempfile("putior_file_raw_")
  dir.create(scratch_dir)
  old_dir <- setwd(scratch_dir)
  on.exit({
    setwd(old_dir)
    unlink(scratch_dir, recursive = TRUE)
  }, add = TRUE)

  raw_code <- put_diagram(workflow, output = "raw")
  expect_message(put_diagram(workflow, output = "file_raw"), "workflow_diagram.mmd", fixed = TRUE)
  expect_identical(list.files(), "workflow_diagram.mmd")
  expect_identical(readLines("workflow_diagram.mmd"), strsplit(raw_code, "\n", fixed = TRUE)[[1]])
  # A file named anyway wins, even with the .md default's name
  expect_message(put_diagram(workflow, output = "file_raw", file = "workflow_diagram.md"),
                 "workflow_diagram.md", fixed = TRUE)
  expect_false(any(grepl("```", readLines("workflow_diagram.md"), fixed = TRUE)))

  # file = NULL counts as no file, as it does for output = "file"
  unlink(list.files())
  expect_message(put_diagram(workflow, output = "file_raw", file = NULL), "workflow_diagram.mmd",
                 fixed = TRUE)
  expect_identical(list.files(), "workflow_diagram.mmd")
  # output = "file" without a file keeps its own default, with the fence
  unlink(list.files())
  expect_message(put_diagram(workflow, output = "file"), "workflow_diagram.md", fixed = TRUE)
  expect_identical(list.files(), "workflow_diagram.md")
  expect_true("```mermaid" %in% readLines("workflow_diagram.md"))
  unlink(list.files())
  expect_message(put_diagram(workflow, output = "file", file = NULL), "workflow_diagram.md",
                 fixed = TRUE)
  expect_identical(list.files(), "workflow_diagram.md")

  # A wrapper that passes put_diagram()'s own default on gets the same
  # names: the default is NULL, not the name for "file"
  wrapper <- function(output, file = formals(put_diagram)$file) {
    put_diagram(workflow, output = output, file = file)
  }
  unlink(list.files())
  expect_message(wrapper("file_raw"), "workflow_diagram.mmd", fixed = TRUE)
  expect_identical(list.files(), "workflow_diagram.mmd")
  unlink(list.files())
  expect_message(wrapper("file"), "workflow_diagram.md", fixed = TRUE)
  expect_identical(list.files(), "workflow_diagram.md")
})

# ============================================================================
# Artifact functionality tests
# ============================================================================

test_that("put_diagram() supports show_artifacts parameter", {
  workflow <- create_test_workflow_with_terminal()
  
  # Test that show_artifacts parameter is accepted
  expect_no_error({
    diagram_simple <- put_diagram(workflow, output = "raw")
    diagram_artifacts <- put_diagram(workflow, show_artifacts = TRUE, output = "raw")
  })
  
  # Diagrams should be different
  diagram_simple <- put_diagram(workflow, output = "raw")
  diagram_artifacts <- put_diagram(workflow, show_artifacts = TRUE, output = "raw")
  expect_false(identical(diagram_simple, diagram_artifacts))
})

test_that("create_artifact_nodes() identifies data files correctly", {
  workflow <- create_test_workflow_with_terminal()
  artifacts <- create_artifact_nodes(workflow)
  
  # Should identify final_results.csv as an artifact (terminal output)
  expect_true(nrow(artifacts) > 0)
  expect_true("final_results.csv" %in% artifacts$file_name)
  expect_true(all(artifacts$node_type == "artifact"))
  expect_true(all(artifacts$is_artifact == TRUE))
})

test_that("artifact nodes have correct shape", {
  # Test artifact node shape
  expect_equal(get_node_shape("artifact"), c("[(", ")]"))
})

test_that("show_artifacts creates artifact nodes in diagram", {
  workflow <- create_test_workflow_with_terminal()
  diagram_code <- put_diagram(workflow, show_artifacts = TRUE, output = "raw")
  
  # Should contain artifact node for terminal output
  expect_true(grepl("artifact_final_results_csv", diagram_code))
  expect_true(grepl("final_results\\.csv", diagram_code))
})

test_that("show_artifacts creates correct connections", {
  workflow <- create_test_workflow_with_terminal()
  diagram_code <- put_diagram(workflow, show_artifacts = TRUE, output = "raw")
  
  # The hop through data.csv is drawn once, through the artifact node (#55);
  # artifact_edges = "both" adds the direct script-to-script edge
  expect_false(grepl("load --> process", diagram_code))
  expect_true(grepl("load --> process",
                    put_diagram(workflow, show_artifacts = TRUE, artifact_edges = "both",
                                output = "raw")))

  # Script-to-artifact and artifact-to-script connections
  expect_true(grepl("load --> artifact_data_csv", diagram_code))
  expect_true(grepl("artifact_data_csv --> process", diagram_code))
  expect_true(grepl("process --> artifact_final_results_csv", diagram_code))
})

test_that("artifact styling is applied correctly", {
  workflow <- create_test_workflow_with_terminal()
  diagram_code <- put_diagram(workflow, show_artifacts = TRUE, output = "raw")
  
  # Should contain artifact styling
  expect_true(grepl("classDef artifactStyle", diagram_code))
  expect_true(grepl("class artifact_", diagram_code))
})

test_that("show_artifacts with show_files shows file labels", {
  workflow <- create_test_workflow_with_terminal()
  diagram_code <- put_diagram(workflow, show_artifacts = TRUE, show_files = TRUE, output = "raw")
  
  # Should have file labels on connections
  expect_true(grepl("-->\\|.*\\|", diagram_code))  # Should have |file| labels
})

test_that("show_artifacts works with different themes", {
  workflow <- create_test_workflow_with_terminal()
  
  # Test multiple themes
  themes <- c("light", "dark", "github", "minimal", "auto")
  
  for (theme in themes) {
    expect_no_error({
      diagram_code <- put_diagram(workflow, show_artifacts = TRUE, theme = theme, output = "raw")
      expect_true(grepl("artifact", diagram_code))
    })
  }
})

test_that("show_artifacts handles workflow with no artifacts", {
  # Create workflow where all outputs are script files
  workflow <- data.frame(
    file_name = c("main.R", "utils.R"),
    id = c("main", "utils"),
    label = c("Main", "Utils"),
    node_type = c("process", "input"),
    input = c("utils.R", NA),
    output = c("results.txt", "utils.R"),  # utils.R is script, not artifact
    stringsAsFactors = FALSE
  )
  
  diagram_code <- put_diagram(workflow, show_artifacts = TRUE, output = "raw")
  
  # Should handle gracefully and show results.txt artifact
  expect_true(grepl("artifact_results_txt", diagram_code))
})

test_that("show_artifacts combines with existing node_type styling", {
  workflow <- create_test_workflow_with_terminal()
  diagram_code <- put_diagram(workflow, show_artifacts = TRUE, style_nodes = TRUE, output = "raw")
  
  # Should have both script node styling and artifact styling
  expect_true(grepl("classDef inputStyle", diagram_code))
  expect_true(grepl("classDef processStyle", diagram_code))
  expect_true(grepl("classDef artifactStyle", diagram_code))
})

# ============================================================================
# Workflow boundary functionality tests
# ============================================================================

test_that("put_diagram() supports show_workflow_boundaries parameter", {
  workflow <- data.frame(
    file_name = c("start.R", "process.R", "end.R"),
    id = c("start_node", "process_node", "end_node"),
    label = c("Start", "Process", "End"),
    node_type = c("start", "process", "end"),
    stringsAsFactors = FALSE
  )
  
  # Test that show_workflow_boundaries parameter is accepted
  expect_no_error({
    diagram_boundaries <- put_diagram(workflow, show_workflow_boundaries = TRUE, output = "raw")
    diagram_no_boundaries <- put_diagram(workflow, show_workflow_boundaries = FALSE, output = "raw")
  })
  
  # Diagrams should be different
  diagram_boundaries <- put_diagram(workflow, show_workflow_boundaries = TRUE, output = "raw")
  diagram_no_boundaries <- put_diagram(workflow, show_workflow_boundaries = FALSE, output = "raw")
  expect_false(identical(diagram_boundaries, diagram_no_boundaries))
})

test_that("workflow boundaries show special icons when enabled", {
  workflow <- data.frame(
    file_name = c("start.R", "end.R"),
    id = c("start_node", "end_node"),
    label = c("Pipeline Start", "Pipeline End"),
    node_type = c("start", "end"),
    stringsAsFactors = FALSE
  )
  
  diagram_code <- put_diagram(workflow, show_workflow_boundaries = TRUE, output = "raw")
  
  # Should contain start and end nodes with special styling
  expect_true(grepl("startStyle", diagram_code))  # Special start styling
  expect_true(grepl("endStyle", diagram_code))  # Special end styling
})

test_that("workflow boundaries hide icons when disabled", {
  workflow <- data.frame(
    file_name = c("start.R", "end.R"),
    id = c("start_node", "end_node"),
    label = c("Pipeline Start", "Pipeline End"),
    node_type = c("start", "end"),
    stringsAsFactors = FALSE
  )
  
  diagram_code <- put_diagram(workflow, show_workflow_boundaries = FALSE, output = "raw")
  
  # Should NOT contain special styling when boundaries are disabled
  expect_false(grepl("startStyle", diagram_code))  # No start styling
  expect_false(grepl("endStyle", diagram_code))  # No end styling
})

test_that("workflow boundary styling is applied when enabled", {
  workflow <- data.frame(
    file_name = c("start.R", "end.R"),
    id = c("start_node", "end_node"),
    label = c("Start", "End"),
    node_type = c("start", "end"),
    stringsAsFactors = FALSE
  )
  
  diagram_code <- put_diagram(workflow, show_workflow_boundaries = TRUE, output = "raw")
  
  # Should contain start and end styling
  expect_true(grepl("classDef startStyle", diagram_code))
  expect_true(grepl("classDef endStyle", diagram_code))
  expect_true(grepl("class start_node startStyle", diagram_code))
  expect_true(grepl("class end_node endStyle", diagram_code))
})

test_that("workflow boundary styling is hidden when disabled", {
  workflow <- data.frame(
    file_name = c("start.R", "end.R"),
    id = c("start_node", "end_node"),
    label = c("Start", "End"),
    node_type = c("start", "end"),
    stringsAsFactors = FALSE
  )
  
  diagram_code <- put_diagram(workflow, show_workflow_boundaries = FALSE, output = "raw")
  
  # Should NOT contain start and end styling when boundaries are disabled
  expect_false(grepl("classDef startStyle", diagram_code))
  expect_false(grepl("classDef endStyle", diagram_code))
})

test_that("a node without node_type gets the process style (E5)", {
  workflow <- data.frame(
    file_name = "a.R",
    id = c("untyped", "empty_type", "typed"),
    label = c("Untyped", "Empty type", "Typed"),
    node_type = c(NA, "", "input"),
    stringsAsFactors = FALSE
  )
  diagram_code <- put_diagram(workflow, output = "raw")
  expect_identical(class_assignments(diagram_code),
                   c(typed = "inputStyle", untyped = "processStyle", empty_type = "processStyle"))

  # Under another theme, the theme's process colours
  dark_code <- put_diagram(workflow, theme = "dark", output = "raw")
  expect_match(dark_code, paste("classDef processStyle", get_theme_colors("dark")$process),
               fixed = TRUE)
  expect_identical(class_assignments(dark_code),
                   c(typed = "inputStyle", untyped = "processStyle", empty_type = "processStyle"))

  # A type putior does not know (validation warns about it) stays unstyled,
  # and the other nodes keep their style
  workflow$node_type[3] <- "unknown_type"
  expect_identical(class_assignments(put_diagram(workflow, output = "raw")),
                   c(untyped = "processStyle", empty_type = "processStyle"))
})

test_that("a factor node_type column is styled like a character one (E5)", {
  workflow <- data.frame(
    file_name = "a.R",
    id = c("untyped", "typed", "empty_type"),
    label = c("Untyped", "Typed", "Empty type"),
    node_type = factor(c(NA, "input", "")),
    stringsAsFactors = FALSE
  )
  diagram_code <- put_diagram(workflow, output = "raw")
  expect_identical(class_assignments(diagram_code),
                   c(typed = "inputStyle", untyped = "processStyle", empty_type = "processStyle"))
})

test_that("a workflow without a node_type column is styled as processes (E5)", {
  workflow <- data.frame(
    file_name = "a.R",
    id = c("first", "second"),
    label = c("First", "Second"),
    output = c("data.csv", NA),
    input = c(NA, "data.csv"),
    stringsAsFactors = FALSE
  )
  diagram_code <- put_diagram(workflow, output = "raw")
  expect_identical(class_assignments(diagram_code),
                   c(first = "processStyle", second = "processStyle"))

  # Data-file nodes keep their own style
  artifact_code <- put_diagram(workflow, show_artifacts = TRUE, output = "raw")
  expect_identical(class_assignments(artifact_code),
                   c(first = "processStyle", second = "processStyle",
                     artifact_data_csv = "artifactStyle"))

  # style_nodes = FALSE still draws no styles
  expect_no_match(put_diagram(workflow, style_nodes = FALSE, output = "raw"), "classDef",
                  fixed = TRUE)
})

test_that("put() annotations without node_type give process-styled nodes (E5)", {
  scan_dir <- file.path(tempdir(), "putior_untyped_nodes")
  dir.create(scan_dir, showWarnings = FALSE)
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines('# put id:"load", label:"Load", output:"data.csv"', file.path(scan_dir, "load.R"))

  workflow <- put(scan_dir)
  # put() leaves the column out when no annotation sets node_type
  expect_false("node_type" %in% names(workflow))
  expect_match(put_diagram(workflow, output = "raw"), "class load processStyle", fixed = TRUE)
})

test_that("one class line lists all nodes of a style, in workflow order", {
  workflow <- data.frame(
    file_name = "a.R",
    id = c("report", "load", "raw", "clean", "done"),
    label = c("Report", "Load", "Raw", "Clean", "Done"),
    node_type = c("output", "process", "input", "process", "end"),
    stringsAsFactors = FALSE
  )
  diagram_code <- put_diagram(workflow, show_workflow_boundaries = TRUE, output = "raw")
  class_lines <- grep("^\\s*class ", strsplit(diagram_code, "\n", fixed = TRUE)[[1]], value = TRUE)
  # One line per style, in the theme's order of styles
  expect_identical(class_lines, c("    class raw inputStyle", "    class load,clean processStyle",
                                  "    class report outputStyle", "    class done endStyle"))
  # Each class line comes right after the classDef of its style
  code_lines <- strsplit(diagram_code, "\n", fixed = TRUE)[[1]]
  for (line_index in grep("^\\s*class ", code_lines)) {
    style_name <- sub("^.* ", "", code_lines[line_index])
    expect_match(code_lines[line_index - 1], paste0("^    classDef ", style_name, " "))
  }

  # Every node keeps its style, once
  classes <- class_assignments(diagram_code)
  expect_identical(classes[order(names(classes))],
                   c(clean = "processStyle", done = "endStyle", load = "processStyle",
                     raw = "inputStyle", report = "outputStyle"))

  # A repeated id (put() warns about it) is one node, listed once
  workflow$id[4] <- "load"
  repeated_code <- suppressWarnings(put_diagram(workflow, output = "raw"))
  expect_match(repeated_code, "\n    class load processStyle\n", fixed = TRUE)
  expect_no_match(repeated_code, "load,load", fixed = TRUE)
})

test_that("the light theme's node text and outlines are legible (E7)", {
  light <- get_theme_colors("light")
  for (node_type in names(light)) {
    style <- light[[node_type]]
    # 4.5:1 for text (WCAG 1.4.3), 3:1 for the outline against the white page (1.4.11)
    expect_gte(contrast_ratio(style_colour(style, "color"), style_colour(style, "fill")), 4.5)
    expect_gte(contrast_ratio(style_colour(style, "stroke"), "#ffffff"), 3)
  }
  expect_identical(light$start, "fill:#fff3e0,stroke:#e65100,stroke-width:3px,color:#9a3412")

  # A theme name get_theme_colors() does not know gets the light theme itself
  expect_identical(get_theme_colors("no_such_theme"), light)
})

test_that("every theme's node text and outlines are legible on its page", {
  theme_pages <- wcag_theme_pages()
  expect_setequal(names(theme_pages), names(get_diagram_themes()))

  # Every node type, so that a theme without a colour for one fails too
  node_types <- wcag_node_types
  for (theme in names(theme_pages)) {
    colours <- get_theme_colors(theme)
    expect_setequal(names(colours), node_types)
    # A theme get_theme_colors() no longer knows gets the light theme's colours,
    # which would pass for it here
    if (theme != "light") {
      expect_false(identical(colours, get_theme_colors("light")),
                   label = paste(theme, "has colours of its own"))
    }
    for (node_type in node_types) {
      style <- colours[[node_type]]
      fill <- style_colour(style, "fill")
      # 4.5:1 for the text on its fill (WCAG 1.4.3)
      expect_gte(contrast_ratio(style_colour(style, "color"), fill), 4.5,
                 label = paste(theme, node_type, "text on fill"))
      # 3:1 against the page for the outline or the fill, whichever shows the
      # node's edge (WCAG 1.4.11)
      for (page in theme_pages[[theme]]) {
        expect_gte(max(contrast_ratio(style_colour(style, "stroke"), page), contrast_ratio(fill, page)), 3,
                   label = paste(theme, node_type, "outline or fill on", page))
      }
    }
  }
})

test_that("simulate_colour_vision() gives colorspace's deutan(), protan() and tritan() colours", {
  # colorspace 2.1.4's output, written out here: colorspace is not a
  # dependency. Without this, a helper that changed nothing would let the
  # simulated contrast test below pass as a copy of the one above
  colours <- c("#ffa000", "#01579b", "#de4968", "#0d1117", "#e0f2fe")
  expected <- list(
    deutan = c("#d6be0b", "#15509a", "#948a64", "#0e1017", "#e9eefe"),
    protan = c("#bfa800", "#335c9e", "#6d6c68", "#0f1117", "#edf1ff"),
    tritan = c("#ff8988", "#006871", "#f22c55", "#0a1213", "#d9f5f6")
  )
  for (deficiency in names(expected)) {
    expect_equal(vapply(colours, simulate_colour_vision, character(1), deficiency = deficiency,
                        USE.NAMES = FALSE),
                 expected[[deficiency]], label = deficiency)
  }
})

test_that("every theme's node text and outlines stay legible in simulated colour-blind vision", {
  # The same rules as above, with every colour (fill, outline, text, page) as
  # seen with full deuteranopia, protanopia or tritanopia
  theme_pages <- wcag_theme_pages()
  for (deficiency in c("deutan", "protan", "tritan")) {
    seen <- function(hex_colour) simulate_colour_vision(hex_colour, deficiency)
    for (theme in names(theme_pages)) {
      colours <- get_theme_colors(theme)
      for (node_type in wcag_node_types) {
        style <- colours[[node_type]]
        fill <- seen(style_colour(style, "fill"))
        stroke <- seen(style_colour(style, "stroke"))
        expect_gte(contrast_ratio(seen(style_colour(style, "color")), fill), 4.5,
                   label = paste(deficiency, theme, node_type, "text on fill"))
        for (page in theme_pages[[theme]]) {
          expect_gte(max(contrast_ratio(stroke, seen(page)), contrast_ratio(fill, seen(page))), 3,
                     label = paste(deficiency, theme, node_type, "outline or fill on", page))
        }
      }
    }
  }
})

test_that("get_node_shape handles workflow boundaries correctly", {
  # With boundaries enabled, should get stadium shapes (no special characters)
  expect_equal(get_node_shape("start", TRUE), c("([", "])"))
  expect_equal(get_node_shape("end", TRUE), c("([", "])"))
  
  # With boundaries disabled, should get regular shapes
  expect_equal(get_node_shape("start", FALSE), c("([", "])"))
  expect_equal(get_node_shape("end", FALSE), c("([", "])"))
})

test_that("workflow boundaries work with different themes", {
  workflow <- data.frame(
    file_name = c("start.R", "end.R"),
    id = c("start_node", "end_node"),
    label = c("Start", "End"),
    node_type = c("start", "end"),
    stringsAsFactors = FALSE
  )
  
  # Test multiple themes with workflow boundaries
  themes <- c("light", "dark", "github", "minimal", "auto")
  
  for (theme in themes) {
    expect_no_error({
      diagram_code <- put_diagram(workflow, show_workflow_boundaries = TRUE, theme = theme, output = "raw")
      expect_true(grepl("startStyle", diagram_code))
      expect_true(grepl("endStyle", diagram_code))
    })
  }
})

# ============================================================================
# Metadata Display (show_source_info) Tests - GitHub Issue #3
# ============================================================================

test_that("show_source_info adds file names inline", {
  workflow <- create_test_workflow()

  # Without source info
  diagram_no_info <- put_diagram(workflow, show_source_info = FALSE, output = "raw")
  expect_false(grepl("<br/>", diagram_no_info))
  expect_false(grepl("01_load\\.R", diagram_no_info))

  # With source info inline
  diagram_with_info <- put_diagram(workflow, show_source_info = TRUE, output = "raw")
  expect_true(grepl("<br/>", diagram_with_info))
  expect_true(grepl("01_load\\.R", diagram_with_info))
  expect_true(grepl("01_load\\.R", diagram_with_info))
})

test_that("show_source_info keeps <br/> inside the quoted label (valid Mermaid, #mermaid-01)", {
  # Regression: the source suffix must sit INSIDE the quoted label. The form
  # `["label"<br/>(file)]` (suffix after the closing quote) is a Mermaid parse
  # error that aborts the entire diagram. Verified against the Mermaid engine.
  workflow <- create_test_workflow()
  diagram <- put_diagram(workflow, show_source_info = TRUE, output = "raw")

  # No closing-quote immediately followed by <br/> anywhere in the output.
  expect_false(grepl('"<br/>', diagram, fixed = TRUE))
  # The <br/>(file) suffix appears before the label's closing quote.
  expect_match(diagram, '\\[".*<br/>\\(.*\\)"\\]')
})

test_that("source_info_style='subgraph' groups nodes by file", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(
    workflow,
    show_source_info = TRUE,
    source_info_style = "subgraph",
    output = "raw"
  )

  # Should contain subgraph declarations
  expect_true(grepl("subgraph", diagram_code))
  expect_true(grepl("end", diagram_code))

  # Should have file names as subgraph labels
  expect_true(grepl("01_load\\.R", diagram_code))
  expect_true(grepl("02_process\\.py", diagram_code))
})

test_that("show_source_info handles missing file_name", {
  workflow <- data.frame(
    file_name = c("test.R", NA, ""),
    id = c("node1", "node2", "node3"),
    label = c("Node 1", "Node 2", "Node 3"),
    node_type = c("process", "process", "process"),
    stringsAsFactors = FALSE
  )

  # Should not error with NA or empty file names
  expect_no_error({
    diagram_code <- put_diagram(workflow, show_source_info = TRUE, output = "raw")
  })

  diagram_code <- put_diagram(workflow, show_source_info = TRUE, output = "raw")
  # Only test.R should show source info
  expect_true(grepl("test\\.R", diagram_code))
})

test_that("show_source_info with invalid source_info_style warns and uses default", {
  workflow <- create_test_workflow()

  expect_warning(
    put_diagram(workflow, show_source_info = TRUE, source_info_style = "invalid", output = "raw"),
    "Invalid source_info_style"
  )
})

test_that("show_source_info excludes artifact nodes from source info", {
  workflow <- create_test_workflow_with_terminal()

  diagram_code <- put_diagram(
    workflow,
    show_artifacts = TRUE,
    show_source_info = TRUE,
    output = "raw"
  )

  # Artifact nodes should NOT have source info appended
  # Script nodes should have source info
  expect_true(grepl("load\\.R", diagram_code))
  # The artifact label should be clean (final_results.csv without additional source info)
  expect_true(grepl("final_results\\.csv", diagram_code))
})

# ============================================================================
# Clickable Hyperlinks (enable_clicks) Tests - GitHub Issue #4
# ============================================================================

test_that("enable_clicks adds click directives", {
  workflow <- create_test_workflow()

  # Without clicks
  diagram_no_clicks <- put_diagram(workflow, enable_clicks = FALSE, output = "raw")
  expect_false(grepl("click ", diagram_no_clicks))

  # With clicks
  diagram_with_clicks <- put_diagram(workflow, enable_clicks = TRUE, output = "raw")
  expect_true(grepl("click ", diagram_with_clicks))
  expect_true(grepl("%% Click Actions", diagram_with_clicks))
})

test_that("click_protocol='vscode' generates correct URLs", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(
    workflow,
    enable_clicks = TRUE,
    click_protocol = "vscode",
    output = "raw"
  )

  # Should have vscode:// protocol
  expect_true(grepl("vscode://file/", diagram_code))
  expect_true(grepl('click load_data "vscode://file/', diagram_code))
})

test_that("click_protocol='file' generates correct URLs", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(
    workflow,
    enable_clicks = TRUE,
    click_protocol = "file",
    output = "raw"
  )

  # Should have file:/// protocol
  expect_true(grepl("file:///", diagram_code))
})

test_that("click_protocol = 'rstudio' warns and writes file:// links (#101)", {
  workflow <- create_test_workflow()

  # RStudio has no rstudio:// URL handler, so the protocol was removed
  expect_warning(
    diagram_code <- put_diagram(workflow, enable_clicks = TRUE,
                                click_protocol = "rstudio", output = "raw"),
    'click_protocol = "rstudio" is not supported', fixed = TRUE
  )
  expect_true(grepl("file:///", diagram_code, fixed = TRUE))
  expect_false(grepl("rstudio://", diagram_code, fixed = TRUE))
  # Without enable_clicks the protocol is not used, so there is no warning
  expect_no_warning(put_diagram(workflow, click_protocol = "rstudio", output = "raw"))
  # Other spellings and forms get the same message
  for (protocol in list("RStudio", c(ide = "rstudio"), factor("rstudio"))) {
    expect_warning(
      code <- put_diagram(workflow, enable_clicks = TRUE, click_protocol = protocol, output = "raw"),
      'click_protocol = "rstudio" is not supported', fixed = TRUE
    )
    expect_true(grepl("file:///", code, fixed = TRUE))
  }
})

test_that("an empty or vector click_protocol warns and uses vscode", {
  workflow <- create_test_workflow()
  for (protocol in list(NULL, character(0), NA, c("vscode", "file"))) {
    expect_warning(
      code <- put_diagram(workflow, enable_clicks = TRUE, click_protocol = protocol, output = "raw"),
      "Invalid click_protocol"
    )
    expect_true(grepl("vscode://", code, fixed = TRUE))
  }
  # A factor or named value is used as its text
  for (protocol in list(factor("file"), c(ide = "file"))) {
    expect_no_warning(code <- put_diagram(workflow, enable_clicks = TRUE,
                                          click_protocol = protocol, output = "raw"))
    expect_true(grepl("file:///", code, fixed = TRUE))
  }
  # The warning names an empty or vector value as R code
  expect_warning(put_diagram(workflow, enable_clicks = TRUE, click_protocol = NULL, output = "raw"),
                 "Invalid click_protocol 'NULL'", fixed = TRUE)
  expect_warning(put_diagram(workflow, enable_clicks = TRUE, click_protocol = c("vscode", "file"),
                             output = "raw"),
                 "Invalid click_protocol 'c(\"vscode\", \"file\")'", fixed = TRUE)
})

test_that("only vscode tooltips name the line, as only vscode links carry it", {
  workflow <- data.frame(id = "a", label = "A", file_name = "a.R", file_path = "a.R",
                         line_number = 3, stringsAsFactors = FALSE)
  expect_match(put_diagram(workflow, output = "raw", enable_clicks = TRUE),
               ':3" "Open a.R at line 3"', fixed = TRUE)
  file_code <- put_diagram(workflow, output = "raw", enable_clicks = TRUE, click_protocol = "file")
  expect_match(file_code, '"Open a.R"', fixed = TRUE)
  expect_false(grepl("at line", file_code, fixed = TRUE))
})

test_that("enable_clicks with invalid protocol warns and uses default", {
  workflow <- create_test_workflow()

  expect_warning(
    put_diagram(workflow, enable_clicks = TRUE, click_protocol = "invalid", output = "raw"),
    "Invalid click_protocol"
  )
})

test_that("normalize_path_for_url handles various inputs", {
  # Empty and NA inputs
  expect_equal(normalize_path_for_url(""), "")
  expect_equal(normalize_path_for_url(NA), "")
  expect_equal(normalize_path_for_url(NULL), "")

  # Normal paths (just check it returns a string and converts slashes)
  result <- normalize_path_for_url("test/path/file.R")
  expect_true(is.character(result))
  expect_false(grepl("\\\\", result))  # No backslashes
})

test_that("generate_click_url creates proper URLs for each protocol", {
  # VS Code without line number
  url_vscode <- generate_click_url("test.R", protocol = "vscode")
  expect_true(grepl("vscode://file/", url_vscode))

  # VS Code with line number
  url_vscode_line <- generate_click_url("test.R", line_number = 42, protocol = "vscode")
  expect_true(grepl(":42$", url_vscode_line))

  # File protocol
  url_file <- generate_click_url("test.R", protocol = "file")
  expect_true(grepl("file:///", url_file))
})

test_that("click URLs use the given path, with one slash for Unix paths (#47)", {
  # Test the URL from a given absolute path, whatever the OS of the test
  local_mocked_bindings(normalize_path_for_url = function(file_path) file_path)
  expect_equal(generate_click_url("/home/u/proj/a.R", 3, "vscode"), "vscode://file/home/u/proj/a.R:3")
  expect_equal(generate_click_url("/home/u/proj/a.R", 3, "file"), "file:///home/u/proj/a.R")
  expect_equal(generate_click_url("D:/p/a.R", 3, "vscode"), "vscode://file/D:/p/a.R:3")
  expect_equal(generate_click_url("D:/p/a.R", NULL, "file"), "file:///D:/p/a.R")
  # Spaces, quotes, # and ; are percent-encoded, as is non-ASCII text
  expect_equal(generate_click_url('/p/say "hi" #1;.R', 3, "vscode"),
               "vscode://file/p/say%20%22hi%22%20%231%3B.R:3")
  expect_equal(generate_click_url("/p/gr\u00f6\u00dfe.R", NULL, "file"), "file:///p/gr%C3%B6%C3%9Fe.R")
  # A UNC path (also WSL paths from Windows R) keeps its server
  expect_equal(generate_click_url("//server/share/a b.R", 2, "vscode"),
               "vscode://file//server/share/a%20b.R:2")
  expect_equal(generate_click_url("//wsl.localhost/Ubuntu/home/a.R", NULL, "file"),
               "file://wsl.localhost/Ubuntu/home/a.R")
  # A "%" is encoded too, also in front of two hex digits
  expect_equal(generate_click_url('/p/a "b" %41 &x.R', 1, "vscode"),
               "vscode://file/p/a%20%22b%22%20%2541%20%26x.R:1")
})

test_that("normalize_path_for_url() makes a relative path absolute (#47)", {
  path <- normalize_path_for_url("no/such/dir/x.R")
  expect_true(grepl("^(/|[A-Za-z]:/)", path))
  expect_true(endsWith(path, "/no/such/dir/x.R"))
})

test_that("click lines use file_path and escape the tooltip (#47)", {
  workflow <- data.frame(
    id = c("lifestyle", "b"), label = c("A", "B"),
    file_name = c('say "hi".R', "direction LR.R"),
    file_path = c('/p/say "hi".R', "/p/direction LR.R"),
    line_number = c(3, NA), stringsAsFactors = FALSE
  )
  click_lines <- grep("^    click ", strsplit(
    put_diagram(workflow, output = "raw", enable_clicks = TRUE), "\n", fixed = TRUE
  )[[1]], value = TRUE)
  expect_match(click_lines[1], '"Open say #quot;hi#quot;.R at line 3"$')
  expect_match(click_lines[1], "say%20%22hi%22.R:3", fixed = TRUE)
  expect_match(click_lines[1], "/p/say", fixed = TRUE)
  expect_match(click_lines[2], '"Open direction#32;LR.R"$')
  # A colon in the tooltip after the id lifestyle is escaped
  colon_workflow <- data.frame(id = "lifestyle", label = "A", file_name = 'k:"v"#x;.R',
                               stringsAsFactors = FALSE)
  colon_line <- grep("^    click ", strsplit(
    put_diagram(colon_workflow, output = "raw", enable_clicks = TRUE), "\n", fixed = TRUE
  )[[1]], value = TRUE)
  expect_match(colon_line, '"Open k#58;#quot;v#quot;#35;x;.R"$')
  expect_false(grepl("(style|classDef).*:\\S*#.*;", colon_line))
  # No line matches Mermaid's direction rule or its colon rule
  expect_false(any(grepl("direction\\s+(TB|BT|RL|LR|TD)", click_lines)))
  expect_false(any(grepl("(style|classDef).*:\\S*#.*;", click_lines)))
  # Without file_path the file name is used
  workflow$file_path <- NULL
  expect_match(put_diagram(workflow, output = "raw", enable_clicks = TRUE),
               "say%20%22hi%22.R:3", fixed = TRUE)
})

test_that("click directives include tooltips", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(workflow, enable_clicks = TRUE, output = "raw")

  # Should have tooltip format: click nodeId "url" "tooltip"
  expect_true(grepl('click load_data "[^"]*" "Open 01_load\\.R"', diagram_code))
})

test_that("click directives respect line_number when available", {
  workflow <- create_test_workflow()
  workflow$line_number <- c(10, 25, 40)

  diagram_code <- put_diagram(workflow, enable_clicks = TRUE, output = "raw")

  # Should include line numbers in URLs (for vscode)
  expect_true(grepl(":10", diagram_code))
  expect_true(grepl(":25", diagram_code))
  expect_true(grepl(":40", diagram_code))

  # Tooltips should mention line numbers
  expect_true(grepl("at line 10", diagram_code))
})

test_that("click directives skip artifact nodes", {
  workflow <- create_test_workflow_with_terminal()

  diagram_code <- put_diagram(
    workflow,
    show_artifacts = TRUE,
    enable_clicks = TRUE,
    output = "raw"
  )

  # Script nodes should have click directives
  expect_true(grepl("click load ", diagram_code))
  expect_true(grepl("click process ", diagram_code))

  # Artifact nodes should NOT have click directives
  expect_false(grepl("click artifact_", diagram_code))
})

test_that("enable_clicks works with all themes", {
  workflow <- create_test_workflow()
  themes <- c("light", "dark", "github", "minimal", "auto",
              "viridis", "magma", "plasma", "cividis")

  for (theme in themes) {
    expect_no_error({
      diagram_code <- put_diagram(
        workflow,
        enable_clicks = TRUE,
        theme = theme,
        output = "raw"
      )
      expect_true(grepl("click ", diagram_code))
    })
  }
})

test_that("show_source_info and enable_clicks work together", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(
    workflow,
    show_source_info = TRUE,
    enable_clicks = TRUE,
    output = "raw"
  )

  # Should have both source info and click directives
  expect_true(grepl("<br/>", diagram_code))
  expect_true(grepl("01_load\\.R", diagram_code))
  expect_true(grepl("click ", diagram_code))
  expect_true(grepl("vscode://file/", diagram_code))
})

# ===========================================================================
# Colorblind-Safe Viridis Theme Tests
# ===========================================================================

test_that("viridis theme produces valid diagram with correct styling", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(workflow, theme = "viridis", output = "raw")

  # Should contain mermaid code

  expect_true(grepl("flowchart", diagram_code))
  expect_true(grepl("classDef", diagram_code))

  # Check viridis-specific colors (deep purple for input)
  expect_true(grepl("#440154", diagram_code))
})

test_that("magma theme produces valid diagram with correct styling", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(workflow, theme = "magma", output = "raw")

  expect_true(grepl("flowchart", diagram_code))
  expect_true(grepl("classDef", diagram_code))

  # Check magma-specific colors (deep purple for input)
  expect_true(grepl("#3b0f70", diagram_code))
})

test_that("plasma theme produces valid diagram with correct styling", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(workflow, theme = "plasma", output = "raw")

  expect_true(grepl("flowchart", diagram_code))
  expect_true(grepl("classDef", diagram_code))

  # Check plasma-specific colors (deep blue for input)
  expect_true(grepl("#0d0887", diagram_code))
})

test_that("cividis theme produces valid diagram with correct styling", {
  workflow <- create_test_workflow()

  diagram_code <- put_diagram(workflow, theme = "cividis", output = "raw")

  expect_true(grepl("flowchart", diagram_code))
  expect_true(grepl("classDef", diagram_code))

  # Check cividis-specific colors (navy for input)
  expect_true(grepl("#00204d", diagram_code))
})

test_that("get_diagram_themes includes viridis family themes", {
  themes <- get_diagram_themes()

  # Check all viridis family themes are present
  expect_true("viridis" %in% names(themes))
  expect_true("magma" %in% names(themes))
  expect_true("plasma" %in% names(themes))
  expect_true("cividis" %in% names(themes))

  # Check descriptions mention colorblind-safe
  expect_true(grepl("colorblind", tolower(themes$viridis)))
  expect_true(grepl("colorblind", tolower(themes$magma)))
  expect_true(grepl("colorblind", tolower(themes$plasma)))
  expect_true(grepl("colorblind", tolower(themes$cividis)))
})

test_that("viridis themes work with all node types", {
  # Create workflow with all node types
  workflow <- data.frame(
    id = c("start_node", "input_node", "process_node", "decision_node",
           "output_node", "end_node"),
    label = c("Start", "Input Data", "Process", "Decision",
              "Output Data", "End"),
    node_type = c("start", "input", "process", "decision", "output", "end"),
    file_path = rep("/test/file.R", 6),
    file_name = rep("file.R", 6),
    line_number = 1:6,
    input = rep(NA_character_, 6),
    output = rep(NA_character_, 6),
    stringsAsFactors = FALSE
  )

  viridis_themes <- c("viridis", "magma", "plasma", "cividis")

  for (theme in viridis_themes) {
    expect_no_error({
      diagram_code <- put_diagram(workflow, theme = theme, output = "raw")
      # All node types should have class definitions
      expect_true(grepl("classDef input", diagram_code))
      expect_true(grepl("classDef process", diagram_code))
      expect_true(grepl("classDef output", diagram_code))
      expect_true(grepl("classDef decision", diagram_code))
      expect_true(grepl("classDef start", diagram_code))
      expect_true(grepl("classDef end", diagram_code))
    })
  }
})

test_that("viridis themes work with artifacts", {
  workflow <- create_test_workflow()

  viridis_themes <- c("viridis", "magma", "plasma", "cividis")

  for (theme in viridis_themes) {
    expect_no_error({
      diagram_code <- put_diagram(
        workflow,
        theme = theme,
        show_artifacts = TRUE,
        output = "raw"
      )
      # Should have artifact class definition
      expect_true(grepl("classDef artifact", diagram_code))
    })
  }
})

test_that("enable_clicks works with viridis themes", {
  workflow <- create_test_workflow()

  viridis_themes <- c("viridis", "magma", "plasma", "cividis")

  for (theme in viridis_themes) {
    expect_no_error({
      diagram_code <- put_diagram(
        workflow,
        enable_clicks = TRUE,
        theme = theme,
        output = "raw"
      )
      expect_true(grepl("click ", diagram_code))
    })
  }
})

test_that("invalid theme falls back to light with warning", {
  workflow <- create_test_workflow()

  expect_warning(
    diagram_code <- put_diagram(workflow, theme = "nonexistent", output = "raw"),
    "Invalid theme"
  )

  # Should still produce valid diagram
  expect_true(grepl("flowchart", diagram_code))
})

# Artifact edges (#55)

diagram_edges <- function(diagram) {
  grep("^    [A-Za-z0-9_]+ -->", strsplit(diagram, "\n", fixed = TRUE)[[1]], value = TRUE)
}

test_that("show_artifacts draws each data hop once, through the file (#55)", {
  workflow <- data.frame(
    id = c("fetch", "clean", "analyze", "report"), label = c("F", "C", "A", "R"),
    file_name = c("fetch.R", "clean.R", "analyze.R", "report.R"),
    input = c(NA, "raw.csv", "clean.csv", "results.rds"),
    output = c("raw.csv", "clean.csv", "results.rds", "report.html"),
    stringsAsFactors = FALSE
  )
  edges <- diagram_edges(put_diagram(workflow, output = "raw", show_artifacts = TRUE))
  expect_length(edges, 7)
  expect_false(any(c("    fetch --> clean", "    clean --> analyze", "    analyze --> report") %in% edges))
  expect_true(all(c("    fetch --> artifact_raw_csv", "    artifact_raw_csv --> clean") %in% edges))

  # "both" keeps the direct edges, as before
  both_edges <- diagram_edges(put_diagram(workflow, output = "raw", show_artifacts = TRUE,
                                          artifact_edges = "both"))
  expect_length(both_edges, 10)
  expect_true("    fetch --> clean" %in% both_edges)
  # Without artifacts nothing changes
  expect_identical(
    put_diagram(workflow, output = "raw"),
    put_diagram(workflow, output = "raw", artifact_edges = "both")
  )
  expect_error(put_diagram(workflow, output = "raw", artifact_edges = "none"))
})

test_that("two files from one producer give no direct edge (#55)", {
  workflow <- data.frame(
    id = c("a", "b"), label = c("A", "B"), file_name = c("a.R", "b.R"),
    input = c(NA, "x.csv, y.csv"), output = c("x.csv, y.csv", "z.csv"),
    stringsAsFactors = FALSE
  )
  edges <- diagram_edges(put_diagram(workflow, output = "raw", show_artifacts = TRUE))
  expect_setequal(edges, c(
    "    a --> artifact_x_csv", "    a --> artifact_y_csv",
    "    artifact_x_csv --> b", "    artifact_y_csv --> b", "    b --> artifact_z_csv"
  ))
})

test_that("a script that another script reads keeps its direct edge (#55)", {
  # utils.R is a script of the workflow, so it has no artifact node
  workflow <- data.frame(
    id = c("utils", "main"), label = c("U", "M"), file_name = c("utils.R", "main.R"),
    input = c(NA, "utils.R, data.csv"), output = c("utils.R", "out.csv"),
    stringsAsFactors = FALSE
  )
  edges <- diagram_edges(put_diagram(workflow, output = "raw", show_artifacts = TRUE))
  expect_true("    utils --> main" %in% edges)
  expect_true("    main --> artifact_out_csv" %in% edges)
})

# Mermaid's size limits (#56)

chain_workflow <- function(step_count) {
  data.frame(
    id = paste0("s", seq_len(step_count)), label = paste("Step", seq_len(step_count)),
    file_name = paste0("s", seq_len(step_count), ".R"),
    input = c(NA, paste0("f", seq_len(step_count - 1), ".csv")),
    output = paste0("f", seq_len(step_count), ".csv"),
    stringsAsFactors = FALSE
  )
}

test_that("warn_about_mermaid_limits() warns above 500 edges (#56)", {
  edge_lines <- function(edge_count) {
    paste(c("flowchart TD", sprintf("    n%d --> n%d", seq_len(edge_count), seq_len(edge_count) + 1)),
          collapse = "\n")
  }
  expect_no_warning(warn_about_mermaid_limits(edge_lines(500), show_artifacts = FALSE))
  expect_warning(warn_about_mermaid_limits(edge_lines(501), show_artifacts = FALSE),
                 "The diagram has 501 edges, more than the 500", fixed = TRUE)
  # With artifacts, the warning suggests leaving them out
  expect_warning(warn_about_mermaid_limits(edge_lines(501), show_artifacts = TRUE),
                 "show_artifacts = FALSE", fixed = TRUE)
  # put_diagram() itself warns (502 steps give 501 edges)
  expect_warning(put_diagram(chain_workflow(502), output = "raw"), "501 edges", fixed = TRUE)
})

test_that("mermaid_text_size() measures what Mermaid compares (#56)", {
  # Frontmatter (also over several lines), %% comment lines and the blank
  # lines before them, and leading whitespace are not counted
  expect_equal(
    mermaid_text_size("---\ntitle: x\nconfig:\n  look: \"classic\"\n---\nflowchart TD\n\n    %% c\n    a --> b"),
    nchar("flowchart TD\n    a --> b")
  )
  workflow <- data.frame(id = c("a", "b"), label = c("A", "B"), file_name = c("a.R", "b.R"),
                         input = c(NA, "x.csv"), output = c("x.csv", NA), stringsAsFactors = FALSE)
  # Measured with mermaid.render(): Mermaid counts 99 for this diagram (drawn
  # without styles, as it was when measured; untyped nodes are styled since E5)
  expect_equal(mermaid_text_size(put_diagram(workflow, style_nodes = FALSE, output = "raw")), 99)
  # A character outside the BMP is two UTF-16 code units, as in JavaScript
  expect_equal(mermaid_text_size("a\U0001F600b"), 4)
  # mermaid.run() rewrites <br> to <br/> before counting
  expect_equal(mermaid_text_size("a<br>b<BR>c<br/>d"), nchar("a<br/>b<br/>c<br/>d"))
})

test_that("put_diagram() warns above Mermaid's 50,000 characters (#56)", {
  one_step <- function(label) {
    data.frame(id = "a", label = label, file_name = "a.R", stringsAsFactors = FALSE)
  }
  # The size includes the newline that ends a code block
  size_with_newline <- function(label) {
    mermaid_text_size(paste0(put_diagram(one_step(label), output = "raw"), "\n"))
  }
  at_limit <- strrep("x", 50000 - size_with_newline("x") + 1)
  expect_equal(size_with_newline(at_limit), 50000)
  expect_no_warning(put_diagram(one_step(at_limit), output = "raw"))
  expect_warning(put_diagram(one_step(paste0(at_limit, "x")), output = "raw"),
                 "The diagram has 50001 characters", fixed = TRUE)
})

# Runs code with another LC_CTYPE; NULL when the system lacks that locale
with_ctype <- function(locale, code) {
  old_locale <- Sys.getlocale("LC_CTYPE")
  on.exit(suppressWarnings(Sys.setlocale("LC_CTYPE", old_locale)), add = TRUE)
  # Windows R warns that the code page is not the system's
  if (!nzchar(suppressWarnings(Sys.setlocale("LC_CTYPE", locale)))) return(NULL)
  code
}

test_that("titles and tooltips keep euro signs and curly quotes in a CP1252 session", {
  skip_on_os(c("mac", "linux", "solaris")) # only Windows has code pages
  # In CP1252 these characters are bytes from 80 to 9F, which [[:cntrl:]]
  # matches
  shown_text <- "5 \u20ac \u201cnet\u201d \u2013 total"
  diagram <- with_ctype("English_United States.1252", {
    native_text <- enc2native(shown_text)
    workflow <- data.frame(
      file_name = native_text, id = "n1", label = "Step", node_type = "process",
      stringsAsFactors = FALSE
    )
    put_diagram(workflow, output = "raw", title = native_text, enable_clicks = TRUE)
  })
  skip_if(is.null(diagram), "no CP1252 locale")
  expect_true(grepl(paste0("title: \"", shown_text, "\""), diagram, fixed = TRUE))
  expect_true(grepl(paste0("accTitle: ", shown_text), diagram, fixed = TRUE))
  expect_true(grepl(paste0("\"Open ", shown_text, "\""), diagram, fixed = TRUE))
})

test_that("replace_control_chars() keeps unmarked UTF-8 text in a C locale", {
  # Windows R 4.1 keeps the system's code page in a C locale
  code_page <- with_ctype("C", l10n_info()[["codepage"]])
  skip_if(!is.null(code_page) && code_page != 0L, "the C locale has a code page")
  cafe_bytes <- as.raw(c(0x43, 0x61, 0x66, 0xc3, 0xa9))
  replaced <- with_ctype("C", putior:::replace_control_chars(rawToChar(cafe_bytes)))
  expect_identical(charToRaw(replaced), cafe_bytes)
})

test_that("replace_control_chars() accepts what gsub() accepts", {
  expect_identical(putior:::replace_control_chars(character()), character())
  expect_identical(putior:::replace_control_chars(NA), NA_character_)
  expect_identical(putior:::replace_control_chars(factor("a\tb")), "a b")
})

test_that("a workflow without any label shows the ids", {
  scan_dir <- tempfile("putior_no_labels_")
  dir.create(scan_dir)
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(c('# put id:"first", output:"x.csv"', '# put id:"second", input:"x.csv"'),
             file.path(scan_dir, "steps.R"))
  workflow <- put(scan_dir)
  expect_null(workflow$label)

  for (node_labels in c("label", "both", "name")) {
    code <- put_diagram(workflow, output = "raw", node_labels = node_labels)
    expect_match(code, 'first["first"]', fixed = TRUE)
    expect_match(code, 'second["second"]', fixed = TRUE)
  }
  code <- put_diagram(workflow, output = "raw", show_source_info = TRUE)
  expect_match(code, 'first["first<br/>(steps.R)"]', fixed = TRUE)
})

test_that("a custom property is not taken for the standard one it starts with", {
  scan_dir <- tempfile("putior_partial_names_")
  dir.create(scan_dir)
  on.exit(unlink(scan_dir, recursive = TRUE), add = TRUE)
  writeLines(c(
    '# put id:"first", label_note:"a note", node_type_hint:"start", output:"x.csv"',
    '# put id:"second", input_note:"x.csv", output_note:"y"'
  ), file.path(scan_dir, "steps.R"))
  expect_no_warning(workflow <- put(scan_dir))
  # output still defaults to the file name
  expect_identical(workflow$output, c("x.csv", "steps.R"))

  code <- put_diagram(workflow, output = "raw", node_labels = "both")
  expect_match(code, 'first["first"]', fixed = TRUE)
  expect_match(code, 'second["second"]', fixed = TRUE)
  expect_no_match(code, "-->", fixed = TRUE)

  # A custom flag does not mark an artifact, which would have no click link
  flag_workflow <- data.frame(file_name = "a.R", file_path = "a.R", id = "one", is_artifact_note = "n")
  code <- put_diagram(flag_workflow, output = "raw", enable_clicks = TRUE)
  expect_match(code, "click one", fixed = TRUE)

  # Only a data frame built by hand lacks output: put() fills it in
  hand_built <- data.frame(file_name = c("a.R", "b.R"), id = c("a", "b"),
                           input = c(NA, "x.csv"), output_note = c("x.csv", NA))
  expect_no_match(put_diagram(hand_built, output = "raw"), "-->", fixed = TRUE)
})

test_that("a custom property is not validated or used as the standard one", {
  expect_identical(validate_annotation(
    list(id_note = "", node_type_hint = "slow", input_note = "n", output_note = "n"), ""
  ), character())
  # put() always fills in output, so this is the usual case
  expect_identical(
    validate_annotation(list(input_note = "n", output = "x.csv"), ""), character()
  )

  skip_if_not_installed("uuid")
  # A UUID, not put()'s fallback node_1
  properties <- parse_put_annotation('# put id_note:"note", label:"A"')
  expect_match(properties[["id"]], "^[0-9a-f-]{36}$")
})
