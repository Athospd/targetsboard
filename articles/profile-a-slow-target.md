# Profile a slow target

A slow pipeline is usually slow in one or two targets. The board shows
which, then profiles one with [profvis](https://profvis.r-lib.org/) to
show where inside it the time goes, without rerunning the pipeline.

![The legend's Times switch shows each target's last build time on the
graph: model 4.1 s, ozone_model 5.2 s, clean 1.0 s; model's Debug
section has a Profile switch, which shows the code that profiles it and
a Profile button; a click runs it in the background, and a notification
links the flame graph of
model](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/profile-a-slow-target.gif)

## Try it

The GIF uses the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md),
as it is, after a **Run all**. Its `model` target sleeps 4 seconds, the
slow one. Profiling needs the profvis package:

``` r

install.packages("profvis")
```

## Find the slow targets

- **Times and Sizes**, two switches in the graph’s legend, show each
  built target’s last build time and stored size in its subtitle: a
  pattern’s summed over its branches. The slowest and largest tenth are
  marked. The browser remembers the switches.
- The **Metadata** tab lists `tar_meta()`’s `seconds` and `bytes`
  readably, slowest first.
- The **Log** tab’s timeline draws the last run: a bar per target it
  built, from its start to its end, on lanes that keep overlapping
  targets apart. It totals the time spent outside every target, in
  targets itself (setup, storing values, metadata): “2.4 s of 9.1 s
  outside targets”.

The times are the targets’ last builds: a target skipped since keeps the
time of the build before.

## Profile one target

Open the slow target’s pane, then its **Debug** section, and turn on
**Profile**. The switch lasts for the session;
`options(targetsboard.profile = TRUE)` turns it on from the start.

It shows the code that profiles the target in your console. It is
Reproduce’s code, from [Reproduce and debug a
target](https://athospd.github.io/targetsboard/articles/reproduce-and-debug.md),
with the command wrapped in
[`profvis::profvis()`](https://profvis.r-lib.org/reference/profvis.html):

``` r

targets::tar_load_globals()
targets::tar_load(c(clean)) # its inputs
set.seed(808688450) # its seed
profvis::profvis({
  fit_ozone(clean)
})
```

Or click **Profile**: the board runs that code once in a background
process, with the inputs from the store, while you go on. When it ends,
a notification links the flame graph: **Open the flame graph of model**.
The store doesn’t change, and nothing else runs.

- A target whose last build took over a minute asks first: profiling
  runs it again, as long, and its profile can be large.
- A target that errored has no Profile: it would stop at the error.
  [Reproduce](https://athospd.github.io/targetsboard/articles/reproduce-and-debug.md)
  it instead.
- Without profvis installed, the section says so, and the code is still
  there to copy.

Read the flame graph from the bottom: the widest bars are where the time
went. See [profvis’s
guide](https://profvis.r-lib.org/articles/profvis.html).

## Profile the whole run

Sometimes no single target is slow, and the run still is: targets’ own
work (loading the store, storing values, writing metadata) can be a
large part of it. After a run, the run summary offers **Profile the
whole run**: the manual’s [profiling
example](https://books.ropensci.org/targets/performance.html), to copy.
It runs `tar_make()` in your session under profvis, its flame graph
printed with `aggregate = TRUE`, or under proffer without profvis. It
rebuilds only what is outdated, so invalidate first to profile a full
run. Restart R before it, as for a debug run.

## Hints

After a run, the run summary may offer **hints**: the targets manual’s
[performance
advice](https://books.ropensci.org/targets/performance.html) applied to
your targets’ last builds, each with why in numbers and the code to
copy. A large value stored as rds, a pattern of many quick branches, or
a quick target sent to a worker are some. They are under each target’s
Settings too, and in `tar_board_state()$hints`.

When one piece of advice fits many targets, the run summary’s list folds
them under it, as “Stores absolute paths (24)”, each named by its
target. Open a hint to read it: “Don’t show this hint” hides it for that
target, “Don’t show this kind” hides that advice for every target. “*n*
hidden · Show” brings them back, and
`options(targetsboard.hints = FALSE)` turns them all off.
