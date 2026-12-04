# R code for a target, as the board gives it to copy

The code of the Value pane's Debug section and the Problems pane: to
read its value, to reproduce it in your session (its inputs from the
store, its seed, its command), or to run it under the debugger. Paste it
into the console the board runs from.

## Usage

``` r
tar_board_code(
  name,
  what = c("reproduce", "debug_run", "read"),
  script = targets::tar_config_get("script", project = project),
  project = Sys.getenv("TAR_PROJECT", "main"),
  store = NULL
)
```

## Arguments

- name:

  A target, or a branch by its name.

- what:

  `"read"`, `"reproduce"` or `"debug_run"`.

- script:

  Path to the targets script. Defaults to the project's, as
  `targets::tar_config_get("script", project = project)` gives it. A
  Quarto or R Markdown document (`.qmd`, `.Rmd`) is a pipeline written
  as one: the board loads it through
  [`tarchetypes::tar_tangle()`](https://docs.ropensci.org/tarchetypes/reference/tar_tangle.html),
  which needs the parsermd package.

- project:

  The project of `_targets.yaml` to start on. Defaults to the
  `TAR_PROJECT` environment variable, or `"main"`.

- store:

  Path to the data store, as `targets::tar_make(store = )` takes it.
  Defaults to the project's, from `_targets.yaml`. Every part of the
  board reads it, and the runs it starts write to it (#531).

## Value

The code, a string. A branch reproduces only from its workspace
([`targets::tar_workspace()`](https://docs.ropensci.org/targets/reference/tar_workspace.html)):
without one, an error says so.

## Examples

``` r
if (interactive()) {
cat(tar_board_code("model", "reproduce"))
}
```
