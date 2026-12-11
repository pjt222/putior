# Checks the cheatsheet as a reader gets it: the text of the PDF, which is
# what copying from it gives. Run from the package root, inside renv:
#
#   pdftotext -raw inst/cheatsheet/putior-cheatsheet.pdf <text file>
#   Rscript dev/cheatsheet/check-pdf-text.R <text file>
#
# Without an argument it runs pdftotext itself, if it is on the PATH
# (poppler-utils). It stops at the first failed check:
#
# 1. Every file under inst/cheatsheet/examples/ is in the text as one block
#    of lines, in order.
# 2. The example folders rebuilt from that text give the same Mermaid code as
#    diagrams/<name>.mmd, the code of the PNG drawn next to them.
# 3. Every annotation in the text (a comment prefix, `put` and a property,
#    with its `\` continuations) scans without warnings to one node that
#    holds every key:"value" it writes, as written. A continued line that
#    lost its comment prefix ends the annotation: put() drops it and the
#    lines after it, with a warning, which fails here. No property line is
#    left outside an annotation: one with a comment prefix anywhere, or one
#    without right after an annotation (both lost the `\` before them).
# 4. No opening or double typographic quote (U+2018, U+201C, U+201D) is in
#    the text: Typst turns a ' or " after inline code into one, and code
#    copied with it does not run. The closing single quote (U+2019) is the
#    prose apostrophe.
#
# pdftotext collapses runs of spaces to one (the PDF has them: Typst writes
# each space as a glyph), so lines are compared with runs of spaces collapsed;
# put() ignores the indentation of continued lines.
stopifnot(file.exists("DESCRIPTION"), dir.exists("inst/cheatsheet/examples"))

text_file <- commandArgs(trailingOnly = TRUE)[1]
if (is.na(text_file)) {
  stopifnot("pdftotext not found; pass the text file instead" = nzchar(Sys.which("pdftotext")))
  text_file <- tempfile(fileext = ".txt")
  status_code <- system2("pdftotext", c("-raw", "inst/cheatsheet/putior-cheatsheet.pdf", text_file))
  stopifnot(status_code == 0)
}

pkgload::load_all(".", export_all = FALSE, helpers = FALSE, quiet = TRUE)
source("inst/cheatsheet/examples.R")

collapse_spaces <- function(lines) trimws(gsub(" +", " ", lines), which = "right")

pdf_lines <- collapse_spaces(readLines(text_file, encoding = "UTF-8", warn = FALSE))
pdf_lines <- pdf_lines[nzchar(pdf_lines)]
cat("PDF text:", length(pdf_lines), "non-empty lines\n")

# 4. Typographic quotes
quote_lines <- grep("[‘“”]", pdf_lines, value = TRUE)
if (length(quote_lines) > 0) {
  stop("Typographic quotes in the PDF text:\n  ", paste(quote_lines, collapse = "\n  "), call. = FALSE)
}
cat("4. no opening or double typographic quotes\n")

# 1. Example files as blocks; returns the matched PDF lines
find_block <- function(block_lines, haystack) {
  block_length <- length(block_lines)
  starts <- which(haystack == block_lines[1])
  for (start in starts) {
    candidate <- haystack[start:min(length(haystack), start + block_length - 1)]
    if (identical(candidate, block_lines)) return(candidate)
  }
  NULL
}

example_root <- "inst/cheatsheet/examples"
example_files <- list.files(example_root, recursive = TRUE)
pdf_copies <- list()
for (relative_file in example_files) {
  file_lines <- collapse_spaces(readLines(file.path(example_root, relative_file), warn = FALSE))
  file_lines <- file_lines[nzchar(file_lines)]
  copied <- find_block(file_lines, pdf_lines)
  if (is.null(copied)) {
    stop("Example file ", relative_file, " is not in the PDF text as one block", call. = FALSE)
  }
  pdf_copies[[relative_file]] <- copied
}
cat("1.", length(example_files), "example files found verbatim\n")

# 2. Rebuild each example folder from the PDF text and draw it
# (cheatsheet_example_dir() reads the examples below cheatsheet_package_root)
copy_root <- tempfile("cheatsheet-from-pdf-")
for (relative_file in names(pdf_copies)) {
  copy_file <- file.path(copy_root, "inst", "cheatsheet", "examples", relative_file)
  dir.create(dirname(copy_file), recursive = TRUE, showWarnings = FALSE)
  writeLines(pdf_copies[[relative_file]], copy_file)
}
cheatsheet_package_root <- copy_root
for (example_name in names(cheatsheet_examples)) {
  from_pdf <- normalize_mermaid_ids(draw_cheatsheet_example(example_name))
  drawn <- paste(readLines(file.path("inst/cheatsheet/diagrams", paste0(example_name, ".mmd"))),
                 collapse = "\n")
  if (!identical(from_pdf, drawn)) {
    stop("Example '", example_name, "' copied from the PDF gives other Mermaid code than ",
         "diagrams/", example_name, ".mmd", call. = FALSE)
  }
}
cat("2.", length(cheatsheet_examples), "diagrams drawn from the PDF text match their PNGs\n")

