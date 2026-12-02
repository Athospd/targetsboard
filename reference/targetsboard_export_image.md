# Images of the DAG widget's graph

`targetsboard_export_image()` asks the widget for an image of its whole
graph, whatever is in view. The widget sends it back as
`input$<inputId>_image`: `list(format, data_url)`, or
`list(format, error)` if it could not draw it.
`save_targetsboard_image()` writes that image to a file.

## Usage

``` r
targetsboard_export_image(session, inputId, format = c("png", "svg"))

save_targetsboard_image(image, path)
```

## Arguments

- session:

  The Shiny session.

- inputId:

  The input slot of the widget.

- format:

  `"png"` or `"svg"`.

- image:

  `input$<inputId>_image`.

- path:

  File to write.

## Value

`targetsboard_export_image()` is called for its side effect.
`save_targetsboard_image()` returns `path`, invisibly.

## Examples

``` r
if (interactive()) {
server <- function(input, output, session) {
  observeEvent(input$snapshot, targetsboard_export_image(session, "dag"))
  observeEvent(input$dag_image, save_targetsboard_image(input$dag_image, "dag.png"))
}
}
```
