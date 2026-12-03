#' The Script tab
#'
#' The script the board has loaded, as it is on disk, read only, and where
#' things are: the script, the project folder, the data store and what is in
#' it, the `_targets.yaml` in use and, when the board shows projects, the
#' line that puts your console on the board's (`Sys.setenv(TAR_PROJECT = )`).
#' Each copies with a click. It follows Load, and the files as they change: it
#' looks again every second, and shows again only when something changed.
#'
#' @param id The module's id.
#' @noRd
script_view_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::card_body(
    class = "tb-script-view",
    shiny::uiOutput(ns("paths")),
    shiny::uiOutput(ns("settings")),
    shiny::uiOutput(ns("code"))
  )
}

#' @rdname script_view_ui
#' @param script The script the board has loaded: a reactive.
#' @param editor Gives the way to open a file in the author's editor, or
#'   NULL when there is none (board_editor()).
#' @param settings The pipeline-wide settings, as the poller read them in
#'   the script's process (`poller_why()`): a reactive, or NULL (#477).
#' @return Nothing: the tab only shows, and opens its files.
#' @noRd
script_view_server <- function(id, script, editor = board_editor, settings = NULL) {
  stopifnot(shiny::is.reactive(script), is.null(settings) || shiny::is.reactive(settings))
  shiny::moduleServer(id, function(input, output, session) {
    state <- watch_changes(function() script_view_state(script()))

    output$paths <- shiny::renderUI({
      shiny::req(state())
      paths_table(state()$paths, open_input = if (!is.null(editor())) session$ns("open"))
    })
    # In the author's editor (#401). The browser sends a row, never a path:
    # only a file the tab lists opens.
    shiny::observeEvent(input$open, {
      paths <- shiny::req(state())$paths
      row <- suppressWarnings(as.integer(input$open))
      open <- editor()
      if (is.null(open) || length(row) != 1 || is.na(row) || !row %in% which(openable(paths))) return()
      open(paths$path[row], 1)
      shiny::showNotification(paste0("Opened ", basename(paths$path[row]), " in your editor."), type = "message")
    })
    output$settings <- shiny::renderUI({
      shiny::req(settings, settings())
      settings_table(settings())
    })
    output$code <- shiny::renderUI({
      shiny::req(state())
      text <- state()$text
      if (is.null(text)) {
        return(shiny::tags$p(class = "text-muted", "The script can't be read."))
      }
      code_block(basename(state()$script), "script", text)
    })
    invisible()
  })
}

# What the tab shows, read from disk: compared with the last, so the tab
# shows again only when something changed.
script_view_state <- function(script) {
  # A pipeline written as a document shows the document (#136).
  shown <- tangle_document(script) %||% script
  text <- tryCatch(
    paste(readLines(shown, warn = FALSE), collapse = "\n"),
    error = function(e) NULL, warning = function(w) NULL
  )
  list(script = shown, text = text, paths = where_things_are(script))
}

#' Where things are: the paths the board and targets work with
#'
#' The store and the configuration as targets finds them from the board's
#' folder: `tar_config_get()` follows `_targets.yaml`, `TAR_CONFIG` and
#' `TAR_PROJECT`.
#'
#' @param script The script the board has loaded.
#' @return A data frame: `label`, `path` (absolute), `exists`, and `depth`
#'   (1 for what is inside the store).
#' @noRd
where_things_are <- function(script) {
  full <- function(path) unname(vapply(path, absolute_path, ""))
  store <- targets::tar_config_get("store")
  config <- Sys.getenv("TAR_CONFIG", "_targets.yaml")
  rows <- data.frame(
    label = c(
      "Script", "Folder", "Data store",
      "Metadata", "Progress", "Values", "Workspaces",
      "Configuration"
    ),
    path = full(c(
      script, getwd(), store,
      file.path(store, "meta", "meta"), file.path(store, "meta", "progress"),
      file.path(store, "objects"), file.path(store, "workspaces"),
      config
    )),
    depth = c(0, 0, 0, 1, 1, 1, 1, 0)
  )
  rows$exists <- file.exists(rows$path)
  # The board's project, as the line for the author's console (projects.R).
  if (shows_projects()) {
    rows <- rbind(rows, data.frame(
      label = "Project", path = project_env_code(active_project()), depth = 0, exists = TRUE
    ))
  }
  rows
}

