# Finding your way in a large graph

A pipeline with a few hundred targets draws as a wall of small nodes.
The board has four ways in: search for what you want, focus on one
target and its neighbours, fold what you don’t need, and draw only part
of the graph.

![On a graph of 64 small nodes, typing 'warning: ties' in the search box
lists the three targets that warned and lights them up while the rest
dims; Enter zooms to the first, fit_20, and opens its pane with the
warning](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/large-graph.gif)

The GIF uses the bootstrap example `targets_test_scale_static.R` (in
`inst/examples/pipelines/` of a clone of the repository) at 30 reps.

## Search

The box over the graph, or `/` and Ctrl+F, finds targets by anything the
board knows: name, description, status, command, the code of the
functions a target uses, inputs and outputs, format, repository, errors
and warnings. As you type, the matches light up and the rest dims; each
hit in the list says where it matched.

Enter shows the first match, zoomed in, with its pane; Enter again steps
to the next. Clearing the box brings the whole graph back.

A prefix narrows the search to one field:

| Prefix | Searches |
|----|----|
| `name:` | the target’s name |
| `code:`, `command:` | its command and the code of the functions it uses |
| `error:`, `warning:` | its error and warnings |
| `status:` | its status (`errored`, `outdated`, …) |
| `format:`, `repository:` | how and where it is stored |
| `type:`, `kind:` | stem or pattern, and its kind |
| `input:`, `output:` | the targets it reads, and those that read it |
| `description:` | its description |

## Focus on one target

A click on a target lights its direct inputs and outputs, and the edges
to them, and dims the rest, as `tar_visnetwork()` does. The right-click
menu selects further: “Select what it depends on”, “Select what depends
on it” and “Select its lineage”, at every level. Ctrl-click (Cmd-click
on a Mac) adds a target to the selection, and Shift-drag selects those
in a box. Dragging one of the selected targets moves them all.

A click on a status in the legend selects every target with it, say all
the outdated ones. A selection gets a toolbar of its own, to Run or
Invalidate the group.

## Fold what you don’t need

- **`tar_map()` families**: each gets a labelled box on the canvas, and
  its button folds the family into one node that takes the family’s
  edges and its worst status. The same button unfolds it. To fold
  several at once, select a target of each: the selection’s toolbar has
  Fold and Unfold, and its right-click menu “Fold their families” and
  “Unfold their families”.
- **Patterns** are one node; their toolbar’s Branches button unfolds the
  branches under it, failing ones first, up to 50.
- **Functions and globals** are off by default; the switch in the
  sidebar draws them.

A folded family leaves its targets’ room empty. Tidy vertically or Tidy
horizontally then lays out the graph as shown: each folded family takes
one node’s room, and its hidden targets move with it. After an unfold,
Tidy again to spread them out.

![Three tar_map() families; a target of two of them is selected and Fold
in their toolbar folds both, leaving gaps; Tidy horizontally closes the
gaps. Then the right-click menu's Unfold their families brings their
targets back, and Tidy spreads them out
again](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/large-graph-fold.gif)

## Draw only part of the graph

[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
passes its extra arguments to
[`targets::tar_visnetwork()`](https://docs.ropensci.org/targets/reference/tar_visnetwork.html),
so its filters work the same way, on every redraw (see the [targets
manual](https://books.ropensci.org/targets/walkthrough.html)):

``` r

targetsboard::tar_board(names = starts_with("model"))
targetsboard::tar_board(names = report, shortcut = TRUE)
targetsboard::tar_board(exclude = starts_with("boot"))
```

`names` draws those targets and everything upstream of them; with
`shortcut = TRUE`, only those targets. `allow` and `exclude` keep or
drop targets by tidyselect. Another script loaded from the board is
drawn whole.

Load asks before drawing a script with more than 500 targets, which can
use up the browser’s memory. Change the limit with
`options(targetsboard.confirm_nodes = )`.
