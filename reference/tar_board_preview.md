# How the board previews a target's value

The value preview, opened by a double-click on a target, shows its value
in a frame: a header with the target's class, size, format and build
time, and one tab per *view* of the value. `tar_board_preview()` gives
the views: an S3 generic, so a class gets its own preview with a method.

## Usage

``` r
# S3 method for class 'tar_board_files'
tar_board_preview(x, target, ...)

# S3 method for class 'tar_board_file'
tar_board_preview(x, target, ...)

# S3 method for class 'tbl_lazy'
tar_board_preview(x, target, ...)

# S3 method for class 'list'
tar_board_preview(x, target, ...)

# Default S3 method
tar_board_preview(x, target, ...)

tar_board_preview(x, target, ...)

# S3 method for class 'ggplot'
tar_board_preview(x, target, ...)

# S3 method for class 'gg'
tar_board_preview(x, target, ...)

# S3 method for class 'htmlwidget'
tar_board_preview(x, target, ...)

# S3 method for class 'gt_tbl'
tar_board_preview(x, target, ...)

# S3 method for class 'character'
tar_board_preview(x, target, ...)

# S3 method for class 'shiny.tag'
tar_board_preview(x, target, ...)

# S3 method for class 'shiny.tag.list'
tar_board_preview(x, target, ...)

# S3 method for class 'CmdStanFit'
tar_board_preview(x, target, ...)

# S3 method for class 'data.frame'
tar_board_preview(x, target, ...)

# S3 method for class 'numeric'
tar_board_preview(x, target, ...)

# S3 method for class 'logical'
tar_board_preview(x, target, ...)

# S3 method for class 'factor'
tar_board_preview(x, target, ...)

# S3 method for class 'Date'
tar_board_preview(x, target, ...)

# S3 method for class 'POSIXct'
tar_board_preview(x, target, ...)

# S3 method for class 'torch_tensor'
tar_board_preview(x, target, ...)

# S3 method for class 'nn_module'
tar_board_preview(x, target, ...)
```

## Arguments

- x:

  The target's value, as
  [`targets::tar_read()`](https://docs.ropensci.org/targets/reference/tar_read.html)
  returns it.

- target:

  What the board knows about the target, from the store: a list with
  `name`, `format`, `bytes` (its size in the store) and `time` (when it
  was built). For a pattern, also `pattern`: `branches` (how many),
  `branch` (the one shown, or 0 for all of them combined), `branch_name`
  and `total_bytes`; `bytes`, `format` and `time` are then the branch's.

- ...:

  For future arguments.

## Value

A view, a named list of views, or `NULL`.

## Details

A method returns one view, or a named list of views shown as tabs in
that order. A view is HTML (a tag, a tag list or an htmlwidget) or a
plot, wrapped in
[`tar_board_preview_plot()`](https://athospd.github.io/targetsboard/reference/tar_board_preview_plot.md).
`NULL` means no view of its own. The frame always adds a last tab,
"Printed", with what [`print()`](https://rdrr.io/r/base/print.html)
shows, and falls back to it alone when a method errors.

## Files

The value of a file target (`format = "file"`) is its paths. The board
shows each file in its own section, 50 at a time, and builds a file's
view only when its section opens: `tar_board_preview()` is called with
the path, of class `tar_board_file_<extension>` (lower case) and
`tar_board_file`. The board's method shows images, PDF and HTML files,
CSV and TSV files as tables, Markdown, and the first lines of text
files, with R code in colour. A duckdb or SQLite file (`.duckdb`, `.db`,
`.sqlite`) lists its tables, with their columns, row counts and first
rows: opened read-only, in another process, by the board itself (it
needs DBI and duckdb or RSQLite). A `.sql` file shows its connection,
with anything like a password masked, and the targets it reads, from
sqltargets' header comments. A method for, say, `tar_board_file_parquet`
adds a type. A rendered website or book (a folder with an `index.html`,
as
[`tarchetypes::tar_quarto()`](https://docs.ropensci.org/tarchetypes/reference/tar_quarto.html)
returns for a Quarto project) shows its front page, with its links; a
Quarto source shows the page it rendered to, from the project's output
folder.

## Where methods come from

A package registers its methods as usual, with `S3method()` in its
NAMESPACE (roxygen2's
`@exportS3Method targetsboard::tar_board_preview`). For a project's own
classes, put the methods in a file `_targetsboard.R` in the board's
folder, beside `_targets.R`. The board sources that file, and only that
file, when it starts and on Refresh, and registers the
`tar_board_preview.<class>()` functions it defines. A method there
replaces the board's own, or a package's, for the same class, and is
dropped when it is removed from the file. The pipeline itself never runs
inside the board.

## Glimpsing a database

A stored dbplyr lazy table keeps its query, not its connection. Its
Value pane offers "Glimpse in the database" (its first 100 rows) and
"Count rows", once `_targetsboard.R` defines how to connect:

    tar_board_connect <- function(target, backend) {
      DBI::dbConnect(duckdb::duckdb(), "path/to.duckdb", read_only = TRUE)
    }

`target` is the target's name and `backend` its stored connection's
class, such as `"duckdb_connection"`; return `NULL` for a target the
board shouldn't read. Read credentials as the pipeline does (environment
variables, keyring), and connect read-only where you can: the board runs
only the stored query, capped, but can't enforce read-only itself. Each
glimpse asks first, showing the SQL (every time on a warehouse billed by
use; on BigQuery, with its dry run's estimate of the bytes it would
process), runs in a background process for up to 30 s
(`options(targetsboard.glimpse_timeout)`), and is kept for the session
only: never stored, never in an export.

A sqltargets `tar_sql()` target gets the same two buttons: they run its
`.sql` file's query again, with its params, on the same connection.
`backend` is then the class its `-- !preview conn=` line's driver makes
([`duckdb::duckdb()`](https://r.duckdb.org/reference/duckdb.html) gives
`"duckdb_connection"`). Only a `SELECT` or `WITH` query runs, and only
glue's `{param}` and `{param*}` are filled.

## Examples

``` r
# In _targetsboard.R, for values of class "bootstrap_summary":
tar_board_preview.bootstrap_summary <- function(x, target, ...) {
  list(
    Estimates = htmltools::tags$pre(format(x$estimates)),
    Draws = tar_board_preview_plot(function() hist(x$draws))
  )
}
```
