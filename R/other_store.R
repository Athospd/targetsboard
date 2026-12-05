# A run in another store (#580). tar_make(script = "x.R") from a console
# with TAR_PROJECT unset builds into targets' default store, not the
# board's project's: the board, right about its own store, stays still. It
# says where the run is going, gives the console line that runs this
# project, and offers to follow that run. It never changes the session's
# TAR_PROJECT.

# The stores in this folder other than the board's: targets' default and
# each project's in _targets.yaml, those that exist.
other_stores <- function(store = targets::tar_config_get("store")) {
  # The author's file, not the board's copy (user_config()).
  config <- user_config()
  listed <- tryCatch(targets::tar_config_projects(config = config), error = function(e) character())
  stores <- vapply(listed, function(project) {
    tryCatch(targets::tar_config_get("store", config = config, project = project), error = function(e) NA_character_)
  }, character(1))
  stores <- unique(c("_targets", stores[!is.na(stores)]))
  stores <- stores[dir.exists(stores)]
  same <- normalizePath(stores, winslash = "/", mustWork = FALSE) == normalizePath(store, winslash = "/", mustWork = FALSE)
  stores[!same]
}

# The runs going in those stores (active_run()): `store`, and `follow`,
# whether every target it has run so far is one of `targets`, the loaded
# script's, so the board can follow it with that script.
other_runs <- function(store = targets::tar_config_get("store"), targets = character()) {
  stores <- Filter(function(s) !is.null(active_run(s)), other_stores(store))
  if (!length(stores)) return(NULL)
  follow <- vapply(stores, function(s) {
    progress <- tryCatch(targets::tar_progress(fields = "parent", store = s), error = function(e) NULL)
    parents <- unique(progress$parent)
    length(parents) > 0 && all(parents %in% targets)
  }, logical(1))
  data.frame(store = stores, follow = unname(follow))
}

# The console line that runs `project`: its store and script, from
# _targets.yaml.
project_console_line <- function(project) {
  if (identical(project, "main")) return("targets::tar_make()")
  sprintf("Sys.setenv(TAR_PROJECT = %s); targets::tar_make()", deparse(project))
}

# The notice under the run summary: each run going in another store.
other_run_ui <- function(runs, project, store, follow_input) {
  if (is.null(runs) || !nrow(runs)) return(NULL)
  shiny::tags$div(
    class = "tb-other-run alert alert-warning small p-2 mt-2", role = "status",
    lapply(seq_len(nrow(runs)), function(i) {
      shiny::tags$p(
        class = "mb-1",
        shiny::HTML(sprintf(
          "A run is going in <code>%s</code>, not in this project's store <code>%s</code>.",
          htmltools::htmlEscape(runs$store[i]), htmltools::htmlEscape(store)
        )),
        if (runs$follow[i]) {
          shiny::tags$button(
            type = "button", class = "btn btn-sm btn-warning ms-1 tb-follow-run",
            "Follow this run"
          ) |> send_on_click(follow_input, runs$store[i])
        }
      )
    }),
    code_block("To run this project from the console", "console_project", project_console_line(project))
  )
}

# The hint in the script bar, off main (#580): the line that makes a
# console run go into this project's store.
project_hint_ui <- function(project, hide_input) {
  if (identical(project, "main")) return(NULL)
  shiny::tags$div(
    class = "tb-project-hint small text-body-secondary d-flex align-items-center gap-2 mt-1",
    shiny::tags$span("In the console:"),
    shiny::tags$code(sprintf("Sys.setenv(TAR_PROJECT = %s)", deparse(project))),
    shiny::tags$button(
      type = "button", class = "btn btn-sm btn-link text-body-secondary p-0 tb-copy",
      title = "Copy", `aria-label` = "Copy", `data-copy` = sprintf("Sys.setenv(TAR_PROJECT = %s)", deparse(project)),
      shiny::icon("copy")
    ),
    shiny::tags$button(
      type = "button", class = "btn btn-sm btn-link text-body-secondary p-0 ms-auto tb-project-hint-hide",
      title = "Hide this hint", `aria-label` = "Hide this hint", shiny::icon("xmark")
    ) |> send_on_click(hide_input, TRUE)
  )
}

read_project_hint_hidden <- function(path = board_settings_path()) {
  isTRUE(read_board_settings(path)$project_hint_hidden)
}

write_project_hint_hidden <- function(path = board_settings_path()) {
  settings <- read_board_settings(path)
  settings$project_hint_hidden <- TRUE
  write_user_json(settings, path)
}
