#' Auto-Annotation Functions for putior
#'
#' Functions for automatically detecting workflow elements from code analysis,
#' generating PUT annotation comments, and merging manual with auto-detected annotations.
#'
#' @name put_auto
NULL

#' Auto-Detect Workflow from Code Analysis
#'
#' Analyzes source code files to automatically detect workflow elements including
#' inputs, outputs, and dependencies without requiring explicit PUT annotations.
#' This is similar to how roxygen2 auto-generates documentation skeletons.
#'
#' @param path Character string specifying the path to the folder containing files,
#'   or path to a single file
#' @param pattern Regex pattern for filtering files (e.g., `\\.R$` for R files only).
#'   The default, `NULL`, scans the file types with auto-detection, ignoring
#'   case (`APP.PY` and `makefile` too). A pattern you pass is matched as
#'   written, case included.
#' @param recursive Logical. Should subdirectories be searched recursively?
#'   Default: TRUE
#' @param detect_inputs Logical. Should file inputs be detected? Default: TRUE
#' @param detect_outputs Logical. Should file outputs be detected? Default: TRUE
#' @param detect_dependencies Logical. Should script dependencies (source calls)
#'   be detected? Default: TRUE
#' @param include_line_numbers Logical. Should line numbers be included?
#'   Default: FALSE
#' @param exclude Character vector of regex patterns. Files whose full path
#'   matches any pattern are excluded from scanning. Default: NULL (no exclusion).
#' @param log_level Character string specifying log verbosity for this call.
#'   Overrides the global option \code{putior.log_level} when specified.
#'   Options: "DEBUG", "INFO", "WARN", "ERROR". See \code{\link{set_putior_log_level}}.
#' @param include_hidden Logical. Should a folder scan include files and
#'   folders whose names start with a dot, such as \code{.config/}? They are
#'   left out by default, as in \code{\link{list.files}()}. With \code{TRUE},
#'   folders such as \code{.git}, \code{.venv} and \code{.claude} are searched
#'   too, which can take long. \code{exclude}, for example
#'   \code{exclude = c("/\\\\.git/", "/\\\\.venv/")}, keeps their files from
#'   being read, but the folders are still searched. To scan one hidden folder
#'   only, give it as \code{path}.
#'   A path to a single file is read either way. Default: FALSE
#'
#' @return A data frame in the same format as \code{\link{put}()}, containing:
#'   \itemize{
#'     \item file_name: Name of the source file
#'     \item file_path: Path to the file, as the scan found it
#'     \item file_type: File extension (r, py, sql, etc.)
#'     \item id: Auto-generated node identifier (based on file name)
#'     \item label: Human-readable label (file name without extension)
#'     \item input: Comma-separated list of detected input files
#'     \item output: Comma-separated list of detected output files
#'     \item node_type: Inferred node type (input/process/output)
#'   }
#'   This format is directly compatible with \code{\link{put_diagram}()}.
#'
#' @family auto-annotation
#' @export
#'
#' @examples
#' \dontrun{
#' # Auto-detect workflow from a directory
#' workflow <- put_auto("./src/")
#' put_diagram(workflow)
#'
#' # Auto-detect with line numbers
#' workflow <- put_auto("./scripts/", include_line_numbers = TRUE)
#'
#' # Only detect outputs (useful for finding data products)
#' outputs_only <- put_auto("./analysis/", detect_inputs = FALSE)
#' }
#'
#' @seealso \code{\link{put}} for manual annotation extraction,
#'   \code{\link{put_generate}} for generating annotation comments,
#'   \code{\link{put_merge}} for combining manual and auto-detected annotations
put_auto <- function(path,
                     pattern = NULL,
                     recursive = TRUE,
                     detect_inputs = TRUE,
                     detect_outputs = TRUE,
                     detect_dependencies = TRUE,
                     include_line_numbers = FALSE,
                     exclude = NULL,
                     log_level = NULL,
                     include_hidden = FALSE) {
  # Set log level for this call if specified
  restore_log_level <- with_log_level(log_level)
  on.exit(restore_log_level(), add = TRUE)

  # Default pattern covers languages with detection support, ignoring case
  if (is.null(pattern)) pattern <- default_file_pattern(detection_only = TRUE)
  ignore_case <- pattern_ignores_case(pattern)

  putior_log("INFO", "Starting auto-detection scan")
  putior_log("DEBUG", "Auto-detection parameters: path='{path}', detect_inputs={detect_inputs}, detect_outputs={detect_outputs}, detect_dependencies={detect_dependencies}")

  # Input validation
  validate_path_arg(path, "put_auto")

  # Handle both files and directories
  scan_root <- NULL
  if (dir.exists(path)) {
    scan_root <- path
    files <- list_scan_files(path, pattern, recursive, ignore_case, include_hidden)
  } else {
    # Single file case — match basename like list.files() does
    if (!grepl(pattern, basename(path), ignore.case = ignore_case)) {
      warning("File does not match pattern ", describe_file_pattern(pattern), ": ", path,
              call. = FALSE)
      return(as_putior_workflow(empty_auto_result_df(include_line_numbers)))
    }
    files <- path
  }

  # Apply exclusion patterns
  files <- filter_excluded_files(files, exclude)

  if (length(files) == 0) {
    pattern_label <- describe_file_pattern(pattern)
    putior_log("WARN", "No files matching pattern {pattern_label} found in: {path}")
    warning("No files matching pattern ", pattern_label, " found in: ", path, call. = FALSE)
    return(as_putior_workflow(empty_auto_result_df(include_line_numbers)))
  }

  putior_log("INFO", "Found {length(files)} file(s) to analyze")

  # Process each file
  results <- list()

  # Warnings name a file by its path below the scanned folder, as put()'s do
  file_labels <- relative_scan_paths(files, scan_root)
  for (file_index in seq_along(files)) {
    putior_log("DEBUG", "Auto-detecting workflow elements in: {file_labels[file_index]}")
    file_result <- detect_workflow_elements(
      files[file_index],
      detect_inputs = detect_inputs,
      detect_outputs = detect_outputs,
      detect_dependencies = detect_dependencies,
      include_line_numbers = include_line_numbers,
      file_label = file_labels[file_index]
    )

    if (!is.null(file_result)) {
      results[[length(results) + 1]] <- file_result
    }
  }

  # Convert to data frame
  if (length(results) > 0) {
    df <- do.call(rbind, lapply(results, as.data.frame, stringsAsFactors = FALSE))
    rownames(df) <- NULL
    # Ids come from file names, so a-b.R and a_b.R, a.R and a.py, or two
    # load.R in different folders would share one id and one node (#46);
    # compare them in their Mermaid form, where a--b and a_b are equal too
    df$id <- make_unique_ids(df$id, key = sanitize_node_id)
    putior_log("INFO", "Auto-detection complete: found {nrow(df)} workflow node(s)")
    return(as_putior_workflow(df))
  } else {
    putior_log("INFO", "Auto-detection complete: no workflow elements detected")
    return(as_putior_workflow(empty_auto_result_df(include_line_numbers)))
  }
}

