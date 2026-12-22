# Changelog

## putior 0.2.0

### Breaking Changes

- [`put()`](https://pjt222.github.io/putior/reference/put.md) now
  defaults to `recursive = TRUE` (previously `FALSE`), as do the new
  functions
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  and
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md).
  Directory scans now include subdirectories by default. Pass
  `recursive = FALSE` for the old behavior.
  ([\#34](https://github.com/pjt222/putior/issues/34))

- [`put()`](https://pjt222.github.io/putior/reference/put.md) scans all
  supported file types by default, not only `.R`, `.r`, `.py`, `.sql`,
  `.sh` and `.jl` files, so an unchanged call can return more nodes, for
  example from `.js` or `.yaml` files. Pass
  `pattern = "\\.(R|r|py|sql|sh|jl)$"` for the old behavior. See
  Improvements for details.

- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  output now starts with a frontmatter block that keeps Mermaid 11’s
  drawing on Mermaid 12 renderers that set a theme: GitHub has drawn
  Mermaid 12’s “neo” look, with labels wrapped at 120px, since it moved
  to Mermaid 12.1.0 in October 2026. The block sets the dagre layout,
  the classic look, a 200px wrapping width and no minimum node width; it
  sets no theme, so the page’s light or dark theme still applies.
  Mermaid 9.3.0 to 11.17.2 draw the same with or without it. The new
  argument `mermaid_config` takes `"classic"` (the default), `"none"`
  for the previous output, or a named list written as the configuration.
  The title, if any, shares the frontmatter. The MCP `put_diagram` tool
  has the same argument. Mermaid reads the frontmatter only at the very
  start of the diagram code, and versions before 9.3.0 not at all: text
  in front of it, such as an `%%{init}%%` line, makes the diagram fail
  to parse, so use `mermaid_config` instead, or `"none"` for such hosts.
  ([\#54](https://github.com/pjt222/putior/issues/54))

- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  output now also carries accessibility metadata for screen readers,
  right after the `flowchart` line: `accTitle` with the `title`, if one
  is given, and `accDescr` with a summary such as “Workflow with 4 steps
  and 3 data files.” (`.internal` variables are not counted as files).
  Mermaid puts them into the SVG’s `<title>` and `<desc>`; the
  frontmatter title alone does not (Mermaid 10.5.0 and later). The title
  is escaped so that Mermaid shows it as written: like labels, plus `<`
  and `%%{`, which Mermaid’s sanitizer and directive handling would
  change. Mermaid reads these lines from 9.1.0 on; for an older renderer
  use `accessibility = FALSE` together with `mermaid_config = "none"`.
  The MCP `put_diagram` tool has the same argument.
  [`?put_diagram`](https://pjt222.github.io/putior/reference/put_diagram.md)
  and `GUIDE.md` now list the Mermaid versions that putior supports and
  that its CI tests. A decision node with the id `accDescr` is now
  written as `node_accDescr`: `accDescr{` started an accDescr block, and
  the node lost its shape and label.
  ([\#50](https://github.com/pjt222/putior/issues/50))

- With `show_artifacts = TRUE`,
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  now draws each data hop once, through the file’s node
  (`script --> file --> script`). Before, it also drew a direct edge
  between the two scripts, so every hop appeared twice and the diagram
  had about 1.5 times the edges it needed, which brings Mermaid’s
  500-edge limit closer. A script that another script reads (such as
  `utils.R`) has no file node and keeps its direct edge.
  `artifact_edges = "both"` draws the direct edges as before; the MCP
  `put_diagram` tool has the same argument.
  ([\#55](https://github.com/pjt222/putior/issues/55))

### New Features

Everything in this section is new since putior 0.1.0. Where an entry
says what changed or what happened before, it describes development
versions of 0.2.0, not putior 0.1.0.

#### MCP Server Integration

- Added
  [`putior_mcp_server()`](https://pjt222.github.io/putior/reference/putior_mcp_server.md)
  to expose putior functions as MCP tools for AI assistants
- Added
  [`putior_mcp_tools()`](https://pjt222.github.io/putior/reference/putior_mcp_tools.md)
  to get/filter tool definitions for custom MCP integrations
- 16 tools available: `put`, `put_diagram`, `put_auto`, `put_generate`,
  `put_merge`, `get_comment_prefix`, `get_supported_extensions`,
  `list_supported_languages`, `get_detection_patterns`,
  `get_diagram_themes`, `putior_guide`, `putior_help`,
  `set_putior_log_level`, `is_valid_put_annotation`, `split_file_list`,
  `ext_to_language`
- Supports Claude Code, Claude Desktop, and other MCP-compatible clients
- Tools return JSON (workflow data as one object per node) or plain
  text. They print nothing, because with the stdio transport stdout is
  the protocol channel, and never write files or the clipboard, so every
  tool except `set_putior_log_level` is read-only. The `put_diagram`
  tool scans a `path` and returns the Mermaid code.
  ([\#65](https://github.com/pjt222/putior/issues/65))
- The `put_diagram` tool takes a `source` argument: `annotations` (the
  default) scans with
  [`put()`](https://pjt222.github.io/putior/reference/put.md), `auto`
  draws the workflow that
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md)
  detects, and `merge` combines both like
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md),
  with `merge_strategy`. When a scan finds nothing and R warned (the
  directory is empty, no file matches `pattern`, a file cannot be read),
  the scan tools now fail with R’s warnings instead of returning `[]` or
  empty text: the warnings never reached the client. When nothing
  warned, `put_diagram` says what is missing for its `source`: no
  annotations (and it suggests `source = "auto"`), or no file that
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md)
  can analyze. ([\#73](https://github.com/pjt222/putior/issues/73))
- An argument that a client sends as `null` gets its default. Before,
  most arguments of the scan and diagram tools and of
  `list_supported_languages` then stopped the call with “argument is of
  length zero”.
- R warnings now reach the client. Over stdio they never did: they were
  written to stderr when the server stopped, so a `<` in a title or
  label, a diagram over Mermaid’s limits or an invalid annotation went
  unnoticed. A tool that warned returns the warnings (at most 20, each
  cut to 1,000 characters) as a second text item after its unchanged
  result. For `put_diagram` they are Mermaid comment lines, so the
  diagram still renders when a client joins both items, and a `%%{` in a
  quoted label cannot act as a directive. An error lists the warnings
  raised before it. The MCP server needs mcptools 1.0.0 or later, which
  passes such a list on; older versions turned it into `"<object>"`
  text.
- [`putior_mcp_server()`](https://pjt222.github.io/putior/reference/putior_mcp_server.md)
  serves only its 16 tools. mcptools’ tools for choosing a running R
  session (`list_r_sessions`, `select_r_session`) were on as well, so
  clients saw 18 tools, and a call could run in a user’s live R session
  instead of the server’s own process.
- Over HTTP (`type = "http"`), the tools scan only the folder given as
  `root` (default: the working directory), with the ACP server’s rules,
  and replies show the root as `<root>`; before, a client could scan any
  folder the server’s R process could read. `put_diagram` refuses
  `enable_clicks` over HTTP, as its links name files by their path on
  the server. A `token` makes mcptools require the header
  `Plumber-Shared-Secret: <token>`; a server on an address other than a
  loopback one refuses to start without one. Without a token, the server
  answers only requests addressed to a loopback name (against DNS
  rebinding). mcptools’ own settings (trusted hosts, shared secret) stay
  in force. Before serving, the server tests that mcptools refuses
  requests without the token or from an untrusted Host, and does not
  start if it does not. Over stdio nothing changes.
  [`?putior_mcp_server`](https://pjt222.github.io/putior/reference/putior_mcp_server.md)
  describes the security model.
  ([\#111](https://github.com/pjt222/putior/issues/111))

#### ACP Server Integration

- Added
  [`putior_acp_server()`](https://pjt222.github.io/putior/reference/putior_acp_server.md)
  to expose putior as an ACP agent for inter-agent communication via
  REST API
- Added
  [`putior_acp_manifest()`](https://pjt222.github.io/putior/reference/putior_acp_manifest.md)
  for agent discovery
- Supports natural language requests for all core operations
- Requests may scan only the folder given as `root` (default: the
  working directory) and what lies below it; a path outside it, also
  through a symbolic link, is rejected, and a scan skips files that
  links inside it lead outside to (a folder with more than 200 such
  links is refused). Before, a request could name any absolute path the
  server’s R process could read. Network and device paths are rejected
  before the disk is touched, and messages show the root as `<root>`. A
  `token` makes the server require `Authorization: Bearer <token>` on
  `/runs`; a server on an address other than a loopback one refuses to
  start without one. Without a token, the server answers only requests
  addressed to a loopback name (against DNS rebinding). `POST /runs`
  needs `Content-Type: application/json`, and a `Content-Length` over 1
  MB is refused; these checks, the Host and the token come before the
  request is handled. Run IDs are 128 random bits from openssl, also
  without the uuid package, where they were a timestamp and a counter
  that another client could guess.
  [`?putior_acp_server`](https://pjt222.github.io/putior/reference/putior_acp_server.md)
  describes the security model.
  ([\#111](https://github.com/pjt222/putior/issues/111))
- A path with `..` or control characters ends the run with an error; it
  used to be replaced by `.` with a warning in the server log, so the
  run scanned the server’s working directory. An unquoted `../` path is
  now recognized, so it is rejected too instead of being ignored.
- Unquoted paths in a request work: `scan ./R/` read the path as `./R/`,
  with the space in front, and reported that it does not exist.
- Requests name paths in more forms: Windows paths (`D:/data`,
  `C:\Users\me`), `~/` paths, relative paths such as `R/` that exist,
  and paths in backticks or curly quotes; punctuation after a path
  (`./R?`) is dropped. A path-like word wins over a quoted word that is
  not one (`for ./R/ using the 'dark' theme`, `titled "ETL" for ./R/`),
  a theme or direction name is never the path, and an apostrophe
  (“Let’s”) is no quote. A lone `/`, `\`, `~` or drive in prose is not
  taken for the root of a drive or the home directory. A scan with no
  path in the request reads the server’s `root` folder and says so;
  before, an unrecognized path silently gave the results of another
  folder. A `..` after a drive (`D:..\x`) is rejected like any other.
  ([\#109](https://github.com/pjt222/putior/issues/109))
- The server works over HTTP. Every `POST /runs` failed with “500
  Internal Server Error”: plumber2’s JSON parser turns the request’s
  `input` into a data frame, which the request handling did not expect.
  The tests had called the handlers directly; a test now sends real
  requests to a running server. Responses now give scalars as JSON
  scalars (`"name": "putior"`, not `["putior"]`), a missing session id
  as `null`, and `GET /runs/<run_id>` returns a stored run.
  ([\#113](https://github.com/pjt222/putior/issues/113))
- Warnings that R raises during a run (invalid annotations, a `<` in a
  label, …) come as a second `text/plain` part of the output; the server
  only logged them.
- A scan whose annotations name no input (or no label) is listed; the
  run stopped with “missing value where TRUE/FALSE needed”.

#### Multi-Language Comment Syntax (30+ Languages)

- Added support for 30+ programming languages with automatic comment
  prefix detection
- Comment styles: `#` (R, Python, Shell, etc.), `--` (SQL, Lua,
  Haskell), `//` (JavaScript, TypeScript, C/C++, Go, Rust, Java, etc.),
  `%` (MATLAB, LaTeX)
- Added
  [`get_comment_prefix()`](https://pjt222.github.io/putior/reference/get_comment_prefix.md),
  [`get_supported_extensions()`](https://pjt222.github.io/putior/reference/get_supported_extensions.md),
  [`ext_to_language()`](https://pjt222.github.io/putior/reference/ext_to_language.md)
- Added
  [`list_supported_languages()`](https://pjt222.github.io/putior/reference/list_supported_languages.md)
  to enumerate all supported languages

#### Auto-Detection Patterns (18 Languages, 902 Patterns)

- Full auto-detection for: R, Python, SQL, Shell, Julia, JavaScript,
  TypeScript, Go, Rust, Java, C, C++, MATLAB, Ruby, Lua, WGSL,
  Dockerfile, Makefile
- Pattern inheritance: TypeScript extends JavaScript, C++ extends C
- Single authoritative language registry (`R/language_registry.R`)

#### LLM Detection Patterns

- 54 patterns for modern AI/ML libraries across R and Python
- R: ellmer, tidyllm, httr2 (API requests)
- Python: ollama, openai, anthropic, langchain, transformers, litellm,
  vllm, google generative AI, groq

#### Auto-Annotation Feature

- Added
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md)
  for automatic workflow detection from code analysis
- Added
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  for generating PUT annotation comments (roxygen2-style)
  - Now supports `output = "raw"` for programmatic access
- Added
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)
  for combining manual and auto-detected annotations
  - Three merge strategies: “manual_priority”, “supplement”, “union”
  - Like [`put()`](https://pjt222.github.io/putior/reference/put.md), it
    warns about issues in the manual annotations, such as an unknown
    node type, a continued line that lost its comment prefix or a
    repeated id; `validate = FALSE` turns these warnings off. The MCP
    `put_merge` tool has the argument too, and the MCP `put_diagram`
    tool with `source = "merge"` and the ACP merge operation report the
    warnings

#### Colorblind-Safe Themes

- Added 4 viridis family themes for accessibility:
  - `viridis`: Purple-blue-green-yellow (general accessibility)
  - `magma`: Purple-red-yellow (high contrast, print-friendly)
  - `plasma`: Purple-pink-orange-yellow (presentations)
  - `cividis`: Blue-gray-yellow (deuteranopia/protanopia optimized)
- The four themes use colors of the perceptually uniform viridis
  palettes; like all themes, they are checked for contrast also in
  simulated deuteranopia, protanopia and tritanopia.

#### Custom Theme API

- Added
  [`put_theme()`](https://pjt222.github.io/putior/reference/put_theme.md)
  for creating custom color palettes
  ([\#39](https://github.com/pjt222/putior/issues/39)). The text color’s
  key is `color`, also spelled `colour`; the outline is `stroke`.
- New `palette` parameter on
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  accepts `putior_theme` objects
- Override individual node types (input, process, output, decision,
  artifact, start, end)
- Base theme inheritance — customize only what you need. An override
  keeps every key it does not set from the `base` theme’s style for that
  node type, including the text color and the border width (3px for
  start and end nodes, 1px for artifacts); earlier development versions
  dropped the unset keys and forced a 2px border
  ([\#61](https://github.com/pjt222/putior/issues/61)). If an override
  changes how light `fill` is, set `color` too, so the label stays
  readable

#### Block Comment Annotations

- Added PUT annotation support inside `/* */` and `/** */` block
  comments ([\#37](https://github.com/pjt222/putior/issues/37))
- Use `* put` as line prefix inside block bodies for all `//`-prefix
  languages
- Supports single-line block comments and JSDoc-style patterns

#### File Exclusion

- Added `exclude` parameter to
  [`put()`](https://pjt222.github.io/putior/reference/put.md),
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md),
  and
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)
  for regex-based file exclusion
  ([\#38](https://github.com/pjt222/putior/issues/38))
- Added `include_hidden` parameter to
  [`put()`](https://pjt222.github.io/putior/reference/put.md),
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md),
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)
  and the MCP scan tools. A folder scan leaves out files and folders
  whose names start with a dot, such as `.github/`; with
  `include_hidden = TRUE` it reads them too. The sandbox now says when
  it does not scan a file for this reason.

#### WGSL Shader Language Support

- Registered `.wgsl` with `//` comment prefix
  ([\#31](https://github.com/pjt222/putior/issues/31))
- 17 auto-detection patterns for GPU bindings, textures, samplers, and
  naga-oil imports

#### Dockerfile Support

- Handle extensionless Dockerfile via `.FILENAME_MAP`
  ([\#35](https://github.com/pjt222/putior/issues/35))
- 13 detection patterns for FROM, COPY, ADD, EXPOSE, VOLUME, CMD, RUN

#### Makefile Support

- Handle Makefile and GNUmakefile via `.FILENAME_MAP`
  ([\#36](https://github.com/pjt222/putior/issues/36))
- 10 detection patterns for include, wildcard, target rules, install,
  shell commands

#### Metadata Display

- Added `show_source_info` parameter to
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  for displaying source file information in diagram nodes
- Added `source_info_style` parameter with “inline” and “subgraph”
  display options

#### Clickable Hyperlinks

- Added `enable_clicks` parameter to
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  for making nodes clickable
- Added `click_protocol` parameter: “vscode” or “file”. The development
  version also offered “rstudio”, which was removed before release:
  RStudio has no URL scheme for opening files, so `rstudio://` links did
  nothing. `click_protocol = "rstudio"` now warns and writes `file://`
  links. ([\#101](https://github.com/pjt222/putior/issues/101))
- Click tooltips name the line (“Open a.R at line 3”) only for
  `vscode://` links, which open that line; `file://` links have no line
  number.
- Click directives include line numbers when available

#### Structured Logging

- Optional `logger` package integration for debugging annotation parsing
- Log levels: DEBUG, INFO, WARN (default), ERROR
- Added
  [`set_putior_log_level()`](https://pjt222.github.io/putior/reference/set_putior_log_level.md)
  for configuration
- Per-call override via `log_level` parameter on core functions

#### S3 Workflow Class

- Workflow data frames now have `putior_workflow` S3 class
- Added
  [`print.putior_workflow()`](https://pjt222.github.io/putior/reference/print.putior_workflow.md)
  for concise workflow summaries
- Added
  [`summary.putior_workflow()`](https://pjt222.github.io/putior/reference/summary.putior_workflow.md)
  for structured summary information
- `putior_workflow` inherits from `data.frame`, so code that uses the
  result as a data frame keeps working

#### Interactive Sandbox

- New
  [`run_sandbox()`](https://pjt222.github.io/putior/reference/run_sandbox.md)
  opens an interactive Shiny app for trying PUT annotations: paste or
  type annotated code, simulate several files, and see the workflow
  diagram update as you edit (needs the shiny package)
- Added copy-to-clipboard button for quick Mermaid code export
- Added optional shinyAce syntax highlighting (graceful degradation)
- The sandbox loads Mermaid 12.3.0 from jsdelivr, pinned with a
  Subresource Integrity hash
  ([\#48](https://github.com/pjt222/putior/issues/48)). It draws
  diagrams in Mermaid 11’s classic style (dagre layout, classic look,
  200px label wrapping, no minimum node width), which putior’s themes
  are made for and which GitLab, Quarto and VS Code show. GitHub moved
  to Mermaid 12 in October 2026 and draws putior diagrams in the neo
  look with labels wrapped at 120px
  ([\#54](https://github.com/pjt222/putior/issues/54)). A diagram with a
  syntax error shows Mermaid’s error message. Mermaid 12 needs a current
  browser (ES2024; Safari 17.4 or later)
- File markers (`# ===== File: name.R =====`) are read one line at a
  time, with any spaces or tabs around them, at least three `=` and an
  optional closing run, so an unclosed marker no longer takes the next
  file with it and a name containing `=` is recognized. When two
  simulated files have the same name (ignoring case), both are kept, the
  later one in a `copy_2/` folder, and the status line says so; so does
  text before the first marker, which is ignored. File names are made
  safe to write on Windows (trailing dots dropped, characters such as
  `:` or `?` replaced), and a file that still cannot be written is left
  out with a note instead of emptying the whole diagram
  ([\#53](https://github.com/pjt222/putior/issues/53))
- The status line shows the warnings that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) gives for
  the text, such as an annotation it cannot read, a continued line that
  lost its comment prefix or a repeated id. Their line numbers are the
  editor’s, also when the text simulates several files. A warning that
  names the app’s scratch folder shows it as `<sandbox>`. When no file
  name is one that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) scans, the
  status line says how to name the files
- If Mermaid cannot be loaded from jsdelivr (no network, a blocked CDN),
  the preview says so instead of staying blank, and the copy button and
  the Mermaid Code tab still work. A diagram that changes while the
  preview is hidden is drawn as soon as the preview is visible again,
  whether its tab is shown or a collapsed pane is opened
  ([\#64](https://github.com/pjt222/putior/issues/64))

#### Documentation

- Documented all valid `node_type` values across vignettes and reference
  ([\#40](https://github.com/pjt222/putior/issues/40))
- 8 comprehensive vignettes including quick-start, annotation guide,
  features tour, API reference, showcase, troubleshooting,
  quick-reference, and AI integration
- A two-page cheatsheet for US Letter
  (`inst/cheatsheet/putior-cheatsheet.pdf`): annotation syntax, comment
  prefixes, node types, functions, diagram options, themes and three
  examples, with every diagram drawn from the example files shown next
  to it. `putior_help("cheatsheet")` prints where it is installed. The
  README, the site’s navigation bar and the quick-start vignette link
  it. It is licensed CC BY 4.0 (see `LICENSE.note`); its source is a
  Quarto document rendered through Typst (`inst/cheatsheet/README.md` in
  the repository).
- 20 example files in `inst/examples/`
- [`putior_guide()`](https://pjt222.github.io/putior/reference/putior_guide.md)
  and
  [`putior_help()`](https://pjt222.github.io/putior/reference/putior_help.md)
  for in-session reference
- The 0.1.0 vignette `getting-started` is replaced by `quick-start` and
  `annotation-guide`

### Improvements

- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  checks `direction`: it takes `"TD"`, `"TB"`, `"LR"`, `"BT"` or `"RL"`
  (or an unambiguous abbreviation, such as `"L"`), and other values give
  an error. 0.1.0 wrote any value into the diagram, which Mermaid then
  could not parse.
- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  warns when a diagram is over Mermaid’s default limits of 500 edges
  (`maxEdges`) or 50,000 characters (`maxTextSize`). Renderers such as
  GitHub, GitLab and Quarto then show an error or an empty placeholder,
  and the diagram cannot raise either limit itself. The size is counted
  as `mermaid.render()` counts it (without the frontmatter and comments,
  with the newline that ends a code block), and the Mermaid check
  confirms both limits at the boundary. Hosts that use `mermaid.run()`,
  such as pkgdown sites, count up to a few characters less, so the
  warning there can come a little early, never late. The warning names
  the options;
  [`?put_diagram`](https://pjt222.github.io/putior/reference/put_diagram.md)
  and the troubleshooting vignette describe both limits. Large diagrams
  are also much faster to generate: a 500-step chain took about two
  minutes, because every input looked through every step’s outputs, and
  now takes about two seconds.
  ([\#56](https://github.com/pjt222/putior/issues/56))
- An annotation line that is not valid UTF-8, such as one with a Latin-1
  `é`, is now left out on R 4.1 and 4.2 too, with the lines it continues
  into, as on newer R versions. Before, R 4.1 on Linux lost all
  annotations of the file, and R 4.2, or R 4.1 on Windows, could return
  the invalid text. The package is now checked on R 4.1 in CI.
- [`?put_diagram`](https://pjt222.github.io/putior/reference/put_diagram.md)
  and the troubleshooting vignette describe what Mermaid 13 (13.0.0,
  December 2026) does differently with putior’s diagrams: it ignores the
  `look` setting, removes the links of `enable_clicks = TRUE`, shows
  some characters in tooltips and in the screen reader title as
  entities, shows math and some HTML tags in labels as written, and has
  other size limits. The output of
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  is unchanged.
- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  writes one `class` line for all nodes of a style, such as
  `class load,clean,report processStyle`, instead of one line per node.
  A diagram in which several nodes share a style is shorter (by 23
  characters for each further process node), so it reaches Mermaid’s
  50,000-character limit later.
- `put_diagram(output = "clipboard_raw")` copies the bare Mermaid code
  to the clipboard. `output = "clipboard"` still copies it inside a
  ```` ```mermaid ```` fence, as the console prints it, which a README
  or an issue needs; Mermaid’s parser rejects the fence (“No diagram
  type detected”), so an editor that hands the text to Mermaid as it is
  needs the bare code. Likewise `put_diagram(output = "file_raw")`
  writes the bare code to `file`, for a `.mmd` file that mermaid-cli
  renders; `output = "file"` still writes the fence. `file` now defaults
  to `NULL`, which means `workflow_diagram.md` for `"file"`, as before,
  and `workflow_diagram.mmd` for `"file_raw"`. An unknown `output` value
  now warns and lists the valid values (0.1.0 printed the diagram
  without a word). For a value with a dot, a slash or a backslash, the
  warning suggests `output = "file_raw"` if it ends in `.mmd` or
  `.mermaid` and `output = "file"` otherwise, with the value as `file`;
  a value without them, such as `"file_rw"`, gets only the list. An
  `output` value that is not one string, such as a number or `NA`, now
  stops with an error; before, a number picked an output by its position
  in the list, without a warning. The MCP tools are unchanged: none of
  them writes to the clipboard or to a file
- [`put()`](https://pjt222.github.io/putior/reference/put.md)’s warning
  about repeated ids says where they are: for each id, the file and line
  of the annotations that use it, as in
  `load_data: load.R line 2, old/load.R line 2`; a file is named by its
  path below the scanned folder. 0.1.0 named only the ids. A long list
  is shortened, so that the advice at the end of the warning stays in
  view (R prints the first 1,000 bytes of a warning unless
  `warning.length` is changed): of one id’s places the first five are
  listed (down to two for a first id whose places are very long), and
  the ids are listed in the order in which they repeat until the first
  that does not fit into 900 bytes; the others are counted. One very
  long id or path can still make the warning longer than 1,000 bytes,
  and R then cuts off the advice. An empty id (`id:""`), which has a
  warning of its own, is no longer listed
- [`put()`](https://pjt222.github.io/putior/reference/put.md)’s warnings
  `Validation issues in <file> line N`,
  `Invalid PUT annotation syntax in <file> line N` and
  `Error processing <file>` name a file by its path below the scanned
  folder, as the warning about repeated ids does, so that `R/utils.R`
  and `tests/utils.R` can be told apart now that `recursive = TRUE` is
  the default. 0.1.0 named the file by its base name. A file in the
  scanned folder itself, and a single scanned file, keep their base
  name, and so does a file whose path is not valid in the session’s
  encoding (such as a folder named in Latin-1 on a UTF-8 system)
- [`put()`](https://pjt222.github.io/putior/reference/put.md) scans
  every supported file type by default (see
  [`get_supported_extensions()`](https://pjt222.github.io/putior/reference/get_supported_extensions.md)),
  and files named `Dockerfile`, `Makefile` or `GNUmakefile`. 0.1.0
  scanned `.R`, `.r`, `.py`, `.sql`, `.sh` and `.jl` files. Pass a
  `pattern` to scan fewer types
- [`put()`](https://pjt222.github.io/putior/reference/put.md)’s default
  file-name pattern ignores case, so a scan without `pattern` now also
  finds files such as `APP.PY` and `query.SQL`. 0.1.0’s
  [`put()`](https://pjt222.github.io/putior/reference/put.md) matched
  its default, `"\\.(R|r|py|sql|sh|jl)$"`, as written, so it found `.R`
  and `.r` but not `.PY` or `.SQL`. A pattern you pass is still matched
  as written, case included, even a copy of the default, and so are
  `exclude` patterns. On a file system that tells case apart, `x.py` and
  `x.PY` in one folder are now both scanned. A warning of
  [`put()`](https://pjt222.github.io/putior/reference/put.md),
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  or
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)
  that shows the default pattern adds “(ignoring case)” after it

### Bug Fixes

- Fixed pipe characters (`|`) in node labels breaking Mermaid diagram
  parsing. Pipes are now escaped using the `#124;` entity.
  ([\#33](https://github.com/pjt222/putior/issues/33))
- [`put()`](https://pjt222.github.io/putior/reference/put.md) now gives
  annotations without an `id` a fallback id (`node_1`, `node_2`, …) when
  the uuid package is not installed. Before, such annotations had no id:
  if none had one,
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  failed with a misleading “missing required column(s): id” error, and
  if only some had one, it silently dropped the others. This broke the
  quick-start example and the sandbox templates for anyone without uuid.
  ([\#58](https://github.com/pjt222/putior/issues/58))
- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  no longer fails with “missing value where TRUE/FALSE needed” when no
  annotation of the workflow has a `label`. The nodes then show their
  ids, as a node without a label already did next to labeled ones
- A custom property whose name starts like a standard one, such as
  `label_note` or `input_note`, is no longer taken for the standard one.
  For `label`, `input` and `node_type` this happened when no annotation
  had the standard property: the custom one showed up as the node’s
  label, drew an edge or changed the shape. For `output` it happened
  whenever the annotation itself had none, and `output` then did not
  default to the file name. Validation could also warn about the custom
  property
- Annotation values may now contain the other kind of quote:
  `label:"Don't panic"` and `label:'Say "hi"'` keep their labels.
  Before, [`put()`](https://pjt222.github.io/putior/reference/put.md)
  dropped any value with a quote character in it, without a warning, and
  the node showed its id instead; the troubleshooting vignette even
  recommended `label:"Load 'raw' data"`. There are still no escapes, so
  a value cannot contain its own kind of quote, and backslashes in
  Windows paths stay as they are. A property that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) cannot
  read is now named in its validation warning (with `validate = TRUE`,
  the default) instead of being dropped silently, and
  [`is_valid_put_annotation()`](https://pjt222.github.io/putior/reference/is_valid_put_annotation.md)
  returns `FALSE` for such a line. An annotation that ends with a
  continuation `\` (without a comma before it) on the last line of the
  file no longer loses its last property.
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  wraps a value that contains a double quote in single quotes, so that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) reads its
  suggestions back unchanged.
  ([\#91](https://github.com/pjt222/putior/issues/91))
- A comment may now follow the values of an annotation, as the
  [`put()`](https://pjt222.github.io/putior/reference/put.md) help page,
  the vignettes and the cheatsheet have always shown
  (`# put id:"a", label:"Load" # first step`). Before, the comment made
  the last property unreadable, and it was dropped. Outside quotes,
  whitespace followed by `#`, `--`, `//` or `%` after a value starts the
  comment. In a multiline annotation, a comment may also come before the
  continuation `\` of a line.
  ([\#91](https://github.com/pjt222/putior/issues/91))
- [`put()`](https://pjt222.github.io/putior/reference/put.md) now warns
  when a continuation `\` is followed by a line that does not start with
  the file’s comment prefix (with `validate = TRUE`, the default). A
  blank line counts only when the next non-blank line starts with a
  property (`key:"value"`), with or without the prefix. Such a line ends
  the annotation, as before, so it and the continued lines after it are
  not read as part of the annotation; until now they were dropped
  without a warning. The warning names the line with the `\` and the
  line without the prefix. A `\` on the last line of the file, or one
  followed by the next single-line annotation, still ends the annotation
  without a warning; one followed by a block-comment annotation
  (`/* put ... */`) warns, and both annotations are read.
- [`put()`](https://pjt222.github.io/putior/reference/put.md) now also
  warns when an annotation ends at a line without a continuation `\` and
  the next non-blank line has the comment prefix and starts with a
  property (`key:"value"`), as in `# put id:"a", label:"A"` followed by
  `# output:"a.csv"` (with `validate = TRUE`, the default). Such a line
  is not read as part of the annotation, as before; until now it was
  dropped without a warning.
  [`put()`](https://pjt222.github.io/putior/reference/put.md) cannot
  tell a forgotten `\` from a comment that is shaped like a property,
  such as `# Note: "x" is the raw table`, so that warns too. Code, the
  next annotation, a comment in prose or an empty comment line after the
  annotation gives no warning, and neither does an annotation in a block
  comment, which is read line by line.
- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  gives every node one Mermaid id and uses it in the node definition,
  edges, `class` lines and click directives. Before, edges to an
  artifact whose path has two punctuation characters in a row (such as
  `./raw data (v2).csv`) used a different id than the artifact node, so
  Mermaid drew an extra unlabeled node and left the artifact
  unconnected. Annotation ids that differ only in punctuation (`a-b` and
  `a_b`) were merged into one node with a self-loop; they now stay two
  nodes (`a_b`, `a_b_2`) and
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  warns. Two data files whose names differ only in punctuation get two
  artifact nodes. ([\#46](https://github.com/pjt222/putior/issues/46))
- Node ids that are Mermaid keywords (`end`, `graph`, `flowchart`,
  `subgraph`, `style`, `class`, `classDef`, `click`, `linkStyle`,
  `call`, `href`, `interpolate`, and the link targets `_self`, `_blank`,
  `_parent`, `_top`) made the whole diagram fail to parse. They are now
  written as `node_end` and so on. `id:"end"` is a natural name for a
  pipeline’s last step.
  ([\#45](https://github.com/pjt222/putior/issues/45))
- A diagram was not drawn if a node with the id `constructor`,
  `toString`, `valueOf`, `hasOwnProperty`, `isPrototypeOf`,
  `propertyIsEnumerable` or `toLocaleString` had a connection or was in
  a subgraph: every JavaScript object has properties with these names,
  and Mermaid 11 and 12 look ids up in plain objects and find these
  there. They are now written as `node_constructor` and so on.
- With `show_files = TRUE`, edge labels are now quoted and escaped like
  node labels (`-->|"raw data (v2).csv"|`). A file name with parentheses
  or other special characters made the diagram fail to parse.
  ([\#45](https://github.com/pjt222/putior/issues/45))
- The `title` of
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  is now written as a quoted YAML string. A title with `:` (such as
  `"ETL: stage 1"`) made the diagram fail to parse, and text after `#`
  was dropped as a YAML comment.
  ([\#45](https://github.com/pjt222/putior/issues/45))
- A `#` in a label that Mermaid would read as a character entity is now
  escaped as `#35;`. Mermaid decodes `#<name>;` and `#<digits>;`, so a
  label such as
  `Step `[`#35`](https://github.com/pjt222/putior/issues/35)`;` was
  shown as `Step #`. A plain `#` (`C#`,
  `item `[`#1`](https://github.com/pjt222/putior/issues/1)) is left
  alone.
  [`?put_diagram`](https://pjt222.github.io/putior/reference/put_diagram.md)
  now describes how labels and ids are written.
  ([\#45](https://github.com/pjt222/putior/issues/45))
- Labels that contain Mermaid syntax are now written so that Mermaid
  shows them as written. Mermaid read a line with `direction`,
  whitespace and `TB`, `BT`, `RL` or `LR` (and `TD` from Mermaid 11.17.2
  on), as in “Change direction LR to TB”, as a direction statement and
  dropped it: the node lost its label, and with
  `source_info_style = "subgraph"` a file named `direction LR.R` made
  the diagram fail to parse. That whitespace is now written as an entity
  (`direction#32;LR`). The same rule spans line breaks, so an edge to an
  id ending in `direction` (`wind_direction`) followed by an edge from
  an id starting with `LR` (`LR_prep`) lost both edges; such an edge now
  ends with `;`. On a line where `style` or `classDef` comes before it,
  in the label or in the node id, a `:` followed by an escaped
  character, as in `style:"bold"` (written `style:#quot;bold#quot;`), is
  now written as `#58;`: Mermaid removed the last `;` of such a line and
  showed `style:"bold#quot`.
  ([\#89](https://github.com/pjt222/putior/issues/89))
- A `%%{` in a node, edge or subgraph label is now written with its
  first `%` as `#37;`, so that Mermaid shows it as written. Mermaid
  removes `%%{...}%%` directives from the whole diagram text before it
  parses it, so a label such as “Budget 50%%{x: draft” was cut short or
  made the diagram fail to parse, and with a later `}%%` the text in
  between was lost.
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  now also warns when the `title` contains a `<`: the drawn title then
  shows HTML entities such as `&lt;`, `&gt;` and `&amp;` and drops text
  that looks like an HTML tag, and no escape avoids that. The `accTitle`
  line shows the title as written.
  ([\#98](https://github.com/pjt222/putior/issues/98))
- A label with U+2028 or U+2029 (line and paragraph separator) followed
  by `%%` made the diagram fail to parse: Mermaid removes comment lines
  with a JavaScript regex that treats these characters as line ends.
  They are now written as spaces, as line breaks are. The title, the
  accTitle line and click tooltips already replaced them, except in the
  C locale; they now do so there too.
  ([\#104](https://github.com/pjt222/putior/issues/104))
- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  now warns when a drawn label contains a `<` before a letter, `/`, `!`
  or `?`, such as `n<threshold` or `<draft>`: Mermaid draws labels as
  HTML and reads it as the start of a tag, so the text up to the next
  `>` disappears (`a<b and c>d` shows “ad”). The docs show `&lt;` for a
  `<` that should show (`\lt` in `$$...$$` math). The tags `br`, `b`,
  `i`, `em`, `strong`, `sub`, `sup`, `code` and `span` still count as
  intended HTML. ([\#102](https://github.com/pjt222/putior/issues/102))
- Fixed documentation using deprecated `name` instead of `id` in
  examples
- Replaced unsafe `1:nrow()` loops with `seq_len(nrow())` to handle
  empty data frames
- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  gives a node without `node_type` the theme’s process style. Such a
  node was drawn with the process shape, the documented default, but
  without a style, so Mermaid drew it in its own default colors under
  every theme. This includes every node of a project whose annotations
  set no `node_type` at all. An empty `node_type` counts as none; a
  `node_type` putior does not know, such as a misspelled one, still gets
  no style. Each untyped node adds a `class` line, as typed nodes always
  did, so a diagram close to Mermaid’s 50,000-character limit can now go
  over it
  ([`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  warns).
- The light theme, the default, draws `start` nodes with darker text
  (`#9a3412`) and outline (`#e65100`). The text had a contrast of 3.46:1
  against the node’s fill, below the 4.5:1 that WCAG asks for text, and
  the outline 2.70:1 against a white page, below 3:1.
- The `dark`, `auto`, `minimal` and `github` themes have new colors. In
  `dark`, `auto` and `minimal`, node text or outlines were hard to see.
  Node text now has a contrast of at least 4.5:1 against its fill, and
  each node’s outline or fill at least 3:1 against GitHub’s dark page
  (`#0d1117`) and, for all but `dark`, against a white page. This holds
  also in simulated deuteranopia, protanopia and tritanopia. Some picks
  also keep node types apart in simulated deuteranopia, where they
  looked alike before.
  - `dark`: the input node is a lighter blue (`#01579b`, outline
    `#039be5`), the process outline lighter, the decision node amber
    (`#ffa000`), and the decision and start nodes have black text.
  - `auto`: all nodes but artifacts have black text (white reached only
    2.15:1 to 4.23:1), and the input fill is lighter (`#60a5fa`), so
    that it differs from the process node; the decision and start
    outlines are darker.
  - `minimal`: darker artifact and start outlines.
  - `github`: the input node is sky blue with a blue outline
    (`#0284c7`), which tells it apart from the process node also in
    simulated deuteranopia, where their fills look alike; the decision
    and start outlines are darker, and the output and end text too.

### Fixes to features that are new in 0.2.0

These entries fix features that were not in putior 0.1.0, or checks
added while 0.2.0 was developed. They matter only to users of a
development version.

- [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md)
  and
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md),
  which derive ids from file names, give files that would share an id
  (`a-b.R` and `a_b.R`, `end.R` and `node_end.R`, or `load.R` in two
  folders) distinct ids (`load`, `load_2`).
  `put_generate(output = "file")` writes each annotation next to the
  file it belongs to; when a file in between gave no annotation, the
  next one went into the wrong `.put` file.
  ([\#46](https://github.com/pjt222/putior/issues/46))
- The sandbox shows diagram errors in its status line instead of a blank
  preview. ([\#58](https://github.com/pjt222/putior/issues/58))
- In a Windows session with a code page such as CP1252 (the default
  before R 4.2), a diagram title, accTitle or click tooltip lost
  characters such as euro signs, curly quotes and dashes: they were
  taken for control characters and written as spaces. They now show.
- The `viridis`, `magma`, `plasma` and `cividis` themes draw each node
  with an outline or fill of at least 3:1 against a white page and
  against GitHub’s dark page (`#0d1117`). Several nodes reached neither:
  light nodes with light outlines against white (`magma`’s output node:
  outline 1.05:1, fill 2.02:1), and dark input nodes with dark outlines
  against the dark page. The new outlines are colors of each theme’s own
  palette; a few were picked to keep 3:1 also in simulated color-blind
  vision. `magma`’s start node has a darker fill (`#f1605d`), which
  tells it apart from the output node also in simulated deuteranopia.
  All outlines but the artifact’s (gray, as before) now come from one
  part of each theme’s palette, in two or three close shades: teal in
  `viridis`, red to pink in `magma` and `plasma`, gray in `cividis`. The
  fills, unchanged but for `magma`’s start node, tell the node types
  apart.
- A
  [`put_theme()`](https://pjt222.github.io/putior/reference/put_theme.md)
  palette inherits the new colors of its base theme, the text color
  included, for every theme whose colors changed (see the entries above
  and under Bug Fixes).
- [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md)
  and
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  name a file as
  [`put()`](https://pjt222.github.io/putior/reference/put.md) does, by
  its path below the scanned folder: in
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md)’s
  warning `Error processing <file>` (which
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  gives too) and in `put_generate(insert = TRUE)`’s messages
  `Skipping <file> - already has PUT annotation` and
  `Inserted annotation into: <file>` and its warning
  `Failed to insert annotation into <file>`; in
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)’s
  warning `The suggested annotation for <file> leaves out its <key>`;
  and in the header line `# Suggested annotations for: <file>` of each
  multiline suggestion, so `R/utils.R` and `tests/utils.R` no longer get
  the same header. They named it by its base name. Now that
  [`put()`](https://pjt222.github.io/putior/reference/put.md)’s warnings
  name the path,
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md),
  which scans with
  [`put()`](https://pjt222.github.io/putior/reference/put.md) and
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
  names a file it cannot read the same way in both warnings.
- The default file-name patterns of
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  and
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)
  ignore case, as
  [`put()`](https://pjt222.github.io/putior/reference/put.md)’s does, so
  a scan without `pattern` also finds files such as `APP.PY` and
  `query.SQL`. All four functions find a `makefile` or `dockerfile` in
  lower case (GNU make reads a `makefile`). A `Dockerfile`, `Makefile`
  or `GNUmakefile` spelled in another case also gets its language, is
  not reported as a file reference without an extension, and is read as
  a file name by
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md).
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md)
  gives `x.py` and `x.PY` in one folder the ids `x` and `x_2`, as it
  already did for `s.r` and `s.R`. An upper-case `.C` or `.H` file is
  read as C++, as gcc reads it:
  [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md),
  and so
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  and
  [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md),
  apply C++’s detection patterns to it. They find C++ reads such as
  `std::ifstream`, but they also take
  `sprintf(path, "frame_%u.raw", n >> shift);` for an input, as they do
  in a `.cpp` file. `ext_to_language("C")` and `ext_to_language("H")`
  give `"cpp"`. `.c` and `.h` stay C, and `.M` stays MATLAB.
- `put_generate(insert = TRUE)` no longer starts a file with a blank
  line, and no longer damages an empty file or one that holds only
  header lines (a shebang, roxygen lines, or comments in its first three
  lines): after the annotation it wrote a line `NA` and, if the file had
  lines, repeated the last one. It now adds a blank line between the
  annotation and the lines before and after it, where there are any,
  unless the next line is already blank (or holds only spaces and tabs).
- `put_generate(insert = TRUE)` finds an existing annotation as
  [`put()`](https://pjt222.github.io/putior/reference/put.md) does: also
  inside a `/* */` or `/** */` block, and no longer in a comment where
  `put` is not followed by a space, `|` or `:`, such as
  `# putative outlier filter`. It added a second annotation to a file
  annotated inside a block, so that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) showed two
  nodes for it. A line that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) takes for
  an annotation but cannot read (it warns about it unless
  `validate = FALSE`), such as `# put id:load` without quotes, also
  makes it skip the file.
- A comment that starts with `put` is an annotation only when a property
  comes first after `put` and its separator, as in `# put id:"load"` or
  `# put| label:"Load"`, or when a comma is followed by a property with
  a quoted value, as in `# put node type:"process", id:"a"`
  ([\#137](https://github.com/pjt222/putior/issues/137)).
  [`put()`](https://pjt222.github.io/putior/reference/put.md) no longer
  warns about prose comments such as `# put the results in a list`,
  `-- put the rows into staging` or `// put the data aside`, or about
  the `put:` keys of swagger-jsdoc blocks in JavaScript and TypeScript
  block comments, and `put_generate(insert = TRUE)` no longer skips a
  file because of them. A comment such as
  `# put the output in: "results.csv"` no longer gives a node with a
  generated id. A first property with a quoted key or an `=`
  (`# put "id":"load"`, `# put id="load"`) still counts, so
  [`put()`](https://pjt222.github.io/putior/reference/put.md) still
  warns about it, and so does a comment whose first word ends with a
  colon, such as `# put TODO: fix later`. The first line of a multiline
  annotation still counts when it ends with `\`, and a comment followed
  by a line with the comment prefix and a property (`key:"value"`) still
  gets the warning that a backslash is missing. A comment with no
  property in either place, such as `# put id "x"` (neither a colon nor
  an `=` after `id`), is now an ordinary comment.
  [`is_valid_put_annotation()`](https://pjt222.github.io/putior/reference/is_valid_put_annotation.md)
  now returns `FALSE` where it returned `TRUE` for three kinds of line:
  a line without a property in either place, also when
  [`put()`](https://pjt222.github.io/putior/reference/put.md) reads it
  as the first line of a multiline annotation (`# put my key:"v", \`); a
  line on which `put` does not follow the comment prefix, such as a
  continuation line on its own or `x <- 1 # put id:"a"`; and a line that
  writes `PUT` in capitals, which the troubleshooting guide already gave
  as `FALSE`.
  [`put()`](https://pjt222.github.io/putior/reference/put.md) takes no
  line of the last two kinds for the start of an annotation. For `NA` it
  returns `FALSE` instead of an error.
- The warning about an annotation that
  [`put()`](https://pjt222.github.io/putior/reference/put.md) cannot
  read shows the expected format with the line’s comment prefix
  (`-- put`, `// put`, `% put`; `* put` inside a block comment and
  `/* put` on the line that opens one); it always showed `# put`.
- Renamed `putior_skills()` to
  [`putior_guide()`](https://pjt222.github.io/putior/reference/putior_guide.md).
  The function, its MCP tool (`putior_guide`), and its ACP operation
  (`guide`) all use the new name. `putior_help("skills")` still works as
  an alias for backward compatibility. The inst file was renamed from
  `SKILLS.md` to `GUIDE.md`, and the vignette from `skills.Rmd` to
  `ai-integration.Rmd`.
- [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  and the MCP and ACP servers accept `direction = "TB"`, Mermaid’s
  synonym for `"TD"`. GUIDE.md named `TB` as the default, but `"TB"` was
  rejected with an error.
  ([\#79](https://github.com/pjt222/putior/issues/79))
- Click links (`enable_clicks = TRUE`) now use the path the scan
  recorded (`file_path`) instead of the file’s base name, which was
  resolved against the working directory at the time the diagram was
  made. Absolute Unix paths give `vscode://file/home/...` and
  `file:///home/...` instead of a doubled or quadrupled slash, UNC paths
  (`//server/share/...`) give `vscode://file//server/...` and
  `file://server/...`, and a relative path to a missing file is made
  absolute. Paths are percent-encoded, and tooltips escaped like labels:
  a quote in a file name made the diagram fail to parse, and a name such
  as `direction LR.R` made Mermaid drop the click line. The docs now say
  that Mermaid keeps click links only with `securityLevel: "loose"`, so
  they do not work on GitHub, GitLab or in Quarto with default settings.
  The pkgdown site and the sandbox stay `"strict"`, because `"loose"`
  would also let click callbacks run JavaScript.
  ([\#47](https://github.com/pjt222/putior/issues/47))
- Fixed `show_source_info = TRUE` using `<small>` HTML tags that are
  unsupported by GitHub’s Mermaid renderer. Source file names are now
  shown without HTML formatting tags.
  ([\#32](https://github.com/pjt222/putior/issues/32))
- Fixed logging, which wrote nothing with logger 0.3 or later: every log
  call failed inside logger and the error was hidden. The
  `putior.log_level` option, set by
  [`set_putior_log_level()`](https://pjt222.github.io/putior/reference/set_putior_log_level.md)
  or for one call by the `log_level` argument, is now the only
  threshold, and an invalid `log_level` is an error. With logger
  installed, WARN-level messages now appear on stderr next to the
  matching R warnings.
  ([\#70](https://github.com/pjt222/putior/issues/70))
- Fixed single-line block comment annotations (`/* put ... */`) silently
  losing their last property, which could drop an output and its edge.
  ([\#72](https://github.com/pjt222/putior/issues/72))
- [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)
  no longer merges a manual annotation and an auto-detected file into
  one node when their ids meet: auto-detected rows get a suffix when
  their id (also in its Mermaid form, where `1` is `node_1`) is already
  used, so an unannotated `node_1.R` next to an annotation with the
  fallback id `node_1` stays separate. It also matches manual and
  auto-detected rows by file path, so an annotated `x/load.R` no longer
  hides an unannotated `y/load.R`, and with
  `merge_strategy = "supplement"` or `"union"` no longer takes the
  inputs and outputs detected in the other file.
  ([\#74](https://github.com/pjt222/putior/issues/74))
- [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md)’s
  new `validate` argument comes after `include_line_numbers`, as in
  [`put()`](https://pjt222.github.io/putior/reference/put.md), so
  `exclude` moves from sixth to seventh place: a call that passed
  `exclude` by position now has to name it.
- With `source_info_style = "subgraph"`, subgraph ids are now
  `file_<name>` and never equal a node id. Before, a file `load.R` with
  a node `id:"load"` failed to render (“would create a cycle”) on
  Mermaid 11, and on Mermaid 12, which GitHub uses, the node silently
  disappeared. Files with the same name in different folders now get one
  subgraph each instead of sharing one, and the subgraph label then
  includes as much of the folder path as it takes to tell them apart
  (`x/load.R`, `a/x/load.R`).
  ([\#45](https://github.com/pjt222/putior/issues/45),
  [\#46](https://github.com/pjt222/putior/issues/46))
- With `show_source_info = TRUE` and `source_info_style = "subgraph"`,
  the subgraphs have no fill and a gray border
  (`classDef sourceFile fill:none,stroke:#808080`), so that their nodes
  show on the page. On Mermaid’s subgraph fill, `#474949` with its dark
  theme, nodes of several themes had less than 3:1 (the `dark` theme’s
  process node: 1.44:1). The border has 3.95:1 against white and 4.79:1
  against GitHub’s dark page (`#0d1117`). In the classic look that
  putior sets by default, Mermaid’s own border had 2.47:1 against white
  with Mermaid’s default theme, and 2.21:1 against `#0d1117` with its
  dark theme. A subgraph color set in `mermaid_config`
  (`themeVariables`: `clusterBkg`, `clusterBorder`, as a hex color, or
  as `"none"` in any letter case) takes the place of putior’s fill or
  border; putior writes it into the class, so that Mermaid draws it in
  the classic and the neo look, whether or not the page sets a Mermaid
  theme. For any other value it warns and keeps its own fill or border.
  With `style_nodes = FALSE`, putior writes no class and checks no
  value, and subgraphs keep Mermaid’s fill and border, or, where Mermaid
  applies them, those that `mermaid_config` sets.
- Fixed ACP
  [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md)
  called with invalid `output = "raw"` (now supported)
- Fixed MCP theme enum missing viridis family themes
- Fixed ACP theme extraction regex missing colorblind-safe themes

## putior 0.1.0

CRAN release: 2025-06-19

- Initial CRAN submission
- Added [`put()`](https://pjt222.github.io/putior/reference/put.md)
  function for extracting workflow annotations from source code files
- Added
  [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)
  function for creating Mermaid flowchart diagrams
- Added
  [`is_valid_put_annotation()`](https://pjt222.github.io/putior/reference/is_valid_put_annotation.md)
  for validating annotation syntax
- Support for multiple programming languages: R, Python, SQL, Shell, and
  Julia
- Multiline annotation support with backslash continuation syntax for
  better code style compliance
- Automatic UUID generation when `id` field is omitted from annotations
- Automatic output defaulting to file name when `output` field is
  omitted
- Renamed annotation field from `name` to `id` for better graph theory
  alignment
- Five built-in themes for diagrams: light, dark, auto, minimal, and
  github
- Automatic file flow tracking between workflow steps
- Comprehensive vignette with examples
- Full test coverage for all major functions
