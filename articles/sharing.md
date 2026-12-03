# Sharing a board

The board runs on your machine. To show a pipeline to someone else, a
colleague without R, a reviewer, or yourself later, export it as **one
HTML page**: the graph as it is now, and each target’s Value pane. It
opens in any browser, with no R and no Shiny, and nothing runs from it.

![An exported page of the airquality example open in a browser: the
graph with every target up to date, ozone_plot selected, and its pane on
the right with the plot, its facts and the Preview, Printed and Command
tabs](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/sharing.png)

The page above is the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md),
3.7 MB.

## From the board

**Export**, under the run controls, opens a dialog:

- **Values of**: the targets on the board, or the ones you selected;
- **Leave out a value larger than (MB)**: 10 by default. The values it
  leaves out are listed, biggest first; a click on one raises the limit
  just above it;
- an estimate of the page, and **the same, in R**, to copy.

**Export** builds the page in the background (Cancel stops it), then
**Save** downloads it.

## From R

``` r

targetsboard::tar_board_export("board.html")
targetsboard::tar_board_export("models.html", names = starts_with("model"))
```

[`tar_board_export()`](https://athospd.github.io/targetsboard/reference/tar_board_export.md)
works without a board open, so a CI job can attach the page to its run.
It reads the values in a new R process, as `tar_make()` does; `names`
picks the targets whose values go in, with tidyselect, and the graph
still shows every target.

## What the page holds

- **The graph**, with its statuses as they were when you exported it. A
  click on a target shows its pane.
- **Each target’s pane**: its facts, its views (tables, widgets, plots
  as images), its printed value, its command and its error.
- **Patterns**: the first 20 branches, picked from a menu.
- **File targets**: the first 20 files, as the board shows them: images,
  PDFs, HTML reports, tables and text.

Left out, with their facts only:

- values larger than `max_bytes` (10 MB), and files larger than it;
- values stored in the cloud (`repository = "aws"` or `"gcp"`): reading
  them costs, and needs credentials;
- values whose format runs code to read them (`tar_format()`);
- whatever is left once the page reaches `max_total` (50 MB).

The page holds **your data’s values**: share it as you would that data.
It has no Run, Invalidate or Open in editor: nothing runs from it.

`self_contained = FALSE` writes the page with a folder of its scripts
and styles beside it, instead of one file.

To keep a picture of the graph alone, the download button under the
graph’s zoom controls saves it as a PNG.
