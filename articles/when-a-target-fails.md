# When a target fails

A target errored. The board shows which one, its error and where it came
from, and gives you the code that brings the failure back into your
console.

![A red target, forecast; the Problems tab lists its error and clean's
warnings; a click on its row shows the error, object 'Wind' not found,
and its traceback; then the Debug section's Reproduce code is
copied](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/when-a-target-fails.gif)

## Try it

The GIF uses the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md),
with one typo: in `forecast`’s command, change `Wind = 8` to `wind = 8`,
then **Run all**. `forecast` fails, and the rest builds: the example
sets `tar_option_set(error = "continue")`.

``` r

file.copy(
  system.file("examples", "pipelines", "targets_airquality.R", package = "targetsboard"),
  "_targets.R"
)
writeLines(sub("Wind = 8", "wind = 8", readLines("_targets.R"), fixed = TRUE), "_targets.R")
targetsboard::tar_board()
```

## Find it

A failed target is red on the graph, and the run summary counts it under
**errored**. The **Problems** tab lists every target whose latest build
errored or warned, with its message; its badge counts them, red when one
errored. A pattern’s row says which of its branches failed.

Click a row: the board goes back to the graph, focuses that target and
opens its pane.

## Read it

The pane starts with the problem:

- **Error**: the message, as R gave it (`object 'Wind' not found`);
- **Traceback**: the calls that led to it, through your own code. Calls
  inside packages fold away under “N calls in packages”;
- **Seed** and **Inputs**: the target’s random seed, and the targets it
  read (a click on one goes to it).

The traceback comes from the target’s **workspace**: when a target
errors, targets saves what it had (its inputs, the globals, its seed) in
the store, as long as `workspace_on_error` is on, its default. See the
targets manual’s [chapter on
debugging](https://books.ropensci.org/targets/debugging.html).

A target that only warned keeps no workspace, so it has its warnings but
no traceback. To get one, turn on **Stop at warnings** in the Control
Panel and run it again: its warnings become errors.

## Reproduce it

The pane’s **Debug** section, open for a target with a problem, has the
code to copy into your console:

- **Reproduce** loads the target’s workspace
  ([`targets::tar_workspace()`](https://docs.ropensci.org/targets/reference/tar_workspace.html))
  and runs its command, so the error happens again in your session,
  where you can look at its inputs and try a fix.
- **Debug run** runs the pipeline in your session and stops inside the
  target, in the debugger
  ([`debug_run_script()`](https://athospd.github.io/targetsboard/reference/debug_run_script.md)).
  Restart R first.

Both start with the folder to run them from. The same code comes from R,
for a script or an agent:

``` r

cat(targetsboard::tar_board_code("forecast"))
cat(targetsboard::tar_board_code("forecast", "debug_run"))
```

## Fix it

Fix the script and save it: the board reads it again, and `forecast`
turns outdated. Run just it from the toolbar over it, or **Run all**:
targets skips what’s up to date, so only `forecast` builds.

**Keep going after errors**, in the Control Panel, builds everything it
can around a failed target, for a pipeline that doesn’t set
`error = "continue"` itself.
