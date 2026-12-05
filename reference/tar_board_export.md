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

The page holds *data*: the values of the targets it includes. It says
which when it writes them; `names` picks the ones to share. Values
stored in the cloud (`repository = "aws"` or `"gcp"`) aren't included:
reading them costs, and needs credentials. Neither are values over
`max_bytes`, nor values whose store runs custom code to read them
(`tar_format()`). A pattern shows its first branches, picked from a
menu. A file target shows its files, each as the board does: images,
PDFs, HTML reports, tables and text, in the page.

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
#> /tmp/RtmpnRmFUZ/file1f9f49d8fa48.html holds the values of 2 targets: x and y. Share it as you would that data.
# }
```
