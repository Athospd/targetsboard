# A plot, as a view of a value

For
[`tar_board_preview()`](https://athospd.github.io/targetsboard/reference/tar_board_preview.md)
methods: the board draws `plot` at the size of the preview, again when
it is resized or made full-screen.

## Usage

``` r
tar_board_preview_plot(plot)
```

## Arguments

- plot:

  A plot to draw: a ggplot or another object that draws when printed, or
  a function that draws (base or grid graphics).

## Value

A view for
[`tar_board_preview()`](https://athospd.github.io/targetsboard/reference/tar_board_preview.md).

## Examples

``` r
# A function that draws, with base graphics: the board calls it to draw.
view <- tar_board_preview_plot(function() hist(rnorm(100)))
class(view)
#> [1] "tar_board_preview_plot"

# A ggplot: the board prints it to draw.
if (requireNamespace("ggplot2", quietly = TRUE)) {
  plot <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) + ggplot2::geom_point()
  view <- tar_board_preview_plot(plot)
}
```
