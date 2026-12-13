#' Language Comment Syntax Registry
#'
#' Internal data structures and functions for managing comment syntax
#' across different programming languages. This enables putior to recognize
#' PUT annotations in languages with different comment styles.
#'
#' @name language_registry
#' @keywords internal
NULL

#' Language Groups by Comment Syntax
#'
#' A list defining programming languages grouped by their single-line comment syntax.
#' Each group contains the comment prefix, supported file extensions, and language names.
#'
#' @format A named list with four groups:
#' \describe{
#'   \item{hash}{Languages using \code{#} for comments (R, Python, Shell, etc.)}
#'   \item{dash}{Languages using \code{--} for comments (SQL, Lua, Haskell)}
#'   \item{slash}{Languages using \code{//} for comments (JavaScript, C, Go, etc.)}
#'   \item{percent}{Languages using \code{\%} for comments (MATLAB, LaTeX)}
#' }
#'
#' @keywords internal
LANGUAGE_GROUPS <- list(
  hash = list(
    prefix = "#",
    extensions = c("r", "py", "sh", "bash", "jl", "rb", "pl", "yaml", "yml", "toml", "dockerfile", "makefile"),
    languages = c("r", "python", "shell", "julia", "ruby", "perl", "yaml", "toml", "dockerfile", "makefile"),
    block_open = NULL,
    block_close = NULL,
    block_line_prefix = NULL
  ),
  dash = list(
    prefix = "--",
    extensions = c("sql", "lua", "hs"),
    languages = c("sql", "lua", "haskell"),
    block_open = NULL,
    block_close = NULL,
    block_line_prefix = NULL
  ),
  slash = list(
    prefix = "//",
    extensions = c("js", "ts", "jsx", "tsx", "c", "cpp", "h", "hpp", "java", "go",
                   "rs", "swift", "kt", "cs", "php", "scala", "groovy", "d", "wgsl"),
    languages = c("javascript", "typescript", "c", "cpp", "java", "go", "rust",
                  "swift", "kotlin", "csharp", "php", "scala", "groovy", "d", "wgsl"),
    block_open = "/*",
    block_close = "*/",
    block_line_prefix = "*"
  ),
  percent = list(
    prefix = "%",
    extensions = c("m", "tex"),
    languages = c("matlab", "latex"),
    block_open = NULL,
    block_close = NULL,
    block_line_prefix = NULL
  )
)

#' Get Comment Prefix for File Extension
#'
#' Returns the single-line comment prefix for a given file extension.
#' Falls back to \code{#} for unknown extensions.
#'
#' @param ext Character string of the file extension (without dot)
#' @return Character string of the comment prefix
#'
#' @family language-support
#' @export
#'
#' @examples
#' get_comment_prefix("r")    # Returns "#"
#' get_comment_prefix("sql")  # Returns "--"
#' get_comment_prefix("js")   # Returns "//"
#' get_comment_prefix("tex")  # Returns "%"
#' get_comment_prefix("xyz")  # Returns "#" (fallback)
get_comment_prefix <- function(ext) {
  ext <- tolower(ext)

  for (group in LANGUAGE_GROUPS) {
    if (ext %in% group$extensions) {
      return(group$prefix)
    }
  }

  # Default fallback to hash for unknown extensions
  return("#")
}

#' Get Block Comment Syntax for File Extension
#'
#' Returns the block comment delimiters for languages that support them.
#' Returns NULL for languages without block comment support.
#'
#' @param ext Character string of the file extension (without dot)
#' @return Named list with \code{block_open}, \code{block_close}, and
#'   \code{block_line_prefix}, or NULL if the language has no block comments.
#' @keywords internal
get_block_comment_syntax <- function(ext) {
  ext <- tolower(ext)
  for (group in LANGUAGE_GROUPS) {
    if (ext %in% group$extensions && !is.null(group$block_open)) {
      return(list(
        block_open = group$block_open,
        block_close = group$block_close,
        block_line_prefix = group$block_line_prefix
      ))
    }
  }
  NULL
}

#' Get All Supported File Extensions
#'
#' Returns a character vector of all file extensions supported by putior's
#' annotation parsing system.
#'
#' @return Character vector of supported file extensions (without dots)
#'
#' @family language-support
#' @export
#'
#' @examples
#' get_supported_extensions()
get_supported_extensions <- function() {
  extensions <- character()
  for (group in LANGUAGE_GROUPS) {
    extensions <- c(extensions, group$extensions)
  }
  unique(extensions)
}

