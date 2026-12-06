# Launch the targets board

`tar_board()` starts the board in a background R process and returns at
once, so your session stays free to run `tar_make()` and friends while
the board follows along. `tar_board_app()` returns the board as a Shiny
app object instead, to run in the foreground or deploy.

## Usage

``` r
tar_board(
  script = targets::tar_config_get("script", project = project),
  port = getOption("shiny.port"),
  targets_only = NULL,
  metadata = NULL,
  host = getOption("shiny.host", "127.0.0.1"),
  browse = TRUE,
  verbose = TRUE,
  scripts = NULL,
  project = Sys.getenv("TAR_PROJECT", "main"),
  store = NULL,
  ...
)

tar_board_app(
  script = targets::tar_config_get("script", project = project),
  targets_only = NULL,
  metadata = NULL,
  options = list(),
  scripts = NULL,
  project = Sys.getenv("TAR_PROJECT", "main"),
  store = NULL,
  ...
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

- port:

  Port to serve the board on. Defaults to the `shiny.port` option or,
  without one, 8765: a fixed port, so the browser keeps the board's
  settings (theme, mode, legend) from one start to the next. When 8765
  is in use, often by a board already running, the next free port up
  from it. A port you give that is in use is an error.

- targets_only:

  Show only targets, without functions and globals, at first: the
  board's "Functions and globals" switch draws them, or not, and
  remembers it per script in the store. `NULL`, the default, is as the
  switch was left for `script`, else `TRUE`.

- metadata:

  Optional: `targets::tar_visnetwork()$x` for the first render. Computed
  from `script` when `NULL`, and empty when there is no script yet.

- host:

  Host to serve the board on. Defaults to the `shiny.host` option or,
  without one, `"127.0.0.1"`: only your own machine can reach it.

- browse:

  Open the board in your browser once it is up.

- verbose:

  Show a spinner while the board starts, and print its url.

- scripts:

  Optional: other targets scripts to switch to, offered in the board's
  Script field. The field lists them under `script` and filters them as
  you type; only these can be chosen. Pick one and press Load.

- project:

  The project of `_targets.yaml` to start on. Defaults to the
  `TAR_PROJECT` environment variable, or `"main"`.

- store:

  Path to the data store, as `targets::tar_make(store = )` takes it.
  Defaults to the project's, from `_targets.yaml`. Every part of the
  board reads it, and the runs it starts write to it (#531).

- ...:

  Passed on to
  [`targets::tar_visnetwork()`](https://docs.ropensci.org/targets/reference/tar_visnetwork.html)
  on every redraw of `script`'s graph, e.g.
  `names = starts_with("model")`, `allow`, `exclude`, `shortcut = TRUE`,
  `degree_from`. tidyselect expressions are kept as written. Another
  script loaded from the board is drawn whole. Anything
  `tar_visnetwork()` doesn't take is an error.

- options:

  Passed on to
  [`shiny::shinyApp()`](https://rdrr.io/pkg/shiny/man/shinyApp.html),
  e.g. `list(port = 8080)`.

## Value

`tar_board()`: the background process, a
[`callr::r_bg()`](https://callr.r-lib.org/reference/r_bg.html) object,
invisibly. Use `$is_alive()` and `$kill()` on it, read the board's log
with `readLines(app$get_output_file())`, and reopen the board with
`browseURL(attr(app, "url"))`. `tar_board_app()`: a
[`shiny::shinyApp()`](https://rdrr.io/pkg/shiny/man/shinyApp.html)
object.

## Details

Like
[`targets::tar_watch()`](https://docs.ropensci.org/targets/reference/tar_watch.html),
the board needs no arguments: it shows the pipeline of the current
project, with the script and store set in its configuration
(`_targets.R` and `_targets/` unless `_targets.yaml`, or the
`TAR_CONFIG` and `TAR_PROJECT` environment variables, say otherwise).
The graph comes from the script: the store only records the targets'
statuses. Without a script yet, the board starts empty and draws the
pipeline once the script appears.

Also like
[`targets::tar_watch()`](https://docs.ropensci.org/targets/reference/tar_watch.html),
`tar_board()` serves the board on a random free port, waits until it is
up, opens it in your browser and prints its url.

## Projects

A `_targets.yaml` can define several projects, each with its own script
and store, and the `TAR_PROJECT` environment variable chooses one
(`"main"` unless set): see the targets manual's chapter on projects. The
board starts on that project, or on `project`, and a Project field left
of the Script field switches it, when `_targets.yaml` has more than one
project or the board isn't on `"main"`. Loading another project's script
switches to that project too. The board's project is its own: your R
session's `TAR_PROJECT` is never changed, and the Script tab gives the
line to make it follow.

## Large pipelines

The page keeps every target on the graph in memory, so very large graphs
can make the browser slow or crash the tab. When a script loaded from
the Script field has more than 500 targets on its graph, the board asks
before drawing it, and Cancel keeps the current graph. Set the limit
with `options(targetsboard.confirm_nodes = )` before starting the board,
e.g. `Inf` never to ask.

## Runs

Run uses
[`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html),
unless the script sets up future
([`future::plan()`](https://future.futureverse.org/reference/plan.html))
or clustermq (`options(clustermq.scheduler = )`): then
[`targets::tar_make_future()`](https://docs.ropensci.org/targets/reference/tar_make_future.html)
or
[`targets::tar_make_clustermq()`](https://docs.ropensci.org/targets/reference/tar_make_clustermq.html),
and the run summary says which. Their workers are a literal `workers =`
in the `plan()` call, or 1; set them with
`options(targetsboard.workers = )`. The script is read for these calls,
never run.

## Your editor

Started from RStudio, Positron (with the rstudioapi package) or VS
Code's terminal (with its `code` command), a target's right-click menu
has "Open in editor": its `tar_*()` call, or a function's definition, in
the script or the `R/` folder, opened at its line. The board runs in the
background, so it asks this session to open it: this works while the
session is idle at its prompt (it needs the later package). Without an
editor, the menu has no such item.

## Value previews

A double-click on a target opens its value in a frame, with a tab per
view of it and a last tab with what
[`print()`](https://rdrr.io/r/base/print.html) shows. A class gets its
own views with a
[`tar_board_preview()`](https://athospd.github.io/targetsboard/reference/tar_board_preview.md)
method, from a package or from the project's `_targetsboard.R`. A value
larger than 100 MB in the store is read only when asked; set the limit
with `options(targetsboard.preview_bytes = )`.

## Profiling

The Value pane's Debug section can profile a target with profvis: re-run
it once, with its inputs from the store, in a background process, and
open its flame graph. It's off by default: a switch there turns it on
for the session, and `options(targetsboard.profile = TRUE)` turns it on
from the start. The section also gives the code, to run in the console.
The manual's performance advice that fits your targets shows as hints;
`options(targetsboard.hints = FALSE)` turns them off.

## Themes

The board's look is the "Targets board" theme. A few Bootstrap themes
from Bootswatch, checked for readable text in light and dark mode, can
replace it: pick one in the top bar, and the browser remembers it. A
dark theme, such as Darkly, keeps the page in dark mode and hides the
switch. To start the board with a theme, whatever the browser remembers,
set `options(targetsboard.theme = )` to its name, e.g. `"Cosmo"`.

A theme of your own: set the option to a Bootstrap 5
[`bslib::bs_theme()`](https://rstudio.github.io/bslib/reference/bs_theme.html),
e.g. `bslib::bs_theme(version = 5, primary = "#7b2cbf")`, or your
project's brand, `bslib::bs_theme(version = 5, brand = "_brand.yml")`
(with the `brand.yml` package). It comes first in the picker as "Your
theme", and the board takes its colours from it. The board's own themes
are checked for readable text everywhere; yours only warns when its page
text reads under 4.5:1 on its background.

## Files it writes

Outside your session's temporary folder, the board writes only in the
store's `user/` folder (`_targets/user/`), which targets leaves to its
users, and only once the store exists:

- `targetsboard_layout.json`: where you left the targets on the graph,
  and the view, so the board opens as you left it;

- `targetsboard_settings.json`: whether each script was last drawn with
  its functions and globals;

- `targetsboard_session.json`: the running board's address and process,
  for
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md).
  A board opened before the store exists writes it once the first run
  makes the store. It stays after the board stops, read as closed.

Run, Stop and Invalidate change the store as
[`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html)
and
[`targets::tar_invalidate()`](https://docs.ropensci.org/targets/reference/tar_invalidate.html)
do, and only when you click them.

## Examples

``` r
if (interactive()) {
app <- tar_board()                 # opens the board in your browser
targets::tar_make()                # the board follows along
browseURL(attr(app, "url"))        # reopen it after closing the tab
app$kill()

# switch between scripts from the board's Script field:
tar_board(scripts = c("_targets.R", "pipelines/other.R"))

# or in the foreground:
shiny::runApp(tar_board_app())
}
```
