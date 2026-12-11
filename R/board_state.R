# The pipeline and the board as another R process sees them (#286): what a
# coding assistant, or a script, reads instead of the board's page. Read
# only: nothing here runs, invalidates or unlocks anything.

#' The pipeline's state, as the board shows it
#'
#' What the board would show, read from any R process: each target's
#' status, its problems, why outdated targets are outdated, whether a run is
#' going, and the board that's open on this store, if any. For a person or a
#' coding assistant working in the console next to the board. It reads the
#' script and the store, and runs nothing.
#'
#' @inheritParams tar_board
#' @return A `tar_board_state` list, printed as a summary:
#'   * `project`, `script`, `store`;
#'   * `board`: the board open on this store, `list(url, pid, script,
#'     project)`, or `NULL`. Before the store exists (no run yet), `NULL`
#'     can't tell: a board records itself in the store, once there is one;
#'   * `run`: the run going, `list(pid, r_session)`, or `NULL`. With
#'     `r_session = TRUE` it's an R session (an IDE's console, a debug run),
#'     which holds the store's lock until it ends or [mark_run_ended()];
#'   * `targets`: a data frame of `name`, `type` and `status` (targets'
#'     statuses, as in [targets::tar_network()]);
#'   * `problems`: a data frame of `name`, `error` and `warnings`, without
#'     colour codes, a branch by its own name. Only the script's targets,
#'     as the board's Problems pane lists them;
#'   * `stan`: Stan's checks of each built stantargets fit, read from its
#'     stored diagnostics and summary, never by running Stan: a data frame
#'     of `fit`, `check` (`divergences`, `treedepth`, `ebfmi`, `rhat`,
#'     `ess`), `ok`, and the `problem` and what to try (`advice`), `NA`
#'     when it passed. A check the targets don't allow isn't listed, so a
#'     fit is never called healthy by default;
#'   * `outdated`: for each outdated target, its reasons, as sentences;
#'   * `settings`: the pipeline-wide settings, a data frame of `name`,
#'     `value` (as text), `changed` (from targets' default) and `where` they
#'     are set (`tar_option_set()` or `_targets.yaml`), or `NULL`;
#'   * `hints`: the targets manual's performance advice that fits these
#'     targets' last builds, a data frame of `name`, `rule`, `why` (in
#'     numbers), `code` to apply it, the manual's `url`, and whether the
#'     board's "Don't show this hint" or "Don't show this kind" `hidden` it;
#'   * `timeline`: the last run, a bar per target it built: a data frame of
#'     `name`, `label`, `start` and `end` (seconds from the run's start),
#'     `lane` and `status`, with attributes `wall` (the run's seconds) and
#'     `outside` (the seconds no target ran), or `NULL` before a run;
#'   * `errors`: what couldn't be read, if anything.
#' @examples
#' if (interactive()) {
#' state <- tar_board_state()
#' state                       # a summary
#' state$problems              # what failed or warned
#' state$outdated[["model"]]   # why `model` would rerun
#' }
#' @export
tar_board_state <- function(script = targets::tar_config_get("script", project = project),
                            project = Sys.getenv("TAR_PROJECT", "main"), store = NULL) {
  if (!nzchar(project)) project <- "main"
  check_project(project)
  with_config(board_config(store, project), with_project(project, {
    store <- targets::tar_config_get("store")
    found <- read_pipeline(script)
    targets <- found$reasons$vertices
    targets <- targets[targets$type %in% c("stem", "pattern"), c("name", "type", "status"), drop = FALSE]
    rownames(targets) <- NULL
    reasons <- found$reasons
    if (!is.null(reasons)) reasons$manifest <- found$manifest
    handle <- active_run()
    structure(list(
      project = project,
      script = script,
      store = store,
      board = open_board(store),
      run = if (!is.null(handle)) list(pid = run_pid(handle), r_session = interactive_r(handle)),
      targets = targets,
      problems = store_problems(if (!is.null(found$reasons)) targets$name),
      stan = stan_fits_health(target_commands(found$manifest), read_meta("data", store = store), stan_read(store)),
      outdated = if (!is.null(reasons)) outdated_reasons(reasons) else list(),
      settings = found$settings,
      hints = mark_hidden(
        performance_hints(read_meta(targets_only = TRUE), found$manifest, crew = length(found$controllers) > 0),
        read_hidden_hints(board_settings_path(store))
      ),
      timeline = last_run_timeline(crew = length(found$controllers) > 0),
      errors = found$errors
    ), class = "tar_board_state")
  }))
}

