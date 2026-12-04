# Patterns and branches

A pattern (`pattern = map(x)`, see the manual’s [dynamic branching
chapter](https://books.ropensci.org/targets/dynamic.html)) is one node
on the graph, but it runs as many branches. When one branch fails, or
gives an odd value, you need to see that branch: which one it is, what
it ran on, and how to run it again on its own.

![ozone_model, a pattern over months, is red; its toolbar's Branches
shows five small nodes under it, September (red) first, then May to
August; a click on September shows its error, too few hot days in
September, and its input, months, slice 5 of 5; then August's value
alone, branch 4 of 5, as a
table](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/patterns-and-branches.gif)

## Try it

The GIF uses the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md):
`ozone_model` fits one model per month, `pattern = map(months)`. To make
one branch fail, add a line at the top of `fit_month()`, then **Run
all**:

``` r

if (month == "September") stop("too few hot days in ", month)
```

## See the branches

A pattern’s node shows how many of its branches have built, in a thin
bar, red when one failed. Focus it, then **Branches** in its toolbar:
its branches unfold under it, as small nodes in their status’s colours,
the failing ones first. Past 50, the rest are counted. **Fold** folds
them again; one pattern unfolds at a time.

A branch reads as what it ran on: `September`, `May`, or a file’s name,
a string, a number or a date. That label is its slice of the pattern’s
first `map()` variable, when it’s short. Otherwise, for a data frame’s
rows or a `cross()`, a branch keeps its number. Its hash name,
`ozone_model_51a2e3...`, stays in tooltips and in every piece of code.

The same labels name branches in the Value pane’s title, in the Metadata
table and in search: “September”, or `branch: September`, finds the
pattern that ran on it.

## A failing branch

A click on a branch opens the pattern’s pane on that branch. The
Problems tab has one row for the pattern (“1 of 5 errored”), and its
pane lists **Branches with problems**. Each has:

- its error or warnings, and its traceback;
- **Inputs**: the slice of each target it mapped, “`months`, slice 5 of
  5”, with the code that reads it and a few printed lines of it. It
  works for `map()`, `cross()`, `slice()`, lists and groups, and an
  upstream pattern’s branch;
- its seed, and the code that reproduces it.

## One branch’s value

A pattern’s value previews one branch at a time, as
`tar_read(ozone_model, branches = 4)` reads it, opening on the first.
The arrows and the number step through them. **All branches** combines
them, while their total size is under the preview’s limit
(`options(targetsboard.preview_bytes = )`, see
[Options](https://athospd.github.io/targetsboard/articles/options.md)).

## Reproduce a branch

A branch’s **Debug** section reproduces that branch alone. When it
errored, it loads its workspace:

``` r

targets::tar_workspace(ozone_model_51a2e322453256a7) # its inputs, the globals and its seed
fit_month(clean, months)
```

A branch that built, or only warned, has no workspace. Then the code
cuts the slices it ran on, as targets did, and loads its other inputs
whole:

``` r

targets::tar_load_globals()
targets::tar_load(c(clean)) # its inputs
months <- vctrs::vec_slice(targets::tar_read(months), 4) # its slice
set.seed(1523186079) # its seed
fit_month(clean, months)
```

Only when its slices can’t be known, as when its pattern didn’t finish,
does a branch need a workspace.
`tar_option_set(workspaces = "<branch name>")` keeps one on its next
run. See [Reproduce and debug a
target](https://athospd.github.io/targetsboard/articles/reproduce-and-debug.md)
for workspaces and the debug run. A branch’s **Debug run** builds the
pattern and stops in that branch.
[`tar_board_code()`](https://athospd.github.io/targetsboard/reference/tar_board_code.md)
takes a branch’s name too.

## `error = "null"` stand-ins

With `tar_option_set(error = "null")`, a target or branch that errors
stores `NULL` in its place, and the pipeline goes on. That `NULL` isn’t
a result, so the Value pane doesn’t show it as one:

- a branch’s pane says “This branch errored: with error =”null”, targets
  stored NULL in its place and went on”, with its error’s first line;
- **All branches** names the branches it leaves out, since `tar_read()`
  drops their `NULL`s: “1 of 5 branches errored and are left out”.