# The paths as a table: each the value preview's copy button, cut short
# with an ellipsis when narrow, whole on hover and when copied; one not
# there yet says so. With an editor (`open_input`), each file there is opens
# in it too (#401).
paths_table <- function(paths, open_input = NULL) {
  can_open <- openable(paths)
  missing_note <- function(label) {
    if (label == "Configuration") "none: targets' defaults" else "not created yet"
  }
  rows <- lapply(seq_len(nrow(paths)), function(i) {
    row <- paths[i, ]
    shiny::tags$tr(
      shiny::tags$th(scope = "row", class = if (row$depth > 0) "ps-4 fw-normal", row$label),
      shiny::tags$td(shiny::tags$div(
        class = "tb-path",
        copy_code_button(row$path),
        if (!is.null(open_input) && can_open[i]) open_button(row$path, open_input, i),
        if (!row$exists) shiny::tags$span(class = "tb-path-note text-muted small", missing_note(row$label))
      ))
    )
  })
  shiny::tags$table(
    class = "table table-sm align-middle tb-paths",
    shiny::tags$caption(class = "caption-top", "Where things are"),
    shiny::tags$tbody(rows)
  )
}

#' The pipeline-wide settings, as a table (#477)
#'
#' Each name links to its help, with what it does on hover; a value that
#' isn't targets' default is marked.
#' @param settings `poller_why()`'s `settings`.
#' @noRd
settings_table <- function(settings) {
  help <- "https://docs.ropensci.org/targets/reference/"
  about <- c(
    memory = "Whether a target's value stays in memory once built, or is read again when needed.",
    garbage_collection = "How often a run frees memory: every n targets, or never (0).",
    trust_timestamps = "Whether to trust files' times, not rehash files that look unchanged.",
    format = "How each target's value is stored by default.",
    storage = "Who stores a value: the main process, or the worker that built it.",
    retrieval = "Who loads a target's inputs: the main process, or the worker.",
    deployment = "Where targets run by default: on workers, or in the main process.",
    controller = "crew's controller: the workers a run uses.",
    seconds_meta_append = "How long a run waits between writes of the metadata: why the board can lag during a run.",
    seconds_meta_upload = "How long a run waits between uploads of the metadata to the cloud.",
    seconds_reporter = "How long a run waits between messages in the console."
  )
  rows <- lapply(seq_len(nrow(settings)), function(i) {
    row <- settings[i, ]
    page <- if (row$where == "_targets.yaml") "tar_make.html" else "tar_option_set.html"
    shiny::tags$tr(
      shiny::tags$th(scope = "row", class = "fw-normal", shiny::tags$a(
        href = paste0(help, page), target = "_blank", rel = "noopener", title = about[[row$name]] %||% NULL,
        shiny::tags$code(row$name)
      )),
      shiny::tags$td(
        shiny::tags$code(row$value),
        if (isTRUE(row$changed)) shiny::tags$span(class = "badge text-bg-secondary ms-2 tb-setting-changed", "changed")
      ),
      shiny::tags$td(class = "text-muted small", row$where)
    )
  })
  shiny::tags$table(
    class = "table table-sm align-middle tb-paths tb-settings", # the paths table's look
    shiny::tags$caption(class = "caption-top", "Pipeline settings"),
    shiny::tags$tbody(rows)
  )
}

# The rows that are files there to open: not folders, nor what isn't made yet.
openable <- function(paths) paths$exists & file.exists(paths$path) & !dir.exists(paths$path)

# An icon button that asks the server to open a row's file.
open_button <- function(path, input_id, row) {
  label <- paste("Open", basename(path), "in your editor")
  send_on_click(shiny::tags$button(
    type = "button", class = "btn btn-sm btn-link text-body-secondary tb-open",
    `aria-label` = label, title = label,
    shiny::icon("up-right-from-square")
  ), input_id, row)
}

# A path made absolute, as the system names it, even when it doesn't exist
# yet: normalizePath() only resolves what exists (on Windows it keeps short
# names, RUNNER~1; on macOS a link, /var for /private/var; on Linux it stays
# relative). So the deepest folder that exists is resolved, and the rest
# added to it.
absolute_path <- function(path) {
  # Relative unless it starts at a root, a drive, a home (~) or a share (\\).
  if (!grepl("^([/~]|[A-Za-z]:|[\\\\])", path)) path <- file.path(getwd(), path)
  if (file.exists(path)) return(normalizePath(path, winslash = "/"))
  parent <- dirname(path)
  if (identical(parent, path)) return(path)
  file.path(absolute_path(parent), basename(path))
}