# Authoritative list of languages with auto-detection pattern support.
# This is the single source of truth -- referenced by list_supported_languages()
# and get_detection_patterns(). When adding a new language with detection patterns,
# add it here and create the corresponding get_<language>_patterns() function.
.LANGUAGES_WITH_DETECTION <- c(
  "r", "python", "sql", "shell", "julia",
  "javascript", "typescript", "go", "rust",
  "java", "c", "cpp", "matlab", "ruby", "lua",
  "wgsl", "dockerfile", "makefile"
)

# Package-level constant for extension to language mapping
# These are the canonical language names used by get_detection_patterns()
.LANGUAGE_MAP <- list(
  # Hash group
  "r" = "r",
  "py" = "python",
  "sh" = "shell",
  "bash" = "shell",
  "jl" = "julia",
  "rb" = "ruby",
  "pl" = "perl",
  "yaml" = "yaml",
  "yml" = "yaml",
  "toml" = "toml",
  "dockerfile" = "dockerfile",
  "makefile" = "makefile",

  # Dash group
  "sql" = "sql",
  "lua" = "lua",
  "hs" = "haskell",

  # Slash group
  "js" = "javascript",
  "ts" = "typescript",
  "jsx" = "javascript",
  "tsx" = "typescript",
  "c" = "c",
  "cpp" = "cpp",
  "h" = "c",
  "hpp" = "cpp",
  "java" = "java",
  "go" = "go",
  "rs" = "rust",
  "swift" = "swift",
  "kt" = "kotlin",
  "cs" = "csharp",
  "php" = "php",
  "scala" = "scala",
  "groovy" = "groovy",
  "d" = "d",
  "wgsl" = "wgsl",

  # Percent group
  "m" = "matlab",
  "tex" = "latex"
)

# Filename to language mapping for extensionless files (e.g., Dockerfile),
# looked up ignoring case
.FILENAME_MAP <- list(
  "Dockerfile" = "dockerfile",
  "Makefile" = "makefile",
  "GNUmakefile" = "makefile"
)

#' Get Language Name from File Extension
#'
#' Converts a file extension to a standardized language name used internally
#' for detection pattern lookup. Case does not matter, except that the
#' upper-case extensions \code{C} and \code{H} give \code{"cpp"}, as compilers
#' such as gcc read \code{x.C} and \code{x.H} as C++, while \code{c} and
#' \code{h} give \code{"c"}.
#'
#' @param ext Character string of the file extension (without dot)
#' @return Character string of the language name, or NULL if not supported
#'
#' @family language-support
#' @export
#'
#' @examples
#' ext_to_language("r")     # Returns "r"
#' ext_to_language("py")    # Returns "python"
#' ext_to_language("sql")   # Returns "sql"
#' ext_to_language("js")    # Returns "javascript"
#' ext_to_language("C")     # Returns "cpp"
#' ext_to_language("xyz")   # Returns NULL
ext_to_language <- function(ext) {
  # Upper-case .C and .H are C++ (gcc reads them so), unlike .c and .h
  if (ext %in% c("C", "H")) {
    return("cpp")
  }
  ext <- tolower(ext)

  if (ext %in% names(.LANGUAGE_MAP)) {
    return(.LANGUAGE_MAP[[ext]])
  }

  return(NULL)
}

#' Resolve Language from File Path
#'
#' Tries file extension first, then falls back to filename matching, ignoring
#' case, for extensionless files like Dockerfile.
#'
#' @param file_path Path to the file
#' @return Named list with language, ext, and comment_prefix
#' @noRd
resolve_language_from_file <- function(file_path) {
  # The language is looked up with the extension as written (x.C is C++);
  # ext and the comment syntax take it in lower case
  written_ext <- tools::file_ext(file_path)
  file_ext <- tolower(written_ext)
  if (nchar(file_ext) > 0) {
    return(list(
      language = ext_to_language(written_ext),
      ext = file_ext,
      comment_prefix = get_comment_prefix(file_ext)
    ))
  }
  # Extensionless: check .FILENAME_MAP, ignoring case
  lang <- filename_map_language(basename(file_path))
  if (!is.null(lang)) {
    return(list(
      language = lang,
      ext = lang,
      comment_prefix = get_comment_prefix(lang)
    ))
  }
  list(language = NULL, ext = "", comment_prefix = "#")
}

