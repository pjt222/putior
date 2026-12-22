# put id:"put_entry", label:"Entry Point - Scan Files", node_type:"start", output:"workflow_data.rds"
#' Scan Source Files for PUT Annotations
#'
#' Scans source files in a directory for PUT annotations that define workflow
#' nodes, inputs, outputs, and metadata. Supports multiple programming languages
#' with their native comment syntax, including single-line and multiline formats.
#'
#' @param path Character string specifying the path to the folder containing files,
#'   or path to a single file
#' @param pattern Regex pattern for filtering files (e.g., `\\.R$` for R files only).
#'   The default, `NULL`, scans every supported file type, ignoring case
#'   (`APP.PY`, `query.SQL` and `makefile` too). A pattern you pass is matched
#'   as written, case included.
#' @param recursive Logical. Should subdirectories be searched recursively?
#'   Default: TRUE
#' @param include_line_numbers Logical. Should line numbers be included in output?
#'   Default: FALSE
#' @param validate Logical. Should annotations be validated for common issues?
#'   Default: TRUE
#' @param exclude Character vector of regex patterns. Files whose full path
#'   matches any pattern are excluded from scanning. Default: NULL (no exclusion).
#'   Example: \code{exclude = c("_meta\\\\.R$", "deprecated/")}
#' @param log_level Character string specifying log verbosity for this call.
#'   Overrides the global option \code{putior.log_level} when specified.
#'   Options: "DEBUG", "INFO", "WARN", "ERROR". See \code{\link{set_putior_log_level}}.
#' @param include_hidden Logical. Should a folder scan include files and
#'   folders whose names start with a dot, such as \code{.github/}? They are
#'   left out by default, as in \code{\link{list.files}()}. With \code{TRUE},
#'   folders such as \code{.git}, \code{.venv} and \code{.claude} are searched
#'   too, which can take long. \code{exclude}, for example
#'   \code{exclude = c("/\\\\.git/", "/\\\\.venv/")}, keeps their files from
#'   being read, but the folders are still searched. To scan one hidden folder
#'   only, give it as \code{path}.
#'   A path to a single file is read either way. Default: FALSE
#'
#' @return A data frame containing file names and all properties found in annotations.
#'   Always includes columns: file_name, file_type, and any properties found in
#'   PUT annotations (typically: id, label, node_type, input, output).
#'   Annotations without an \code{id} get one: a UUID when the uuid package is
#'   installed, otherwise \code{node_1}, \code{node_2}, and so on.
#'   Valid \code{node_type} values: \code{"input"}, \code{"process"} (default),
#'   \code{"output"}, \code{"decision"}, \code{"start"}, \code{"end"}.
#'   An additional type \code{"artifact"} is used internally by \code{put_diagram()}
#'   for data file nodes and should not be set manually.
#'   If include_line_numbers is TRUE, also includes line_number.
#'   Note: If output is not specified in an annotation, it defaults to the file name.
#'
#' @section Supported Languages:
#' PUT annotations work with any language by using the appropriate comment prefix:
#' \itemize{
#'   \item **Hash (#)**: R, Python, Shell, Julia, Ruby, Perl, YAML
#'   \item **Dash (--)**: SQL, Lua, Haskell
#'   \item **Slash (//)**: JavaScript, TypeScript, C/C++, Java, Go, Rust, Swift, Kotlin, C#
#'   \item **Percent (%)**: MATLAB, LaTeX
#' }
#'
#' @section PUT Annotation Syntax:
#' PUT annotations can be written in single-line or multiline format.
#' The comment prefix is determined automatically by file extension.
#'
#' **Single-line format (various languages):**
#' \preformatted{
#' # put id:"node1", label:"Process"       # R/Python
#' --put id:"node1", label:"Query"        -- SQL
#' //put id:"node1", label:"Handler"      // JavaScript
#' %put id:"node1", label:"Compute"       % MATLAB
#' }
#'
#' **Multiline format:** Use backslash (\\) for line continuation
#' \preformatted{
#' # put id:"node1", label:"Process Data", \\
#' #    input:"data.csv", \\
#' #    output:"result.csv"
#' }
#'
#' **Benefits of multiline format:**
#' \itemize{
#'   \item Compliance with code style guidelines (styler, lintr)
#'   \item Improved readability for complex workflows
#'   \item Easier maintenance of long file lists
#'   \item Better code organization and documentation
#' }
#'
#' **Syntax rules:**
#' \itemize{
#'   \item End lines with backslash (\\) to continue. A line without one
#'     (other than an empty comment line) ends the annotation, and \code{put()} warns (with
#'     \code{validate = TRUE}) when the next non-blank line has the comment
#'     marker and starts with a property (key:"value"): that line is not
#'     read as part of the annotation
#'   \item Each continuation line must start with the appropriate comment marker;
#'     a line without it ends the annotation, and \code{put()} warns (with
#'     \code{validate = TRUE}). A blank line ends it too, with a warning only
#'     when the next non-blank line starts with a property (key:"value"),
#'     with or without the marker
#'   \item Properties are automatically joined with proper comma separation
#'   \item Works with all PUT formats: prefix+put, prefix + put, prefix+put|, prefix+put:
#' }
#'
#' @family core-workflow
#' @export
#'
#' @examples
#' \dontrun{
#' # Scan a directory for workflow annotations (recursive by default)
#' workflow <- put("./src/")
#'
#' # Scan top-level only (opt out of recursion)
#' workflow <- put("./project/", recursive = FALSE)
#'
#' # Scan a single file
#' workflow <- put("./script.R")
#'
#' # Include line numbers for debugging
#' workflow <- put("./src/", include_line_numbers = TRUE)
#'
#' # Scan JavaScript/TypeScript files
#' workflow <- put("./frontend/", pattern = "\\.(js|ts|jsx|tsx)$")
#'
#' # Scan SQL files
#' workflow <- put("./sql/", pattern = "\\.sql$")
#'
#' # Single-line PUT annotations (various languages):
#' # R/Python: # put id:"load_data", label:"Load Dataset"
#' # SQL:      --put id:"query", label:"Execute Query"
#' # JS/TS:    //put id:"handler", label:"API Handler"
#' # MATLAB:   %put id:"compute", label:"Compute Results"
#' #
#' # Multiline PUT annotations work the same across languages:
#' # # put id:"complex_process", label:"Complex Processing", \
#' # #    input:"file1.csv,file2.csv", \
#' # #    output:"results.csv"
#' #
#' # --put id:"etl_job", label:"ETL Process", \
#' # --    input:"source_table", \
#' # --    output:"target_table"
#' }
put <- function(path,
                pattern = NULL,
                recursive = TRUE,
                include_line_numbers = FALSE,
                validate = TRUE,
                exclude = NULL,
                log_level = NULL,
                include_hidden = FALSE) {
  # Set log level for this call if specified
  restore_log_level <- with_log_level(log_level)
  on.exit(restore_log_level(), add = TRUE)

  # Default pattern covers all supported languages, ignoring case
  if (is.null(pattern)) pattern <- default_file_pattern(detection_only = FALSE)
  ignore_case <- pattern_ignores_case(pattern)

  putior_log("INFO", "Starting PUT annotation scan")
  putior_log("DEBUG", "Scan parameters: path='{path}', pattern='{pattern}', recursive={recursive}")

  # Input validation
  validate_path_arg(path, "put")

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
      return(as_putior_workflow(empty_result_df(include_line_numbers)))
    }
    files <- path
  }

  # Apply exclusion patterns
  files <- filter_excluded_files(files, exclude)

  if (length(files) == 0) {
    pattern_label <- describe_file_pattern(pattern)
    putior_log("WARN", "No files matching pattern {pattern_label} found in: {path}")
    warning(
      "No files matching pattern ", pattern_label, " found in: ", path, "\n",
      "Check that:\n",
      "- The directory contains source files with the expected extensions\n",
      "- The pattern matches your file types (default covers all supported extensions)\n",
      "- To limit: pattern = \"\\\\.R$\" or see get_supported_extensions()",
      call. = FALSE
    )
    return(as_putior_workflow(empty_result_df(include_line_numbers)))
  }

  # Warnings and the log name a file by its path below the scanned folder,
  # so that files with the same name in different folders can be told apart
  file_labels <- relative_scan_paths(files, scan_root)
  putior_log("INFO", "Found {length(files)} file(s) to scan")
  putior_log("DEBUG", "Files: {paste(file_labels, collapse=', ')}")

  # Process files
  results <- list()
  processing_errors <- character()

  for (file_index in seq_along(files)) {
    file <- files[file_index]
    putior_log("DEBUG", "Processing file: {file_labels[file_index]}")
    file_result <- process_single_file(file, include_line_numbers, validate,
                                       file_label = file_labels[file_index])

    if (is.character(file_result)) {
      # Error occurred
      processing_errors <- c(processing_errors, file_result)
    } else if (length(file_result) > 0) {
      # Valid results found
      results <- c(results, file_result)
    }
  }

  # Report any errors
  if (length(processing_errors) > 0) {
    warning("Errors processing files:\n", paste(processing_errors, collapse = "\n"),
            call. = FALSE)
  }

  # Convert results to data frame
  if (length(results) > 0) {
    results <- fill_missing_ids(results)
    df <- convert_results_to_df(results, include_line_numbers)

    # Check for duplicate IDs if validation is enabled
    if (validate && "id" %in% names(df)) {
      # An empty id (id:"") has a warning of its own, from validation
      duplicate_ids <- unique(df$id[duplicated(df$id) & !is.na(df$id) & nzchar(df$id)])
      if (length(duplicate_ids) > 0) {
        putior_log("WARN", "Duplicate node IDs found: {paste(duplicate_ids, collapse=', ')}")
        # Where each annotation starts. The rows of df are in the order of
        # results, which carry the lines.
        annotation_places <- paste(
          relative_scan_paths(df$file_path, scan_root), "line",
          vapply(results, function(annotation) {
            attr(annotation, "source_line") %||% NA_integer_
          }, integer(1))
        )
        warning(
          format_duplicate_id_warning(
            duplicate_ids,
            lapply(duplicate_ids, function(duplicate_id) {
              annotation_places[!is.na(df$id) & df$id == duplicate_id]
            })
          ),
          call. = FALSE
        )
      }
    }

    putior_log("INFO", "Scan complete: found {nrow(df)} workflow node(s) in {length(files)} file(s)")
    return(as_putior_workflow(df))
  } else {
    putior_log("INFO", "Scan complete: no PUT annotations found in {length(files)} file(s)")
    as_putior_workflow(empty_result_df(include_line_numbers))
  }
}

