
<!-- README.md is generated from README.Rmd. Please edit that file -->

# targetsboard <img src="man/figures/logo.png" align="right" height="139" alt="targetsboard hex sticker: a pulse reaching a target" />

<!-- badges: start -->

[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![R-CMD-check](https://github.com/Athospd/targetsboard/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/Athospd/targetsboard/actions/workflows/R-CMD-check.yaml)
[![Codecov test
coverage](https://codecov.io/gh/Athospd/targetsboard/graph/badge.svg)](https://app.codecov.io/gh/Athospd/targetsboard)
<!-- badges: end -->

targetsboard is a live board for a
[targets](https://docs.ropensci.org/targets/) pipeline, and a drop-in
replacement for `targets::tar_watch()`. It helps you find out why a
target fails, see what it produced, and fix it:

- **Debug**: every error and warning in one place, and an error’s
  traceback through your own functions. Each target says why it is
  outdated, or why a run skipped it.
- **Preview**: open any target’s value (data frames, plots, models,
  files, reports, database tables) without `tar_read()` in your console.
- **Reproduce**: copy the code that rebuilds a failing target from what
  it had, or that stops in the debugger inside it.
- **Hints**: the targets manual’s performance advice, applied to your
  targets, with the code to change.

It runs in a background R process, so your session stays free.

![An error found, fixed and rebuilt on the board: the Problems tab lists
it, the pane shows the error and its traceback; the script is fixed,
only that target is rebuilt, and nothing else
reruns](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/readme-demo.gif)<!-- -->

**[Website](https://athospd.github.io/targetsboard/)**: articles, the
function reference and the changelog.

**[Cheatsheet
(PDF)](https://github.com/Athospd/targetsboard/blob/main/dev/cheatsheet/targetsboard-cheatsheet.pdf)**:
the whole board on two pages.

**[Reading](https://athospd.github.io/pipeline-driven-analysis/)**:
*Pipeline-driven data analysis in the AI era*, by Athos Petri Damiani,
the board’s author: why pipeline-driven analysis, not notebooks, keeps
the work under human control when AI writes the code, with the examples
in R and the board in the workflow.

**Early stage.** Help, support and ideas are welcome!

## Installation

Install targetsboard from CRAN:

``` r
install.packages("targetsboard")
```

Or the development version from GitHub:

``` r
remotes::install_github("Athospd/targetsboard")
```

## Usage

In a folder with a `_targets.R`, launch the board with `tar_board()`.
Like `tar_watch()`, it needs no arguments: it reads the project’s script
and store, serves the board on port 8765 (or the next free one) and
opens it in your browser.

``` r
library(targetsboard)

app <- tar_board()                     # opens the board in your browser
targets::tar_make()                    # the board follows along
browseURL(attr(app, "url"))            # reopen it after closing the tab
app$kill()                             # shut it down, or press the power button
```

On the board, you can:

- **Run** the whole pipeline, or only the targets you select, and
  **Stop** a run, wherever it was started: [Running your
  pipeline](https://athospd.github.io/targetsboard/articles/running.html).
- **See why** a target is outdated, or why a run skips it: [Why a target
  reruns, or
  doesn’t](https://athospd.github.io/targetsboard/articles/why-it-reruns.html).
- **Preview** any target’s value: [Looking at
  values](https://athospd.github.io/targetsboard/articles/looking-at-values.html).
- **Debug** a failed target, and copy the code that reproduces it: [When
  a target
  fails](https://athospd.github.io/targetsboard/articles/when-a-target-fails.html)
  and [Reproduce and debug a
  target](https://athospd.github.io/targetsboard/articles/reproduce-and-debug.html).
- **Find** a target in a large graph, and **share** the board as one
  HTML page: [Finding your way in a large
  graph](https://athospd.github.io/targetsboard/articles/large-graph.html),
  [Sharing a
  board](https://athospd.github.io/targetsboard/articles/sharing.html).

New to the board? Start with [Get
started](https://athospd.github.io/targetsboard/articles/get-started.html),
or [Coming from
tar_watch()](https://athospd.github.io/targetsboard/articles/coming-from-tar-watch.html).
`?tar_board` lists its arguments (a `script`, a `port`, other `scripts`
to switch to), and the
[Options](https://athospd.github.io/targetsboard/articles/options.html)
article its settings. To run the board in the foreground, or deploy it,
use the Shiny app object: `shiny::runApp(tar_board_app())`.

### Example pipelines

Copy one into an empty folder, open the board, and run it:

``` r
targetsboard::tar_board_example("airquality")
targetsboard::tar_board()
targets::tar_make()
```

It copies the example into the working folder as `_targets.R`, and never
overwrites a file: start in an empty folder, or give `path =`. It’s a
small study of ozone in New York, the pipeline the [Get
started](https://athospd.github.io/targetsboard/articles/get-started.html)
article uses: about 20 targets in about 20 s, a pattern over months and
a `tar_map()` over the weather variables. It needs tarchetypes, ggplot2
and broom. `clean` warns, on purpose: it drops the days with no ozone
reading. Then change the formula in `fit_ozone()`, in `_targets.R`, and
watch `model` and what follows go outdated and rerun.
`tar_board_example()` lists the other examples, and the [Example
pipelines](https://athospd.github.io/targetsboard/articles/example-pipelines.html)
article says what each one shows and needs.

### The DAG widget in your own Shiny app

`targetsboard()` draws the board’s graph from the nodes and edges of
`targets::tar_visnetwork()`; see `?targetsboard` for updating it and
following a run.

``` r
library(shiny)
net <- targets::tar_visnetwork(targets_only = TRUE)$x
ui <- fluidPage(targetsboard("dag", net$nodes, net$edges, height = "600px"))
server <- function(input, output, session) {
  observe(print(input$dag_focused_node)) # id of the focused target
}
shinyApp(ui, server)
```

## With Claude Code

A Claude Code plugin teaches Claude to work next to the board: read what
it shows (`tar_board_state()`), explain and reproduce a failed target
(`tar_board_code()`), and run safely around the store’s lock.

``` sh
claude plugin install targetsboard --marketplace Athospd/targetsboard
```

On Claude Code before 2.1.275:
`/plugin marketplace add Athospd/targetsboard`, then
`/plugin install targetsboard@targetsboard`.

What it does and doesn’t, updates and removal: [Working with Claude
Code](https://athospd.github.io/targetsboard/articles/claude-code.html).

## Development

See [CONTRIBUTING](https://github.com/Athospd/targetsboard/blob/main/.github/CONTRIBUTING.md): building the front end in
`srcjs/`, running the tests, reviews and PRs.
