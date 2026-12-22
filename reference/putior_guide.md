# Access putior Guide for AI Assistants

Provides structured reference documentation for AI coding assistants
(Claude Code, GitHub Copilot, etc.) to help users with putior.

## Usage

``` r
putior_guide(topic = NULL, output = c("console", "raw", "clipboard"))
```

## Arguments

- topic:

  Character string specifying section. NULL for full content. Options:
  "quick-start", "syntax", "languages", "functions", "patterns",
  "examples", or NULL (all)

- output:

  Output format: "console" (default), "raw", or "clipboard"

## Value

Invisibly returns content as character vector. With output="raw",
returns as single string.

## Details

For step-by-step procedures, see the
[agent-almanac](https://github.com/pjt222/agent-almanac) repository,
which provides 6 skills for the complete putior workflow.

## See also

Other integration:
[`putior_acp_manifest()`](https://pjt222.github.io/putior/reference/putior_acp_manifest.md),
[`putior_acp_server()`](https://pjt222.github.io/putior/reference/putior_acp_server.md),
[`putior_help()`](https://pjt222.github.io/putior/reference/putior_help.md),
[`putior_mcp_server()`](https://pjt222.github.io/putior/reference/putior_mcp_server.md),
[`putior_mcp_tools()`](https://pjt222.github.io/putior/reference/putior_mcp_tools.md)

## Examples

``` r
# Show full guide
putior_guide()
#> ---
#> name: putior
#> description: Extract workflow annotations from source code and generate Mermaid diagrams
#> version: 0.2.0
#> tags: [r, documentation, workflow, mermaid, visualization, multi-language, code-analysis]
#> languages: [R, Python, SQL, JavaScript, TypeScript, Go, Rust, Java, C, C++, MATLAB, Ruby, Lua, Julia, Shell, WGSL, Dockerfile, Makefile]
#> repository: https://github.com/pjt222/putior
#> documentation: https://pjt222.github.io/putior/
#> ---
#> 
#> # putior Quick Reference
#> 
#> > For step-by-step procedures, see the
#> > [agent-almanac](https://github.com/pjt222/agent-almanac) putior skills:
#> > [install-putior](https://github.com/pjt222/agent-almanac/blob/main/skills/install-putior/SKILL.md),
#> > [analyze-codebase-workflow](https://github.com/pjt222/agent-almanac/blob/main/skills/analyze-codebase-workflow/SKILL.md),
#> > [annotate-source-files](https://github.com/pjt222/agent-almanac/blob/main/skills/annotate-source-files/SKILL.md),
#> > [generate-workflow-diagram](https://github.com/pjt222/agent-almanac/blob/main/skills/generate-workflow-diagram/SKILL.md),
#> > [configure-putior-mcp](https://github.com/pjt222/agent-almanac/blob/main/skills/configure-putior-mcp/SKILL.md),
#> > [setup-putior-ci](https://github.com/pjt222/agent-almanac/blob/main/skills/setup-putior-ci/SKILL.md)
#> 
#> ## Direct Access (Non-R Environments)
#> 
#> Access this guide without running R:
#> 
#> | Method | URL |
#> |--------|-----|
#> | Web Page | https://pjt222.github.io/putior/articles/ai-integration.html |
#> | Raw Markdown | https://raw.githubusercontent.com/pjt222/putior/main/inst/GUIDE.md |
#> | GitHub View | https://github.com/pjt222/putior/blob/main/inst/GUIDE.md |
#> 
#> For R users: `putior_guide(output = "raw")` returns this content as a string.
#> 
#> ## Quick Start
#> 
#> ```r
#> # 1. Extract annotations from source files
#> workflow <- put("./R/")
#> 
#> # 2. Generate Mermaid diagram
#> put_diagram(workflow)
#> 
#> # 3. Auto-detect workflow without annotations
#> workflow <- put_auto("./src/")
#> ```
#> 
#> ## Annotation Syntax
#> 
#> Add `# put` comments to source files to define workflow nodes:
#> 
#> ```r
#> # put id:"load", label:"Load Data", output:"raw_data.csv"
#> data <- read.csv("input.csv")
#> 
#> # put id:"transform", label:"Clean Data", input:"raw_data.csv", output:"clean.rds"
#> clean <- transform(data)
#> 
#> # put id:"analyze", label:"Run Analysis", input:"clean.rds", node_type:"decision"
#> results <- analyze(clean)
#> ```
#> 
#> ### Annotation Properties
#> 
#> | Property | Required | Description | Example |
#> |----------|----------|-------------|---------|
#> | `id` | No | Unique node identifier (generated if left out) | `id:"load_data"` |
#> | `label` | No | Display text (defaults to id) | `label:"Load CSV"` |
#> | `input` | No | Input files/data (comma-separated) | `input:"a.csv, b.csv"` |
#> | `output` | No | Output files/data | `output:"result.rds"` |
#> | `node_type` | No | Shape: input, process (default), output, decision, start, end | `node_type:"decision"` |
#> 
#> Values go in double or single quotes. A value may contain the other kind of quote (`label:"Don't panic"`, `label:'Say "hi"'`) but not its own; there are no escapes, so backslashes in Windows paths stay as they are. A comment may follow the last value (`# put id:"a", label:"Load"   # first step`). With `validate = TRUE` (the default), `put()` warns about each property it cannot read. A comment with no property (`key:`) right after `put` and no property with a quoted value after a comma (`, id:"a"`), such as `# put the results in a list`, is an ordinary comment, unless it ends with `\` or the next non-blank line has the prefix and starts with a property with a quoted value (`key:"value"`; then `put()` warns that the `\` is missing). A mistyped first property such as `"id":"a"` or `id="a"` still counts, and `put()` warns about it.
#> 
#> ### Multiline Annotations
#> 
#> Use backslash for continuation:
#> 
#> ```r
#> # put id:"complex_step", \
#> #     label:"Multi-step Process", \
#> #     input:"file1.csv, file2.csv", \
#> #     output:"combined.rds"
#> ```
#> 
#> Start every continued line with the comment prefix. A line without it ends the annotation, and `put()` warns (with `validate = TRUE`); so does a blank line before a line that starts with a property (`key:"value"`), with or without the prefix. End every line but the last with `\`: a line without one (other than an empty comment line) ends the annotation, and `put()` warns when the next non-blank line has the prefix and starts with a property.
#> 
#> ### Block Comment Annotations
#> 
#> Languages using `//` comments also support PUT annotations inside `/* */` and `/** */` blocks:
#> 
#> ```javascript
#> /**
#>  * put id:"handler", label:"Request Handler", input:"request.json", output:"response.json"
#>  */
#> function handleRequest(req, res) { ... }
#> ```
#> 
#> Use `* put` as the line prefix inside block comment bodies. Backslash continuation does not work inside block comments, so keep each annotation on one line.
#> 
#> ## Multi-Language Comment Syntax
#> 
#> putior automatically detects comment style by file extension (18 languages with auto-detection, 30+ total):
#> 
#> | Prefix | Languages | Extensions |
#> |--------|-----------|------------|
#> | `# put` | R, Python, Shell, Julia, Ruby, Perl, YAML, Dockerfile, Makefile | `.R`, `.py`, `.sh`, `.jl`, `.rb`, `.pl`, `.yaml`, `Dockerfile`, `Makefile` |
#> | `-- put` | SQL, Lua, Haskell | `.sql`, `.lua`, `.hs` |
#> | `// put` | JavaScript, TypeScript, C, C++, Java, Go, Rust, Swift, Kotlin, C#, PHP, WGSL | `.js`, `.ts`, `.c`, `.cpp`, `.java`, `.go`, `.rs`, `.wgsl` |
#> | `% put` | MATLAB, LaTeX | `.m`, `.tex` |
#> 
#> ### Examples by Language
#> 
#> ```sql
#> -- query.sql
#> -- put id:"fetch", label:"Fetch Customers", output:"customers"
#> SELECT * FROM customers;
#> ```
#> 
#> ```javascript
#> // transform.js
#> // put id:"process", label:"Transform JSON", input:"data.json", output:"output.json"
#> const result = data.map(transform);
#> ```
#> 
#> ```matlab
#> % analysis.m
#> % put id:"stats", label:"Statistical Analysis", input:"data.mat", output:"results.mat"
#> results = compute_statistics(data);
#> ```
#> 
#> ## Core Functions
#> 
#> ### `put()` - Extract Annotations
#> 
#> ```r
#> # Scan directory for annotations
#> workflow <- put("./R/")
#> 
#> # Scan specific file
#> workflow <- put("./scripts/pipeline.R")
#> 
#> # Custom file pattern
#> workflow <- put("./src/", pattern = "\\.py$")
#> 
#> # Enable debug logging
#> workflow <- put("./R/", log_level = "DEBUG")
#> 
#> # Exclude test files
#> workflow <- put("./R/", exclude = "test")
#> 
#> # Include files and folders whose names start with a dot, such as .github/
#> workflow <- put(".", include_hidden = TRUE, exclude = c("/\\.git/", "/\\.venv/"))
#> ```
#> 
#> ### `put_diagram()` - Generate Diagrams
#> 
#> ```r
#> # Basic diagram
#> put_diagram(workflow)
#> 
#> # Customize appearance
#> put_diagram(workflow,
#>   direction = "LR",           # Left-to-right (default: "TD", top-down)
#>   theme = "github",           # Theme: github, light, dark, auto, minimal
#>   show_artifacts = TRUE       # Show data files as nodes (script --> file --> script)
#> )
#> put_diagram(workflow, show_artifacts = TRUE, artifact_edges = "both")  # Also the direct edges
#> 
#> # Colorblind-safe themes (viridis family)
#> put_diagram(workflow, theme = "viridis")  # Purple-blue-green-yellow
#> put_diagram(workflow, theme = "magma")    # Warm: purple-red-yellow
#> put_diagram(workflow, theme = "plasma")   # Vibrant: purple-pink-yellow
#> put_diagram(workflow, theme = "cividis")  # Blue-yellow (max accessibility)
#> 
#> # Interactive features
#> put_diagram(workflow,
#>   enable_clicks = TRUE,       # Clickable nodes; need a renderer with securityLevel "loose" (not GitHub/GitLab/Quarto defaults); Mermaid 13 removes them, except vscode:// links if the page allows them in linkSchemes
#>   click_protocol = "vscode",  # vscode or file
#>   show_source_info = TRUE     # Show source file in nodes
#> )
#> 
#> # Output options
#> put_diagram(workflow, output = "clipboard")        # Copy to clipboard, in a ```mermaid fence
#> put_diagram(workflow, output = "clipboard_raw")    # Copy without the fence, for Mermaid editors
#> put_diagram(workflow, output = "file", file = "workflow.md")  # Save to file
#> put_diagram(workflow, output = "file_raw", file = "workflow.mmd")  # Save without the fence, for mermaid-cli
#> mermaid_code <- put_diagram(workflow, output = "raw")  # Return as string
#> 
#> # Mermaid configuration in the diagram's frontmatter
#> put_diagram(workflow, mermaid_config = "classic")  # Default: Mermaid 11's look, also on GitHub's Mermaid 12
#> put_diagram(workflow, mermaid_config = "none")     # No configuration
#> put_diagram(workflow, mermaid_config = list(look = "neo"))  # Your own; a theme key is left out
#> 
#> # Screen reader text: accTitle (from title) and accDescr (a summary) are on by default
#> put_diagram(workflow, title = "Sales Pipeline")
#> put_diagram(workflow, accessibility = FALSE)       # Leave them out
#> ```
#> 
#> #### Mermaid versions
#> 
#> putior writes classic Mermaid syntax only. The frontmatter (title and `mermaid_config`) needs Mermaid 9.3.0 or later, `accTitle`/`accDescr` 9.1.0 or later; for older renderers use `mermaid_config = "none"` and `accessibility = FALSE`.
#> 
#> | Renderer | Mermaid (2026-10-12) | Source |
#> |----------|----------------------|--------|
#> | GitHub | 12.1.0 | measured on github.com |
#> | pkgdown site, sandbox | 12.3.0 | putior's pin (set 2026-11-20) |
#> | Quarto 1.10, 1.11 | 11.12.0 | bundle (RStudio's Quarto 1.9.38 ships it too, measured) |
#> | VS Code | 11.17.0 | package lock |
#> | GitLab | 11.16.1 | package.json |
#> | Positron | 11.15.0 | package lock |
#> 
#> CI draws every diagram option on Mermaid 11.12.0, 11.17.2, 12.1.0 and 12.3.0 (`tests/mermaid/`). Newer syntax such as `@{ shape: ... }` (Mermaid 11.3+) is not used while Quarto ships 11.12.0.
#> 
#> ### `put_auto()` - Auto-Detect Workflow
#> 
#> Analyze code to detect inputs/outputs without annotations:
#> 
#> ```r
#> # Auto-detect from R files
#> workflow <- put_auto("./R/")
#> 
#> # Control what to detect
#> workflow <- put_auto("./src/",
#>   detect_inputs = TRUE,
#>   detect_outputs = TRUE,
#>   detect_dependencies = TRUE
#> )
#> 
#> # Combine with manual annotations
#> workflow <- put_merge("./src/", merge_strategy = "supplement")
#> 
#> # Exclude vendor/test directories
#> workflow <- put_auto("./src/", exclude = c("vendor", "test"))
#> ```
#> 
#> ### `put_generate()` - Generate Annotation Templates
#> 
#> ```r
#> # Print suggested annotations
#> put_generate("./R/")
#> 
#> # Copy to clipboard
#> put_generate("./R/", output = "clipboard")
#> 
#> # Multiline style
#> put_generate("./R/", style = "multiline")
#> ```
#> 
#> ## Auto-Detection Patterns
#> 
#> Languages with pattern-based detection (902 patterns total):
#> 
#> | Language | Patterns | Key Libraries |
#> |----------|----------|---------------|
#> | R | 124 | readr, data.table, DBI, arrow, ellmer |
#> | Python | 159 | pandas, numpy, sqlalchemy, transformers, langchain |
#> | JavaScript | 71 | Node.js fs, Express, mongoose, Prisma |
#> | TypeScript | 88 | All JS + NestJS, TypeORM |
#> | Java | 73 | NIO, JDBC, Jackson, Spring Boot |
#> | Ruby | 64 | File, CSV, Rails, ActiveRecord |
#> | Rust | 60 | std::fs, serde, sqlx, diesel |
#> | Go | 44 | os, bufio, database/sql, gorm |
#> | C++ | 44 | fstream, boost, std::filesystem |
#> | MATLAB | 44 | readtable, imread, h5read |
#> | Julia | 27 | CSV.jl, DataFrames, JLD2 |
#> | C | 24 | stdio.h, POSIX, mmap |
#> | Lua | 20 | io library, loadfile |
#> | WGSL | 17 | GPU bindings, textures, samplers, naga-oil |
#> | Dockerfile | 13 | FROM, COPY, ADD, EXPOSE, VOLUME, CMD, RUN |
#> | Shell | 12 | cat, redirects, source |
#> | Makefile | 10 | include, wildcard, target rules, install |
#> | SQL | 8 | FROM, JOIN, COPY |
#> 
#> ### LLM Library Detection
#> 
#> Detects modern AI/ML libraries:
#> 
#> **R**: ellmer (`chat()`, `chat_openai()`, `chat_claude()`), tidyllm, httr2 API calls
#> 
#> **Python**: ollama, openai, anthropic, langchain, transformers, litellm, vllm, groq
#> 
#> ## Helper Functions
#> 
#> ```r
#> # Get comment prefix for extension
#> get_comment_prefix("sql")   # Returns "--"
#> get_comment_prefix("js")    # Returns "//"
#> 
#> # List supported extensions
#> get_supported_extensions()
#> 
#> # List supported languages
#> list_supported_languages()                    # All 30+ languages
#> list_supported_languages(detection_only = TRUE)  # 18 with auto-detection
#> 
#> # Get detection patterns
#> patterns <- get_detection_patterns("python")
#> patterns <- get_detection_patterns("r", type = "input")
#> 
#> # Available themes
#> get_diagram_themes()
#> 
#> # Interactive help
#> putior_help()
#> ```
#> 
#> ## Common Patterns
#> 
#> ### Document Existing Codebase
#> 
#> ```r
#> # 1. Auto-generate annotation suggestions
#> put_generate("./R/", output = "clipboard")
#> 
#> # 2. Paste into source files and customize
#> # 3. Extract and visualize
#> workflow <- put("./R/")
#> put_diagram(workflow)
#> ```
#> 
#> ### Quick Visualization Without Annotations
#> 
#> ```r
#> # Instant workflow diagram from code analysis
#> workflow <- put_auto("./src/")
#> put_diagram(workflow, show_artifacts = TRUE)
#> ```
#> 
#> ### Hybrid Approach
#> 
#> ```r
#> # Manual annotations for key files, auto-detect the rest
#> workflow <- put_merge("./src/", merge_strategy = "supplement")
#> put_diagram(workflow)
#> ```
#> 
#> ### Export for Documentation
#> 
#> ```r
#> # Save Mermaid diagram to markdown file
#> put_diagram(workflow, output = "file", file = "docs/workflow.md")
#> 
#> # Get raw Mermaid code for embedding
#> mermaid_code <- put_diagram(workflow, output = "raw")
#> ```
#> 
#> ## Node Types
#> 
#> | Type | Mermaid Shape | Use For |
#> |------|---------------|---------|
#> | `input` | Stadium `([...])` | Data sources, file loading, API inputs |
#> | `process` | Rectangle `[...]` (default) | Data processing, transformations |
#> | `output` | Subroutine `[[...]]` | Report generation, exports, final outputs |
#> | `decision` | Diamond `{...}` | Conditional logic, branching workflows |
#> | `start` | Stadium `([...])` | Workflow entry point (special boundary styling) |
#> | `end` | Stadium `([...])` | Workflow exit point (special boundary styling) |
#> | `artifact` | Cylinder `[(...)]` | Data files (auto-created with `show_artifacts = TRUE`) |
#> 
#> > **Note**: `artifact` nodes are automatically created by `put_diagram()` when `show_artifacts = TRUE`. They are not set manually via `node_type`.
#> 
#> ## Diagram Themes
#> 
#> | Theme | Use Case |
#> |-------|----------|
#> | `light` | Bright colors (default) |
#> | `dark` | Dark mode environments |
#> | `auto` | GitHub-adaptive with solid colors |
#> | `minimal` | Print-friendly, grayscale |
#> | `github` | Optimized for README files |
#> | `viridis` | Colorblind-safe (purple-blue-green-yellow) |
#> | `magma` | Colorblind-safe (purple-red-yellow) |
#> | `plasma` | Colorblind-safe (purple-pink-yellow) |
#> | `cividis` | Maximum accessibility (blue-yellow) |
#> 
#> ## Interactive Sandbox
#> 
#> Launch browser-based annotation playground:
#> 
#> ```r
#> run_sandbox()  # Requires shiny package
#> ```
#> 
#> ## Quarto/RMarkdown Integration
#> 
#> ```r
#> # In R chunk
#> workflow <- put("./R/")
#> mermaid_code <- put_diagram(workflow, output = "raw")
#> ```
#> 
#> Then use `knitr::knit_child()` to embed as native Mermaid chunk.
#> 
#> ## Logging
#> 
#> Enable debug output for troubleshooting:
#> 
#> ```r
#> # Set globally
#> options(putior.log_level = "DEBUG")
#> set_putior_log_level("DEBUG")
#> 
#> # Per-call override
#> workflow <- put("./R/", log_level = "DEBUG")
#> ```
#> 
#> Levels: `DEBUG`, `INFO`, `WARN` (default), `ERROR`
#> 
#> ## Tips for AI Assistants
#> 
#> 1. **Start with `put_auto()`** for unfamiliar codebases to quickly understand data flow
#> 2. **Use `put_generate()`** to create annotation templates users can customize
#> 3. **Prefer `put_merge()`** when combining manual and auto-detected workflows
#> 4. **Check comment syntax** - use correct prefix for target language
#> 5. **Enable `show_artifacts = TRUE`** to visualize data file dependencies
#> 6. **Use `enable_clicks = TRUE`** for navigable documentation

# Show specific topic
putior_guide("quick-start")
#> ## Quick Start
#> 
#> ```r
#> # 1. Extract annotations from source files
#> workflow <- put("./R/")
#> 
#> # 2. Generate Mermaid diagram
#> put_diagram(workflow)
#> 
#> # 3. Auto-detect workflow without annotations
#> workflow <- put_auto("./src/")
#> ```
#> 

# Get raw markdown for AI consumption
guide_md <- putior_guide(output = "raw")
```