#' Name scanned files by their path below the scanned folder
#'
#' put()'s warning about repeated ids names files this way: two files with
#' the same name in different folders can be told apart, and the path to the
#' scanned folder, which the caller gave, is not repeated.
#'
#' @param file_paths File paths as \code{list.files(scan_root, full.names =
#'   TRUE)} returns them: the folder as given (a leading tilde expanded), a
#'   separator unless the folder ends in one, then the path below the folder
#' @param scan_root The scanned folder as given to put(), or NULL when a
#'   single file was scanned
#' @param windows Read a backslash as a separator too, as Windows does
#' @return For each file its path below \code{scan_root}, with "/" between
#'   its parts; its base name when there is no scanned folder, the file is
#'   not below it, or its path is not valid in the session's encoding
#' @noRd
relative_scan_paths <- function(file_paths, scan_root = NULL,
                                windows = .Platform$OS.type == "windows") {
  separator <- if (windows) "[/\\\\]" else "/"
  # R's character functions stop with an error at a path that is not valid
  # in the session's encoding, such as a folder named in Latin-1 on a UTF-8
  # system, and a few byte sequences that the C library counts as characters
  # are still not valid UTF-8 (the ACP server cannot send them). Such a file
  # keeps its base name, which basename() finds byte by byte, so that the
  # scan goes on as before.
  readable <- !is.na(nchar(file_paths, allowNA = TRUE)) & validEnc(file_paths)
  shown_paths <- basename(file_paths)
  shown_paths[readable] <- sub(paste0("^.*", separator), "", file_paths[readable])
  # A scanned folder that cannot be read leaves every path below it unread
  # too; it is checked only because sub() below would stop at it
  if (is.null(scan_root) || is.na(nchar(scan_root, allowNA = TRUE))) {
    return(shown_paths)
  }

  root <- sub(paste0(separator, "+$"), "", path.expand(scan_root))
  readable_paths <- file_paths[readable]
  below_root <- substring(readable_paths, nchar(root) + 1L)
  relative_paths <- sub(paste0("^", separator, "+"), "", below_root)
  if (windows) {
    relative_paths <- gsub("\\", "/", relative_paths, fixed = TRUE)
  }
  is_below_root <- startsWith(readable_paths, root) & grepl(paste0("^", separator), below_root)
  shown_paths[readable][is_below_root] <- relative_paths[is_below_root]
  shown_paths
}

# The size put()'s warning about repeated ids aims at, in bytes. R prints at
# most getOption("warning.length") bytes of a warning (1000 unless changed),
# and the MCP and ACP servers cut each warning at 1,000 characters
# (.MAX_WARNING_CHARACTERS), so a longer message loses its end: the advice.
.DUPLICATE_ID_WARNING_BYTES <- 900L

# The places listed for one repeated id; the others are counted
.DUPLICATE_ID_MAX_PLACES <- 5L

