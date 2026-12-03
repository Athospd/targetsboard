# Get started

targetsboard is a board for the author of a
[targets](https://docs.ropensci.org/targets/) pipeline: the pipeline as
a graph that follows every run, what each target produced, and what went
wrong. It replaces
[`targets::tar_watch()`](https://docs.ropensci.org/targets/reference/tar_watch.html),
and runs next to your R session, not inside it.

![A board on a pipeline that never ran: Run all builds it, its targets
turn green, and a double-click on ozone_plot shows the
plot](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/get-started.gif)

## Install

``` r

install.packages("targetsboard")
# or the development version:
remotes::install_github("Athospd/targetsboard")
```

## Open the board

In a folder with a `_targets.R`, call
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
with no arguments, as you would `tar_watch()`:

``` r

targetsboard::tar_board()
```

It reads the pipeline’s script and store, starts in a background R
process, and opens in your browser. Your session stays free: run
`tar_make()` there and the board follows along.

To follow this page with the pipeline in the GIF, a small study of ozone
in New York, copy the package’s example into an empty folder first:

``` r

file.copy(
  system.file("examples", "pipelines", "targets_airquality.R", package = "targetsboard"),
  "_targets.R"
)
targetsboard::tar_board()
```

It needs tarchetypes, ggplot2 and broom.

## Run the pipeline

Click **Run all** in the Control Panel. The board runs
[`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html)
in its own process, and each target takes its status’s colour as it goes
(the legend shows them, in every theme):

- **outdated**: it will build on the next run;
- **running**, with a spinner, and the edges feeding it move;
- **up to date**: built, and nothing it depends on changed since;
- **errored**: its pane shows the error and its traceback; see [When a
  target
  fails](https://athospd.github.io/targetsboard/articles/when-a-target-fails.md).

A target whose last build warned carries a **!** mark, as `clean` does
in the example: it dropped the days with no ozone reading. A pattern,
such as `ozone_model`, counts its branches as they finish (3/5).

The run summary under the buttons shows the run’s clock and its counts,
and afterwards, the last run’s. **Stop** ends a run, wherever it was
started.

## A tour of the board

- **The graph.** Drag to move, scroll to zoom. A click focuses a target:
  what it depends on and what depends on it stay highlighted. A
  **double-click** opens its value. The legend counts the targets in
  each status; a click on one selects them. Its **Times** and **Sizes**
  switches show each target’s build time and stored size.
- **The Value pane**, on the right: why the target is outdated or up to
  date, then its card: **Preview** (a table, a plot, a file),
  **Printed** (what [`print()`](https://rdrr.io/r/base/print.html)
  shows), **Command** and **Settings**. The toolbar over a focused
  target runs or invalidates it.
- **The Control Panel**, on the left: Run all, two switches for
  debugging runs, Stop, Invalidate all, **Functions and globals** (show
  them on the graph), and Export (the board as one HTML page).
- **The tabs** over the graph:
  - **Problems**: every target with an error or warnings;
  - **Log**: the latest run’s output;
  - **Console**: every action you take, as R code you can rerun;
  - **Script**: the script, and where its store and files are;
  - **tar_visnetwork()**: targets’ own graph, for comparison;
  - **Metadata**: `tar_meta()`, with build times and sizes.
- **The script field** at the top: the script the board reads. **Load**
  another one, or refresh it after you edit it (the board also notices
  on its own).
- **Search** (`/`): find a target by name, command, function or format.

## Close it

The power button in the top right closes the board. From R:

``` r

app <- targetsboard::tar_board()
browseURL(attr(app, "url")) # reopen the tab
app$kill()                  # shut it down
```
