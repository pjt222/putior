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
# with a space at its end is not read: Mermaid fails to parse it.
class_assignments <- function(diagram_code) {
  code_lines <- strsplit(diagram_code, "\n", fixed = TRUE)[[1]]
  matches <- regmatches(code_lines, regexec("^\\s*class\\s+(\\S+)\\s+(\\S+)$", code_lines))
  matches <- Filter(length, matches)
  unlist(lapply(matches, function(match) {
    node_ids <- strsplit(match[2], ",", fixed = TRUE)[[1]]
    stats::setNames(rep(match[3], length(node_ids)), node_ids)
  }))
}

# WCAG 2.1 relative luminance and contrast ratio of #rrggbb colours, and one
# colour of a classDef style string ("fill:#e1f5fe,stroke:#01579b,...")
relative_luminance <- function(hex_colour) {
  # Anything else, such as the character(0) of a missing style property,
  # would otherwise count as black
  stopifnot(is.character(hex_colour), length(hex_colour) == 1, grepl("^#[0-9a-fA-F]{6}$", hex_colour))
  channels <- strtoi(substring(hex_colour, c(2, 4, 6), c(3, 5, 7)), 16L) / 255
  channels <- ifelse(channels <= 0.03928, channels / 12.92, ((channels + 0.055) / 1.055)^2.4)
  sum(c(0.2126, 0.7152, 0.0722) * channels)
}
contrast_ratio <- function(first, second) {
  luminances <- sort(c(relative_luminance(first), relative_luminance(second)), decreasing = TRUE)
  (luminances[1] + 0.05) / (luminances[2] + 0.05)
}
style_colour <- function(style, property) {
  sub(paste0(".*(^|,)", property, ":(#[0-9a-fA-F]{6}).*"), "\\2", style)
}

# The pages each theme's node colours are checked against: GitHub's dark page
# for the dark theme, a white page and GitHub's dark page for all others
wcag_theme_pages <- function() {
  white_page <- "#ffffff"
  dark_page <- "#0d1117"
  both_pages <- c(white_page, dark_page)
  list(
    light = both_pages, dark = dark_page, auto = both_pages, minimal = both_pages,
    github = both_pages, viridis = both_pages, magma = both_pages,
    plasma = both_pages, cividis = both_pages
  )
}
wcag_node_types <- c("input", "process", "output", "decision", "artifact", "start", "end")

# A #rrggbb colour as seen with full deuteranopia, protanopia or tritanopia:
# the matrices of Machado, Oliveira and Fernandes (2009) at severity 1, applied
# to linear RGB, as colorspace's deutan(), protan() and tritan() do (checked
# against colorspace 2.1.4 for every colour of every theme)
simulate_colour_vision <- function(hex_colour, deficiency) {
  machado_matrices <- list(
    deutan = c(0.367322, 0.860646, -0.227968, 0.280085, 0.672501, 0.047413,
               -0.011820, 0.042940, 0.968881),
    protan = c(0.152286, 1.052583, -0.204868, 0.114503, 0.786281, 0.099216,
               -0.003882, -0.048116, 1.051998),
    tritan = c(1.255528, -0.076749, -0.178779, -0.078411, 0.930809, 0.147602,
               0.004733, 0.691367, 0.303900)
  )
  transform <- matrix(machado_matrices[[deficiency]], nrow = 3, byrow = TRUE)
  channels <- strtoi(substring(hex_colour, c(2, 4, 6), c(3, 5, 7)), 16L) / 255
  linear <- ifelse(channels <= 0.03928, channels / 12.92, ((channels + 0.055) / 1.055)^2.4)
  simulated <- pmin(pmax(drop(transform %*% linear), 0), 1)
  encoded <- ifelse(simulated <= 0.03928 / 12.92, 12.92 * simulated,
                    1.055 * simulated^(1 / 2.4) - 0.055)
  sprintf("#%02x%02x%02x", round(encoded[1] * 255), round(encoded[2] * 255), round(encoded[3] * 255))
}