#' Word put()'s warning about repeated ids
#'
#' The first line names the ids, one line for each id lists where it is used,
#' and the advice follows. To stay within \code{.DUPLICATE_ID_WARNING_BYTES},
#' the ids are listed in order until the first that does not fit; it and the
#' ids after it are counted on the first line instead, even when a later one
#' would fit. An id's places beyond \code{.DUPLICATE_ID_MAX_PLACES} are counted
#' too. The first id is always listed, with at least two of its places (fewer
#' than five only when five do not fit), so one very long id or path still
#' makes the message longer than that.
#'
#' @param duplicate_ids The repeated ids, each once
#' @param places_by_id For each id, in the same order, where it is used (each
#'   place as "<file> line <n>")
#' @return The warning message (one string)
#' @noRd
format_duplicate_id_warning <- function(duplicate_ids, places_by_id) {
  place_line <- function(id_index, max_places = .DUPLICATE_ID_MAX_PLACES) {
    places <- places_by_id[[id_index]]
    shown_places <- utils::head(places, max_places)
    hidden_count <- length(places) - length(shown_places)
    paste0(
      "  ", duplicate_ids[id_index], ": ", paste(shown_places, collapse = ", "),
      if (hidden_count > 0) {
        paste0(", and ", hidden_count, if (hidden_count == 1L) " more place" else " more places")
      }
    )
  }
  # The message for the first ids, as many as there are place lines
  build_message <- function(place_lines) {
    hidden_count <- length(duplicate_ids) - length(place_lines)
    paste(c(
      paste0(
        "Duplicate node IDs found: ",
        paste(duplicate_ids[seq_along(place_lines)], collapse = ", "),
        if (hidden_count > 0) paste0(", and ", hidden_count, " more")
      ),
      place_lines,
      "Each node must have a unique ID within the workflow.",
      "Solutions:",
      "- Use unique 'id' values in your PUT annotations",
      "- Omit 'id' to have one generated automatically"
    ), collapse = "\n")
  }
  fits <- function(place_lines) {
    nchar(build_message(place_lines), type = "bytes") <= .DUPLICATE_ID_WARNING_BYTES
  }

  place_lines <- vapply(seq_along(duplicate_ids), place_line, character(1))
  # The first id alone can be too long: then fewer of its places are listed,
  # before any further id is tried
  max_places <- .DUPLICATE_ID_MAX_PLACES
  while (max_places > 2L && !fits(place_lines[1L])) {
    max_places <- max_places - 1L
    place_lines[1L] <- place_line(1L, max_places)
  }

  # Each further id makes the message longer, so the first that does not fit
  # ends the list
  shown_count <- 1L
  while (shown_count < length(duplicate_ids) && fits(place_lines[seq_len(shown_count + 1L)])) {
    shown_count <- shown_count + 1L
  }
  build_message(place_lines[seq_len(shown_count)])
}

#' Collect a possibly multiline PUT annotation starting at a given line
#'
#' If the line ends with backslash, collects continuation lines following the
#' same comment prefix. Returns the fully assembled annotation string, with
#' the line that ended it if that line lost its comment prefix.
#'
#' @param lines Character vector of all file lines
#' @param start_idx Index of the PUT annotation line
#' @param escaped_prefix Regex-escaped comment prefix (e.g., "\\#", "\\/\\/")
#' @param comment_pattern Regex matching any comment line
#' @param put_pattern Regex matching a PUT annotation line
#' @param file_label File name for log messages
#' @return A list: \code{content}, the assembled single-line annotation
#'   string; \code{lost_line}, the index of a line without the comment
#'   prefix that followed a continuation backslash and so ended the
#'   annotation with something lost (\code{NA} otherwise, also for a blank
#'   line that no property line follows); \code{lost_is_blank}, TRUE when
#'   that line is blank; \code{backslash_line}, the index of the last
#'   line read that ends with a continuation backslash; and
#'   \code{closing_line}, the index of the annotation's last line when that
#'   line does not end with a continuation backslash (\code{NA} when the
#'   annotation ended another way: at the next annotation, at a line without
#'   the comment prefix, at a line that is not valid UTF-8, or at the end of
#'   the file)
#' @noRd
collect_multiline_annotation <- function(lines, start_idx, escaped_prefix,
                                         comment_pattern, put_pattern,
                                         file_label = "") {
  full_content <- strip_comment_before_continuation(lines[start_idx])
  lost_line <- NA_integer_
  lost_is_blank <- FALSE
  backslash_line <- start_idx
  closing_line <- NA_integer_

  if (!grepl("\\\\\\s*$", full_content)) {
    return(list(content = full_content, lost_line = lost_line,
                lost_is_blank = lost_is_blank, backslash_line = backslash_line,
                closing_line = start_idx))
  }

  putior_log("DEBUG", "Multiline annotation detected at line {start_idx} in {file_label}")
  has_continuation <- TRUE
  current_idx <- start_idx

  while (has_continuation && current_idx < length(lines)) {
    full_content <- sub("\\\\\\s*$", " ", full_content)
    current_idx <- current_idx + 1L

    if (current_idx > length(lines)) break
    if (grepl(put_pattern, lines[current_idx])) break

    continuation_line <- lines[current_idx]
    # A line without the comment prefix ends the annotation; the caller
    # warns, because it and any continued lines after it are lost. A blank
    # line ends it too, with a warning only when the next non-blank line
    # starts like a property (key:"value", with or without the prefix): a
    # heuristic for a continued line that the blank line cut off. Code or a
    # comment shaped like key:"value" warns too, and a property after a
    # comment after the blank line is lost without a warning.
    # A line that is not valid in its encoding ends it as well. validEnc()
    # finds it, because grepl() can match such a line in R 4.1 and 4.2; see
    # find_put_lines().
    if (!validEnc(continuation_line) || !grepl(comment_pattern, continuation_line)) {
      # One that has the prefix ends the annotation without a warning, as
      # before: joining it in would make the steps after this one fail on
      # its bytes.
      if (grepl(comment_pattern, continuation_line, useBytes = TRUE)) break
      lost_is_blank <- grepl("^\\s*$", continuation_line, useBytes = TRUE)
      if (!lost_is_blank ||
          !is.na(next_property_line(lines, current_idx, escaped_prefix, put_pattern))) {
        lost_line <- current_idx
      }
      break
    }

    continuation <- strip_comment_before_continuation(
      sub(sprintf("^\\s*%s\\s*", escaped_prefix), "", continuation_line),
      after_value = TRUE
    )
    # A line that is only a comment is skipped when it continues, and ends
    # the annotation otherwise, as before (#91). Joined in, it would start a
    # comment that cuts every line after it.
    if (grepl("^\\s*(#|--|//|%)", continuation)) {
      if (!grepl("\\\\\\s*$", continuation_line)) {
        closing_line <- current_idx
        break
      }
      backslash_line <- current_idx
      next
    }

    if (nchar(trimws(continuation)) > 0) {
      if (!grepl("^\\s*,", continuation)) {
        full_content <- paste0(full_content, ", ", trimws(continuation))
      } else {
        full_content <- paste0(full_content, trimws(continuation))
      }
    }

    if (nchar(trimws(continuation)) > 0 || grepl("\\\\\\s*$", continuation_line)) {
      has_continuation <- grepl("\\\\\\s*$", continuation_line)
      if (!has_continuation) closing_line <- current_idx
    }
    # An empty comment line without a backslash passes the continuation on,
    # so the backslash that reaches a lost line can be further up
    if (grepl("\\\\\\s*$", continuation_line)) backslash_line <- current_idx
  }

  # A backslash on the file's last line continues into nothing; left in
  # place, it made the last property unreadable (#91)
  list(content = sub("\\\\\\s*$", "", full_content), lost_line = lost_line,
       lost_is_blank = !is.na(lost_line) && lost_is_blank,
       backslash_line = backslash_line, closing_line = closing_line)
}

