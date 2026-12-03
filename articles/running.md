# Running your pipeline

The board runs your pipeline for you: all of it, or only the targets you
pick. Before a run, it tells you what will rerun, and why.

![plot_trend() changed, so the three trend_plot targets are outdated,
and the pane of one says why: plot_trend changed; two of them are
selected with Ctrl-click and run from their toolbar; they build, and the
third stays
outdated](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/running.gif)

## Try it

The GIF uses the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md),
built once, then with one edit: in `plot_trend()`, change
`linewidth = 0.9` to `linewidth = 1.6`. The three `trend_plot_*` targets
turn outdated.

## What will rerun, and why

An **outdated** target builds on the next run; an up-to-date one is
skipped. That’s targets’ rule (see
[`targets::tar_outdated()`](https://docs.ropensci.org/targets/reference/tar_outdated.html)
and
[`targets::tar_cue()`](https://docs.ropensci.org/targets/reference/tar_cue.html));
the board shows it on the graph, and says why in the target’s pane,
under **Why it is outdated**:

- **its command changed**, or **a function or object it uses changed**,
  named, with where it’s defined;
- **something upstream is outdated**, so it will rerun after it;
- **its file changed or is missing**, for a `format = "file"` target;
- **its seed, format or settings changed**, or **it never ran**;
- a **rerun rule** of tarchetypes (`tar_age()`, `tar_change()`,
  `tar_force()`, `tar_skip()`), in plain words.

An up-to-date target’s pane says what a run would check, and when it
last built.

## Run all, or some

- **Run all**, in the Control Panel, runs
  [`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html)
  on the whole pipeline. Up-to-date targets are skipped.
- **Run on one target**: the toolbar over a focused target, or its
  right-click menu. It builds that target and what it needs, as
  `tar_make(names = )` does, and nothing downstream.
- **Run on several**: Ctrl-click (Cmd-click on a Mac) adds a target to
  the selection, and Shift-drag selects those in a box. The right-click
  menu also selects **what it depends on**, **what depends on it** or
  **its lineage**. A selection gets its own toolbar: **Run 2**,
  **Invalidate 2**. Escape clears it.

Run while a run is going, and the targets are **queued**: a clock marks
each, and the queue starts by itself when the run ends. Run on a queued
target unqueues it.

If your script sets up future
([`future::plan()`](https://future.futureverse.org/reference/plan.html))
or clustermq, the board runs `tar_make_future()` or
`tar_make_clustermq()`, as targets would. Set their workers with
`options(targetsboard.workers = )`.

## Run options

Two switches under **Run all**, for debugging:

- **Keep going after errors**: build everything that doesn’t depend on a
  failed target (targets’ `error = "continue"`), for a pipeline that
  doesn’t set it itself.
- **Stop at warnings**: a warning stops the target as an error would, so
  it leaves a
  [workspace](https://athospd.github.io/targetsboard/articles/when-a-target-fails.md)
  to debug it from.

## Stop, and start over

- **Stop** ends the run going, wherever it was started: from the board
  or from your console. Queued targets are dropped.
- **Invalidate**, on a target or a selection, and **Invalidate all**
  make targets outdated
  ([`targets::tar_invalidate()`](https://docs.ropensci.org/targets/reference/tar_invalidate.html)),
  so the next run builds them again. Invalidate all asks first, and is
  off while a run is going.

A run started from the board goes on if you close the board. A run
started from your console shows on the board as well: it follows the
store, not who ran it.
