#' The Problems tab
#'
#' What errored or warned in the latest builds of the board's targets: a
#' table, and a count in the tab's title, red with errors, yellow with only
#' warnings. A click on a row asks to show its target on the board.
#'
#' Its UI is in two places: `problems_count_ui()` in the tab's title,
#' `problems_ui()` in the tab.
#'
#' @param id The module's id.
#' @noRd
problems_count_ui <- function(id) {
  shiny::uiOutput(shiny::NS(id, "count"), inline = TRUE)
}

#' @rdname problems_count_ui
#' @noRd
problems_ui <- function(id) {
  reactable::reactableOutput(shiny::NS(id, "table"))
}

#' @rdname problems_count_ui
#' @param board The board's graph, `list(x = tar_visnetwork()$x, ...)`: a
#'   reactive.
#' @param tar_meta `tar_meta(targets_only = TRUE)`: a reactive.
#' @param dead The targets whose stored value is dead (dead_targets()): a
#'   reactive, or NULL.
#' @param stan stan_fits_health(): a reactive, or NULL (#443).
#' @return The name of the target whose row was clicked, a reactive that
#'   fires on every click, even on the same row twice.
#' @noRd
problems_server <- function(id, board, tar_meta, dead = NULL, stan = NULL) {
  stopifnot(shiny::is.reactive(board), shiny::is.reactive(tar_meta), is.null(dead) || shiny::is.reactive(dead),
            is.null(stan) || shiny::is.reactive(stan))
  shiny::moduleServer(id, function(input, output, session) {
    problems <- shiny::reactive({
      targets <- board_targets(board()$x$nodes)
      problems_table(tar_meta(), if (length(targets)) targets, dead = if (!is.null(dead)) dead(),
                     stan = if (!is.null(stan)) stan())
    })

    output$count <- shiny::renderUI({
      n <- nrow(problems())
      if (n == 0) return(NULL)
      errors <- any(problems()$problem == "Error")
      shiny::tags$span(class = paste("badge ms-1", if (errors) "text-bg-danger" else "text-bg-warning"), n)
    })

    output$table <- reactable::renderReactable({
      board_table(
        problems(),
        columns = list(
          name = reactable::colDef(name = "Target", minWidth = 120),
          problem = reactable::colDef(name = "Problem", width = 130),
          message = reactable::colDef(name = "Message", minWidth = 300),
          branches = reactable::colDef(name = "Branches", width = 140)
        ),
        defaultPageSize = 50,
        language = reactable::reactableLang(noData = "No problems: no target errored or warned in its latest build, stored a dead connection, or failed Stan's checks."),
        on_row_click = session$ns("row_clicked")
      )
    })

    shiny::reactive(input_name(input$row_clicked))
  })
}
