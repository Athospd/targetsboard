# FAQ and troubleshooting

Most problems come with a message from the board. Each entry here quotes
it, says why it happens, and how to fix it.

## The script doesn’t load

> \_targets.R doesn’t load, so the board still shows its last working
> graph. The error: …

The board reads your script in a separate R process, as `tar_make()`
does, and it failed there: often a typo while you edit, a package that
isn’t installed, or a file the script reads that isn’t there. The board
keeps the last graph that worked, and redraws on its own once the script
loads again.

To see the error in full, run
[`targets::tar_validate()`](https://docs.ropensci.org/targets/reference/tar_validate.html)
or
[`targets::tar_manifest()`](https://docs.ropensci.org/targets/reference/tar_manifest.html)
in your console.

> \_targets.R opens a database file the running pipeline holds, so it
> doesn’t load while the run goes on.

A connection made at the top of the script (DuckDB, SQLite) locks the
file the run uses. Open it inside the targets that need it, through a
function such as `db_connect()`, not when the script is read.

## No targets script yet

> No targets script at \_targets.R yet: the board will draw it once it
> exists.

[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
started in a folder without `_targets.R`, or without the script your
`_targets.yaml` project names. Write it, or open the board from the
project’s folder; the board draws it as soon as it exists.

## The graph looks old

The board redraws when the script, a file it sources, or a file target’s
file (`format = "file"`) changes, and when a run ends. It doesn’t see
other changes: a package updated, an environment variable, a data file
read without a file target, or a file inside a folder target.
**Refresh**, left of the script’s path, recomputes the graph now.

While a run goes, statuses come from targets’ progress file and are
live, but a value or a time can lag a few seconds: targets writes its
records in batches. They catch up when the run ends.

## The board doesn’t follow my run

A console run that builds into another store than the board’s: most
often `tar_make(script = )` on a project, which builds into `_targets/`
(see [Running a project from the
console](https://athospd.github.io/targetsboard/articles/scripts-and-projects.html#running-a-project-from-the-console)).
The Control Panel names the store the run went to, and gives the line
that runs the board’s project, or **Follow this run**.

## A run is stuck on the store’s lock

> Process ID … is already running a {targets} pipeline

targets lets one process at a time run on a store, and records which.
When the process is a pipeline, it may really be running: wait, or Stop
it. When it is an R session, often one that ran
`tar_make(callr_function = NULL)` or a debug run and lives on, the board
says so and offers **Unblock and run**. It never unblocks without
asking, since that session might be running. From your console,
[`targets::tar_unblock_process()`](https://docs.ropensci.org/targets/reference/tar_unblock_process.html)
does the same.

## The port is taken

> Port 8080 is already in use, maybe by a board you started before:
> `$kill()` it, or pick another `port`.

Without a `port`, the board uses 8765, or the next free port when 8765
is taken, and says so. With a `port` you give, it won’t start over
something else listening there. Stop the old board (the power button in
its header, or `$kill()` on what
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
returned), or pass another `port`.

## Does it work with renv?

Yes. Every process the board starts (the board itself, the one that
watches the store, the runs, the previews) gets the library paths of the
R session that called
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md).
In an renv project, those are the project’s library. Two things to keep
in mind:

- **Install targetsboard into the project’s library,**
  `renv::install("targetsboard")`, or the board’s process can’t load it.
  The board isn’t a dependency of the pipeline, so
  [`renv::snapshot()`](https://rstudio.github.io/renv/reference/snapshot.html)
  leaves it out of the lockfile unless your code uses it.
- **Start R in the project folder**, where its `.Rprofile` activates
  renv. A session started elsewhere has that session’s libraries, and so
  does the board, even with `script =` pointing into the project.

## Nothing previews

- **It isn’t built**: double-click a target that has run; its pane says
  when a target has no value yet.
- **It is large**: a value over 100 MB in the store is read only when
  you ask, from its pane. Change the limit with
  `options(targetsboard.preview_bytes = )`.
- **It is in the cloud** (`repository = "aws"` or `"gcp"`): the pane
  says so, and downloads it only when you ask.
- **Reading it runs the store’s own code** (`tar_format()`,
  `tar_repository_cas()`): the board asks once a session whether you
  trust the store, unless the `TAR_ASK` environment variable is
  `"false"`. It then reads as `tar_read()` does, so the packages that
  code needs must be installed.
- **It is a file target in the cloud or a CAS**: reading it would write
  the stored file over the one in your project, so the pane gives the
  code instead ([Pipelines with cloud
  storage](https://athospd.github.io/targetsboard/articles/cloud-storage.md)).

## A value shows Printed only

The **Printed** tab is what
[`print()`](https://rdrr.io/r/base/print.html) shows, and it is always
there. When it is the only tab, the board has no view for that class:
add one with a
[`tar_board_preview()`](https://athospd.github.io/targetsboard/reference/tar_board_preview.md)
method in `_targetsboard.R` ([Looking at
values](https://athospd.github.io/targetsboard/articles/looking-at-values.md)).

When a view failed, the pane says so over Printed:

> The preview failed: …

That is a bug in the method, the board’s or yours; the message says what
went wrong.

## A large pipeline is slow

- **Load asks** before drawing a script with more than 500 targets.
  Change the limit with `options(targetsboard.confirm_nodes = )`.
- **Functions and globals** are off by default: leave them off on a
  large graph.
- **Fold** `tar_map()` families into one node each, and leave patterns
  folded.
- **Draw part of the graph**:
  `tar_board(names = , allow = , exclude = )` ([Finding your way in a
  large
  graph](https://athospd.github.io/targetsboard/articles/large-graph.md)).

The graph’s slow part, working out which targets are outdated, runs in a
separate process, so the board stays usable while it works.

## Still stuck?

Open an issue at <https://github.com/Athospd/targetsboard/issues> with
the board’s message, `packageVersion("targetsboard")` and
`packageVersion("targets")`.
