#' The page's top bar: its title, other controls and the power button
#'
#' @param id The module's id.
#' @param ... Other controls, put before the power button: the theme picker
#'   and the dark mode button (theme_ui()).
#' @noRd
chrome_ui <- function(id, ...) {
  ns <- shiny::NS(id)
  shiny::tags$div(
    class = "d-flex justify-content-between align-items-center w-100",
    shiny::tags$span(class = "tb-app-title", brand_wordmark()),
    shiny::tags$div(
      class = "d-flex align-items-center gap-2",
      ...,
      shiny::actionButton(
        ns("turn_off"), NULL,
        icon = shiny::icon("power-off"), title = "Turn the board off", class = "btn-sm"
      )
    )
  )
}

#' @param running A function: whether the board's own run is going.
#' @return An empty list: the power button stops the board.
#' @noRd
chrome_server <- function(id, running = function() FALSE) {
  shiny::moduleServer(id, function(input, output, session) {
    # The power button: stop the board. In tar_board()'s background process,
    # that ends the process too. During the board's own run, ask first (#353).
    turn_off <- function() shiny::stopApp("The board is turned off.")
    shiny::observeEvent(input$turn_off, {
      if (!isTRUE(running())) return(turn_off())
      shiny::showModal(shiny::modalDialog(
        title = shiny::tagList(shiny::icon("power-off"), "Turn the board off during a run?"),
        shiny::p(class = "text-body-secondary", "The run the board started may stop with it."),
        footer = shiny::tagList(
          shiny::modalButton("Cancel"),
          shiny::actionButton(session$ns("turn_off_confirm"), "Turn off", icon = shiny::icon("power-off"), class = "btn-danger")
        ),
        easyClose = TRUE
      ))
    })
    shiny::observeEvent(input$turn_off_confirm, turn_off())

    list()
  })
}

#' The brand's mark, inline, in the theme's text colour
#'
#' The wordmark, the Pulse mark and the name, the name as outlines
#' (inst/app/www/wordmark.svg, written by make_logo.py on the media
#' branch): inline rather than an image, so it takes `currentColor` in
#' every theme and mode. Its
#' `aria-label` is the name screen readers read.
#' @noRd
brand_wordmark <- function() {
  shiny::HTML(paste(readLines(app_sys("app/www/wordmark.svg"), warn = FALSE), collapse = "
"))
}
