# Export the board as a standalone HTML page

Writes a snapshot of the pipeline that anyone can open in a browser,
with no R and no Shiny: the graph with its statuses as they are now,
and, for each target, its Value pane (facts, views, printed value,
command, and error). A click on a target shows its pane. For sharing
results with someone who doesn't run R, attaching to a pull request or a
CI run, or keeping what a run produced.

## Usage

``` r
tar_board_export(
  file = "board.html",
  names = NULL,
  script = targets::tar_config_get("script"),
  store = targets::tar_config_get("store"),
  max_bytes = 1e+07,
  max_total = 5e+07,
  self_contained = TRUE,
  values = TRUE,
  targets_only = TRUE,
  callr_function = callr::r
)
```

## Arguments

- file:

  The page to write.

- names:

  The targets whose values to include, with tidyselect as in
  [`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html):
  e.g. `c(data, starts_with("model_"))`. `NULL`, the default, includes
  them all. The graph shows every target.

- script, store:

  The targets script and store, targets' defaults.

- max_bytes:

  A target whose value is larger in the store is listed with its facts
  only; so is a file larger than this.

- max_total:

  The page's size, roughly: once its views reach it, the targets,
  branches and files left are listed with their facts only.

- self_contained:

  `TRUE`: one file. `FALSE`: the page and a folder of its scripts and
  styles beside it, `<file>_files`.

- values:

  `FALSE` leaves every value and file out: the page keeps the graph, the
  run, and each target's facts, command and error, and is safe to
  publish where the data couldn't be.

- targets_only:

  `FALSE` draws the functions and globals the targets use too, each with
  its code, as
  [`targets::tar_visnetwork()`](https://docs.ropensci.org/targets/reference/tar_visnetwork.html)
  does. Code isn't data: it goes in with `values = FALSE` too.

- callr_function:

  How to read the values:
  [`callr::r`](https://callr.r-lib.org/reference/r.html), the default,
  in a new R process, as
  [`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html)
  does; `NULL` in this session. The board must be installed for
  [`callr::r`](https://callr.r-lib.org/reference/r.html).

## Value

`file`, invisibly. It writes only `file`, and with
`self_contained = FALSE` the folder `<file>_files` beside it.

## Details

When the store has a run, the page opens with it: how it ended, when,
its counts, its problems (each a link to its target) and its timeline,
as the Log tab draws it.
[`tar_board_summary()`](https://athospd.github.io/targetsboard/reference/tar_board_summary.md)
writes the same run as Markdown, for a CI job's own page.

The page holds *data*: the values of the targets it includes. It says
which when it writes them; `names` picks the ones to share. Values
stored in the cloud (`repository = "aws"` or `"gcp"`) aren't included:
reading them costs, and needs credentials. Neither are values over
`max_bytes`, nor values whose store runs custom code to read them
(`tar_format()`, `tar_repository_cas()`). A pattern shows its first
branches, picked from a menu. A file target shows its files, each as the
board does: images, PDFs, HTML reports, tables and text, in the page. An
HTML report keeps its own look: the stylesheets, scripts and images
beside it (a Quarto report's `<name>_files/` or `site_libs/` folder) go
into the page too.

With `targets_only = FALSE`, the graph also draws the functions and
globals the targets use, as the board's "Functions and globals" switch
does, and a click on one shows the board's pane: a function's code as
written, with its file and line; a global's definition and the targets
that use it. Not a global's value: the page never runs the script.

## Examples

``` r
# \donttest{
# A small pipeline in a temporary folder, its page in another.
targets::tar_dir({
  targets::tar_script(
    list(targets::tar_target(x, 1:10), targets::tar_target(y, sum(x))),
    ask = FALSE
  )
  targets::tar_make(reporter = "silent")
  tar_board_export(tempfile(fileext = ".html"))
})
#> /tmp/RtmptJyP93/file1e8d70d5925a.html holds the values of 2 targets: x and y. Share it as you would that data.
# }
```