#' Generate PUT Annotation Comments
#'
#' Analyzes source code files and generates suggested PUT annotation comments
#' based on detected inputs, outputs, and dependencies. This is similar to
#' how roxygen2 generates documentation skeletons.
#'
#' @param path Character string specifying the path to a file or directory
#' @param pattern Regex pattern for filtering files (e.g., `\\.R$` for R files only).
#'   The default, `NULL`, scans the file types with auto-detection, ignoring
#'   case (`APP.PY` and `makefile` too). A pattern you pass is matched as
#'   written, case included.
#' @param recursive Logical. Should subdirectories be searched recursively?
#'   Default: TRUE
#' @param output Character string specifying output destination:
#'   \itemize{
#'     \item "console" - Print to console (default)
#'     \item "raw" - Return as string without printing
#'     \item "clipboard" - Copy to clipboard (requires clipr package)
#'     \item "file" - Write to files with .put suffix
#'   }
#' @param insert Logical. If TRUE, insert each suggested annotation into its
#'   source file, after the file's header lines (a shebang, roxygen lines, and
#'   comment lines among its first three lines), and skip a file that already
#'   has a PUT annotation. The whole file is written again. Use with caution.
#'   Default: FALSE
#' @param style Character string specifying annotation style:
#'   \itemize{
#'     \item "single" - Single-line annotations
#'     \item "multiline" - Multiline annotations with backslash continuation
#'   }
#'   Default: "multiline"
#' @param exclude Character vector of regex patterns. Files whose full path
#'   matches any pattern are excluded. Default: NULL (no exclusion).
#' @param log_level Character string specifying log verbosity for this call.
#'   Overrides the global option \code{putior.log_level} when specified.
#'   Options: "DEBUG", "INFO", "WARN", "ERROR". See \code{\link{set_putior_log_level}}.
#' @param include_hidden Logical. Should a folder scan include files and
#'   folders whose names start with a dot, such as \code{.config/}? They are
#'   left out by default, as in \code{\link{list.files}()}. With \code{TRUE},
#'   folders such as \code{.git}, \code{.venv} and \code{.claude} are searched
#'   too, which can take long. \code{exclude}, for example
#'   \code{exclude = c("/\\\\.git/", "/\\\\.venv/")}, keeps their files from
#'   being read, but the folders are still searched. To scan one hidden folder
#'   only, give it as \code{path}.
#'   A path to a single file is read either way. With \code{insert = TRUE},
#'   annotations are inserted into these files too, and
#'   \code{output = "file"} writes its \code{.put} files next to them.
#'   Default: FALSE
#'
#' @return Invisibly returns a character vector of generated annotations.
#'   Side effects depend on the \code{output} parameter.
#'
#' @family auto-annotation
#' @export
#'
#' @examples
#' \dontrun{
#' # Print suggested annotations to console
#' put_generate("./analysis.R")
#'
#' # Copy to clipboard for easy pasting
#' put_generate("./scripts/", output = "clipboard")
#'
#' # Generate multiline style annotations
#' put_generate("./src/", style = "multiline")
#'
#' # Insert annotations directly into files (use with caution)
#' put_generate("./new_script.R", insert = TRUE)
#' }
#'
#' @seealso \code{\link{put_auto}} for direct workflow detection,
#'   \code{\link{put}} for extracting existing annotations
put_generate <- function(path,
                         pattern = NULL,
                         recursive = TRUE,
                         output = "console",
                         insert = FALSE,
                         style = "multiline",
                         exclude = NULL,
                         log_level = NULL,
                         include_hidden = FALSE) {
  # Default pattern covers languages with detection support, ignoring case
  if (is.null(pattern)) pattern <- default_file_pattern(detection_only = TRUE)
  ignore_case <- pattern_ignores_case(pattern)

  # Set log level for this call
  restore_log_level <- with_log_level(log_level)
  on.exit(restore_log_level(), add = TRUE)

  # Input validation
  validate_path_arg(path, "put_generate")

  valid_outputs <- c("console", "clipboard", "file", "raw")
  if (!output %in% valid_outputs) {
    stop(
      "Invalid output: '", output, "'\n",
      "Valid options: ", paste(valid_outputs, collapse = ", "), "\n",
      "Examples:\n",
      "  put_generate(path, output = \"console\")   # Print to screen\n",
      "  put_generate(path, output = \"clipboard\") # Copy to clipboard\n",
      "  put_generate(path, output = \"file\")      # Write to .put files\n",
      "  put_generate(path, output = \"raw\")       # Return as string",
      call. = FALSE
    )
  }

  valid_styles <- c("single", "multiline")
  if (!style %in% valid_styles) {
    stop(
      "Invalid style: '", style, "'\n",
      "Valid options: ", paste(valid_styles, collapse = ", "), "\n",
      "- single: One-line annotation format\n",
      "- multiline: Multi-line format with backslash continuation\n",
      "See putior_help(\"annotation\") for syntax examples.",
      call. = FALSE
    )
  }

  # Handle both files and directories
  scan_root <- NULL
  if (dir.exists(path)) {
    scan_root <- path
    files <- list_scan_files(path, pattern, recursive, ignore_case, include_hidden)
  } else {
    # Single file case — match basename like list.files() does
    if (!grepl(pattern, basename(path), ignore.case = ignore_case)) {
      warning("File does not match pattern ", describe_file_pattern(pattern), ": ", path,
              call. = FALSE)
      return(invisible(character(0)))
    }
    files <- path
  }

  # Apply exclusion patterns
  files <- filter_excluded_files(files, exclude)

  if (length(files) == 0) {
    warning("No files matching pattern ", describe_file_pattern(pattern), " found in: ", path,
            call. = FALSE)
    return(invisible(character(0)))
  }

  # Detect each file once. Number only the files that give an annotation,
  # as put_auto() does, so both suggest the same ids, and keep the ids
  # distinct in their Mermaid form too (a--b and a_b would merge there)
  # Warnings and messages name a file by its path below the scanned folder
  file_labels <- relative_scan_paths(files, scan_root)
  elements_by_file <- lapply(seq_along(files), function(file_index) {
    detect_workflow_elements(files[file_index], include_line_numbers = FALSE,
                             file_label = file_labels[file_index])
  })
  has_elements <- !vapply(elements_by_file, is.null, logical(1))
  node_ids <- rep(NA_character_, length(files))
  node_ids[has_elements] <- make_unique_ids(
    vapply(files[has_elements], auto_node_id, character(1), USE.NAMES = FALSE),
    key = sanitize_node_id
  )

  # Generate annotations for each file, with ids that differ between files
  all_annotations <- character()
  annotated_files <- character()

  for (file_index in which(has_elements)) {
    file <- files[[file_index]]
    annotation <- generate_annotation_for_file(file, style, node_id = node_ids[file_index],
                                               elements = elements_by_file[[file_index]],
                                               file_label = file_labels[file_index])
    if (!is.null(annotation) && nchar(annotation) > 0) {
      all_annotations <- c(all_annotations, annotation)
      annotated_files <- c(annotated_files, file)

      if (insert) {
        insert_annotation_into_file(file, annotation, file_label = file_labels[file_index])
      }
    }
  }

  # Handle output
  combined <- paste(all_annotations, collapse = "\n\n")

  switch(output,
    "console" = {
      cat(combined, "\n")
    },
    "raw" = {
      # Return as string without printing
    },
    "clipboard" = {
      copy_to_clipboard(
        content = combined,
        success_msg = "Annotations copied to clipboard"
      )
    },
    "file" = {
      # Write each annotation to a .put file next to the file it belongs to
      # (files without an annotation are skipped, so index by annotated file)
      for (i in seq_along(annotated_files)) {
        put_file <- paste0(annotated_files[i], ".put")
        writeLines(all_annotations[i], put_file)
        message("Annotations written to: ", put_file)
      }
    }
  )

  return(invisible(all_annotations))
}

