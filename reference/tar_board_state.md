# The pipeline's state, as the board shows it

What the board would show, read from any R process: each target's
status, its problems, why outdated targets are outdated, whether a run
is going, and the board that's open on this store, if any. For a person
or a coding assistant working in the console next to the board. It reads
the script and the store, and runs nothing.

## Usage

``` r
tar_board_state(
  script = targets::tar_config_get("script", project = project),
  project = Sys.getenv("TAR_PROJECT", "main"),
  store = NULL
)
```

## Arguments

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

A `tar_board_state` list, printed as a summary:

- `project`, `script`, `store`;

- `board`: the board open on this store,
  `list(url, pid, script, project)`, or `NULL`. Before the store exists
  (no run yet), `NULL` can't tell: a board records itself in the store,
  once there is one;

- `run`: the run going, `list(pid, r_session)`, or `NULL`. With
  `r_session = TRUE` it's an R session (an IDE's console, a debug run),
  which holds the store's lock until it ends or
  [`mark_run_ended()`](https://athospd.github.io/targetsboard/reference/mark_run_ended.md);

- `targets`: a data frame of `name`, `type` and `status` (targets'
  statuses, as in
  [`targets::tar_network()`](https://docs.ropensci.org/targets/reference/tar_network.html));

- `problems`: a data frame of `name`, `error` and `warnings`, without
  colour codes, a branch by its own name. Only the script's targets, as
  the board's Problems pane lists them;

- `stan`: Stan's checks of each built stantargets fit, read from its
  stored diagnostics and summary, never by running Stan: a data frame of
  `fit`, `check` (`divergences`, `treedepth`, `ebfmi`, `rhat`, `ess`),
  `ok`, and the `problem` and what to try (`advice`), `NA` when it
  passed. A check the targets don't allow isn't listed, so a fit is
  never called healthy by default;

- `outdated`: for each outdated target, its reasons, as sentences;

- `settings`: the pipeline-wide settings, a data frame of `name`,
  `value` (as text), `changed` (from targets' default) and `where` they
  are set (`tar_option_set()` or `_targets.yaml`), or `NULL`;

- `hints`: the targets manual's performance advice that fits these
  targets' last builds, a data frame of `name`, `rule`, `why` (in
  numbers), `code` to apply it, the manual's `url`, and whether the
  board's "Don't show this hint" or "Don't show this kind" `hidden` it;

- `timeline`: the last run, a bar per target it built: a data frame of
  `name`, `label`, `start` and `end` (seconds from the run's start),
  `lane` and `status`, with attributes `wall` (the run's seconds) and
  `outside` (the seconds no target ran), or `NULL` before a run;

- `errors`: what couldn't be read, if anything.

## Examples

``` r
if (interactive()) {
state <- tar_board_state()
state                       # a summary
state$problems              # what failed or warned
state$outdated[["model"]]   # why `model` would rerun
}
```
