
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

The package comes with pipelines to try the board with. Run one from any
folder: its store goes where `store` says, and nothing is written into
the package.

``` r
script <- system.file("examples", "pipelines", "targets_judicial.R", package = "targetsboard")
targetsboard::tar_board(script = script, store = "_targets_judicial")
targets::tar_make(script = script, store = "_targets_judicial")
```

The showcases: `judicial` (court decisions into a searchable database),
`stan_demo`, `airquality`, `preview_gallery`, `database` and
`and_tidymodels`; each needs the packages its script loads. From a
clone, `inst/examples/pipelines/_targets.yaml` has them all as targets
projects:
`Sys.setenv(TAR_CONFIG = "inst/examples/pipelines/_targets.yaml", TAR_PROJECT = "bootstrap")`.
To change one, copy it first: `tar_board_example("judicial")` puts it in
the working folder as `_targets.R`, with its files. The
[Example pipelines](https://athospd.github.io/targetsboard/articles/example-pipelines.html)
article says what each one shows and needs.

### The DAG widget in your own Shiny app

`targetsboard()` draws the board’s graph from
`targets::tar_visnetwork()`’s nodes and edges; see `?targetsboard` for
updating it and following a run.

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

See [CONTRIBUTING](.github/CONTRIBUTING.md): building the front end in
`srcjs/`, running the tests, reviews and PRs.