#' Merge Manual and Auto-Detected Annotations
#'
#' Combines manually written PUT annotations with auto-detected workflow elements,
#' allowing flexible strategies for handling conflicts and supplementing information.
#'
#' @param path Character string specifying the path to a file or directory
#' @param pattern Regex pattern for filtering files (e.g., `\\.R$` for R files only).
#'   The default, `NULL`, scans the file types with auto-detection, ignoring
#'   case (`APP.PY` and `makefile` too). A pattern you pass is matched as
#'   written, case included.
#' @param recursive Logical. Should subdirectories be searched recursively?
#'   Default: TRUE
#' @param merge_strategy Character string specifying how to merge:
#'   \itemize{
#'     \item "manual_priority" - Manual annotations override auto-detected (default)
#'     \item "supplement" - Auto fills in missing input/output fields only
#'     \item "union" - Combine all detected I/O from both sources
#'   }
#' @param include_line_numbers Logical. Should line numbers be included?
#'   Default: FALSE
#' @param validate Logical. Should the manual annotations be validated for
#'   common issues, with the warnings that \code{\link{put}()} gives for
#'   them? Auto-detected nodes are not validated. Default: TRUE
#' @param exclude Character vector of regex patterns. Files whose full path
#'   matches any pattern are excluded. Default: NULL (no exclusion).
#' @param log_level Character string specifying log verbosity for this call.
#'   Overrides the global option \code{putior.log_level} when specified.
#'   Options: "DEBUG", "INFO", "WARN", "ERROR". See \code{\link{set_putior_log_level}}.
#' @param include_hidden Logical. Should a folder scan include files and
#'   folders whose names start with a dot, such as \code{.config/}? They are
#'   left out by default, as in \code{\link{list.files}()}. With \code{TRUE},
#'   folders such as \code{.git}, \code{.venv} and \code{.claude} are searched
#'   too, which can take long. \code{exclude}, for example
#'   \code{exclude = c("/\\\\.git/", "/\\\\.venv/")}, keeps their files from
#'   being read, but the folders are still searched. To scan one hidden folder
#'   only, give it as \code{path}.
#'   A path to a single file is read either way. Default: FALSE
#'
#' @return A data frame in the same format as \code{\link{put}()}, containing
#'   merged workflow information from both manual and auto-detected sources.
#'
#' @family auto-annotation
#' @export
#'
#' @examples
#' \dontrun{
#' # Merge with manual annotations taking priority
#' workflow <- put_merge("./src/")
#' put_diagram(workflow)
#'
#' # Supplement manual annotations with auto-detected I/O
#' workflow <- put_merge("./scripts/", merge_strategy = "supplement")
#'
#' # Combine all inputs/outputs from both sources
#' workflow <- put_merge("./analysis/", merge_strategy = "union")
#' }
#'
#' @seealso \code{\link{put}} for manual annotation extraction,
#'   \code{\link{put_auto}} for auto-detection
put_merge <- function(path,
                      pattern = NULL,
                      recursive = TRUE,
                      merge_strategy = "manual_priority",
                      include_line_numbers = FALSE,
                      validate = TRUE,
                      exclude = NULL,
                      log_level = NULL,
                      include_hidden = FALSE) {
  # Default pattern covers languages with detection support, ignoring case;
  # its mark goes on to put() and put_auto()
  if (is.null(pattern)) pattern <- default_file_pattern(detection_only = TRUE)

  # Set log level for this call
  restore_log_level <- with_log_level(log_level)
  on.exit(restore_log_level(), add = TRUE)

  # Input validation
  valid_strategies <- c("manual_priority", "supplement", "union")
  if (!merge_strategy %in% valid_strategies) {
    stop(
      "Invalid merge_strategy: '", merge_strategy, "'\n",
      "Valid options: ", paste(valid_strategies, collapse = ", "), "\n",
      "- manual_priority: Manual annotations override auto-detected\n",
      "- supplement: Auto fills in missing input/output fields only\n",
      "- union: Combine all detected I/O from both sources",
      call. = FALSE
    )
  }

  # Get manual annotations
  manual <- put(
    path = path,
    pattern = pattern,
    recursive = recursive,
    include_line_numbers = include_line_numbers,
    validate = validate,
    exclude = exclude,
    include_hidden = include_hidden
  )

  # Get auto-detected annotations
  auto <- put_auto(
    path = path,
    pattern = pattern,
    recursive = recursive,
    include_line_numbers = include_line_numbers,
    exclude = exclude,
    include_hidden = include_hidden
  )

  # If one is empty, return the other

  if (nrow(manual) == 0 && nrow(auto) == 0) {
    return(as_putior_workflow(empty_auto_result_df(include_line_numbers)))
  }

  if (nrow(manual) == 0) {
    return(auto)
  }

  if (nrow(auto) == 0) {
    return(manual)
  }

  # Merge based on strategy
  merged <- merge_annotations(manual, auto, merge_strategy)

  return(as_putior_workflow(merged))
}

