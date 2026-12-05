# Coming from tar_watch() or tar_visnetwork()

If you watch your pipeline with targets’ own
[`tar_watch()`](https://books.ropensci.org/targets/walkthrough.html), or
draw it with `tar_visnetwork()`, the board is a drop-in replacement. It
shows the same graph and adds what you’d otherwise do in the console.
This page says what maps to what.

## The one-line switch

``` r

# Before
targets::tar_watch()

# After
targetsboard::tar_board()
```

Like `tar_watch()`,
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
starts in a background process, opens your browser, and returns, so your
console stays free. With no arguments it finds the script and store as
targets does, `_targets.yaml` and `TAR_PROJECT` included. Stop it with
the power button in the board’s header, or `$kill()` on what
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
returns.

## What maps to what

| `tar_watch()` | [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md) |
|----|----|
| The graph, redrawn every `seconds` | The graph, redrawn when the script, a file it sources or a file target’s file changes, and when a run ends; statuses follow a run live, without redrawing. **Refresh** redraws now |
| `targets_only` | the same argument, and a **Functions and globals** switch, remembered per script |
| `exclude` | the same, and `tar_visnetwork()`’s other filters (`names`, `allow`, `shortcut`), passed on through `...` |
| `outdated = FALSE`, to go faster | not needed: the slow part runs in a separate process, so the board stays responsive while it works |
| `label = c("time", "size", "branches")` | the legend’s **Times** and **Sizes** switches; a pattern shows its branches done (“3/6”) while a run goes |
| `degree_from`, `degree_to` | a click lights a target’s direct inputs and outputs; the right-click menu selects its dependencies, dependents or lineage, at every level |
| `display = "summary"`, `"branches"`, `"progress"` | the run summary under the run controls, the legend’s counts, the **Log** tab and the **Metadata** tab (every `tar_meta()` row, searchable) |
| `project`, `config` | `project`, and a **Project** field when `_targets.yaml` has several |
| `host`, `port`, `browse`, `verbose` | the same; without a `port`, the board uses 8765 (a random port in `tar_watch()`), so the browser keeps its settings |
| `theme` | a theme picker in the header, light and dark mode, and `options(targetsboard.theme = )` |

The `tar_visnetwork()` graph itself is still there: the board’s
**tar_visnetwork()** tab draws it, as `tar_watch()` does, recomputed
with the board’s own graph.

## What the board adds

- **Run and stop** from the board: everything, or one target, or a
  selection, with keep going and stop-at-warnings switches ([Running
  your
  pipeline](https://athospd.github.io/targetsboard/articles/running.md)).
- **Why a target is outdated**, in words, and why a run skips one.
- **Values** in a pane, without `tar_read()`: tables, plots, models,
  files ([Looking at
  values](https://athospd.github.io/targetsboard/articles/looking-at-values.md)).
- **Problems**: errors and warnings, tracebacks, and the code to
  reproduce a failed target in your console ([When a target
  fails](https://athospd.github.io/targetsboard/articles/when-a-target-fails.md)).
- **Search** by anything the board knows, and folding `tar_map()`
  families and patterns ([Finding your way in a large
  graph](https://athospd.github.io/targetsboard/articles/large-graph.md)).
- **Projects, scripts and your editor**: switch project or script, and
  open a target’s code at its line ([Scripts, projects and your
  editor](https://athospd.github.io/targetsboard/articles/scripts-and-projects.md)).
- **Export** the board as one HTML page ([Sharing a
  board](https://athospd.github.io/targetsboard/articles/sharing.md)).

## What stays the same

The board reads and writes the same store as targets: it runs
`tar_make()`, and never changes your script. Close it any time; your
pipeline is as it was, and `tar_make()` from your console works as
before. A run started in your console shows on the board too.
