
<!-- README.md is generated from README.Rmd. Please edit that file -->

# targetsboard <img src="man/figures/logo.png" align="right" height="139" alt="targetsboard hex sticker: a pulse reaching a target" />

<!-- badges: start -->

[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![R-CMD-check](https://github.com/Athospd/targetsboard/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/Athospd/targetsboard/actions/workflows/R-CMD-check.yaml)
[![Codecov test
coverage](https://codecov.io/gh/Athospd/targetsboard/graph/badge.svg)](https://app.codecov.io/gh/Athospd/targetsboard)
[![CRAN
status](https://img.shields.io/cran/v/targetsboard)](https://CRAN.R-project.org/package=targetsboard)
<!-- badges: end -->

A board for the author of a
[targets](https://docs.ropensci.org/targets/) pipeline, to understand it
while working on it: its structure, what is outdated, what each target
produced and what a run is doing. It is meant to replace
`targets::tar_watch()` for the author. The DAG is drawn with [React
Flow](https://reactflow.dev): targets are coloured by status (up to
date, outdated, running or errored), running targets show a spinner and
the edges feeding them are animated, and targets whose last build raised
warnings carry a warning mark. Clicking a target focuses it: what it
depends on and what depends on it directly stay highlighted, as in
`tar_visnetwork()`, and its value is previewed. When the pipeline
changes, targets already drawn keep their place.

<figure>
<img src="man/figures/README-board.png"
alt="The board while tar_make() runs: model_a is running, model_b and report are outdated, clean raised a warning, and check errored: its problem, traceback and code to reproduce it are in the pane on the right" />
<figcaption aria-hidden="true">The board while tar_make() runs: model_a
is running, model_b and report are outdated, clean raised a warning, and
check errored: its problem, traceback and code to reproduce it are in
the pane on the right</figcaption>
</figure>

![An error found, fixed and rebuilt on the board: the Problems tab lists
it, the pane shows the error, its traceback and the code to reproduce
it; the script is fixed, only that target is rebuilt, and nothing else
reruns](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/readme-demo.gif)<!-- -->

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

In your normal targets workflow, launch the board with `tar_board()`. It
runs in a background R process, so your session stays free:

``` r
library(targetsboard)

app <- tar_board()                     # opens the board in your browser

targets::tar_make()                    # the board follows along

app$is_alive()
readLines(app$get_output_file())       # the board's log
browseURL(attr(app, "url"))            # reopen it after closing the tab
app$kill()                             # shut it down, or press the power button
```

You can also run the pipeline from the board. **Run all** makes the
whole pipeline, and **Stop** kills the run going, wherever it was
started. **Invalidate all** makes every target outdated with
`targets::tar_invalidate()`, so the next run builds them all again: it
asks first, and is disabled while a run is going. To run or invalidate
some targets, right-click one, or use the toolbar over it. Ctrl-click
(Cmd-click on a Mac) or Shift-drag selects several targets, and the menu
can select what a target depends on or what depends on it: the menu and
toolbar of a group act on all of it. Two switches under **Run all** help
debugging: **Keep going after errors** builds what it can after an
error, and **Stop at warnings** turns warnings into errors, so they
leave a workspace. Runs from the board go on if the board stops.

When a target errors or warns, its value preview starts with its
problem: the error or warnings, the traceback through your own
functions, and code to copy into the console, to reproduce it from what
the target had or to stop in the debugger inside it
(`debug_run_script()`). The **Problems** tab lists every target with a
problem, and the **Log** tab shows the latest run’s output. While a run
goes, a pattern shows how many of its branches are done.

Like `targets::tar_watch()`, `tar_board()` needs no arguments: it shows
the current project’s pipeline, using the script and store from its
targets configuration (`_targets.R` and `_targets/` unless
`_targets.yaml` says otherwise). The graph comes from the script, since
the store only records statuses; without a script yet, the board starts
empty and draws the pipeline once the script appears. As `tar_watch()`
does, `tar_board()` serves it on a random free port (or the `shiny.port`
option), waits until it is up, opens it in your browser and prints its
url; `browse = FALSE` skips the browser. It also takes a `script`, a
`port`, a `host` and `targets_only`, and `scripts`: other scripts to
switch to, listed in the board’s Script field, which filters them as you
type. To run the board in the foreground, or deploy it, use the Shiny
app object instead:

``` r
shiny::runApp(tar_board_app(script = "_targets.R"))
```

### Example pipelines

From a clone of this repository, `inst/examples/pipelines/` has
pipelines to try the board with: a bootstrap analysis with dynamic and
static branching, row groups and values of unusual types; one pipeline
per situation the tests cover (a slow run, problems, run modes, groups
of targets, …); and two bootstraps at scale. Each is a targets project,
with its own store:

``` r
Sys.setenv(
  TAR_CONFIG = "inst/examples/pipelines/_targets.yaml",
  TAR_PROJECT = "bootstrap" # or test_problems, test_slow, ...: see the file
)
targets::tar_make()
targetsboard::tar_board()
```

### The DAG widget in your own Shiny app

`targetsboard()` and `update_targetsboard()` take the nodes and edges of
`targets::tar_visnetwork()`:

``` r
library(shiny)
net <- targets::tar_visnetwork(targets_only = TRUE)$x

ui <- fluidPage(targetsboard("dag", net$nodes, net$edges, height = "600px"))

server <- function(input, output, session) {
  observe({
    invalidateLater(2000)
    net <- targets::tar_visnetwork(targets_only = TRUE)$x
    update_targetsboard(session, "dag", net$nodes, net$edges, height = "600px")
  })
  observe(print(input$dag_focused_node)) # id of the focused target
}

shinyApp(ui, server)
```

`tar_visnetwork()` hashes the whole pipeline, which gets slow on big
ones. To follow a running pipeline, push only the statuses from
`targets::tar_progress()` with `update_targetsboard_status()`: the
widget updates them in place.

``` r
progress <- targets::tar_progress()
update_targetsboard_status(session, "dag", setNames(progress$progress, progress$name))
```

## With Claude Code

A Claude Code plugin teaches Claude to work next to the board: read what it
shows (`tar_board_state()`), explain and reproduce a failed target
(`tar_board_code()`), run safely around the store's lock, and open or share
the board. Install it from this repository:

```
/plugin install targetsboard --marketplace Athospd/targetsboard
```

Or from a shell:

```
claude plugin install targetsboard --marketplace Athospd/targetsboard
```

Or, on Claude Code before 2.1.275:

```
/plugin marketplace add Athospd/targetsboard
/plugin install targetsboard@targetsboard
```

### What it does, and what it doesn't

- **It's instructions only.** The plugin is two Markdown files Claude reads:
  [`SKILL.md`](inst/skills/targetsboard/SKILL.md) and
  [`targets-gotchas.md`](inst/skills/targetsboard/references/targets-gotchas.md),
  a few minutes' reading. No hooks, servers or scripts, and no
  `allowed-tools`: it grants no permissions, so Claude Code still asks before
  each command, as your permission settings say.
- **Why the install warns you.** Claude Code shows the same warning for every
  plugin from a marketplace other than Anthropic's: a plugin *could* run code.
  This one has none to run.
- **What Claude reads, and runs.** It reads the board's state, the errors and
  your code. It runs your pipeline (`tar_make()`, or the code that reproduces
  a target) only when you ask it to run or to fix and run, after saying what
  will rerun and which targets write outside the store (files, reports,
  databases): your pipeline's code runs with its side effects.
- **What it never does without asking:** delete or invalidate the store,
  unlock a store another R session holds, read values from the cloud, start
  a long run, or share an export (which holds your targets' values). It never
  installs packages, writes outside the project's folder, or changes Claude
  Code's settings.
- **Before letting Claude edit**, commit your work, so every change is a
  diff you can review or undo.
- **Updates are yours to take.** Claude Code doesn't update plugins from
  marketplaces other than Anthropic's unless you turn auto-update on (the
  Marketplaces tab of `/plugin`). To stay on a version you've read, add the
  marketplace at its tag, e.g. `/plugin marketplace add
  Athospd/targetsboard#v0.4.0`.
- **To remove it:** `/plugin uninstall targetsboard`, or
  `/plugin marketplace remove targetsboard` to remove the marketplace with it.

## Development

- The React front end lives in `srcjs/`. The built bundle in
  `inst/htmlwidgets/` is committed, so installing needs no Node. After
  changing `srcjs/`, run `npm ci` once, then `npm run build` and commit
  the bundle (CI checks it is up to date). `npm run dev` /
  `npm run watch` make a development build with a source map.
- `dev/` holds scripts for running the board while developing; example
  pipelines are in `inst/examples/`.
- Tests: `devtools::test()`. Test files run in parallel, 2 at a time
  unless `TESTTHAT_CPUS` says more: `Sys.setenv(TESTTHAT_CPUS = 8)` cuts
  a full run to less than half. The browser tests (`test-browser-*.R`)
  need Chrome, use the installed targetsboard, and are skipped on CRAN.