# Internal helper functions

#' Detect workflow elements in a single file
#' @param file Path to source file
#' @param detect_inputs Whether to detect inputs
#' @param detect_outputs Whether to detect outputs
#' @param detect_dependencies Whether to detect dependencies
#' @param include_line_numbers Whether to include line numbers
#' @param file_label How the warning and the log name the file: put_auto()
#'   and put_generate() give its path below the scanned folder
#' @return Named list with workflow elements
#' @keywords internal
detect_workflow_elements <- function(file,
                                     detect_inputs = TRUE,
                                     detect_outputs = TRUE,
                                     detect_dependencies = TRUE,
                                     include_line_numbers = FALSE,
                                     file_label = basename(file)) {
  tryCatch({
    # Read file content
    lines <- readLines(file, warn = FALSE, encoding = "UTF-8")
    content <- paste(lines, collapse = "\n")

    # Resolve language from file path (supports extensionless files like Dockerfile)
    resolved <- resolve_language_from_file(file)
    file_ext <- resolved$ext
    language <- resolved$language

    if (is.null(language)) {
      putior_log("DEBUG", "Unsupported file extension '{file_ext}' for {file_label}")
      return(NULL)
    }

    putior_log("DEBUG", "Detected language '{language}' for {file_label}")

    # Get detection patterns
    patterns <- get_detection_patterns(language)

    # Detect elements
    inputs <- character()
    outputs <- character()
    dependencies <- character()
    input_lines <- integer()
    output_lines <- integer()

    if (detect_inputs) {
      input_result <- detect_files_from_patterns(content, lines, patterns$input)
      inputs <- input_result$files
      input_lines <- input_result$lines
      if (length(inputs) > 0) {
        putior_log("DEBUG", "Detected {length(inputs)} input(s) in {file_label}: {paste(inputs, collapse=', ')}")
      }
    }

    if (detect_outputs) {
      output_result <- detect_files_from_patterns(content, lines, patterns$output)
      outputs <- output_result$files
      output_lines <- output_result$lines
      if (length(outputs) > 0) {
        putior_log("DEBUG", "Detected {length(outputs)} output(s) in {file_label}: {paste(outputs, collapse=', ')}")
      }
    }

    if (detect_dependencies) {
      dep_result <- detect_files_from_patterns(content, lines, patterns$dependency)
      dependencies <- dep_result$files
      if (length(dependencies) > 0) {
        putior_log("DEBUG", "Detected {length(dependencies)} dependency(ies) in {file_label}")
      }
    }

    # Generate node ID and label from filename
    file_name <- basename(file)
    file_base <- tools::file_path_sans_ext(file_name)
    node_id <- auto_node_id(file)

    # Determine node type based on detected elements
    node_type <- infer_node_type(inputs, outputs)

    # Build result
    result <- list(
      file_name = file_name,
      file_path = file,
      file_type = file_ext,
      id = node_id,
      label = file_base,
      input = if (length(inputs) > 0) paste(unique(inputs), collapse = ",") else NA_character_,
      output = if (length(outputs) > 0) paste(unique(outputs), collapse = ",") else file_name,
      node_type = node_type,
      auto_detected = TRUE
    )

    if (include_line_numbers) {
      result$line_number <- 1L  # Node represents the whole file
    }

    return(result)

  }, error = function(e) {
    warning("Error processing ", file_label, ": ", e$message, call. = FALSE)
    return(NULL)
  })
}

