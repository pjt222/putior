# Quick Start

## Your First Diagram in 2 Minutes

### Step 1: Install

``` r

install.packages("putior")
```

``` r

library(putior)
```

### Step 2: Add Annotations to Your Code

Add `# put` comments to your R scripts:

``` r

# my_analysis.R
# put label:"Load Data", output:"raw_data"
data <- read.csv("sales.csv")

# put label:"Clean Data", input:"raw_data", output:"clean_data"
clean <- data[complete.cases(data), ]

# put label:"Generate Report", input:"clean_data", output:"report.html"
rmarkdown::render("report.Rmd")
```

### Step 3: Generate Diagram

``` r

workflow <- put("my_analysis.R")
put_diagram(workflow)
```

That’s it! You’ll see a flowchart like this:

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
    accDescr: Workflow with 3 steps and 3 data files.
    load(["Load Data"])
    clean["Clean Data"]
    report[["Generate Report"]]

    %% Connections
    load --> clean
    clean --> report

    %% Styling
    classDef inputStyle fill:#e0f2fe,stroke:#0284c7,stroke-width:2px,color:#075985
    class load inputStyle
    classDef processStyle fill:#ede9fe,stroke:#7c3aed,stroke-width:2px,color:#5b21b6
    class clean processStyle
    classDef outputStyle fill:#dcfce7,stroke:#16a34a,stroke-width:2px,color:#166534
    class report outputStyle
```

------------------------------------------------------------------------

## Try It Now

``` r

# Create a temporary file with annotations
temp_file <- tempfile(fileext = ".R")
writeLines(c(
  '# put label:"Extract", output:"raw.csv"',
  'data <- read.csv("source.csv")',
  '',
  '# put label:"Transform", input:"raw.csv", output:"clean.csv"',
  'clean <- transform(data)',
  '',
  '# put label:"Load", input:"clean.csv", output:"database.db"',
  'write_to_db(clean)'
), temp_file)

# Scan, then clean up
workflow <- put(temp_file)
unlink(temp_file)

# Visualize
cat("```mermaid\n", put_diagram(workflow, output = "raw"), "\n```\n", sep = "")
```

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
    accDescr: Workflow with 3 steps and 3 data files.
    c5842344_ad1d_4fc7_aa9e_cad4f1d0dd81["Extract"]
    node_912c0105_68b2_4751_b3ea_78cae281ad2e["Transform"]
    node_933cccdf_437d_4520_938b_f44467ff57ab["Load"]

    %% Connections
    c5842344_ad1d_4fc7_aa9e_cad4f1d0dd81 --> node_912c0105_68b2_4751_b3ea_78cae281ad2e
    node_912c0105_68b2_4751_b3ea_78cae281ad2e --> node_933cccdf_437d_4520_938b_f44467ff57ab

    %% Styling
    classDef processStyle fill:#f3e5f5,stroke:#4a148c,stroke-width:2px,color:#000000
    class c5842344_ad1d_4fc7_aa9e_cad4f1d0dd81,node_912c0105_68b2_4751_b3ea_78cae281ad2e,node_933cccdf_437d_4520_938b_f44467ff57ab processStyle
```

------------------------------------------------------------------------

## Annotation Syntax at a Glance

    # put label:"Step Name", input:"file.csv", output:"result.csv"

| Field | Purpose | Required |
|----|----|----|
| `label` | Human-readable name | Recommended (defaults to the `id`) |
| `input` | Files/data consumed | No |
| `output` | Files/data produced | No |
| `id` | Unique identifier | No (auto-generated) |
| `node_type` | `input`, `process`, `output`, `decision`, `start`, `end` | No (defaults to `process`) |

**Multiple inputs/outputs:** Use commas: `input:"a.csv, b.csv"`

------------------------------------------------------------------------

## Multi-Language Support

putior works with 30+ languages. Comment prefix is auto-detected:

| Language             | Annotation           |
|----------------------|----------------------|
| R, Python, Shell     | `# put label:"..."`  |
| SQL, Lua             | `-- put label:"..."` |
| JavaScript, Go, Rust | `// put label:"..."` |
| MATLAB               | `% put label:"..."`  |

------------------------------------------------------------------------

## Common Patterns

### Scan a Directory

``` r

workflow <- put("./src/")
put_diagram(workflow)
```

### Leave Out Subdirectories

``` r

workflow <- put("./project/", recursive = FALSE)
```

### Auto-Detect Workflow (No Annotations!)

``` r

# Automatically detect file I/O from code
workflow <- put_auto("./src/")
put_diagram(workflow)
```

### Choose a Theme

``` r

put_diagram(workflow, theme = "github")  # or: light, dark, minimal, viridis
```

### Save to File

``` r

put_diagram(workflow, output = "file", file = "workflow.md")
```

------------------------------------------------------------------------

## Interactive Sandbox

Experiment without creating files:

``` r

run_sandbox()  # Opens Shiny app
```

------------------------------------------------------------------------

## Quick Reference

``` r

# Core functions
put(path)                    # Extract annotations
put_diagram(workflow)        # Generate Mermaid diagram
put_auto(path)               # Auto-detect workflow (no annotations)
put_generate(path)           # Generate annotation suggestions

# Useful options
put("./", recursive = FALSE)  # Leave out subdirectories
put_diagram(wf, theme = "github", direction = "LR")
put_diagram(wf, show_artifacts = TRUE)  # Show data files
```

**Need help?** Run
[`?put`](https://pjt222.github.io/putior/reference/put.md) or
[`?put_diagram`](https://pjt222.github.io/putior/reference/put_diagram.md)
for full documentation. For a two-page summary to print, open the
[cheatsheet
(PDF)](https://github.com/pjt222/putior/blob/main/inst/cheatsheet/putior-cheatsheet.pdf),
or run `putior_help("cheatsheet")` to find the copy installed with
putior.

------------------------------------------------------------------------

## See Also

| Guide | Description |
|----|----|
| [Annotation Guide](https://pjt222.github.io/putior/articles/annotation-guide.md) | Complete syntax reference |
| [Features Tour](https://pjt222.github.io/putior/articles/features-tour.md) | Auto-detection, themes, logging |
| [API Reference](https://pjt222.github.io/putior/articles/api-reference.md) | Function documentation |
| [Showcase](https://pjt222.github.io/putior/articles/showcase.md) | Real-world examples |
| [Quick Reference](https://pjt222.github.io/putior/articles/quick-reference.md) | At-a-glance reference card |
| [Cheatsheet (PDF)](https://github.com/pjt222/putior/blob/main/inst/cheatsheet/putior-cheatsheet.pdf) | Two pages to print |
| [Troubleshooting](https://pjt222.github.io/putior/articles/troubleshooting.md) | Common issues and solutions |
| [AI Integration](https://pjt222.github.io/putior/articles/ai-integration.md) | MCP/ACP integration guide |
