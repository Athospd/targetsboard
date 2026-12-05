#' The search box: targets by anything the board knows (#381)
#'
#' A selectize in the address bar. Typing sends the query (srcjs/actions.js,
#' `data-tb-search`); the server answers with its hits, one per target, by its
#' best match (search_hits(), #576), which the box lists as they come: its
#' own filter is off. Picking one sends `<id>_picked`, the target's name; the
#' query stays, and Enter again steps to the next target. `/` or Ctrl+F jumps
#' to it.
#' @param id The module's id.
#' @noRd
search_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tags$div(
    class = "tb-search", title = "Search targets: names, commands, function code, errors, formats... Prefixes: code:, error:, format:",
    shiny::selectizeInput(
      ns("box"), NULL, choices = NULL, width = "100%",
      options = list(placeholder = "Search targets  ( / )", maxOptions = 100, openOnFocus = FALSE)
    ),
    # Where actions.js finds the box and its inputs.
    shiny::tags$span(hidden = NA, `data-tb-search` = ns("box"), `data-tb-query` = ns("query"), `data-tb-picked` = ns("picked"))
  )
}

#' @rdname search_ui
#' @param index The search index (search_index()): a reactive, read only
#'   while a query is typed.
#' @return A list of reactives: `matches`, the names a query matches, or NULL
#'   without a query; `picked`, a hit picked, an event.
#' @noRd
search_server <- function(id, index) {
  stopifnot(shiny::is.reactive(index))
  shiny::moduleServer(id, function(input, output, session) {
    query <- shiny::debounce(shiny::reactive(trimws(input$query %||% "")), 150)
    hits <- shiny::reactive({
      if (!nzchar(query())) return(NULL)
      search_hits(index(), query())
    })
    shiny::observe({
      found <- hits()
      if (is.null(found)) return()
      rows <- lapply(seq_len(nrow(found)), function(i) list(
        value = paste(found$name[i], found$field[i], sep = "\n"), label = found$name[i],
        name = found$name[i], field = found$field[i], snippet = found$snippet[i], also = found$also[i]
      ))
      session$sendCustomMessage("tb-search-hits", list(id = session$ns("box"), hits = rows))
    })
    list(
      matches = shiny::reactive(if (!is.null(hits())) unique(hits()$name)),
      picked = shiny::reactive(input_name(input$picked))
    )
  })
}
