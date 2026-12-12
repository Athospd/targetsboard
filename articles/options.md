# Options reference

The board needs no settings. When you want one, it is an R option: set
it in your session before
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md),
or in your `.Rprofile` to keep it.
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
passes it on to the board’s own process.

``` r

options(targetsboard.theme = "Nord", targetsboard.preview_bytes = 500e6)
targetsboard::tar_board()
```

## The board’s options

| Option | Default | What it does |
|----|----|----|
| `targetsboard.theme` | none: the browser’s last pick, else `"Targets board"` | Starts the board on this theme, whatever the browser remembers: one of the names below, or a [`bslib::bs_theme()`](https://rstudio.github.io/bslib/reference/bs_theme.html) of your own. |
| `targetsboard.preview_bytes` | `100e6` (100 MB) | A value larger than this in the store is read only when you ask, from its pane ([Looking at values](https://athospd.github.io/targetsboard/articles/looking-at-values.md)). |
| `targetsboard.confirm_nodes` | `500` | Load asks before drawing a script with more targets than this, which can use up the browser’s memory ([Finding your way in a large graph](https://athospd.github.io/targetsboard/articles/large-graph.md)). |
| `targetsboard.workers` | the `plan()`’s literal `workers =`, else 1 | The workers of a run through `tar_make_future()` or `tar_make_clustermq()`, which the board uses when the script sets up future or clustermq. |
| `targetsboard.profile` | `FALSE` | `TRUE` turns on profiling from the start: the Value pane’s Debug section re-runs a target once under profvis and opens its flame graph. Otherwise a switch there turns it on for the session. |
| `targetsboard.hints` | `TRUE` | `FALSE` turns off the performance hints: the run summary’s Hints button and the Hints section of a target’s Settings. A hint hides with its “Don’t show this hint”, or with every hint of its kind with “Don’t show this kind”. |

## The switches’ start values

Every switch of the board starts as an option says, when you set one:
`options(targetsboard.<switch> = )`. The switch still works while the
board runs, and a change isn’t written back to the option. Without the
option, the board starts as the table’s last column says.

``` r

options(targetsboard.keep_going = TRUE, targetsboard.mode = "dark", targetsboard.costs = c("time", "size"))
targetsboard::tar_board()
```

| Switch | Option | Values | Without the option |
|----|----|----|----|
| Keep going after errors | `targetsboard.keep_going` | `TRUE`, `FALSE` | off on every start |
| Stop at warnings | `targetsboard.stop_at_warnings` | `TRUE`, `FALSE` | off on every start |
| Light or dark mode | `targetsboard.mode` | `"light"`, `"dark"` | the browser’s last mode, else light |
| Times and Sizes badges | `targetsboard.costs` | [`character()`](https://rdrr.io/r/base/character.html), `"time"`, `"size"`, or both | the browser’s last, else none |
| The status legend, open | `targetsboard.legend` | `TRUE`, `FALSE` | the browser’s last, else open |
| The Control Panel | `targetsboard.sidebar` | `"open"`, `"collapsed"` | the browser’s last, else open |
| Functions and globals | `targetsboard.targets_only` | `TRUE` hides them, `FALSE` shows them | `tar_board(targets_only = )` first, else the script’s last, saved in the store |
| The theme | `targetsboard.theme` | see [Themes](#themes) | the browser’s last pick, else `"Targets board"` |
| Profile | `targetsboard.profile` | `TRUE`, `FALSE` | off |
| Hints | `targetsboard.hints` | `TRUE`, `FALSE` | on |

A value the board doesn’t know is an error when
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
starts.

The run modes stay off unless you turn them on, so one left on in a
session doesn’t surprise the next. An option is a choice you make on
purpose:
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
says which run modes it turned on, and each run’s Log header names them.
They apply to the runs the board starts, not to `tar_make()` in your
console. To keep going after errors there too, set
`tar_option_set(error = "continue")` in the script: that’s targets’ way,
and the board follows it.

## Themes

The theme picker in the top bar changes the board’s look while it runs,
and the sun and moon button beside it switches between light and dark
mode. The browser remembers both for the next start.
`targetsboard.theme` starts the board on a theme instead, whatever the
browser remembers, and `targetsboard.mode` on a mode.

The themes:

- the board’s: `"Targets board"` and `"Flow"`;
- from editors: `"Catppuccin"`, `"Tokyo Night"`, `"Nord"`, `"Gruvbox"`,
  `"Solarized"`, `"GitHub"`, and the dark-only `"Glow Night"` and
  `"2077"`;
- from Bootswatch: `"Cosmo"`, `"Minty"`, `"Pulse"`, and the dark-only
  `"Darkly"` and `"Vapor"`.

A theme colours the whole board: the page, the graph’s canvas, the
tables and the Value pane. A dark-only theme keeps the page dark and
hides the light/dark button. An unknown name is an error when
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
starts.

### A theme of your own

`targetsboard.theme` also takes a Bootstrap 5
[`bslib::bs_theme()`](https://rstudio.github.io/bslib/reference/bs_theme.html):

``` r

options(targetsboard.theme = bslib::bs_theme(version = 5, primary = "#7b2cbf"))
targetsboard::tar_board()
```

Your project’s brand works the same way, with the `brand.yml` package:
`bslib::bs_theme(version = 5, brand = "_brand.yml")`. The board doesn’t
read a `_brand.yml` on its own.

Your theme comes first in the picker as “Your theme”, and the canvas,
the statuses, the edges and the controls take their colours from it, as
for a Bootswatch theme. The board’s own themes are each checked for
readable text on every part of the board; yours isn’t. It warns when
your page text reads under 4.5:1 on its background, in light or dark
mode, and a Bootstrap 4 theme is an error.

## Where the board listens

| Option | Default | What it does |
|----|----|----|
| `shiny.port` | `8765`, or the next free port | The port, as `tar_board(port = )`. A fixed port lets the browser keep the board’s settings from one start to the next. |
| `shiny.host` | `"127.0.0.1"` | The address, as `tar_board(host = )`: only your own machine can reach the board. |

## Environment variables

targets’ own, which the board follows as targets does:

| Variable | What it does |
|----|----|
| `TAR_CONFIG` | The `_targets.yaml` to read, `"_targets.yaml"` by default. |
| `TAR_PROJECT` | The project of `_targets.yaml` to start on, `"main"` by default; `tar_board(project = )` too ([Scripts, projects and your editor](https://athospd.github.io/targetsboard/articles/scripts-and-projects.md)). |

## The graph widget

For the graph alone, in your own Shiny app,
[`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md)
sets the widget’s look: the legend, the minimap, the zoom controls, the
edges and more. See
[`?targetsboard_options`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md).