#' R code for a target, as the board gives it to copy
#'
#' The code of the Value pane's Debug section and the Problems pane: to read
#' its value, to reproduce it in your session (its inputs from the store,
#' its seed, its command), or to run it under the debugger. Paste it into
#' the console the board runs from.
#'
#' @inheritParams tar_board
#' @param name A target, or a branch by its name.
#' @param what `"read"`, `"reproduce"` or `"debug_run"`.
#' @return The code, a string. A branch reproduces only from its workspace
#'   ([targets::tar_workspace()]): without one, an error says so.
#' @examples
#' if (interactive()) {
#' cat(tar_board_code("model", "reproduce"))
#' }
#' @export
tar_board_code <- function(name, what = c("reproduce", "debug_run", "read"),
                           script = targets::tar_config_get("script", project = project),
                           project = Sys.getenv("TAR_PROJECT", "main"), store = NULL) {
  what <- match.arg(what)
  if (!rlang::is_string(name) || !nzchar(name)) cli::cli_abort("{.arg name} must be one target's name.")
  if (!nzchar(project)) project <- "main"
  check_project(project)
  with_config(board_config(store, project), with_project(project, {
    store <- targets::tar_config_get("store")
    meta <- read_meta(c("parent", "seed"))
    row <- if (!is.null(meta)) meta[meta$name == name, , drop = FALSE]
    parent <- if (!is.null(row) && nrow(row)) na_null(row$parent[1])
    # No metadata row (an invalidated branch): progress keeps its pattern (#575).
    if (is.null(parent)) {
      progress <- tryCatch(targets::tar_progress(fields = "parent", store = store), error = function(e) NULL)
      parent <- if (!is.null(progress)) na_null(progress$parent[progress$name == name][1])
      if (identical(parent, name)) parent <- NULL # a target is its own parent there
    }
    if (what == "read") return(read_code(name, store))
    if (what == "debug_run") {
      return(debug_run_code(name, script, run = parent %||% name, store = store, dir = board_dir()))
    }
    found <- read_pipeline(script)
    target <- parent %||% name
    command <- found$manifest$command[found$manifest$name == target]
    if (!length(command)) cli::cli_abort("The script has no target {.val {target}}.")
    workspaces <- workspaces_now(store)
    workspace <- name %in% workspaces$current
    # A branch without a workspace: its slices of what it maps (#332).
    slices <- if (!is.null(parent) && !workspace) {
      branch_slices(
        pattern_grid(parent, found$manifest$pattern[match(parent, found$manifest$name)], script = script),
        name,
        read_meta(c("type", "children", "bytes", "iteration")),
        store
      )
    }
    if (!is.null(parent) && !workspace && is.null(slices)) {
      cli::cli_abort(c(
        "Branch {.val {name}} reproduces only from its workspace, and it has none.",
        i = "Its slices aren't known: its pattern didn't finish, the pipeline changed since it ran, or a slice is gone.",
        i = "{.code tar_option_set(workspaces = \"{name}\")} keeps one on its next run."
      ))
    }
    edges <- found$reasons$edges
    targets <- found$manifest$name
    inputs <- intersect(edges$from[edges$to == target], targets)
    reproduce_code(name, command[[1]], workspace, inputs, if (!is.null(row) && nrow(row)) na_null(row$seed[1]),
                   script = script, store = store, dir = board_dir(), slices = slices,
                   stale = name %in% workspaces$stale)
  }))
}

#' @export
print.tar_board_state <- function(x, ...) {
  cli::cli_text("Project {.val {x$project}}, script {.path {x$script}}, store {.path {x$store}}")
  cli::cli_ul()
  if (is.null(x$board) && !dir.exists(x$store)) {
    cli::cli_li("Board: can't tell yet. A board records itself in the store, which the first run makes.")
  } else if (is.null(x$board)) cli::cli_li("Board: none open on this store.")
  else cli::cli_li("Board: {.url {x$board$url}} (process {x$board$pid})")
  if (is.null(x$run)) cli::cli_li("Run: none going.")
  else if (isTRUE(x$run$r_session)) cli::cli_li("Run: an R session (process {x$run$pid}) holds the store's lock.")
  else cli::cli_li("Run: going (process {x$run$pid}).")
  counts <- table(x$targets$status)
  cli::cli_li("Targets: {nrow(x$targets)}{if (length(counts)) paste0(' (', paste(names(counts), counts, collapse = ', '), ')') else ''}")
  cli::cli_end()
  if (nrow(x$problems)) {
    cli::cli_text("Problems:")
    for (i in seq_len(nrow(x$problems))) {
      p <- x$problems[i, ]
      cli::cli_li("{.code {p$name}}: {if (!is.na(p$error)) p$error else paste('warning:', p$warnings)}")
    }
  }
  failed <- if (NROW(x$stan)) x$stan[!x$stan$ok, , drop = FALSE]
  if (NROW(failed)) {
    cli::cli_text("Stan's checks failed:")
    for (i in seq_len(nrow(failed))) cli::cli_li("{.code {failed$fit[[i]]}}: {failed$problem[[i]]}")
  }
  if (length(x$outdated)) {
    cli::cli_text("Outdated:")
    for (name in names(x$outdated)) cli::cli_li("{.code {name}}: {paste(x$outdated[[name]], collapse = ' ')}")
  }
  changed <- x$settings[x$settings$changed %in% TRUE, , drop = FALSE]
  if (NROW(changed)) cli::cli_text("Settings not targets' default: {paste0(changed$name, ' = ', changed$value, collapse = ', ')}.")
  for (i in seq_len(NROW(x$hints))) {
    if (i == 1) cli::cli_text("Hints:")
    cli::cli_li("{.code {x$hints$name[[i]]}}{if (isTRUE(x$hints$hidden[[i]])) ' (hidden)'}: {x$hints$why[[i]]} {.code {x$hints$code[[i]]}}")
  }
  for (error in x$errors) cli::cli_alert_warning(error)
  invisible(x)
}

