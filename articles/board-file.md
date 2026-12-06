# Set up \_targetsboard.R

`_targetsboard.R` is the board’s own file in a project: R code the board
reads, and targets never does. It holds two kinds of function, both
optional:

- **`tar_board_preview.<class>()` methods:** how the Value pane shows a
  class of your own ([Looking at
  values](https://athospd.github.io/targetsboard/articles/looking-at-values.md)).
- **`tar_board_connect()`:** the connection the board uses, when you ask
  it, to glimpse a lazy table or count its rows ([Pipelines that use a
  database](https://athospd.github.io/targetsboard/articles/databases.md)).

A project without one works as before: the file only adds to the board.

## Where it goes

In the folder the board runs in: the working folder of
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md).
That is beside `_targets.R` when you run the board from the project’s
folder, as usual. With `tar_board(script = "pipelines/model.R")`, it
still goes in the folder you started from, not beside that script.

[`tar_board_example()`](https://athospd.github.io/targetsboard/reference/tar_board_example.md)
copies an example’s `_targetsboard.R` along with its script, when it has
one.

## A sketch

``` r

# _targetsboard.R

# A class of your own, shown as two tabs.
tar_board_preview.bootstrap_summary <- function(x, target, ...) {
  list(
    Estimates = htmltools::tags$pre(format(x$estimates)),
    Draws = tar_board_preview_plot(function() hist(x$draws))
  )
}

# The project's database, read-only, for a glimpse.
tar_board_connect <- function(target, backend) {
  DBI::dbConnect(duckdb::duckdb(), "data/warehouse.duckdb", read_only = TRUE)
}
```

The file can call the package’s exported functions, such as
[`tar_board_preview_plot()`](https://athospd.github.io/targetsboard/reference/tar_board_preview_plot.md),
without `targetsboard::`. It doesn’t see the pipeline’s own functions or
objects: the board never runs the pipeline’s code, so a preview method
gets the stored value and nothing else. Call other packages with `::`.

## When the board reads it

- When the board starts.
- Whenever the file’s content changes, within a second or so, with no
  restart and no Refresh. A save that changes nothing reads nothing.
- On **Refresh**.

Each read replaces everything read before: a method you delete is gone.
If the file fails to load, a notification gives the error, and the board
keeps the methods it had. The glimpse sources the file again in its own
process each time, so a new `tar_board_connect()` counts at once.

## What to keep out of it

- **Credentials:** read them as the pipeline does, from environment
  variables or a keyring. The file is code, likely in version control.
- **Slow work:** the file is sourced at start, on every change and on
  Refresh. Keep it to function definitions; a method does its work when
  a value is shown.
- **Side effects:** a method shows a value; it shouldn’t write files or
  change the store.
