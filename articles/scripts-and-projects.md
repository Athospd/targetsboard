# Scripts, projects and your editor

The board draws one targets script at a time, with its store. This page
is about which one, how to switch, where its files are, and how to get
from the board back to your code.

![A folder with two targets projects: the board shows the airquality
pipeline of project main; the Project field switches to project chain,
and the graph becomes an eight-target chain with its own store; the
Script tab lists where the script, the store, its metadata and
\_targets.yaml are, and shows
chain.R](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/scripts-and-projects.gif)

## The script bar

Over the board’s tabs, as a browser’s address bar: **Refresh**, the
script’s path, and **Load**.

- **Refresh** draws the graph again now, and sources `_targetsboard.R`
  again. You rarely need it: the board redraws on its own when the
  script, a function in a file it sources, or a file target’s file
  changes.
- **Load** draws another script. Type its path, or pick it from the
  list: `tar_board(scripts = )` names the scripts to offer.

``` r

targetsboard::tar_board(scripts = c("_targets.R", "pipelines/other.R"))
```

Load asks before drawing a script with more than 500 targets (see
[Finding your way in a large
graph](https://athospd.github.io/targetsboard/articles/large-graph.md)).

## Projects

A [targets project](https://books.ropensci.org/targets/projects.html) is
an entry of `_targets.yaml` with its own script and store. The GIF’s
folder has two:

``` yaml
main:
  script: _targets.R
  store: _targets

chain:
  script: chain.R
  store: _targets_chain
```

targets writes each entry for you:
`targets::tar_config_set(script = "chain.R", store = "_targets_chain", project = "chain")`.

The board follows them:

- it starts on the project `TAR_PROJECT` names, `"main"` if unset, or on
  `tar_board(project = )`;
- a **Project** field left of the script bar switches project, store
  included. It shows only when `_targets.yaml` has more than one
  project, or the board isn’t on `"main"`, so a plain pipeline looks as
  before;
- loading a script that another project names switches to that project.

The board’s project is its own: your R session’s `TAR_PROJECT` never
changes. The Script tab gives the `Sys.setenv(TAR_PROJECT = )` line to
make your console follow, and code the board gives you (a `tar_read()`,
a debug run) names the project’s store.

## Running a project from the console

A project is its script **and** its store. `tar_make(script = "stan.R")`
alone changes the script only: with `TAR_PROJECT` unset, targets uses
the project `"main"`, or its own defaults when `_targets.yaml` has no
`"main"`, and builds into `_targets/`, not into the project’s store. The
board, watching the project’s store, stays still.

To run the project the board shows, either:

``` r

Sys.setenv(TAR_PROJECT = "stan")
targets::tar_make()
```

or give both:
`targets::tar_make(script = "stan.R", store = "_targets_stan")`.

Off `"main"`, the board shows the first line under the script bar, to
copy (hide it with its cross; the board remembers). When a run goes into
another store of the folder (`_targets/`, or another project’s), the
Control Panel says so, with the line above. If that run’s targets are
the loaded script’s, **Follow this run** points the board at that store,
with the same script. The board never changes your session’s
`TAR_PROJECT`.

## The Script tab

The script the board has loaded, as it is on disk, with a Copy button,
and above it, **where things are**: the script, the folder, the data
store with its metadata, progress, values and workspaces, the
`_targets.yaml` in use and the active project. A click copies a path. It
follows Load and edits to the files.

## Open in your editor

In RStudio, Positron or VS Code, the board opens code at its line:

- **a target’s right-click menu**, “Open in editor”: its `tar_target()`
  (or other `tar_*()`) call;
- **a function’s or a global’s** menu: its definition, in the script, in
  `R/` or in any file the script sources;
- **the Value pane**: the icon beside the `tar_read()` chip, and beside
  a function’s or a global’s code;
- **the Script tab**: the icon beside each file.

Without one of these editors, or when the board was started outside an
interactive session, the items aren’t there.