#' Find the property line that follows a line
#'
#' @param lines Character vector of all file lines
#' @param after_idx Index of the line to look after: a blank line that
#'   follows a continuation backslash, or the last line of an annotation
#' @param escaped_prefix Regex-escaped comment prefix
#' @param put_pattern Regex matching a PUT annotation line
#' @param prefix_required TRUE when only a line with the comment prefix
#'   counts
#' @return The index of the next non-blank line after \code{after_idx} when
#'   that line, with or without the comment prefix, starts with a
#'   key:"value" pair and does not start a new annotation; \code{NA}
#'   otherwise. The key is a word without spaces: a phrase before the
#'   colon, as in \code{# Next step: "clean"}, does not count, but a single
#'   word followed by a colon and a quote, as in \code{# Note: "x"}, does.
#' @noRd
next_property_line <- function(lines, after_idx, escaped_prefix, put_pattern,
                               prefix_required = FALSE) {
  # useBytes: sub() fails on a line that is not valid UTF-8 (a Latin-1
  # script), and the failure would drop every annotation in the file
  next_idx <- as.integer(after_idx) + 1L
  while (next_idx <= length(lines) &&
         grepl("^\\s*$", lines[next_idx], useBytes = TRUE)) {
    next_idx <- next_idx + 1L
  }
  if (next_idx > length(lines) ||
      grepl(put_pattern, lines[next_idx], useBytes = TRUE)) {
    return(NA_integer_)
  }
  prefix_pattern <- sprintf("^\\s*%s", escaped_prefix)
  if (prefix_required &&
      !grepl(prefix_pattern, lines[next_idx], useBytes = TRUE)) {
    return(NA_integer_)
  }
  candidate <- sub(prefix_pattern, "", lines[next_idx], useBytes = TRUE)
  is_property <- grepl("^\\s*,?\\s*[^\\s,:\"']+\\s*:\\s*[\"']", candidate,
                       perl = TRUE, useBytes = TRUE)
  if (is_property) next_idx else NA_integer_
}

#' Describe a property line that follows a finished annotation
#'
#' An annotation ends at the first of its lines without a continuation
#' backslash. When the next non-blank line has the comment prefix and starts
#' with a key:"value" pair, the backslash was probably forgotten: that line
#' and the lines after it are not read. A comment that is shaped like a
#' property gets the same issue, because the two cannot be told apart.
#'
#' @param lines Character vector of all file lines
#' @param closing_line Index of the annotation's last line when it does not
#'   end with a continuation backslash, or \code{NA}
#' @param escaped_prefix Regex-escaped comment prefix
#' @param put_pattern Regex matching a PUT annotation line
#' @param comment_prefix The file's comment prefix, as written (e.g. "#")
#' @return A validation issue (one string), or \code{character()} when no
#'   property line follows
#' @noRd
missing_backslash_issue <- function(lines, closing_line, escaped_prefix,
                                    put_pattern, comment_prefix) {
  if (is.na(closing_line)) {
    return(character())
  }
  property_line <- next_property_line(lines, closing_line, escaped_prefix,
                                      put_pattern, prefix_required = TRUE)
  if (is.na(property_line)) {
    return(character())
  }
  blank_count <- property_line - closing_line - 1L
  paste0(
    "Line ", closing_line, " does not end with `\\`, so the annotation ends ",
    "there, but line ", property_line, " starts with `", comment_prefix,
    "` and a property (key:\"value\"): line ", property_line, " and the ",
    "lines after it are not read as part of the annotation. End line ",
    closing_line, " with `\\`",
    if (blank_count == 1L) " and remove the blank line between them",
    if (blank_count > 1L) " and remove the blank lines between them",
    " if line ", property_line, " belongs to the annotation."
  )
}

#' Describe a continued line that lost its comment prefix
#'
#' @param lost_line Index of the line without the comment prefix that ended
#'   a multiline annotation, or \code{NA}
#' @param backslash_line Index of the line whose continuation backslash
#'   reached it
#' @param comment_prefix The file's comment prefix, as written (e.g. "#")
#' @param lost_is_blank TRUE when the lost line is blank
#' @return A validation issue (one string), or \code{character()} for
#'   \code{NA}
#' @noRd
lost_continuation_issue <- function(lost_line, backslash_line, comment_prefix,
                                    lost_is_blank = FALSE) {
  if (is.na(lost_line)) {
    return(character())
  }
  if (lost_is_blank) {
    problem <- paste0("line ", lost_line, " is blank")
    remedy <- paste0("Remove the blank line and start each continued line with `",
                     comment_prefix, "`, or remove that `\\`.")
  } else {
    problem <- paste0("line ", lost_line, " does not start with `", comment_prefix, "`")
    remedy <- paste0("Start each continued line with `", comment_prefix,
                     "`, or remove that `\\`.")
  }
  paste0(
    "The `\\` at the end of line ", backslash_line, " continues the annotation, ",
    "but ", problem, ", so the annotation ends before it: line ", lost_line,
    " and the lines after it are not read as part of the annotation. ", remedy
  )
}

#' Remove a comment between the values and the continuation backslash
#'
#' The lines of a multiline annotation are joined before they are parsed, so
#' a comment on a line that ends with a continuation \code{\\} would cut all
#' the lines after it (#91). The comment is cut here, line by line, and the
#' backslash is kept. A comment on the last line is cut by
#' \code{parse_put_annotation()}.
#' @param text One line of an annotation
#' @param after_value TRUE for a continuation line: a comment is cut even if
#'   no quoted value comes before it on that line, so that a malformed pair
#'   before it (\code{step:43   # order}) loses only itself
#' @return The line without a comment before its trailing backslash
#' @noRd
strip_comment_before_continuation <- function(text, after_value = FALSE) {
  if (!grepl("\\\\\\s*$", text)) {
    return(text)
  }
  paste0(strip_trailing_comment(sub("\\s*\\\\\\s*$", "", text), after_value), " \\")
}

#' Find PUT annotations inside block comments
#'
#' Scans lines for PUT annotations that appear inside block comment regions
#' (e.g., \code{/* ... */} or \code{/** ... */}). Returns line indices of
#' annotation lines found inside blocks. Existing single-line annotations
#' (found by Pass 1) should be deduplicated by the caller.
#'
#' @param lines Character vector of file lines
#' @param block_syntax Named list from \code{get_block_comment_syntax()}
#' @return Integer vector of line indices containing block PUT annotations
#' @keywords internal
find_block_comment_annotations <- function(lines, block_syntax) {
  block_open <- block_syntax$block_open
  block_close <- block_syntax$block_close
  block_prefix <- block_syntax$block_line_prefix

  # Build the pattern for a PUT annotation inside a block comment
  if (!is.null(block_prefix)) {
    escaped_bp <- gsub("([.|()\\^{}+$*?]|\\[|\\])", "\\\\\\1", block_prefix)
    block_put_pattern <- sprintf("^\\s*%s\\s*put(\\||\\s+|:)", escaped_bp)
  } else {
    block_put_pattern <- "^\\s*put(\\||\\s+|:)"
  }

  # Also match annotations on a block-open line: /** put ... */ or /* put ... */
  open_put_pattern <- sprintf(
    "^\\s*%s\\**\\s*put(\\||\\s+|:)",
    gsub("([.|()\\^{}+$*?]|\\[|\\])", "\\\\\\1", block_open)
  )

  escaped_open <- gsub("([.|()\\^{}+$*?]|\\[|\\])", "\\\\\\1", block_open)
  escaped_close <- gsub("([.|()\\^{}+$*?]|\\[|\\])", "\\\\\\1", block_close)

  in_block <- FALSE
  indices <- integer()

  for (i in seq_along(lines)) {
    line <- lines[i]

    if (!in_block) {
      # Check if this line opens a block comment
      if (grepl(escaped_open, line)) {
        in_block <- TRUE
        # Check same-line close (e.g., /* ... */)
        if (grepl(escaped_close, line)) {
          in_block <- FALSE
        }
        # Check for annotation on the opening line
        if (grepl(open_put_pattern, line)) {
          indices <- c(indices, i)
        }
      }
    } else {
      # Inside block: check for close
      if (grepl(escaped_close, line)) {
        in_block <- FALSE
      }
      # Check for annotation
      if (grepl(block_put_pattern, line)) {
        indices <- c(indices, i)
      }
    }
  }

  indices
}