#' Detect files from pattern list
#' @param content Full file content as single string
#' @param lines File content as line vector
#' @param pattern_list List of detection patterns
#' @return List with files and lines vectors
#' @keywords internal
detect_files_from_patterns <- function(content, lines, pattern_list) {
  files <- character()
  line_nums <- integer()

  for (pattern_def in pattern_list) {
    # Search each line for the pattern and extract file arguments
    for (i in seq_along(lines)) {
      line <- lines[i]

      if (grepl(pattern_def$regex, line, ignore.case = TRUE, perl = TRUE)) {
        # Found a match - now extract the file path from this line
        extracted <- extract_file_path_from_line(line, pattern_def)

        if (!is.null(extracted) && length(extracted) > 0) {
          for (file_path in extracted) {
            if (is_likely_file_path(file_path)) {
              files <- c(files, file_path)
              line_nums <- c(line_nums, i)
            }
          }
        }
      }
    }
  }

  list(files = unique(files), lines = unique(line_nums))
}

#' Extract file path from a line containing a matched function call
#' @param line The line containing the function call
#' @param pattern_def The pattern definition
#' @return Character vector of extracted file paths
#' @keywords internal
extract_file_path_from_line <- function(line, pattern_def) {
  files <- character()

  # Strategy 1: Extract all quoted strings from the line
  # This captures file paths in function arguments like read.csv("file.csv")
  quoted_pattern <- '["\']([^"\']+)["\']'
  matches <- gregexpr(quoted_pattern, line, perl = TRUE)

  if (matches[[1]][1] != -1) {
    matched_strings <- regmatches(line, matches)[[1]]
    for (match_str in matched_strings) {
      # Remove quotes
      file_path <- gsub('^["\']|["\']$', '', match_str)
      if (nchar(file_path) > 0) {
        files <- c(files, file_path)
      }
    }
  }

  return(files)
}

