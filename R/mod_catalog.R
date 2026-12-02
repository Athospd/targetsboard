#' The Catalog tab: every target's stored value in one table (#380)
#'
#' catalog_table() through board_table(): what the pipeline stores, how, where
#' and how big, who made it and who reads it. Filter a column with the box
#' under its header; sort by size for the biggest data. A click on a row asks
#' to show its target on the board, with its Value pane. Read-only.
#' @param id The module's id.
#' @noRd
catalog_ui <- function(id) {
  reactable::reactableOutput(shiny::NS(id, "table"))
}

#' @rdname catalog_ui
#' @param board Reactive: the graph the board draws.
#' @param tar_meta Reactive: `tar_meta()`, or NULL before the first run.
#' @return The name of the target whose row was clicked, a reactive that
#'   fires on every click.
#' @noRd
catalog_server <- function(id, board, tar_meta) {
  stopifnot(shiny::is.reactive(board), shiny::is.reactive(tar_meta))
  shiny::moduleServer(id, function(input, output, session) {
    catalog <- shiny::reactive({
      graph <- shiny::req(board())
      catalog <- catalog_table(graph$x$nodes, graph$x$edges, tar_meta())
      # The legend's words, which the filter matches.
      known <- catalog$status %in% names(catalog_statuses)
      catalog$status[known] <- catalog_statuses[catalog$status[known]]
      catalog
    })
    output$table <- reactable::renderReactable({
      board_table(
        catalog(),
        columns = catalog_columns(catalog()),
        filterable = TRUE,
        defaultPageSize = 50,
        language = reactable::reactableLang(noData = "No targets."),
        on_row_click = session$ns("row_clicked")
      )
    })
    shiny::reactive(input_name(input$row_clicked))
  })
}

# Labels as the legend says them.
catalog_statuses <- c(
  uptodate = "Up to date", outdated = "Outdated", errored = "Errored", running = "Running",
  started = "Running", dispatched = "Running", canceled = "Canceled", queued = "Queued"
)

# The catalog's columns: the name with its description on hover, sizes and
# times readable but sorted as numbers.
catalog_columns <- function(catalog) {
  dash <- intToUtf8(0x2014) # an em dash, kept ASCII in the source
  list(
    name = reactable::colDef(name = "Target", minWidth = 160, cell = function(value, index) {
      description <- catalog$description[index]
      if (is.na(description) || !nzchar(description)) value else htmltools::tags$span(title = description, value)
    }),
    description = reactable::colDef(show = FALSE),
    format = reactable::colDef(name = "Format", minWidth = 80, na = dash),
    repository = reactable::colDef(name = "Repository", minWidth = 100, na = dash),
    bytes = reactable::colDef(
      name = "Size", align = "right", defaultSortOrder = "desc", filterable = FALSE, minWidth = 80,
      cell = function(value) if (is.na(value)) dash else format_bytes(value)
    ),
    built = reactable::colDef(
      name = "Built", minWidth = 160, defaultSortOrder = "desc", filterable = FALSE,
      cell = function(value) if (is.na(value)) "not built" else format(value, "%Y-%m-%d %H:%M")
    ),
    seconds = reactable::colDef(
      name = "Time", align = "right", defaultSortOrder = "desc", filterable = FALSE, minWidth = 70,
      cell = function(value) if (is.na(value)) dash else format_seconds(value)
    ),
    status = reactable::colDef(name = "Status", minWidth = 90),
    branches = reactable::colDef(name = "Branches", align = "right", filterable = FALSE, minWidth = 100, na = ""),
    made_from = reactable::colDef(name = "Made from", minWidth = 140),
    used_by = reactable::colDef(name = "Used by", minWidth = 140),
    path = reactable::colDef(name = "Path", minWidth = 140)
  )
}