#' Tell whether a property follows "put"
#'
#' A comment line that starts with put is an annotation only when a key and
#' a colon come first after put and its separator, as in \code{# put id:"a"},
#' \code{# put| label:'L'} or \code{# put: id:"a"}, or when a comma after
#' put is followed by a key, a colon and a quoted value, as in
#' \code{# put node type:"process", id:"a"}, whose first key is mistyped. A
#' comment such as \code{# put the results in a list} or
#' \code{# put the output in: "results.csv"}, or a swagger-jsdoc
#' \code{*   put:} key, has none (#137). The key has no spaces, commas,
#' colons, quotes or equals signs. No quote is required after a first key's
#' colon, so that \code{# put id:my_node} still counts, and put() warns that
#' it cannot read it. For the same reason a key in quotes and an \code{=} in
#' place of the colon count too: \code{# put "id":"a"} and
#' \code{# put id="a"} are annotations that put() warns about.
#'
#' @param annotation_lines Lines that match a PUT annotation pattern
#' @return A logical vector, TRUE where the text after put starts with a key
#'   (in quotes or not) and a colon or an equals sign, or where a comma is
#'   followed by such a key and a quoted value
#' @noRd
has_annotation_property <- function(annotation_lines) {
  # The engine and the whitespace of the patterns that find annotation
  # lines, so that a Unicode space after put counts here as it does there.
  # [^[:alnum:]]* reaches the put after the comment prefix, which has no
  # letter or digit, so the put in a word such as input: does not count. After
  # the separator may come a | or : after spaces (# put : id:"a"), which
  # put() then tries to read, as it did before. A key in quotes or an =
  # (# put "id":"a", # put id="a") counts too, so that put() still warns
  # about those common mistakes
  after_separator <- "^[^[:alnum:]]*put(\\||\\s+|:)\\s*[|:]?\\s*,?\\s*"
  property_start <- "[\"']?[^[:space:],:\"'=]+[\"']?\\s*[:=]"
  # A property with a quoted value after a comma counts as well, so that a
  # line whose first property is mistyped (# put node type:"process",
  # id:"a") keeps its node and warning; the quote keeps out prose such as
  # # put the file in: "a.csv", then: run it
  quoted_property_after_comma <- paste0(".*,\\s*", property_start, "\\s*[\"']")
  grepl(paste0(after_separator, property_start), annotation_lines) |
    grepl(paste0(after_separator, quoted_property_after_comma), annotation_lines)
}

#' Find the lines that put() takes for PUT annotations
#'
#' The lines on which a single-line comment annotation starts, and the
#' annotation lines inside block comments. \code{process_single_file()}
#' reads the annotations from them; \code{put_generate(insert = TRUE)} skips
#' a file in which there is one.
#'
#' A line counts when the text after put starts with a property
#' (\code{key:}, or a mistyped one such as \code{"key":} or \code{key=}),
#' or when a comma after put is followed by a property with a quoted value
#' (\code{, id:"a"}).
#' A single-line comment counts as well when it ends with a continuation
#' backslash, as the first line of a multiline annotation may, or when the
#' next non-blank line starts with the comment prefix and a property with a
#' quoted value, so that put() can say that a backslash is missing (#122). Other comments
#' that start with put, such as \code{# put the results in a list}, are
#' ordinary comments (#137). A line that is not valid in its encoding does
#' not count.
#'
#' @param lines Character vector of file lines
#' @param file_ext The file's extension, for its block comment syntax
#' @param escaped_prefix The file's comment prefix, escaped for a regex
#' @return A list: \code{pattern}, the regex for a single-line annotation;
#'   \code{all}, the sorted line indices of all annotation lines; and
#'   \code{block}, those found inside block comments
#' @keywords internal
find_put_lines <- function(lines, file_ext, escaped_prefix) {
  # <prefix>put or <prefix> put, then a space, | or :
  put_pattern <- sprintf("^\\s*%s\\s*put(\\||\\s+|:)", escaped_prefix)

  # Pass 1: annotations in single-line comments
  put_line_indices <- grep(put_pattern, lines)
  starts_annotation <- vapply(put_line_indices, function(line_idx) {
    has_annotation_property(lines[line_idx]) ||
      grepl("\\\\\\s*$", lines[line_idx]) ||
      !is.na(next_property_line(lines, line_idx, escaped_prefix, put_pattern,
                                prefix_required = TRUE))
  }, logical(1))
  put_line_indices <- put_line_indices[starts_annotation]

  # Pass 2: annotations inside block comments (if supported)
  block_syntax <- get_block_comment_syntax(file_ext)
  block_indices <- integer()
  if (!is.null(block_syntax)) {
    block_indices <- find_block_comment_annotations(lines, block_syntax)
    # A block line does not continue, so only a property counts there
    block_indices <- block_indices[has_annotation_property(lines[block_indices])]
    # Merge, dedup, sort: avoid counting lines found by Pass 1 twice
    put_line_indices <- sort(unique(c(put_line_indices, block_indices)))
  }

  # A line that is not valid in its encoding is no annotation. Newer R finds
  # no match in it, but R 4.1 and 4.2 can: a later step then failed in R 4.1
  # on Linux and lost the whole file, and R 4.2 kept the invalid text
  put_line_indices <- put_line_indices[validEnc(lines[put_line_indices])]
  block_indices <- block_indices[validEnc(lines[block_indices])]

  list(pattern = put_pattern, all = put_line_indices, block = block_indices)
}

