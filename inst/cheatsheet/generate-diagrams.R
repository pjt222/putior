#!/usr/bin/env Rscript
# Draw the cheatsheet's diagrams (PNG) with the Mermaid CLI.
# Run from the package root: Rscript inst/cheatsheet/generate-diagrams.R
# Then build the PDF; see inst/cheatsheet/README.md.
#
# Each example diagram is drawn from put() on the annotated files under
# inst/cheatsheet/examples/, the same files the cheatsheet shows; see
# inst/cheatsheet/examples.R. The script stops if an example makes put() warn
# or draws another number of edges than expected.
#
# Prerequisites: Node.js with npx (the pinned Mermaid CLI is fetched on first
# use).

stopifnot(
  "Run this script from the package root" =
    file.exists("DESCRIPTION") && file.exists("inst/cheatsheet/mermaid-config.json")
)

# Draw with the source tree when pkgload is available, the installed package otherwise
if (requireNamespace("pkgload", quietly = TRUE)) {
  pkgload::load_all(".", quiet = TRUE)
} else {
  library(putior)
}
source("inst/cheatsheet/examples.R")

# Mermaid CLI and Mermaid, both pinned (#57). mermaid-cli 12.0.0 accepts
# Mermaid ^12.0.0, so Mermaid is pinned next to it, to the version that
# drew the committed images in inst/cheatsheet/diagrams/ (the site's
# version when they were drawn; the pkgdown site and the sandbox may load
# a newer one). tests/mermaid/validate.mjs checks that this pin is a
# tested version. The first run downloads the CLI and a Chrome for
# puppeteer (about 1.4 GB) and needs Node.js 22.13 or later.
# mermaid-config.json gives Mermaid 11's drawing (dagre layout, classic
# look, 200px label wrapping, no minimum node width), which Mermaid 12 does
# not use by default.
# PUTIOR_MMDC overrides the command, for example a local install. Put a
# path with spaces in single quotes; on Windows the command runs inside
# WSL, so it needs WSL paths:
#   PUTIOR_MMDC="'/path/to/node_modules/.bin/mmdc' -p puppeteer.json"
mermaid_cli <- Sys.getenv(
  "PUTIOR_MMDC",
  "npx --yes -p @mermaid-js/mermaid-cli@12.0.0 -p mermaid@12.3.0 mmdc"
)
# The shared configuration (also used by the demo GIF script), plus
# useMaxWidth: false. Without it, a diagram wider than the CLI's 800 px page
# is shrunk to fit, so its text comes out smaller than in the others; the
# cheatsheet prints every diagram at one scale and needs them at full size.
shared_config_lines <- readLines("inst/cheatsheet/mermaid-config.json")
flowchart_line <- grep('"flowchart": {', shared_config_lines, fixed = TRUE)
stopifnot(length(flowchart_line) == 1)
mermaid_config_file <- tempfile("mermaid-config-", fileext = ".json")
writeLines(append(shared_config_lines, '    "useMaxWidth": false,', after = flowchart_line),
           mermaid_config_file)

output_dir <- "inst/cheatsheet/diagrams"
if (!dir.exists(output_dir)) dir.create(output_dir, recursive = TRUE)

# The cheatsheet shows the hex logo. Typst reads files only from the
# cheatsheet's folder, so the logo is copied next to the diagrams.
stopifnot(file.copy("man/figures/logo.png", file.path(output_dir, "logo.png"), overwrite = TRUE))

# Helper function to render Mermaid diagram using mmdc (Mermaid CLI)
# Handles Windows R + WSL mmdc cross-platform scenario
render_mermaid_diagram <- function(mermaid_code, output_file, bg_color = "white", scale = 4) {
  # Write mermaid code to temp file
  mmd_file <- tempfile(fileext = ".mmd")
  writeLines(mermaid_code, mmd_file)

  # Detect platform and construct appropriate command
  is_windows <- .Platform$OS.type == "windows"

  if (is_windows) {
    # Convert Windows paths to WSL paths for mmdc running in WSL
    mmd_abs <- normalizePath(mmd_file, winslash = "/")
    out_abs <- normalizePath(output_file, winslash = "/", mustWork = FALSE)

    convert_to_wsl <- function(path) {
      if (grepl("^[A-Za-z]:", path)) {
        drive <- tolower(substr(path, 1, 1))
        rest <- substr(path, 3, nchar(path))
        paste0("/mnt/", drive, rest)
      } else {
        path
      }
    }
    mmd_wsl <- convert_to_wsl(mmd_abs)
    out_wsl <- convert_to_wsl(out_abs)
    config_wsl <- convert_to_wsl(normalizePath(mermaid_config_file, winslash = "/"))

    # Call the Mermaid CLI through wsl.exe - source nvm to get node in PATH
    cmd <- sprintf(
      'wsl bash -ic "source ~/.nvm/nvm.sh && %s -i \\"%s\\" -o \\"%s\\" -b \\"%s\\" -s %d -c \\"%s\\""',
      mermaid_cli, mmd_wsl, out_wsl, bg_color, scale, config_wsl
    )
  } else {
    # Native Unix/WSL - call the Mermaid CLI directly
    cmd <- sprintf(
      '%s -i "%s" -o "%s" -b "%s" -s %d -c "%s"',
      mermaid_cli, mmd_file, output_file, bg_color, scale, mermaid_config_file
    )
  }

  cat("Rendering:", basename(output_file), "...\n")
  # stderr stays visible, so that a failure shows the CLI's own message
  result <- system(cmd, intern = FALSE, ignore.stdout = TRUE)

  if (result != 0 || !file.exists(output_file)) {
    # Clean up temp file on failure
    unlink(mmd_file)
    warning("Failed to render diagram with: ", mermaid_cli, " (see the error above)")
    return(FALSE)
  }

  # Clean up temp file on success
  unlink(mmd_file)

  cat("  Created:", output_file, "\n")
  TRUE
}

# =============================================================================
# The example diagrams, drawn from the annotated example files
# =============================================================================

diagrams <- lapply(
  stats::setNames(nm = names(cheatsheet_examples)),
  draw_cheatsheet_example
)

# Generate all diagrams
cat("Generating cheatsheet diagrams with mmdc...\n")
cat("Using scale factor 4 for high resolution\n\n")

success_count <- 0
for (name in names(diagrams)) {
  output_file <- file.path(output_dir, paste0(name, ".png"))
  if (render_mermaid_diagram(diagrams[[name]], output_file, bg_color = "white", scale = 4)) {
    success_count <- success_count + 1
    # The code the PNG was drawn from; the cheatsheet render compares it
    # (binary connection: LF line ends on Windows too, as .gitattributes wants)
    mmd_connection <- file(file.path(output_dir, paste0(name, ".mmd")), "wb")
    writeLines(normalize_mermaid_ids(diagrams[[name]]), mmd_connection, useBytes = TRUE)
    close(mmd_connection)
  }
}

cat("\nDone! Generated", success_count, "of", length(diagrams), "diagrams.\n")
if (success_count != length(diagrams)) {
  stop("Only ", success_count, " of ", length(diagrams), " diagrams were drawn", call. = FALSE)
}

# Show file sizes
cat("\nFile sizes:\n")
for (name in names(diagrams)) {
  f <- file.path(output_dir, paste0(name, ".png"))
  if (file.exists(f)) {
    cat(sprintf("  %s: %s KB\n", basename(f), round(file.size(f) / 1024, 1)))
  }
}
