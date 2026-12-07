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
  path <- shiny::HTML(paste0('<span class="text-nowrap">', parts, "</span>", collapse = "/<wbr>"))
  # Bootstrap's own classes, so it follows the theme; index.css adds only
  # what they can't: the blur, the fade, the width (#342).
  shiny::tags$div(
    class = paste(
      "tb-no-script position-absolute top-50 start-50 translate-middle",
      "d-flex flex-column align-items-center text-center gap-2",
      "bg-body bg-opacity-75 rounded-3 p-4 overflow-auto"
    ),
    role = "status",
    shiny::tags$div(class = "fs-2 lh-1 text-body-secondary", `aria-hidden` = "true", shiny::icon("diagram-project")),
    shiny::tags$h2(class = "fs-5 fw-semibold text-body-emphasis m-0", "No pipeline here yet"),
    shiny::tags$p(class = "small text-body-secondary m-0", "The board draws it as soon as this file exists:"),
    shiny::tags$p(class = "m-0", shiny::tags$code(class = "small font-monospace text-body-secondary text-break p-0 bg-transparent", path), copy_path_button(script)),
    shiny::tags$p(class = "small text-body-secondary m-0", "To start one, run this in the project's folder:"),
    htmltools::tagAppendAttributes(
      copy_code_button("targets::use_targets()"),
      class = "bg-body-tertiary border-secondary-subtle text-body-emphasis"
    ),
    shiny::tags$a(
      class = "small text-body-secondary", href = "https://books.ropensci.org/targets/walkthrough.html",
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