# put id:"process_file", label:"Process Single File", node_type:"process", input:"source_files.R", output:"annotations.rds"
#' Process a single file for PUT annotations
#' @param file Path to file
#' @param include_line_numbers Whether to include line numbers
#' @param validate Whether to validate annotations
#' @param file_label How the warnings and the log name the file: put()
#'   gives its path below the scanned folder
#' @return List of annotation results or error message
#' @keywords internal
process_single_file <- function(file, include_line_numbers, validate,
                                file_label = basename(file)) {
  tryCatch(
    {
      # Read file with proper encoding handling
      lines <- readLines(file, warn = FALSE, encoding = "UTF-8")
      putior_log("DEBUG", "Read {length(lines)} lines from {file_label}")

      # Resolve language, extension, and comment prefix from file path
      resolved <- resolve_language_from_file(file)
      file_ext <- resolved$ext
      comment_prefix <- resolved$comment_prefix

      # Escape special regex characters in the prefix (e.g., // -> \/\/)
      escaped_prefix <- gsub("([.|()\\^{}+$*?]|\\[|\\])", "\\\\\\1", comment_prefix)

      # Lines with PUT annotations, in single-line and in block comments
      put_lines <- find_put_lines(lines, file_ext, escaped_prefix)
      put_pattern <- put_lines$pattern
      put_line_indices <- put_lines$all
      block_indices <- put_lines$block

      if (length(put_line_indices) == 0) {
        putior_log("DEBUG", "No PUT annotations found in {file_label}")
        return(list())
      }

      putior_log("DEBUG", "Found {length(put_line_indices)} PUT annotation(s) in {file_label} (prefix: '{comment_prefix}')")

      file_results <- list()

      # Track block-originated indices (skip backslash continuation for these)
      block_index_set <- block_indices

      # Build comment line pattern for continuation lines (matches the comment prefix)
      comment_line_pattern <- sprintf("^\\s*%s", escaped_prefix)

      for (i in seq_along(put_line_indices)) {
        line_idx <- put_line_indices[i]
        line_content <- lines[line_idx]

        # Block-originated annotations: skip backslash continuation,
        # parse the single line directly
        continuation_issue <- character()
        if (line_idx %in% block_index_set) {
          full_content <- line_content
        } else {
          collected <- collect_multiline_annotation(
            lines, line_idx, escaped_prefix, comment_line_pattern, put_pattern,
            file_label
          )
          full_content <- collected$content
          # At most one of the two: the first is about an annotation that
          # ended after a backslash, the second about one that ended without
          continuation_issue <- c(
            lost_continuation_issue(
              collected$lost_line, collected$backslash_line, comment_prefix,
              lost_is_blank = collected$lost_is_blank
            ),
            missing_backslash_issue(
              lines, collected$closing_line, escaped_prefix, put_pattern,
              comment_prefix
            )
          )
        }

        properties <- parse_put_annotation(full_content)
        unparsed_pairs <- attr(properties, "unparsed")

        if (!is.null(properties)) {
          attr(properties, "unparsed") <- NULL
          # Add file metadata
          properties$file_name <- basename(file)
          properties$file_path <- file
          properties$file_type <- file_ext
          # The line the annotation starts on, for put()'s warning about
          # repeated ids. An attribute, so that it adds no column to the
          # result and leaves a property called line_number alone.
          attr(properties, "source_line") <- line_idx

          if (include_line_numbers) {
            properties$line_number <- line_idx
          }
          
          # Default output to file_name if not specified. Not `$output`,
          # which would also match a custom property such as output_note
          if (is.null(properties[["output"]]) || properties[["output"]] == "") {
            properties$output <- basename(file)
          }

          # Validate if requested
          if (validate) {
            validation_issues <- c(
              if (length(unparsed_pairs) > 0) {
                paste0(
                  "Ignored `", unparsed_pairs, "`: not readable as key:\"value\" or ",
                  "key:'value'. A value may contain the other kind of quote but not ",
                  "its own, and only a comment (after whitespace) may follow it."
                )
              },
              validate_annotation(properties, full_content),
              continuation_issue
            )
            if (length(validation_issues) > 0) {
              warning(
                "Validation issues in ", file_label, " line ", line_idx, ":\n",
                paste(validation_issues, collapse = "\n"),
                call. = FALSE
              )
            }
          }

          file_results[[length(file_results) + 1]] <- properties
        } else if (validate) {
          # The example uses the prefix of the line: /* on the line that
          # opens a block comment, * on the lines inside it
          example_prefix <- if (line_idx %in% block_index_set) {
            block_syntax <- get_block_comment_syntax(file_ext)
            if (startsWith(sub("^\\s+", "", line_content), block_syntax$block_open)) {
              block_syntax$block_open
            } else {
              block_syntax$block_line_prefix
            }
          } else {
            comment_prefix
          }
          warning(
            "Invalid PUT annotation syntax in ", file_label, " line ", line_idx, ":\n",
            "  ", full_content, "\n",
            "Expected format: ", example_prefix, " put id:\"node_id\", label:\"Description\"\n",
            if (length(continuation_issue) > 0) paste0(continuation_issue, "\n"),
            "See putior_help(\"annotation\") for syntax details.",
            call. = FALSE
          )
        }
      }

      return(file_results)
    },
    error = function(e) {
      return(paste("Error processing", file_label, ":", e$message))
    }
  )
}

# put id:"validate", label:"Validate Annotations", node_type:"process", input:"annotations.rds", output:"validated_annotations.rds"
#' Validate PUT annotation for common issues
#' @param properties List of annotation properties
#' @param line_content Original line content
#' @return Character vector of validation issues
#' @keywords internal
validate_annotation <- function(properties, line_content) {
  issues <- character()
  # [["id"]], not $id, which would also match a custom property such as id_note

  # Check for empty id (but not missing - missing ids are auto-generated)
  if (!is.null(properties[["id"]]) && properties[["id"]] == "") {
    issues <- c(issues, "Empty 'id' property - either omit id for auto-generation or provide a valid value")
  }

  # Note: Duplicate ID checking is done at the put() function level
  # Check for valid node_type values
  if (!is.null(properties[["node_type"]])) {
    if (!properties[["node_type"]] %in% .VALID_NODE_TYPES) {
      issues <- c(issues, paste(
        "Unusual node_type:", properties[["node_type"]],
        "(expected one of:", paste(.VALID_NODE_TYPES, collapse = ", "), ")"
      ))
    }
  }

  # Check for file extension consistency
  if (!is.null(properties[["input"]]) || !is.null(properties[["output"]])) {
    files_mentioned <- c(properties[["input"]], properties[["output"]])
    files_mentioned <- files_mentioned[!is.na(files_mentioned)]

    for (file_ref in files_mentioned) {
      individual_refs <- trimws(strsplit(file_ref, ",")[[1]])
      for (single_ref in individual_refs) {
        if (nchar(single_ref) > 0 && !grepl("\\.", single_ref) &&
            !is_mapped_filename(single_ref)) {
          issues <- c(issues, paste("File reference missing extension:", single_ref))
        }
      }
    }
  }

  return(issues)
}