# The script read as the poller reads it: in a process of its own, since it
# empties the global environment.
read_pipeline <- function(script) {
  tryCatch(callr::r(poller_why, args = list(script = script)), error = function(e) {
    list(errors = paste("Reading the script failed:", conditionMessage(e)))
  })
}

# The store's problems, a branch by its own name, for the script's targets
# only: as the Problems pane reads them (meta_problems(), #400). `targets`
# NULL (the script didn't read) keeps all.
store_problems <- function(targets = NULL, store = config_get("store")) {
  meta <- read_meta(c("type", "parent", "error", "warnings"), store = store)
  meta <- meta_problems(meta, targets)
  meta <- meta[!is.na(meta$error) | !is.na(meta$warnings), c("name", "error", "warnings"), drop = FALSE]
  rownames(meta) <- NULL
  meta
}

board_dir <- function() normalizePath(getwd(), winslash = "/")

# The board open on a store: tar_board() records it there while it runs, and
# its process, checked by its start time, says it still does.
board_session_path <- function(store = targets::tar_config_get("store")) {
  file.path(store, "user", "targetsboard_session.json")
}

write_board_session <- function(pid, url, script, project, store) {
  handle <- tryCatch(ps::ps_handle(as.integer(pid)), error = function(e) NULL)
  if (is.null(handle)) return(invisible(FALSE))
  write_user_json(list(
    url = url, pid = ps::ps_pid(handle), created = format(ps::ps_create_time(handle), "%Y-%m-%d %H:%M:%OS3", tz = "UTC"),
    script = script, project = project
  ), board_session_path(store))
}

# A board opened before the store existed can't record itself then
# (write_user_json() writes only in a store): its own process does it once
# the first run makes the store, and again if the store is destroyed and
# made anew. While another live board is recorded, it's left alone (#362).
record_board_later <- function(url, script, project, every = 2) {
  running <- TRUE
  shiny::onStop(function() running <<- FALSE)
  check <- function() {
    if (!running) return(invisible())
    # A later() callback runs outside any session: an error here would stop
    # the app, so a _targets.yaml that doesn't parse skips this check (#579).
    store <- tryCatch(config_get("store"), error = function(e) NULL)
    if (!is.null(store) && dir.exists(store) && is.null(open_board(store))) {
      write_board_session(Sys.getpid(), url, script, project, store)
    }
    later::later(check, every)
  }
  check()
}

open_board <- function(store = targets::tar_config_get("store")) {
  path <- board_session_path(store)
  if (!file.exists(path)) return(NULL)
  session <- tryCatch(jsonlite::read_json(path), error = function(e) NULL)
  if (!is.list(session) || is.null(session$pid)) return(NULL)
  handle <- tryCatch(ps::ps_handle(as.integer(session$pid)), error = function(e) NULL)
  alive <- !is.null(handle) && isTRUE(tryCatch(ps::ps_is_running(handle), error = function(e) FALSE))
  if (!alive) return(NULL)
  # A pid reused by another process since that board ended.
  recorded <- as.POSIXct(session$created %||% NA_character_, tz = "UTC")
  started <- tryCatch(ps::ps_create_time(handle), error = function(e) NA)
  if (is.na(recorded) || is.na(started) || abs(as.numeric(difftime(started, recorded, units = "secs"))) > 2) return(NULL)
  session[c("url", "pid", "script", "project")]
}
