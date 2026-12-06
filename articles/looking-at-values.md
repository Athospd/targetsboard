# Looking at values

A double-click on a target opens its value in the pane on the right,
read from the store: no `tar_read()` in your console, and nothing
reruns.

![A double-click on hot_days, a data frame, shows its rows as a table,
then its Columns tab: each column's type, missing values and a small
histogram; a double-click on ozone_plot shows the
plot](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/looking-at-values.gif)

The GIF uses the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md),
built.

## The value’s card

Over the views, the card says what the value is: its class and
dimensions, its size in the store, its storage format and when it was
built. The chip beside its name copies `targets::tar_read(<name>)`.

Then one tab per **view** of the value, and always these:

- **Printed**: what [`print()`](https://rdrr.io/r/base/print.html)
  shows, as in your console;
- **Command**: the target’s command, from `tar_manifest()`;
- **Settings**: its settings, those that differ from targets’ defaults
  in bold.

The board remembers the tab you picked, and opens the next target on it
when it has one.

## What each kind of value shows

- **A data frame**: **Rows**, a table you can sort, filter and search,
  and **Columns**, each column’s type, missing and unique values, a
  summary, and a small histogram for numbers.
- **A vector**: its length and range, a histogram, and its values.
- **A ggplot2 plot**: the plot.
- **A model** that broom knows (`lm`, `glm`, …): its **Estimates** and
  **Fit**, from
  [`broom::tidy()`](https://generics.r-lib.org/reference/tidy.html) and
  [`broom::glance()`](https://generics.r-lib.org/reference/glance.html);
  other models show their
  [`summary()`](https://rdrr.io/r/base/summary.html).
- **A list**: a tree you can unfold.
- **An htmlwidget** or HTML (`htmltools` tags): itself.
- **A gt table**: the table as gt draws it, with its formatting.
- **A file target** (`format = "file"`): each file in its own section:
  images, PDF, HTML, CSV and TSV as tables, Markdown, and the first
  lines of text files. A rendered Quarto or R Markdown report shows its
  page.
- **A pattern**: its branches combined, or one branch, picked from the
  menu over the card.

A value larger than 100 MB in the store is read only when you ask.
Change the limit with `options(targetsboard.preview_bytes = )`, in
bytes, before
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md).

## Your own previews

For a class of your own, write a
[`tar_board_preview()`](https://athospd.github.io/targetsboard/reference/tar_board_preview.md)
method in a file `_targetsboard.R`, in the folder the board runs in
(beside `_targets.R`, as usual). The board sources that file when it
starts, whenever it changes, and on Refresh; the pipeline itself never
runs in the board. See [Set up
\_targetsboard.R](https://athospd.github.io/targetsboard/articles/board-file.md).

A method returns one view, or a named list of views, shown as tabs in
that order. A view is HTML (a tag, a tag list or an htmlwidget) or a
plot, through
[`tar_board_preview_plot()`](https://athospd.github.io/targetsboard/reference/tar_board_preview_plot.md):

``` r

# _targetsboard.R
tar_board_preview.bootstrap_summary <- function(x, target, ...) {
  list(
    Estimates = htmltools::tags$pre(format(x$estimates)),
    Draws = targetsboard::tar_board_preview_plot(function() hist(x$draws))
  )
}
```

`target` says what the board knows about it: its `name`, `format`,
`bytes` and build `time`, and, for a pattern, its branches. If a method
errors, the card falls back to **Printed**. A package can register
methods too, as usual (roxygen2’s
`@exportS3Method targetsboard::tar_board_preview`).

See
[`?tar_board_preview`](https://athospd.github.io/targetsboard/reference/tar_board_preview.md)
for the details, and the preview gallery example
(`inst/examples/pipelines/targets_preview_gallery.R`, from a clone of
the repository) for one target of each kind.