# put id:"parser", label:"Parse Annotation Syntax", node_type:"process", input:"annotations.rds", output:"properties.rds"
#' Extract PUT Annotation Properties
#'
#' Parses a single line containing a PUT annotation and extracts key-value pairs.
#' Supports flexible syntax with optional spaces and pipe separators.
#' Handles multiple comment prefix styles: # (hash), -- (dash), // (slash), % (percent).
#' A value is in double or single quotes and may contain the other kind of
#' quote, but not its own; there are no escapes.
#'
#' @param line Character string containing a PUT annotation
#' @return Named list containing all extracted properties, or NULL if invalid.
#'   Pairs that could not be read are listed in its attribute \code{unparsed}.
#' @keywords internal
#'
parse_put_annotation <- function(line) {
  # Handle NULL input
  if (is.null(line) || length(line) == 0) {
    return(NULL)
  }

  # Convert to character if not already
  line <- as.character(line)

  # Remove the PUT prefix - handle all comment styles:
  # - Hash: #put, # put, #put|, #put:
  # - Dash: --put, -- put, --put|, --put:
  # - Slash: //put, // put, //put|, //put:
  # - Percent: %put, % put, %put|, %put:
  # - Block open: /** put, /* put (on opening line of block comment)
  # - Block line: * put (inside block comment body)
  cleaned <- sub("^\\s*(/\\*\\*?\\s*|\\*\\s*|#|--|//|%)\\s*put(\\||\\s+|:)\\s*", "", line, ignore.case = FALSE)
  # The help page and the vignettes write a comment after the last value
  # (# put id:"a", label:"B"   # note), which made that property unreadable
  # (#91). Cut it first, so that "/* put ... */ // note" keeps its "*/" at
  # the end for the next step.
  cleaned <- strip_trailing_comment(cleaned)
  # A single-line block comment (/* put ... */) also ends with "*/". Strip it,
  # or the last pair fails to parse and is dropped (#72).
  cleaned <- sub("\\s*\\*/\\s*$", "", cleaned)

  # Handle edge case of empty annotation
  if (is.null(cleaned) || length(cleaned) == 0 || nchar(trimws(cleaned)) == 0) {
    return(NULL)
  }

  # Improved parsing to handle edge cases
  # Split on commas, but not commas inside quotes
  pairs <- parse_comma_separated_pairs(cleaned)

  # Extract all key-value pairs. A value is in double or single quotes and
  # may contain the other kind (label:"Don't panic", label:'Say "hi"'), but
  # not its own: there are no escapes, so that the backslashes of Windows
  # paths stay as they are (#91). The last pattern keeps accepting values
  # without quotes between mismatched quotes, as before.
  value_patterns <- c(
    '^([^:"\']+):\\s*"([^"]*)"\\s*$',
    "^([^:\"']+):\\s*'([^']*)'\\s*$",
    '^([^:"\']+):\\s*["\']([^"\']*)["\']\\s*$'
  )
  properties <- list()
  unparsed_pairs <- character()

  for (pair in pairs) {
    pair <- trimws(pair)
    pattern <- value_patterns[vapply(value_patterns, grepl, logical(1), x = pair)][1]
    key <- if (is.na(pattern)) "" else trimws(sub(pattern, "\\1", pair))
    if (nchar(key) == 0) {
      unparsed_pairs <- c(unparsed_pairs, pair)
      next
    }
    # Don't trim value - preserve internal whitespace as specified by user
    properties[[key]] <- sub(pattern, "\\2", pair)
  }

  # Return NULL if no valid properties were found
  if (length(properties) == 0) {
    NULL
  } else {
    # Generate UUID if id is missing (not if it's empty)
    if (is.null(properties[["id"]]) && requireNamespace("uuid", quietly = TRUE)) {
      properties$id <- uuid::UUIDgenerate()
    }
    # The caller warns about pairs it could not read
    if (length(unparsed_pairs) > 0) {
      attr(properties, "unparsed") <- unparsed_pairs
    }
    properties
  }
}

#' Remove a comment that follows the values of an annotation
#'
#' Outside quotes, whitespace followed by \code{#}, \code{--}, \code{//} or
#' \code{\%} after at least one quoted value starts a comment, which runs to
#' the end of the line. It is cut before the pairs are split, so a comment
#' may contain commas and quotes.
#' @param text Annotation text after the \code{put} prefix
#' @param after_value TRUE to cut a comment even before the first quoted
#'   value, for a continuation line, whose values follow the first line's
#' @return The text without the comment
#' @noRd
strip_trailing_comment <- function(text, after_value = FALSE) {
  characters <- strsplit(text, "", fixed = TRUE)[[1]]
  quote_char <- ""
  for (char_index in seq_along(characters)) {
    char <- characters[char_index]
    if (nzchar(quote_char)) {
      if (char == quote_char) {
        quote_char <- ""
        after_value <- TRUE
      }
    } else if (char == '"' || char == "'") {
      quote_char <- char
    } else if (after_value && grepl("^\\s$", char) &&
               grepl("^\\s*(#|--|//|%)", substring(text, char_index + 1L))) {
      return(substring(text, 1L, char_index - 1L))
    }
  }
  text
}

#' Parse comma-separated pairs while respecting quotes
#' @param text Text to parse
#' @return Character vector of pairs
#' @keywords internal
parse_comma_separated_pairs <- function(text) {
  # Handle NULL or empty input
  if (is.null(text) || length(text) == 0 || nchar(text) == 0) {
    return(character(0))
  }

  # Simple implementation - could be improved for complex cases
  # This handles most common cases correctly
  pairs <- character()
  current_pair <- ""
  in_quotes <- FALSE
  quote_char <- ""

  for (i in seq_len(nchar(text))) {
    char <- substr(text, i, i)

    if (!in_quotes && (char == '"' || char == "'")) {
      in_quotes <- TRUE
      quote_char <- char
      current_pair <- paste0(current_pair, char)
    } else if (in_quotes && char == quote_char) {
      in_quotes <- FALSE
      quote_char <- ""
      current_pair <- paste0(current_pair, char)
    } else if (!in_quotes && char == ",") {
      if (nchar(trimws(current_pair)) > 0) {
        pairs <- c(pairs, current_pair)
      }
      current_pair <- ""
    } else {
      current_pair <- paste0(current_pair, char)
    }
  }

  # Add the last pair
  if (nchar(trimws(current_pair)) > 0) {
    pairs <- c(pairs, current_pair)
  }

  return(pairs)
}

# put id:"convert_df", label:"Convert to Data Frame", node_type:"process", input:"properties.rds", output:"workflow_data.rds"
#' Convert results list to data frame
#' @param results List of annotation results
#' @param include_line_numbers Whether line numbers are included
#' @return Data frame
#' @keywords internal
convert_results_to_df <- function(results, include_line_numbers) {
  # Get all unique column names
  all_cols <- unique(unlist(lapply(results, names)))

  # Ensure consistent column order
  standard_cols <- c("file_name", "file_path", "file_type")
  if (include_line_numbers) {
    standard_cols <- c(standard_cols, "line_number")
  }

  other_cols <- sort(setdiff(all_cols, standard_cols))
  col_order <- c(standard_cols, other_cols)

  # Convert to data frame
  result_df <- do.call(rbind, lapply(results, function(x) {
    missing_cols <- setdiff(col_order, names(x))
    x[missing_cols] <- NA
    as.data.frame(x[col_order], stringsAsFactors = FALSE)
  }))

  # Clean row names
  rownames(result_df) <- NULL

  return(result_df)
}

