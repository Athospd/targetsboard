#' The timeline: the last run, one bar per target it built, at the top of
#' the Log tab (#478)
#'
#' @param id The module's id.
#' @noRd
timeline_ui <- function(id) {
  fold("Timeline", shiny::uiOutput(shiny::NS(id, "timeline")), class = "tb-fold-heading tb-log-timeline", open = TRUE)
}

#' @rdname timeline_ui
#' @param tar_meta Reactive: `tar_meta(targets_only = TRUE)`.
#' @param progress Reactive: the progress file's `list(mtime, data)`
#'   (graph_data_server()).
#' @param running Reactive: whether a run goes.
#' @param branch_labels Reactive: branch_labeller(), a branch by its input
#'   (#479).
#' @param crew Reactive: whether the pipeline runs on crew workers; without,
#'   one lane (#563).
#' @return A reactive: the name of the target whose bar was clicked.
#' @noRd
timeline_server <- function(id, tar_meta, progress, running = shiny::reactive(FALSE),
                            branch_labels = shiny::reactive(NULL), crew = shiny::reactive(TRUE)) {
  stopifnot(
    shiny::is.reactive(tar_meta), shiny::is.reactive(progress), shiny::is.reactive(running),
    shiny::is.reactive(branch_labels), shiny::is.reactive(crew)
  )
  shiny::moduleServer(id, function(input, output, session) {
    timeline <- shiny::reactive({
      created <- tryCatch({
        process <- targets::tar_process(names = "created")
        process$value[[1]]
      }, error = function(e) NULL)
      run_timeline(tar_meta(), progress()$data, created, labels = branch_labels(), crew = crew())
    })
    output$timeline <- shiny::renderUI(timeline_tags(timeline(), running(), session$ns("bar")))
    shiny::reactive(input$bar)
  })
}

#' The timeline as HTML: a row per lane, a bar per target, each a button
#' that shows its target on the board
#' @param timeline run_timeline(), or NULL.
#' @param running Whether a run goes: the metadata can lag (#128).
#' @param input_id The input a bar's click sends its target's name to.
#' @noRd
timeline_tags <- function(timeline, running = FALSE, input_id = "bar") {
  if (is.null(timeline)) {
    return(shiny::tags$p(class = "text-muted", "No run to show yet: after a run, each target it built is a bar here, from its start to its end."))
  }
  bars <- timeline$bars
  wall <- max(timeline$wall, 1e-6)
  percent <- function(x) sprintf("%.3f%%", 100 * x / wall)
  lanes <- lapply(seq_len(timeline$lanes), function(lane) {
    on <- bars[bars$lane == lane, , drop = FALSE]
    shiny::tags$div(
      class = "tb-timeline-lane",
      shiny::tags$span(class = "tb-timeline-lane-name", paste("Lane", lane)),
      shiny::tags$div(
        class = "tb-timeline-track",
        lapply(seq_len(nrow(on)), function(i) {
          shiny::tags$button(
            type = "button",
            class = paste("tb-timeline-bar", paste0("tb-timeline-", on$status[[i]])),
            style = sprintf("left: %s; width: %s;", percent(on$start[[i]]), percent(on$end[[i]] - on$start[[i]])),
            title = sprintf("%s: %s, from %s to %s (%s)", on$label[[i]], format_seconds(on$end[[i]] - on$start[[i]]),
                            format_seconds(on$start[[i]]), format_seconds(on$end[[i]]), on$status[[i]]),
            `aria-label` = on$label[[i]],
            on$label[[i]]
          ) |> send_on_click(input_id, on$name[[i]])
        })
      )
    )
  })
  shiny::tags$div(
    class = "tb-timeline",
    shiny::tags$p(
      class = "tb-timeline-summary",
      sprintf("%s of %s outside targets (setup, storing values, metadata).", format_seconds(timeline$outside), format_seconds(timeline$wall))
    ),
    lanes,
    shiny::tags$div(
      class = "tb-timeline-axis",
      shiny::tags$span("0 s"), shiny::tags$span(format_seconds(timeline$wall))
    ),
    shiny::tags$p(
      class = "text-muted small",
      "A bar is a target's command only: storing its value and its metadata fall between bars. ",
      "Lanes keep overlapping targets apart; they aren't workers.",
      if (running) " The run is still going: its metadata can lag, so the last bars come later."
    )
  )
}
