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
| `targetsboard.theme` | none: the browser’s last pick, else `"Targets board"` | Starts the board on this theme, whatever the browser remembers. |
| `targetsboard.preview_bytes` | `100e6` (100 MB) | A value larger than this in the store is read only when you ask, from its pane ([Looking at values](https://athospd.github.io/targetsboard/articles/looking-at-values.md)). |
| `targetsboard.confirm_nodes` | `500` | Load asks before drawing a script with more targets than this, which can use up the browser’s memory ([Finding your way in a large graph](https://athospd.github.io/targetsboard/articles/large-graph.md)). |
| `targetsboard.workers` | the `plan()`’s literal `workers =`, else 1 | The workers of a run through `tar_make_future()` or `tar_make_clustermq()`, which the board uses when the script sets up future or clustermq. |
| `targetsboard.profile` | `FALSE` | `TRUE` turns on profiling from the start: the Value pane’s Debug section re-runs a target once under profvis and opens its flame graph. Otherwise a switch there turns it on for the session. |
| `targetsboard.hints` | `TRUE` | `FALSE` turns off the performance hints: the run summary’s Hints button and the Hints section of a target’s Settings. One hint at a time hides with its “Don’t show this hint”. |

## Themes

The theme picker in the top bar changes the board’s look while it runs,
and the sun and moon button beside it switches between light and dark
mode. The browser remembers both for the next start.
`targetsboard.theme` starts the board on a theme instead, whatever the
browser remembers; the mode is still the browser’s.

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

There is no theme of your own: the board doesn’t take a
[`bslib::bs_theme()`](https://rstudio.github.io/bslib/reference/bs_theme.html)
or a `_brand.yml`. Each of its themes is checked for readable text on
every part of the board, in light and dark mode, which a custom theme
couldn’t be. Pick the closest one from the list.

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