#' Give annotations without an id a fallback id
#'
#' parse_put_annotation() generates a UUID for an annotation without `id` when
#' the uuid package is installed. Without it such annotations have no id, and
#' put_diagram() cannot draw them. Number them instead: node_1, node_2, ...,
#' skipping ids already in use. An explicit empty id (`id:""`) is left alone so
#' that validation still reports it.
#' @param results List of annotation property lists
#' @return The same list, with an `id` on every annotation
#' @noRd
fill_missing_ids <- function(results) {
  has_no_id <- vapply(results, function(annotation) is.null(annotation[["id"]]), logical(1))
  if (!any(has_no_id)) {
    return(results)
  }

  used_ids <- unlist(lapply(results[!has_no_id], function(annotation) annotation[["id"]]))
  # put_diagram() sanitizes ids for Mermaid, which turns "1" or "node-1" into
  # "node_1". Skip those forms too, or the fallback would merge two nodes.
  used_ids <- unique(c(used_ids, vapply(used_ids, sanitize_node_id, character(1))))
  id_counter <- 0L
  for (annotation_index in which(has_no_id)) {
    repeat {
      id_counter <- id_counter + 1L
      fallback_id <- paste0("node_", id_counter)
      if (!fallback_id %in% used_ids) break
    }
    results[[annotation_index]][["id"]] <- fallback_id
  }

  putior_log("DEBUG", "Assigned fallback ids to {sum(has_no_id)} annotation(s) without an id")
  results
}

#' Create empty result data frame
#' @param include_line_numbers Whether to include line_number column
#' @return Empty data frame with correct structure
#' @keywords internal
empty_result_df <- function(include_line_numbers = FALSE) {
  cols <- list(
    file_name = character(),
    file_path = character(),
    file_type = character()
  )

  if (include_line_numbers) {
    cols$line_number <- integer()
  }

  data.frame(cols, stringsAsFactors = FALSE)
}

#' Add putior_workflow class to a data frame
#' @param df Data frame to class
#' @return Data frame with "putior_workflow" class prepended
#' @keywords internal
as_putior_workflow <- function(df) {
  class(df) <- c("putior_workflow", class(df))
  df
}

#' Print a putior workflow
#'
#' Displays a concise summary of a putior workflow data frame.
#'
#' @param x A putior_workflow object
#' @param ... Additional arguments (ignored)
#' @return Invisibly returns x
#' @family core-workflow
#' @export
print.putior_workflow <- function(x, ...) {
  n <- nrow(x)
  if (n == 0) {
    cat("putior workflow: 0 nodes\n")
    return(invisible(x))
  }
  files <- unique(x$file_name)
  n_files <- length(files[!is.na(files)])
  cat("putior workflow:", n, "node(s) from", n_files, "file(s)\n")

  # Show node summary
  if ("node_type" %in% names(x)) {
    types <- table(x$node_type, useNA = "no")
    if (length(types) > 0) {
      cat("  Node types:", paste(paste0(names(types), " (", types, ")"), collapse = ", "), "\n")
    }
  }

  # Print as data frame
  cat("\n")
  print.data.frame(x, ...)
  invisible(x)
}

#' Summarize a putior workflow
#'
#' Provides a structured summary of a putior workflow data frame.
#'
#' @param object A putior_workflow object
#' @param ... Additional arguments (ignored)
#' @return Invisibly returns a list with summary information
#' @family core-workflow
#' @export
summary.putior_workflow <- function(object, ...) {
  n <- nrow(object)
  files <- unique(object$file_name)
  n_files <- length(files[!is.na(files)])

  cat("putior workflow summary\n")
  cat("  Nodes:", n, "\n")
  cat("  Files:", n_files, "\n")

  if (n > 0) {
    if ("node_type" %in% names(object)) {
      types <- table(object$node_type, useNA = "no")
      if (length(types) > 0) {
        cat("  Node types:\n")
        for (type_name in names(types)) {
          cat("    ", type_name, ": ", types[[type_name]], "\n", sep = "")
        }
      }
    }

    # Count connections (nodes with both input and output)
    if ("input" %in% names(object)) {
      has_input <- !is.na(object$input) & object$input != ""
      cat("  Nodes with inputs:", sum(has_input), "\n")
    }
    if ("output" %in% names(object)) {
      has_output <- !is.na(object$output) & object$output != ""
      cat("  Nodes with outputs:", sum(has_output), "\n")
    }
  }

  invisible(list(
    n_nodes = n,
    n_files = n_files,
    node_types = if ("node_type" %in% names(object)) table(object$node_type) else NULL
  ))
}

# Exported utility functions

#' Validate PUT annotation syntax
#'
#' Test helper function to validate PUT annotation syntax
#'
#' An annotation is valid when every property in it can be read; one that
#' \code{put()} would partly ignore (and warn about) is not. Nor is a line
#' on which no property follows put, neither first nor after a comma with a
#' quoted value, such as \code{# put the output in: "results.csv"}
#' (\code{put()} takes such a line only as the start of a multiline
#' annotation), or a line on which put does not follow the comment prefix,
#' such as the continuation line of a multiline annotation or a comment
#' after code. For \code{NA} the result is \code{FALSE}.
#'
#' @param line Character string containing a PUT annotation
#' @return Logical indicating if the annotation is valid
#' @family utilities
#' @export
#'
#' @examples
#' is_valid_put_annotation('# put id:"test", label:"Test"') # TRUE
#' is_valid_put_annotation("# put invalid syntax") # FALSE
is_valid_put_annotation <- function(line) {
  # put() takes no line for an annotation on its own without a property
  if (!has_annotation_property(line)) {
    return(FALSE)
  }
  # The first line of a multiline annotation ends with a continuation
  # backslash, which put() does not read as a property. Inside a block
  # comment there is no continuation, so there the backslash stays.
  if (!grepl("^\\s*(/\\*|\\*)", line)) {
    line <- sub("\\s*\\\\\\s*$", "", line)
  }
  result <- parse_put_annotation(line)
  # put() ignores the pairs it cannot read, so they make the line invalid
  !is.null(result) && length(result) > 0 && is.null(attr(result, "unparsed"))
}

#' Launch putior Interactive Sandbox
#'
#' Opens an interactive Shiny application for experimenting with PUT annotations
#' and workflow diagrams. Users can paste or type annotated code, adjust diagram
#' settings, and see real-time diagram generation without installing the package
#' locally.
#'
#' @details
#' The sandbox app allows you to:
#' \itemize{
#'   \item Enter annotated code with PUT comments
#'   \item Simulate multiple files using file markers
#'   \item Customize diagram appearance (theme, direction, etc.)
#'   \item View extracted workflow data
#'   \item Copy or download generated Mermaid code
#' }
#'
#' @return Launches the Shiny app in the default browser. Returns invisibly.
#'
#' @family interactive
#' @export
#'
#' @examples
#' \dontrun{
#' # Launch the interactive sandbox
#' run_sandbox()
#' }
#'
#' @seealso \code{\link{put}}, \code{\link{put_diagram}}
run_sandbox <- function() {
  if (!requireNamespace("shiny", quietly = TRUE)) {
    stop(
      "The 'shiny' package is required for the interactive sandbox.\n",
      "Install it with: install.packages(\"shiny\")\n",
      "For optional syntax highlighting, also install: install.packages(\"shinyAce\")",
      call. = FALSE
    )
  }

  app_dir <- system.file("shiny", "putior-sandbox", package = "putior")

  if (app_dir == "") {
    stop(
      "Could not find the sandbox app.\n",
      "This may indicate a corrupted package installation.\n",
      "Try reinstalling putior with: install.packages(\"putior\")",
      call. = FALSE
    )
  }

  shiny::runApp(app_dir, launch.browser = TRUE)
}