#' Get Comment Syntax Group for Extension
#'
#' Returns the name of the comment syntax group for a given file extension.
#'
#' @param ext Character string of the file extension (without dot)
#' @return Character string of the group name ("hash", "dash", "slash", "percent"),
#'   or "hash" if not found (default)
#'
#' @keywords internal
get_comment_group <- function(ext) {
  ext <- tolower(ext)

  for (group_name in names(LANGUAGE_GROUPS)) {
    if (ext %in% LANGUAGE_GROUPS[[group_name]]$extensions) {
      return(group_name)
    }
  }

  return("hash")  # Default
}

# Language of an extensionless file named in .FILENAME_MAP, matched without
# regard to case (GNU make reads a "makefile"); NULL for any other name
filename_map_language <- function(file_name) {
  map_index <- match(tolower(file_name), tolower(names(.FILENAME_MAP)))
  if (is.na(map_index)) NULL else .FILENAME_MAP[[map_index]]
}

# Whether each name is one of .FILENAME_MAP's, ignoring case
is_mapped_filename <- function(file_names) {
  tolower(file_names) %in% tolower(names(.FILENAME_MAP))
}

# The default file-name pattern of a scan without `pattern`, marked so that
# it is matched ignoring case: APP.PY, query.SQL and makefile are scanned.
# Only a pattern built here carries the mark, so a pattern the user passes is
# matched as written, even a copy of this one. put_merge() hands its default
# on to put() and put_auto(), and the mark goes with it.
default_file_pattern <- function(detection_only) {
  structure(build_file_pattern(detection_only = detection_only),
            putior_ignore_case = TRUE)
}

# Whether a file-name pattern is a default built by default_file_pattern()
pattern_ignores_case <- function(pattern) {
  isTRUE(attr(pattern, "putior_ignore_case", exact = TRUE))
}

# A file-name pattern as warnings show it, quoted. A default says that it
# ignores case: a copy of it passed back as `pattern` is matched as written
# (Q5 of the E14 review)
describe_file_pattern <- function(pattern) {
  quoted <- paste0("'", pattern, "'")
  if (pattern_ignores_case(pattern)) paste(quoted, "(ignoring case)") else quoted
}

#' Build File Pattern for Supported Extensions
#'
#' Builds a regular expression pattern to match all supported file extensions.
#' Useful for the default pattern parameter in \code{\link{put}} and
#' \code{\link{put_auto}}, which match it ignoring case when they build it
#' themselves (see \code{default_file_pattern()}).
#'
#' @param detection_only Logical. If TRUE, only include extensions with
#'   detection pattern support (R, Python, SQL, Shell, Julia). Default: FALSE
#'
#' @return Character string regular expression pattern
#'
#' @keywords internal
build_file_pattern <- function(detection_only = FALSE) {
  if (detection_only) {
    # Only languages with detection pattern support (18 languages)
    exts <- c("R", "r", "py", "sql", "sh", "jl",
              "js", "jsx", "ts", "tsx", "go", "rs",
              "java", "c", "cpp", "h", "hpp", "m",
              "rb", "lua", "wgsl")
  } else {
    # All supported extensions (annotation parsing only)
    exts <- get_supported_extensions()
    # Add uppercase R variant
    exts <- unique(c(exts, "R"))
  }

  ext_pattern <- paste0("\\.(", paste(exts, collapse = "|"), ")$")

  # Add filename patterns for extensionless files
  filenames <- names(.FILENAME_MAP)
  if (length(filenames) > 0) {
    fn_pattern <- paste0("(^", paste(filenames, collapse = "$|^"), "$)")
    return(paste0("(", fn_pattern, "|", ext_pattern, ")"))
  }
  ext_pattern
}

#' List All Supported Languages
#'
#' Returns a character vector of all programming languages that can have
#' PUT annotations parsed by putior. Note that detection patterns (for
#' \code{put_auto}) may only be available for a subset of these languages.
#'
#' @param detection_only Logical. If TRUE, only return languages with
#'   detection pattern support. Default: FALSE
#'
#' @return Character vector of supported language names
#'
#' @family language-support
#' @export
#'
#' @examples
#' # All languages with annotation parsing support
#' list_supported_languages()
#'
#' # Only languages with auto-detection patterns
#' list_supported_languages(detection_only = TRUE)
list_supported_languages <- function(detection_only = FALSE) {
  if (detection_only) {
    return(.LANGUAGES_WITH_DETECTION)
  }

  # All languages with annotation parsing support
  languages <- character()
  for (group in LANGUAGE_GROUPS) {
    languages <- c(languages, group$languages)
  }
  unique(languages)
}
