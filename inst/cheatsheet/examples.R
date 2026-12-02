# The cheatsheet's example workflows. Each folder under
# inst/cheatsheet/examples/ holds annotated files that the cheatsheet shows
# verbatim (putior-cheatsheet.typ reads them) and that generate-diagrams.R
# scans with put() to draw the diagram next to them. So the code on the sheet
# is exactly the code that drew its diagram.
#
# tests/mermaid/generate-corpus.R sources this file too, so the examples are
# drawn on every tested Mermaid version. Run both from the package root.
#
# For each diagram: the example folder it scans, the put_diagram() arguments,
# and the number of edges the diagram must have. generate-diagrams.R stops if
# put() warns or the edge count differs, so a broken annotation cannot reach
# the sheet. The diagram is saved as diagrams/<name>.png.
cheatsheet_examples <- list(
  linear = list(
    folder = "linear",
    args = list(direction = "LR", show_files = TRUE),
    edges = 2
  ),
  # The same files, with each data file drawn as a node (show_artifacts)
  linear_artifacts = list(
    folder = "linear",
    args = list(direction = "LR", show_artifacts = TRUE),
    edges = 5
  ),
  decision = list(
    folder = "decision",
    args = list(direction = "TD"),
    edges = 5
  ),
  modular = list(
    folder = "modular",
    args = list(direction = "TD"),
    edges = 3
  )
)

cheatsheet_example_dir <- function(example_name) {
  folder <- cheatsheet_examples[[example_name]]$folder
  file.path("inst", "cheatsheet", "examples", folder)
}

# Scan one example; any warning from put() is an error here
scan_cheatsheet_example <- function(example_name) {
  example_dir <- cheatsheet_example_dir(example_name)
  stopifnot(dir.exists(example_dir))
  withCallingHandlers(
    put(example_dir),
    warning = function(condition) {
      stop("put() warned on cheatsheet example '", example_name, "': ",
           conditionMessage(condition), call. = FALSE)
    }
  )
}

# Draw one example and check its edge count
draw_cheatsheet_example <- function(example_name) {
  example <- cheatsheet_examples[[example_name]]
  workflow <- scan_cheatsheet_example(example_name)
  mermaid_code <- do.call(
    put_diagram, c(list(workflow, output = "raw"), example$args)
  )
  edge_count <- sum(grepl("-->", strsplit(mermaid_code, "\n", fixed = TRUE)[[1]], fixed = TRUE))
  if (edge_count != example$edges) {
    stop("Cheatsheet example '", example_name, "' has ", edge_count,
         " edges; expected ", example$edges, call. = FALSE)
  }
  mermaid_code
}