#' Check if a string looks like a file path
#' @param str String to check
#' @return Logical
#' @keywords internal
is_likely_file_path <- function(str) {
  if (is.null(str) || nchar(str) == 0) {
    return(FALSE)
  }

  # Check for file extension
  has_extension <- grepl("\\.[a-zA-Z0-9]{1,10}$", str)

  # Check for path separators
  has_path_sep <- grepl("[/\\\\]", str)

  # Check it's not too short or just an extension
  reasonable_length <- nchar(str) >= 3

  # Check it's not a URL (unless it's a file:// URL)
  not_url <- !grepl("^https?://|^ftp://", str, ignore.case = TRUE)

  # Check for common non-file patterns to exclude
  not_excluded <- !grepl("^(TRUE|FALSE|NULL|NA|NaN|Inf)$", str, ignore.case = TRUE)

  # Check if it's a known extensionless filename (e.g., Dockerfile), ignoring case
  is_known_filename <- is_mapped_filename(basename(str))

  return((has_extension || has_path_sep || is_known_filename) && reasonable_length && not_url && not_excluded)
}

#' Infer node type from inputs and outputs
#' @param inputs Detected input files
#' @param outputs Detected output files
#' @return Character string of node type
#' @keywords internal
infer_node_type <- function(inputs, outputs) {
  has_inputs <- length(inputs) > 0
  has_outputs <- length(outputs) > 0

  if (!has_inputs && has_outputs) {
    return("input")  # Data source/generator

  } else if (has_inputs && !has_outputs) {
    return("output")  # Final consumer
  } else if (has_inputs && has_outputs) {
    return("process")  # Transformation
  } else {
    return("process")  # Default
  }
}

# NOTE: ext_to_language() function has been moved to R/language_registry.R
# It now supports additional languages: JavaScript, TypeScript, C/C++, Java, Go, Rust, etc.

#' Generate annotation text for a single file
#' @param file Path to source file
#' @param style Annotation style ("single" or "multiline")
#' @param node_id Id to use instead of the one derived from the file name
#' @param elements Result of \code{detect_workflow_elements()} for the file,
#'   if already known; detected here when \code{NULL}
#' @param file_label How the header line and the warning name the file:
#'   put_generate() gives its path below the scanned folder
#' @return Annotation string
#' @keywords internal
generate_annotation_for_file <- function(file, style = "multiline", node_id = NULL,
                                         elements = NULL, file_label = basename(file)) {
  # Detect workflow elements
  if (is.null(elements)) {
    elements <- detect_workflow_elements(file, include_line_numbers = FALSE)
  }

  if (is.null(elements)) {
    return(NULL)
  }
  if (!is.null(node_id)) {
    elements$id <- node_id
  }

  # Build annotation parts
  file_name <- basename(file)
  resolved <- resolve_language_from_file(file)
  comment_prefix <- resolved$comment_prefix

  parts <- list()

  parts$id <- annotation_property("id", elements$id, file_label)
  parts$label <- annotation_property("label", elements$label, file_label)

  if (!is.na(elements$node_type) && elements$node_type != "") {
    parts$node_type <- annotation_property("node_type", elements$node_type, file_label)
  }

  if (!is.na(elements$input) && elements$input != "") {
    parts$input <- annotation_property("input", elements$input, file_label)
  }

  if (!is.na(elements$output) && elements$output != "" && elements$output != file_name) {
    parts$output <- annotation_property("output", elements$output, file_label)
  }

  # Format based on style, using the appropriate comment prefix
  if (style == "single") {
    annotation <- paste0(comment_prefix, "put ", paste(unlist(parts), collapse = ", "))
  } else {
    # Multiline format
    first_parts <- unlist(parts[c("id", "label")])
    annotation_lines <- c(
      paste0(comment_prefix, " Suggested annotations for: ", file_label),
      paste0(comment_prefix, "put ", paste(first_parts, collapse = ", "), ", \\")
    )

    remaining <- parts[!names(parts) %in% c("id", "label")]
    for (i in seq_along(remaining)) {
      if (i < length(remaining)) {
        annotation_lines <- c(annotation_lines, paste0(comment_prefix, "    ", remaining[[i]], ", \\"))
      } else {
        annotation_lines <- c(annotation_lines, paste0(comment_prefix, "    ", remaining[[i]]))
      }
    }

    annotation <- paste(annotation_lines, collapse = "\n")
  }

  return(annotation)
}

#' Write one property of a suggested annotation
#'
#' Uses double quotes, or single quotes when the value contains a double
#' quote, so that put() reads the value back unchanged (#91). A value with
#' both kinds of quote cannot be written; it is left out with a warning.
#' @param key Property name
#' @param value Property value
#' @param file_name How the warning names the file the annotation is for
#' @return \code{key:"value"} or \code{key:'value'}, or NULL
#' @noRd
annotation_property <- function(key, value, file_name) {
  if (!grepl('"', value, fixed = TRUE)) {
    return(paste0(key, ':"', value, '"'))
  }
  if (!grepl("'", value, fixed = TRUE)) {
    return(paste0(key, ":'", value, "'"))
  }
  warning("The suggested annotation for ", file_name, " leaves out its ", key,
          ", because the value contains both kinds of quote: ", value,
          call. = FALSE)
  NULL
}

