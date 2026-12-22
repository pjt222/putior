# Quick Reference

## Quickest Start

``` r

put("./src/") |> put_diagram()
```

## Annotation Syntax

    # put id:"node_id", label:"Description", node_type:"process", input:"in.csv", output:"out.csv"

| Field | Required | Default | Description |
|----|----|----|----|
| `label` | Recommended | the `id` | Human-readable name |
| `id` | No | generated | Unique identifier (UUID, or `node_1`, … without uuid) |
| `node_type` | No | `process` | `input`, `process`, `output`, `decision`, `start`, `end` |
| `input` | No | \- | Comma-separated input files |
| `output` | No | filename | Comma-separated output files |

**Multiline**: End lines with `\` for continuation.

## Comment Prefixes

Find your language:

    # put  →  R, Python, Shell, Julia, Ruby, YAML, Perl, TOML, Dockerfile, Makefile
    -- put →  SQL, Lua, Haskell
    // put →  JavaScript, TypeScript, Go, Rust, Java, C, C++, Swift, Kotlin, C#, PHP, Scala, WGSL
    % put  →  MATLAB, LaTeX
    * put  →  Block comments (/* */ and /** */) in all // languages

## Core Functions

| Function | Purpose | Example |
|----|----|----|
| [`put()`](https://pjt222.github.io/putior/reference/put.md) | Extract annotations | `put("./src/")` |
| [`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md) | Generate Mermaid | `put_diagram(workflow)` |
| [`put_auto()`](https://pjt222.github.io/putior/reference/put_auto.md) | Auto-detect workflow | `put_auto("./src/")` |
| [`put_generate()`](https://pjt222.github.io/putior/reference/put_generate.md) | Suggest annotations | `put_generate("./src/")` |
| [`put_merge()`](https://pjt222.github.io/putior/reference/put_merge.md) | Merge manual + auto | `put_merge("./src/")` |

## Key Parameters

**[`put()`](https://pjt222.github.io/putior/reference/put.md)** and scan
functions:

``` r

put(path, pattern = NULL, recursive = TRUE, include_line_numbers = FALSE,
    validate = TRUE, exclude = NULL, log_level = NULL,
    include_hidden = FALSE)
```

**[`put_diagram()`](https://pjt222.github.io/putior/reference/put_diagram.md)**:

``` r

put_diagram(workflow, output = "console", file = NULL, direction = "TD",
    theme = "light", show_artifacts = FALSE, show_source_info = FALSE,
    enable_clicks = FALSE, click_protocol = "vscode", palette = NULL,
    style_nodes = TRUE, node_labels = "label", title = NULL)
```

**[`put_theme()`](https://pjt222.github.io/putior/reference/put_theme.md)**:

``` r

put_theme(base = "light", input = NULL, process = NULL, output = NULL,
    decision = NULL, artifact = NULL, start = NULL, end = NULL)
# Each node type: c(fill = "#hex", stroke = "#hex", color = "#hex")
```

## Common Patterns

**Basic**

``` r

put("./src/") |> put_diagram()
```

**Customize**

``` r

put_diagram(wf, theme = "dark", direction = "LR")
put_diagram(wf, show_artifacts = TRUE)        # Show data files
put_diagram(wf, show_source_info = TRUE)      # Show file info
put_diagram(wf, palette = put_theme(base = "dark", input = c(fill = "#1a5276")))
```

**Save**

``` r

put_diagram(wf, output = "file", file = "workflow.md")
put_diagram(wf, output = "file_raw", file = "workflow.mmd")  # No fence, for mermaid-cli
put_diagram(wf, output = "clipboard")
put_diagram(wf, output = "clipboard_raw")     # No fence, for Mermaid editors
mermaid_code <- put_diagram(wf, output = "raw")
```

**Exclude files**

``` r

put("./src/", exclude = "test")
put_auto("./", exclude = c("vendor", "fixture"))
```

**Debug**

``` r

put("./", log_level = "DEBUG")
```

## Configuration & Utilities

| Function | Purpose | Example |
|----|----|----|
| [`get_comment_prefix()`](https://pjt222.github.io/putior/reference/get_comment_prefix.md) | Comment prefix for extension | `get_comment_prefix("sql")` → `"--"` |
| [`get_supported_extensions()`](https://pjt222.github.io/putior/reference/get_supported_extensions.md) | All supported extensions | [`get_supported_extensions()`](https://pjt222.github.io/putior/reference/get_supported_extensions.md) |
| [`list_supported_languages()`](https://pjt222.github.io/putior/reference/list_supported_languages.md) | Supported languages | `list_supported_languages(detection_only = TRUE)` |
| [`get_detection_patterns()`](https://pjt222.github.io/putior/reference/get_detection_patterns.md) | Auto-detection patterns | `get_detection_patterns("r", type = "input")` |
| [`get_diagram_themes()`](https://pjt222.github.io/putior/reference/get_diagram_themes.md) | Available themes | [`get_diagram_themes()`](https://pjt222.github.io/putior/reference/get_diagram_themes.md) |
| [`is_valid_put_annotation()`](https://pjt222.github.io/putior/reference/is_valid_put_annotation.md) | Validate syntax | `is_valid_put_annotation('# put label:"X"')` |
| [`set_putior_log_level()`](https://pjt222.github.io/putior/reference/set_putior_log_level.md) | Set logging level | `set_putior_log_level("DEBUG")` |
| [`run_sandbox()`](https://pjt222.github.io/putior/reference/run_sandbox.md) | Launch Shiny sandbox | [`run_sandbox()`](https://pjt222.github.io/putior/reference/run_sandbox.md) |

## Themes and Direction

| Theme     | Use Case                                     |
|-----------|----------------------------------------------|
| `light`   | Bright colors (default)                      |
| `dark`    | Dark mode UIs                                |
| `auto`    | Light and dark pages                         |
| `minimal` | Print-friendly, grayscale                    |
| `github`  | README files                                 |
| `viridis` | Colorblind-safe (purple-blue-green-yellow)   |
| `magma`   | Colorblind-safe warm (purple-red-yellow)     |
| `plasma`  | Colorblind-safe vibrant (purple-pink-yellow) |
| `cividis` | Maximum accessibility (blue-yellow only)     |

**Directions**: `TD` (default), `LR`, `BT`, `RL`

## Node Types

| Type       | Shape      | Use For                   |
|------------|------------|---------------------------|
| `input`    | Stadium    | Data loading              |
| `process`  | Rectangle  | Transformations (default) |
| `output`   | Subroutine | Reports, exports          |
| `decision` | Diamond    | Conditional logic         |
| `start`    | Stadium    | Workflow entry point      |
| `end`      | Stadium    | Workflow exit point       |
| `artifact` | Cylinder   | Data files (auto-created) |

``` mermaid
---
config:
  layout: "dagre"
  look: "classic"
  flowchart:
    wrappingWidth: 200
    minNodeWidth: 0
---
flowchart TD
    accDescr: Workflow with 4 steps and 4 data files.
    load(["input"])
    transform["process"]
    export[["output"]]
    check{"decision"}

    %% Connections
    load --> transform
    transform --> export
    transform --> check

    %% Styling
    classDef inputStyle fill:#e0f2fe,stroke:#0284c7,stroke-width:2px,color:#075985
    class load inputStyle
    classDef processStyle fill:#ede9fe,stroke:#7c3aed,stroke-width:2px,color:#5b21b6
    class transform processStyle
    classDef outputStyle fill:#dcfce7,stroke:#16a34a,stroke-width:2px,color:#166534
    class export outputStyle
    classDef decisionStyle fill:#fef3c7,stroke:#b45309,stroke-width:2px,color:#92400e
    class check decisionStyle
```

## See Also

| Guide | Description |
|----|----|
| [Quick Start](https://pjt222.github.io/putior/articles/quick-start.md) | First diagram in 2 minutes |
| [Annotation Guide](https://pjt222.github.io/putior/articles/annotation-guide.md) | Complete syntax reference |
| [Features Tour](https://pjt222.github.io/putior/articles/features-tour.md) | Auto-detection, themes, logging |
| [API Reference](https://pjt222.github.io/putior/articles/api-reference.md) | Function documentation |
| [Showcase](https://pjt222.github.io/putior/articles/showcase.md) | Real-world examples |
| [Troubleshooting](https://pjt222.github.io/putior/articles/troubleshooting.md) | Common issues and solutions |
| [AI Integration](https://pjt222.github.io/putior/articles/ai-integration.md) | MCP/ACP integration guide |
