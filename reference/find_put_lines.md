# Find the lines that put() takes for PUT annotations

The lines on which a single-line comment annotation starts, and the
annotation lines inside block comments.
[`process_single_file()`](https://pjt222.github.io/putior/reference/process_single_file.md)
reads the annotations from them; `put_generate(insert = TRUE)` skips a
file in which there is one.

## Usage

``` r
find_put_lines(lines, file_ext, escaped_prefix)
```

## Arguments

- lines:

  Character vector of file lines

- file_ext:

  The file's extension, for its block comment syntax

- escaped_prefix:

  The file's comment prefix, escaped for a regex

## Value

A list: `pattern`, the regex for a single-line annotation; `all`, the
sorted line indices of all annotation lines; and `block`, those found
inside block comments

## Details

A line counts when the text after put starts with a property (`key:`, or
a mistyped one such as `"key":` or `key=`), or when a comma after put is
followed by a property with a quoted value (`, id:"a"`). A single-line
comment counts as well when it ends with a continuation backslash, as
the first line of a multiline annotation may, or when the next non-blank
line starts with the comment prefix and a property with a quoted value,
so that put() can say that a backslash is missing (#122). Other comments
that start with put, such as `# put the results in a list`, are ordinary
comments (#137). A line that is not valid in its encoding does not
count.