#' Insert annotation at top of file
#' @param file Path to source file
#' @param annotation Annotation text to insert
#' @param file_label How the messages and the warning name the file:
#'   put_generate() gives its path below the scanned folder
#' @keywords internal
insert_annotation_into_file <- function(file, annotation, file_label = basename(file)) {
  tryCatch({
    # Read existing content
    content <- readLines(file, warn = FALSE, encoding = "UTF-8")

    # Resolve comment prefix from file path (supports extensionless files)
    resolved <- resolve_language_from_file(file)
    comment_prefix <- resolved$comment_prefix
    escaped_prefix <- gsub("([.|()\\^{}+$*?]|\\[|\\])", "\\\\\\1", comment_prefix)

    # Skip a file with a line that put() takes for an annotation, in a
    # single-line or in a block comment; a comment such as "# putative" or
    # "# put the results in a list" is none
    has_put <- length(find_put_lines(content, resolved$ext, escaped_prefix)$all) > 0

    if (has_put) {
      message("Skipping ", file_label, " - already has PUT annotation")
      return(invisible(NULL))
    }

    # Find insertion point (after any shebang or initial comments)
    # Build pattern to match header comments using the file's comment prefix
    header_comment_pattern <- sprintf("^%s", escaped_prefix)
    insert_line <- 1
    for (i in seq_along(content)) {
      line <- content[i]
      # Skip shebang, roxygen comments (R-specific), and file header comments
      if (grepl("^#!", line) ||
          grepl("^#'", line) ||
          (i <= 3 && grepl(header_comment_pattern, line))) {
        insert_line <- i + 1
      } else {
        break
      }
    }

    # Insert annotation, with a blank line between it and the lines before
    # and after it, where there are any. The header can be the whole file,
    # so the lines after it may be none. A blank line already after the
    # insertion point (spaces and tabs count as blank) is kept as the one
    # after the annotation, not doubled. The test reads bytes, so a line
    # that is not valid UTF-8 does not stop the insert
    before <- content[seq_len(insert_line - 1)]
    after <- content[seq_along(content) >= insert_line]
    new_content <- c(
      before,
      if (length(before) > 0) "",
      annotation,
      if (length(after) > 0 && grepl("[^ \t\r\n]", after[1], useBytes = TRUE)) "",
      after
    )

    # Write back
    writeLines(new_content, file)
    message("Inserted annotation into: ", file_label)

  }, error = function(e) {
    warning("Failed to insert annotation into ", file_label, ": ", e$message, call. = FALSE)
  })
}

#' Merge manual and auto-detected annotations
#' @param manual Data frame of manual annotations
#' @param auto Data frame of auto-detected annotations
#' @param strategy Merge strategy
#' @return Merged data frame
#' @keywords internal
merge_annotations <- function(manual, auto, strategy) {
  # Ensure auto_detected column exists
  if (!"auto_detected" %in% names(manual)) {
    manual$auto_detected <- FALSE
  }
  if (!"auto_detected" %in% names(auto)) {
    auto$auto_detected <- TRUE
  }

  # Get all column names
  all_cols <- union(names(manual), names(auto))

  # Add missing columns to both
  for (col in setdiff(all_cols, names(manual))) {
    manual[[col]] <- NA
  }
  for (col in setdiff(all_cols, names(auto))) {
    auto[[col]] <- NA
  }

  # Reorder columns
  manual <- manual[, all_cols]
  auto <- auto[, all_cols]

  # Match manual and auto rows by file path, so that two files with the same
  # name in different folders are not mixed up. put() and put_auto() always
  # set file_path; if either side lacks a path for any row, both sides are
  # matched by file name, because a path never equals a bare file name
  has_all_paths <- function(rows) {
    "file_path" %in% names(rows) && !any(is.na(rows$file_path) | rows$file_path == "")
  }
  key_column <- if (has_all_paths(manual) && has_all_paths(auto)) "file_path" else "file_name"
  manual_keys <- manual[[key_column]]
  auto_keys <- auto[[key_column]]

  switch(strategy,
    "manual_priority" = {
      # Keep manual annotations, add auto-detected for files without manual annotations
      manual_files <- manual_keys
      auto_new <- auto[!auto_keys %in% manual_files, ]
      result <- rbind(manual, auto_new)
    },
    "supplement" = {
      # For files with manual annotations, fill in missing input/output from auto
      manual_files <- manual_keys
      for (i in seq_len(nrow(manual))) {
        file_name <- manual$file_name[i]
        auto_row <- auto[auto_keys == manual_keys[i], ]

        if (nrow(auto_row) > 0) {
          # Supplement missing input
          if ((is.na(manual$input[i]) || manual$input[i] == "") &&
              !is.na(auto_row$input[1]) && auto_row$input[1] != "") {
            manual$input[i] <- auto_row$input[1]
          }
          # Supplement missing output
          if ((is.na(manual$output[i]) || manual$output[i] == manual$file_name[i]) &&
              !is.na(auto_row$output[1]) && auto_row$output[1] != "" &&
              auto_row$output[1] != file_name) {
            manual$output[i] <- auto_row$output[1]
          }
        }
      }

      # Add auto-detected for files without manual annotations
      auto_new <- auto[!auto_keys %in% manual_files, ]
      result <- rbind(manual, auto_new)
    },
    "union" = {
      # Combine all I/O from both sources
      manual_files <- manual_keys

      for (i in seq_len(nrow(manual))) {
        auto_row <- auto[auto_keys == manual_keys[i], ]

        if (nrow(auto_row) > 0) {
          # Union inputs
          manual_inputs <- if (!is.na(manual$input[i])) {
            strsplit(manual$input[i], ",")[[1]]
          } else {
            character()
          }
          auto_inputs <- if (!is.na(auto_row$input[1])) {
            strsplit(auto_row$input[1], ",")[[1]]
          } else {
            character()
          }
          all_inputs <- unique(trimws(c(manual_inputs, auto_inputs)))
          if (length(all_inputs) > 0) {
            manual$input[i] <- paste(all_inputs, collapse = ",")
          }

          # Union outputs
          manual_outputs <- if (!is.na(manual$output[i])) {
            strsplit(manual$output[i], ",")[[1]]
          } else {
            character()
          }
          auto_outputs <- if (!is.na(auto_row$output[1])) {
            strsplit(auto_row$output[1], ",")[[1]]
          } else {
            character()
          }
          all_outputs <- unique(trimws(c(manual_outputs, auto_outputs)))
          if (length(all_outputs) > 0) {
            manual$output[i] <- paste(all_outputs, collapse = ",")
          }
        }
      }

      # Add auto-detected for files without manual annotations
      auto_new <- auto[!auto_keys %in% manual_files, ]
      result <- rbind(manual, auto_new)
    }
  )

  rownames(result) <- NULL
  dedupe_auto_ids(result)
}

