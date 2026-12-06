#' One of the board's own tables: Metadata, Problems, Workers (#400, item 4)
#'
#' reactable::reactable() with the board's setup: its theme
#' (board_table_theme()), one line per row, 50 rows a page with a choice of
#' 25 to 200 (#607), and, with `on_row_click`, rows that send their target's
#' name when clicked. Previews have their own, preview_table().
#' @param data A data frame.
#' @param ... More arguments to reactable::reactable(), over these.
#' @param on_row_click The input's full id (namespaced) a clicked row sends
#'   its `name` to, or NULL for rows that aren't clickable.
#' @noRd
board_table <- function(data, ..., on_row_click = NULL) {
  clickable <- if (!is.null(on_row_click)) {
    list(onClick = row_click_js(on_row_click), rowStyle = list(cursor = "pointer"))
  }
  setup <- list(
    theme = board_table_theme(), wrap = FALSE,
    defaultPageSize = 50, showPageSizeOptions = TRUE, pageSizeOptions = c(25, 50, 100, 200)
  )
  do.call(reactable::reactable, c(list(data), utils::modifyList(c(setup, clickable), list(...))))
}

#' A reactable's onClick that sends the clicked row's target name to `input_id`
#'
#' As an event, so a click on the same row twice sends it twice. Not the
#' empty row of an empty table.
#' @param input_id The input's full id, namespaced.
#' @noRd
row_click_js <- function(input_id) {
  reactable::JS(sprintf(
    "function(row) { if (row && row.values && row.values.name) Shiny.setInputValue('%s', row.values.name, {priority: 'event'}); }",
    input_id
  ))
}
