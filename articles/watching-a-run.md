# Watching a run

While a run goes, the board shows where it is: how many targets are
done, which are building, about how long is left, and, on crew workers,
what each controller is doing. Afterwards it keeps the last run: its
counts, a timeline of its targets, its output, and the R code of what
you did.

![A pipeline on two crew workers: Run all, and the run summary counts
targets built and to go while two nodes spin at a time; the Workers tab
shows 2 running on 'local, 2 workers'; after the run, the Log tab's
timeline draws the targets on two lanes, where they
overlapped](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/watching-a-run.gif)

## Try it

The GIF uses a small pipeline on two
[crew](https://wlandau.github.io/crew/) workers: eight targets that each
sleep a second. Copy it into an empty folder as `_targets.R`; it needs
crew:

``` r

writeLines(c(
  "library(targets)",
  "tar_option_set(controller = crew::crew_controller_local(workers = 2))",
  "nap <- function(...) { Sys.sleep(1); 1 }",
  "list(",
  "  tar_target(n, 1:6),",
  "  tar_target(step, nap(n), pattern = map(n)),",
  "  tar_target(total, sum(step)),",
  "  tar_target(report, nap(total))",
  ")"
), "_targets.R")
targetsboard::tar_board()
```

Then **Run all**. Without crew, the same steps hold, on one worker.

## The run summary

Under the run buttons, in the Control Panel:

- **While a run goes:** its clock, and how many targets it has
  **built**, **skipped**, has **running** and has **errored**, and how
  many are still **to go**. “About 0:42 left” estimates the rest from
  those targets’ last builds; a “+” means some have never been built, so
  it’s a lower bound.
- **After it:** the last run’s time and counts, until the next run.
  **Profile the whole run** gives the code that shows where a whole
  run’s time goes, targets’ own overhead included (see [Profile a slow
  target](https://athospd.github.io/targetsboard/articles/profile-a-slow-target.md)).

The counts come from targets’ own files, as `tar_progress_summary()`
counts them, so a run started from your console shows too, and **Stop**
ends a run wherever it was started.

## On the graph

- A building target spins, and the edges feeding it move.
- The **legend** counts the targets in each status as they change. A
  click on a status selects its targets.
- **Times** and **Sizes**, the legend’s switches, show each target’s
  last build time and stored size in its subtitle.

targets writes its metadata in batches, so a value or a time can lag a
few seconds behind a status during a run. Both catch up when the run
ends.

## The Log tab

- **The timeline**, at the top, draws the last run: one bar per target
  it built, from its start to its end, in order. Targets that ran at the
  same time, on crew workers, sit on separate lanes. The time no bar
  covers is targets’ own: setting up, storing values, writing metadata.
  A click on a bar shows its target on the board.
- **The output** of the latest run the board started follows, headed by
  what the run was, and is re-read while it grows.

## The Console tab

Every run, invalidation and value read from the board appears here as
the R call that does the same in your console, in order. Copy one, or
**Copy all** for the session as a script. What the board does stays
something you can do, and learn to do, without it.

## Workers

The **Workers** tab shows when the script sets a
[crew](https://books.ropensci.org/targets/crew.html) controller, through
`tar_option_set(controller = )`. One row per controller, and one for
`main`, the targets with `deployment = "main"`:

- **Running**, **Built** and **Errored**: its targets in this run, from
  targets’ progress file.
- **Last run: targets** and **Last run: worker time**: the last run’s
  totals from
  [`targets::tar_crew()`](https://docs.ropensci.org/targets/reference/tar_crew.html).
  Worker time is summed over the controller’s workers, so it can be
  longer than the run itself; the run summary has the run’s own length.

An unnamed controller is named by its settings, such as “local, 2
workers”, rather than the random name crew gives it.

**Run all** runs
[`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html).
A script set up for
[`future::plan()`](https://future.futureverse.org/reference/plan.html)
or `options(clustermq.scheduler = )` runs with `tar_make_future()` or
`tar_make_clustermq()` instead, which targets keeps for projects set up
that way; `options(targetsboard.workers = )` sets their workers (see
[Options](https://athospd.github.io/targetsboard/articles/options.md)).
