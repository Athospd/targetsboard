# Why a target reruns, or doesn't

targets decides, on every run, which targets to build and which to skip.
When it rebuilds a target you didn’t expect it to, or skips one you
changed, the board says why, in the target’s pane, in targets’ own
terms.

![hot_share's pane says it is up to date: its command, the functions,
objects and targets it uses, and its settings haven't changed since its
last build, so a run skips it; raw's pane says it runs again once its
last build is older than 1 day, due in 24 hours; ozone_plot's pane says
plot_ozone changed, with plot_ozone's code as written and where it is,
\_targets.R:53](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/why-it-reruns.gif)

## Try it

The GIF uses the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md)
with two changes. `raw` is a
[`tarchetypes::tar_age()`](https://docs.ropensci.org/tarchetypes/reference/tar_age.html)
target that runs again once a day:

``` r
tar_age(raw, datasets::airquality, age = as.difftime(1, units = "days")),
```

And after a first **Run all**, `plot_ozone()` draws bigger points:
`geom_point(alpha = 0.7, size = 3.5)`.

## Why it is outdated

An outdated target is built on the next run. Its pane, and its tooltip
on the graph, start with **Why it is outdated**, one line per reason,
from
[`targets::tar_sitrep()`](https://docs.ropensci.org/targets/reference/tar_sitrep.html):

| The board says | targets’ cue |
|----|----|
| It has no record in the store: it is new, was invalidated, or never finished. | `meta` |
| Its command changed. | `command` |
| `plot_ozone` changed. | `depend`: a function or object it uses |
| Upstream, `clean` is outdated. | it depends on an outdated target |
| Its file changed, or is missing. | `file`, for `format = "file"` |
| Its storage format changed. Its repository changed. Its iteration changed. Its seed changed. | `format`, `repository`, `iteration`, `seed` |

A function that changed is named, with a section holding its code, as
written, and the file and line it’s defined in. Functions are read from
the script and the files it sources, without running them. targets keeps
no older version of a function, so the board can’t show what changed in
it, only that it did. The board remembers it while it’s open: after a
run that built only some of the targets using it, the others still name
it.

“Upstream, `clean` is outdated” means the target itself hasn’t changed,
but it will build after something it depends on does, and may then turn
out up to date: targets skips what’s downstream of a target whose new
value is the same as before.

See the manual’s
[walkthrough](https://books.ropensci.org/targets/walkthrough.html) and
[`targets::tar_cue()`](https://docs.ropensci.org/targets/reference/tar_cue.html).

## Why a run skips it

An up-to-date target’s pane says why a run skips it, with when it last
built:

> Up to date: its command, the functions, objects and targets it uses,
> and its settings haven’t changed since its last build, 2026-12-04
> 06:30, so a run skips it.

A target whose cue turns checks off says which, since a change there
won’t rebuild it:

- `tar_cue(mode = "never")`: “Its cue is”never”: a run skips it, even
  when something it uses changes.”
- `tar_cue(command = FALSE)`, or `depend`, `format`, `repository`,
  `iteration` or `file` set to `FALSE`: “Its cue doesn’t check its
  command: a change there doesn’t run it again.”

## tarchetypes’ rerun rules

tarchetypes adds targets whose rule is more than “something changed”.
The pane states the rule whatever the target’s status, in plain words:

| In the script | The board says |
|----|----|
| `tar_age(x, ..., age = as.difftime(1, units = "days"))` | Runs again once its last build is older than 1 day. Due in 24 hours. (or “Built 2 days ago: it is due.”) |
| `tar_force(x, ..., force = TRUE)` | Runs every time. |
| `tar_force(x, ..., force = new_week())` | Runs every time while `new_week()` is true. |
| `tar_skip(x, ..., skip = offline())` | Skipped while `offline()` is true, even when what it depends on changes. |
| `tar_change(x, ..., change = file.mtime("in.csv"))` | Runs again when the value of `file.mtime("in.csv")` changes, checked on every run. |

The cue helpers `tar_cue_age()`, `tar_cue_force()` and `tar_cue_skip()`
read the same. When such a rule is why a target is outdated, Why it is
outdated names the rule (“Its last build is older than 1 day.”, “Forced:
`new_week()` is true.”), not the “always” cue or the hidden `_change`
target the helper sets up. A skipped target looks up to date on the
graph, which is why its rule is always shown.

## Before you run

- To see what a run would build, look at the graph: outdated targets
  have their own colour, and the Legend counts them.
- To build a target that is up to date, **Invalidate** it first from its
  toolbar: [Running your
  pipeline](https://athospd.github.io/targetsboard/articles/running.md).
- To keep a target from rebuilding while you work on what it uses, a cue
  of `tar_cue(mode = "never")` on it, for now, does that, and the pane
  will say so.