# 3. Every annotation in the text scans. An annotation starts with a comment
# prefix, `put` and a line holding a property (the prefix table's rows, such
# as "# put R, Python, ...", hold none), and goes on while its lines end
# with `\`. Any line of that form starts one, so that check 3 cannot skip
# an annotation it does not parse. Its pairs are read as a key (a run of
# characters without a space, comma, colon or quote), a colon, optional
# spaces and a quoted value; put() reads that and also keys with inner
# spaces, which the sheet does not use and which would show as lost.
key_value <- "(?<![^\\s,])[^\\s,:\"']+:\\s*(\"[^\"]*\"|'[^']*')"
annotation_start <- grep("^(#|--|//|%) put\\b.*:\\s*[\"']", pdf_lines, perl = TRUE)
annotation_lines <- integer()
scan_dir <- tempfile("cheatsheet-annotations-")
dir.create(scan_dir)
extension_for <- c("#" = "R", "--" = "sql", "//" = "js", "%" = "m")
for (start in annotation_start) {
  end <- start
  while (grepl("\\\\$", pdf_lines[end]) && end < length(pdf_lines)) end <- end + 1
  annotation_lines <- c(annotation_lines, start:end)
  annotation <- pdf_lines[start:end]
  prefix <- sub(" .*", "", annotation[1])
  annotation_file <- file.path(scan_dir, paste0("line_", start, ".", extension_for[[prefix]]))
  writeLines(annotation, annotation_file)
  workflow <- withCallingHandlers(
    put(annotation_file),
    warning = function(condition) {
      stop("Annotation at PDF text line ", start, " warns: ", conditionMessage(condition),
           "\n  ", paste(annotation, collapse = "\n  "), call. = FALSE)
    }
  )
  if (nrow(workflow) != 1) {
    stop("Annotation at PDF text line ", start, " scans to ", nrow(workflow), " nodes:\n  ",
         paste(annotation, collapse = "\n  "), call. = FALSE)
  }
  annotation_text <- paste(annotation, collapse = " ")
  pairs <- regmatches(annotation_text, gregexpr(key_value, annotation_text, perl = TRUE))[[1]]
  pair_keys <- sub(":.*", "", pairs)
  pair_values <- sub("^[^:]+:\\s*([\"'])(.*)\\1$", "\\2", pairs, perl = TRUE)
  pair_kept <- vapply(seq_along(pairs), function(index) {
    pair_keys[index] %in% names(workflow) &&
      identical(as.character(workflow[[pair_keys[index]]][1]), pair_values[index])
  }, logical(1))
  if (length(pairs) == 0 || !all(pair_kept)) {
    stop("Annotation at PDF text line ", start, " loses ",
         if (length(pairs) == 0) "every property" else paste(pairs[!pair_kept], collapse = ", "),
         ":\n  ", paste(annotation, collapse = "\n  "), call. = FALSE)
  }
}
# A property line outside every annotation was meant to continue one whose
# `\` got lost: put() warns only when it is the next line after the
# annotation that is not blank, and drops it without a warning when a
# comment line comes between, say. So was a line without a
# comment prefix right after an annotation, which lost the `\` before it and
# its own prefix (the old sheet's defect A1)
property_lines <- grep(paste0("^(#|--|//|%) ", key_value), pdf_lines, perl = TRUE)
after_annotation <- setdiff(annotation_lines + 1L, annotation_lines)
after_annotation <- after_annotation[after_annotation <= length(pdf_lines)]
bare_lines <- after_annotation[grepl(paste0("^ *", key_value), pdf_lines[after_annotation],
                                     perl = TRUE)]
property_lines <- union(property_lines, bare_lines)
orphan_lines <- setdiff(property_lines, annotation_lines)
if (length(orphan_lines) > 0) {
  stop("Property lines that continue no annotation:\n  ",
       paste(pdf_lines[orphan_lines], collapse = "\n  "), call. = FALSE)
}
cat("3.", length(annotation_start), "annotations scan without warnings and keep every property;",
    "no orphaned property lines\n")
cat("All checks passed.\n")
