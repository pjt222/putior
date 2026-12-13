# Shared test helper functions
# This file is automatically loaded by testthat before tests run

#' Create a temporary file for testing
#' @param content Character vector of lines to write
#' @param filename Name of the file to create
#' @param dir Directory to create the file in
#' @return Path to the created file
create_test_file <- function(content, filename, dir) {
  filepath <- file.path(dir, filename)
  writeLines(content, filepath)
  return(filepath)
}

#' Run code and return the messages of the warnings it raises
#'
#' Unlike collect_warnings(), it drops none of them.
#' @param code Code to run
#' @return Character vector of warning messages, in the order raised
raised_warnings <- function(code) {
  warning_messages <- character()
  withCallingHandlers(code, warning = function(warning_condition) {
    warning_messages <<- c(warning_messages, conditionMessage(warning_condition))
    invokeRestart("muffleWarning")
  })
  warning_messages
}

#' Create a project whose manual annotations make put() warn
#'
#' load.R has a node type put() does not know, clean.R a continued line
#' without its comment prefix, and plain.R no annotation at all. With
#' \code{with_duplicate_id}, again.R repeats load.R's id.
#' @param dir_name Name of the folder to create in tempdir()
#' @param with_duplicate_id Whether to add the file that repeats an id
#' @return Path to the created folder
create_merge_validation_project <- function(dir_name, with_duplicate_id = TRUE) {
  project_dir <- file.path(tempdir(), dir_name)
  unlink(project_dir, recursive = TRUE)
  dir.create(project_dir)
  create_test_file(c(
    '# put id:"load", label:"Load", node_type:"oops", output:"data.csv"',
    'data <- read.csv("source.csv")',
    'write.csv(data, "data.csv")'
  ), "load.R", project_dir)
  create_test_file(c(
    '# put id:"clean", label:"Clean", input:"data.csv", \\',
    '  output:"clean.csv"',
    'clean <- read.csv("data.csv")',
    'write.csv(clean, "clean.csv")'
  ), "clean.R", project_dir)
  create_test_file('model <- readRDS("model.rds")', "plain.R", project_dir)
  if (with_duplicate_id) {
    create_test_file('# put id:"load", label:"Load again"', "again.R", project_dir)
  }
  project_dir
}

# The class of each node in Mermaid code, as a character vector named by
# node id. A class line may list several ids, separated by commas
# (class a,b processStyle); an id on two class lines appears twice. A line
# with a space at its end is not read, as Mermaid does not draw it.
class_assignments <- function(diagram_code) {
  code_lines <- strsplit(diagram_code, "\n", fixed = TRUE)[[1]]
  matches <- regmatches(code_lines, regexec("^\\s*class\\s+(\\S+)\\s+(\\S+)$", code_lines))
  matches <- Filter(length, matches)
  unlist(lapply(matches, function(match) {
    node_ids <- strsplit(match[2], ",", fixed = TRUE)[[1]]
    stats::setNames(rep(match[3], length(node_ids)), node_ids)
  }))
}