#' Give auto-detected rows ids that no manual row uses
#'
#' put() gives annotations without an id the fallback ids node_1, node_2, ...,
#' and put_auto() derives ids from file names, so a file named node_1.R (or
#' 1.R, which becomes node_1 in Mermaid) would share an id with a manual
#' annotation and the diagram would merge them (#74). Auto rows whose id is
#' already used, also in its Mermaid form, get a suffix that no other row
#' uses; manual ids and auto ids without a clash never change.
#' @param result Merged workflow with an \code{auto_detected} column
#' @return The workflow with unique auto-detected ids
#' @noRd
dedupe_auto_ids <- function(result) {
  is_auto <- !is.na(result$auto_detected) & result$auto_detected
  id_keys <- vapply(as.character(result$id), sanitize_node_id, character(1),
                    USE.NAMES = FALSE)
  taken_keys <- id_keys[!is_auto]
  for (row_index in which(is_auto)) {
    if (id_keys[row_index] %in% taken_keys) {
      suffix_number <- 2L
      repeat {
        candidate <- paste0(result$id[row_index], "_", suffix_number)
        if (!sanitize_node_id(candidate) %in% c(taken_keys, id_keys)) break
        suffix_number <- suffix_number + 1L
      }
      result$id[row_index] <- candidate
    }
    taken_keys <- c(taken_keys, sanitize_node_id(result$id[row_index]))
  }
  result
}

#' Create empty result data frame for put_auto
#' @param include_line_numbers Whether to include line_number column
#' @return Empty data frame with correct structure
#' @keywords internal
empty_auto_result_df <- function(include_line_numbers = FALSE) {
  cols <- list(
    file_name = character(),
    file_path = character(),
    file_type = character(),
    id = character(),
    label = character(),
    input = character(),
    output = character(),
    node_type = character(),
    auto_detected = logical()
  )

  if (include_line_numbers) {
    cols$line_number <- integer()
  }

  data.frame(cols, stringsAsFactors = FALSE)
}

#' Node id that put_auto() and put_generate() derive from a file name
#' @param file Path to a source file
#' @return Lower-case base name without extension, with characters other than
#'   letters, digits and underscores replaced by underscores
#' @noRd
auto_node_id <- function(file) {
  gsub("[^a-zA-Z0-9_]", "_", tolower(tools::file_path_sans_ext(basename(file))))
}

#' Make ids unique by adding a numeric suffix to repeats
#'
#' The first occurrence keeps its id; later ones get \code{_2}, \code{_3}, ...,
#' skipping any id that another element already has. Ids are compared by
#' \code{key(id)}, so with \code{key = sanitize_node_id} two ids that become
#' the same Mermaid id count as repeats.
#' @param ids Character vector of ids
#' @param key Function that maps an id to the form in which ids are compared
#' @return Character vector of the same length without duplicates
#' @noRd
make_unique_ids <- function(ids, key = identity) {
  unique_ids <- ids
  id_keys <- vapply(ids, key, character(1), USE.NAMES = FALSE)
  assigned_keys <- id_keys[seq_len(min(1L, length(ids)))]
  for (id_index in seq_along(ids)[-1]) {
    if (id_keys[id_index] %in% assigned_keys) {
      suffix_number <- 2L
      repeat {
        candidate <- paste0(ids[id_index], "_", suffix_number)
        if (!key(candidate) %in% c(assigned_keys, id_keys)) break
        suffix_number <- suffix_number + 1L
      }
      unique_ids[id_index] <- candidate
    }
    assigned_keys <- c(assigned_keys, key(unique_ids[id_index]))
  }
  unique_ids
}
