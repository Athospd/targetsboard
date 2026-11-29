#' A notice over the board when there is no targets script yet (#190)
#'
#' The board waits for the script, as `targets::tar_watch()` does, and draws
#' it once it exists. It writes nothing: the notice links the targets manual,
#' whose walkthrough starts a pipeline with `targets::use_targets()`.
#' @param script Path to the script the board waits for.
#' @noRd
no_script_ui <- function(script) {
  # Breaks only after a slash, never inside a name, even at its hyphens: a
  # long path wraps between folders (#342).
  parts <- strsplit(htmltools::htmlEscape(script), "/", fixed = TRUE)[[1]]
  path <- shiny::HTML(paste0("<span>", parts, "</span>", collapse = "/<wbr>"))
  shiny::tags$div(
    class = "tb-no-script", role = "status",
    shiny::tags$div(class = "tb-no-script-icon", `aria-hidden` = "true", shiny::icon("diagram-project")),
    shiny::tags$h2(class = "tb-no-script-title", "No pipeline here yet"),
    shiny::tags$p(class = "tb-no-script-text", "The board draws it as soon as this file exists:"),
    shiny::tags$p(class = "tb-no-script-path", shiny::tags$code(path)),
    shiny::tags$p(class = "tb-no-script-text", "To start one, run this in the project's folder:"),
    copy_code_button("targets::use_targets()"),
    shiny::tags$a(
      class = "tb-no-script-link", href = "https://books.ropensci.org/targets/walkthrough.html",
      target = "_blank", rel = "noopener", "Read the targets walkthrough"
    )
  )
}

#' The notice's output: shown while the loaded script doesn't exist
#'
#' Checked every second, but drawn again only when the script comes or goes.
#' @param loaded_script Reactive: the script the board draws.
#' @noRd
no_script_server <- function(id, loaded_script) {
  stopifnot(shiny::is.reactive(loaded_script))
  shiny::moduleServer(id, function(input, output, session) {
    missing <- shiny::reactivePoll(
      1000, session,
      checkFunc = function() !file.exists(loaded_script() %||% ""),
      valueFunc = function() !file.exists(loaded_script() %||% "")
    )
    output$notice <- shiny::renderUI({
      if (missing()) no_script_ui(normalizePath(loaded_script(), winslash = "/", mustWork = FALSE))
    })
  })
}

no_script_output <- function(id) shiny::uiOutput(shiny::NS(id, "notice"))
