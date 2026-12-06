# What the board runs and writes

The board is a companion for one author, on their own machine: it reads
the pipeline’s script and store, and changes them only when you ask.
This page says exactly what it reads, runs and writes, for anyone
deciding whether to open it on a project.

## What it reads, on its own

- **The script, as targets reads it:**
  [`targets::tar_visnetwork()`](https://docs.ropensci.org/targets/reference/tar_visnetwork.html)
  and `tar_manifest()`, in a separate R process, again when the script
  or a file it sources changes. Reading a script runs its top-level
  code, as `tar_make()` would before building anything:
  [`library()`](https://rdrr.io/r/base/library.html) calls, function
  definitions, `tar_option_set()`, and any global objects, such as a
  database connection made at the top of the script (which the board
  warns about). It never runs a target’s command.
- **The store:** the metadata, the progress file and `meta/process`, and
  a target’s stored value when you open its pane, through `tar_read()`.
  A value larger than `options(targetsboard.preview_bytes = )` is read
  only when you ask.
- **`_targetsboard.R`**, if there is one: your preview methods and your
  database connection ([Set up
  \_targetsboard.R](https://athospd.github.io/targetsboard/articles/board-file.md)).
- **Files targets point to**, to preview them: a file target’s file, a
  report, a plot image.

## What it runs, only when you ask

| You click | The board runs | It changes |
|----|----|----|
| **Run all**, **Run** | [`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html) in a background R process, or `tar_make_future()` / `tar_make_clustermq()` for a script set up for them | the store, as `tar_make()` does |
| **Invalidate** | [`targets::tar_invalidate()`](https://docs.ropensci.org/targets/reference/tar_invalidate.html) | the store’s metadata of those targets |
| **Stop** | ends the run’s process, wherever it was started | nothing else |
| **Profile** (Debug section, when profiling is on) | the target’s command once more, under profvis, with its inputs read from the store, in a background process | nothing: its flame graph goes to the temporary folder |
| **Glimpse in the database**, **Count rows** | the query shown, through your `tar_board_connect()`, in a background process, for 30 s at most | nothing: read-only, if your connection is |

Runs, invalidations and value reads are also written in the Console tab
as the R call that does the same, so they stay within your reach without
the board. The rest is code to copy, which you run yourself: a target’s
Reproduce and Debug run code, profiling a whole run, and pruning or
destroying the store (`tar_prune()`, `tar_destroy()`).

## What it writes and removes

- **In the store’s `user/` folder**, which targets keeps for its users
  and never reads: `targetsboard_layout.json` (where you moved the
  targets), `targetsboard_settings.json` (the board’s settings for this
  project, such as hidden hints), and `targetsboard_session.json` (the
  board open on this store, so
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  and
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  can find it). Only into a store that already exists: a board never
  creates one.
- **In the R session’s temporary folder:** the graph it read, the
  wrapper script of a run with Keep going or Stop at warnings, a copy of
  `_targets.yaml` for `tar_board(store = )`, profiles, and PDF pages
  drawn for a preview. They go when the R session ends.
- **Where you say:**
  [`tar_board_export()`](https://athospd.github.io/targetsboard/reference/tar_board_export.md)
  and the Export button write the page you name;
  [`tar_board_example()`](https://athospd.github.io/targetsboard/reference/tar_board_example.md)
  copies an example into the folder you give it, never over a file
  that’s there.
- **One file it removes:**
  [`mark_run_ended()`](https://athospd.github.io/targetsboard/reference/mark_run_ended.md),
  which the Debug run code calls when your console’s run ends, removes
  the store’s lock, `meta/process`, if your own R session holds it, so
  the next run isn’t refused while that session lives.

It never edits your script, `_targets.yaml` or `_targetsboard.R`.

## Who can reach it

[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
listens on `127.0.0.1` by default: only your own machine can open it.
The board can run targets, so it has no login: don’t serve it on
`0.0.0.0` on a shared network. To reach a board on another machine, open
an SSH tunnel to its port instead. `tar_board(host = , port = )` and the
`shiny.host` and `shiny.port` options set where it listens
([Options](https://athospd.github.io/targetsboard/articles/options.md)).
