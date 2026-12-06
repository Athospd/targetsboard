# targets::tar_visnetwork(), which the board relies on, needs visNetwork,
# but targets only suggests it: so we import it ourselves.
#' @importFrom visNetwork visNetwork
NULL

#' Recompute tar_visnetwork() in a background process, only when needed
#'
#' `tar_visnetwork()` hashes the whole pipeline to tell outdated targets from
#' up-to-date ones, which is slow. So the process only recomputes it when:
#' - the script, or an R file under `R/`, changed (new targets or functions),
#' - a run ended: the progress file changed since the last recompute, has not
#'   changed for `settle` seconds, and the pipeline process is gone,
#' - the app asked for it, by writing to `refresh_path`.
#' Between recomputes, the app follows a run through the cheap progress file.
#'
#' Each recompute is written to `tar_vis_path` as an RDS file holding
#' `list(x = tar_visnetwork()$x, widget = tar_visnetwork(), progress_mtime = )`:
#' `widget` for the `tar_visnetwork` tab, and the modification time of the
#' progress file it reflects, so the app knows which progress is newer.
#' When `tar_visnetwork()` fails (a broken script), the error message is
#' written next to it, to `poller_error_path(tar_vis_path)`, and removed by
#' the next recompute that works: the app shows it.
#'
#' After the graph, the process writes why its outdated targets are outdated
#' to `poller_reasons_path(tar_vis_path)` (outdated_reasons()): the cues of
#' `tar_sitrep()`, and `tar_network(targets_only = FALSE)` to name what
#' changed. They hash the pipeline again, so they come after the graph, which
#' doesn't wait for them. With them goes `manifest`, each target's format and
#' command (`tar_manifest()`), for its icon (target_kinds()), and its
#' settings (target_settings()). The three run in one process of their own
#' (poller_why()).
#'
#' @param script Path to the targets script.
#' @param interval Seconds between two checks; checks are cheap file stats.
#' @param settle Seconds without progress before a run counts as ended.
#' @param filters More arguments to [targets::tar_visnetwork()], from
#'   visnetwork_filters(): values, or expressions kept for tidyselect.
#' @param ... Passed on to [targets::tar_visnetwork()].
#' @return A list: the `process` ([callr::r_bg()]), `tar_vis_path` and
#'   `refresh_path`.
#' @noRd
tar_visnetwork_bg <- function(script, interval = 0.5, settle = 1, filters = list(), ...) {
  tar_vis_path <- tempfile("tar_visnetwork_", fileext = ".rds")
  refresh_path <- sub("[.]rds$", ".refresh", tar_vis_path)

  # The background process checks, then sleeps, for as long as the app
  # runs. Each check is poller_step(), which the tests run in-process.
  bg_process <- callr::r_bg(
    function(step, args, interval) {
      # nocov start: in the background process, which covr doesn't trace.
      state <- NULL
      while (TRUE) {
        # A step that errors (a _targets.yaml that doesn't parse, #579) is
        # skipped: the next one tries again, and the poller lives on.
        state <- tryCatch(do.call(step, c(list(state = state), args)), error = function(e) state)
        Sys.sleep(interval)
      }
      # nocov end
    },
    args = list(step = poller_step, interval = interval, args = list(
      script = script, tar_vis_path = tar_vis_path, refresh_path = refresh_path,
      settle = settle, filters = filters, sourced_paths = sourced_paths,
      active_run = active_run, why = poller_why, dead_kind = dead_value_kind, vis_args = list(...)
    )),
    supervise = TRUE,
    poll_connection = TRUE,
    stdout = sub("[.]rds$", ".log", tar_vis_path),
    stderr = "2>&1"
  )
  invisible(list(process = bg_process, tar_vis_path = tar_vis_path, refresh_path = refresh_path))
}

#' One check of the poller: recompute the graph if needed
#'
#' The body of tar_visnetwork_bg()'s loop, a function of its own so the
#' tests can run it in-process. It runs in the background process, so it is
#' self-contained (`baseenv()`): what it calls from this package comes in as
#' arguments.
#' @param state What the previous check left, or NULL on the first one.
#' @param sourced_paths,active_run,why,dead_kind sourced_paths(), active_run(),
#'   poller_why() and dead_value_kind().
#' @param vis_args More arguments to [targets::tar_visnetwork()].
#' @return The state for the next check.
#' @noRd
poller_step <- function(state, script, tar_vis_path, refresh_path, settle, filters, sourced_paths,
                        active_run, why, dead_kind = NULL, vis_args = list()) {
  if (is.null(state)) {
    state <- list(
      # What the script sources (sourced_paths()), read again when it
      # changes; their folders are listed every time, so a new file there
      # counts too.
      sourced = list(mtime = NULL, paths = "R"),
      computed_code = NULL,
      computed_progress = NULL, # progress mtime of the last recompute
      seen_progress = NULL,     # and the one last seen, since when
      seen_since = Sys.time()
    )
  }
  store <- targets::tar_config_get("store")
  progress_file <- file.path(store, "meta", "progress")

  mtime <- file.mtime(script)
  if (!identical(mtime, state$sourced$mtime)) state$sourced <- list(mtime = mtime, paths = sourced_paths(script))
  listed <- lapply(state$sourced$paths, function(path) {
    if (dir.exists(path)) list.files(path, pattern = "[.][Rr]$", recursive = TRUE, full.names = TRUE)
    else if (file.exists(path)) path
  })
  files <- c(script, sort(unique(unlist(listed))))
  # The files of file targets (#559), from the metadata, read again only
  # when it changes. During a run they count as last drawn: targets writes
  # them then, and the run's end draws the graph anyway.
  meta_mtime <- file.mtime(file.path(store, "meta", "meta"))
  if (!identical(meta_mtime, state$file_targets$mtime)) {
    # A folder target's mtime doesn't change when a file inside it does:
    # only its own entry counts. Inline: this runs in the poller (baseenv).
    meta <- tryCatch(targets::tar_meta(fields = c("format", "path"), store = store), error = function(e) NULL)
    paths <- if (NROW(meta) && all(c("format", "path") %in% names(meta))) {
      unlist(meta$path[meta$format %in% c("file", "file_fast")], use.names = FALSE)
    }
    state$file_targets <- list(mtime = meta_mtime, paths = sort(unique(paths[!is.na(paths) & nzchar(paths)])))
  }
  data <- state$file_targets$paths
  code <- list(
    files = files,
    mtimes = file.mtime(files),
    data = if (length(data) && is.null(active_run())) file.mtime(data) else state$computed_code$data,
    # The store changed outside a run (#608): set below, once the progress
    # says whether a run is writing it.
    meta = state$computed_code$meta,
    refresh = if (file.exists(refresh_path)) readLines(refresh_path, warn = FALSE)
  )

  progress_mtime <- file.mtime(progress_file)
  # tar_invalidate(), tar_delete(), tar_prune() in the console write the
  # metadata, not the progress (#608). A run writes both, the console's too
  # (#621): then its end draws the graph, not each target's record.
  if (is.null(active_run()) && identical(progress_mtime, state$computed_progress)) code$meta <- meta_mtime
  if (!identical(progress_mtime, state$seen_progress)) {
    state$seen_progress <- progress_mtime
    state$seen_since <- Sys.time()
  }
  # A run ended: the progress changed since the last recompute, and hasn't
  # for `settle` seconds, and the pipeline process targets recorded is gone
  # (a killed run leaves targets marked dispatched for good).
  run_ended <- !is.null(state$computed_progress) &&
    !identical(progress_mtime, state$computed_progress) &&
    difftime(Sys.time(), state$seen_since, units = "secs") >= settle &&
    is.null(active_run())

  if (identical(code, state$computed_code) && !run_ended) return(state)

  error_path <- sub("[.]rds$", ".error", tar_vis_path) # poller_error_path()
  widget <- tryCatch(
    do.call(targets::tar_visnetwork, c(list(script = script), vis_args, filters)),
    error = function(e) {
      message("tar_visnetwork() failed: ", conditionMessage(e))
      writeLines(conditionMessage(e), error_path)
      NULL
    }
  )
  if (!is.null(widget)) unlink(error_path)
  # Write to a temp file and rename it into place, so the app never reads a
  # half-written file. On Windows the rename fails while the app holds the
  # file open: then retry on the next check.
  written <- is.null(widget) || {
    tmp <- paste0(tar_vis_path, ".tmp")
    saveRDS(list(x = widget$x, widget = widget, progress_mtime = progress_mtime), file = tmp)
    file.rename(tmp, tar_vis_path) || { unlink(tmp); FALSE }
  }
  # A broken script is retried once it changes again, not every check.
  if (written) {
    state$computed_code <- code
    state$computed_code$meta <- meta_mtime # what this graph reflects: a run's end draws it once
    state$computed_progress <- progress_mtime
  }
  if (is.null(widget) || !written) return(state)

  reasons_path <- sub("[.]rds$", "_reasons.rds", tar_vis_path) # poller_reasons_path()
  # Why targets are outdated, and the manifest: one process for the three,
  # not one each (poller_why()).
  args <- c(list(script = script), if (!is.null(dead_kind)) list(known = state$dead, dead_kind = dead_kind))
  found <- tryCatch(callr::r(why, args = args), error = function(e) {
    list(errors = c(why = conditionMessage(e)))
  })
  for (error in found$errors) message(error)
  reasons <- found$reasons
  manifest <- found$manifest
  if (!is.null(reasons)) reasons$progress_mtime <- progress_mtime
  state$dead <- found$dead
  if (!is.null(reasons) || !is.null(manifest)) {
    if (is.null(reasons)) reasons <- list(progress_mtime = progress_mtime)
    reasons$manifest <- manifest
    reasons$cloud <- found$cloud
    reasons$controllers <- found$controllers
    reasons$globals <- found$globals
    reasons$functions <- found$functions
    reasons$settings <- found$settings
    reasons$dead <- found$dead
    tmp <- paste0(reasons_path, ".tmp")
    saveRDS(reasons, file = tmp)
    if (!file.rename(tmp, reasons_path)) unlink(tmp)
  }
  state
}
environment(poller_step) <- baseenv()

#' Why targets are outdated, and the manifest, for the poller
#'
#' What outdated_reasons() reads: `tar_sitrep()`, and `tar_network()` to name
#' what changed; and `tar_manifest()`, each target's format, command, cue
#' and settings (target_kinds(), skipped_reasons(), target_settings()). The
#' poller runs it in a process of its own, where the three load the script
#' in turn (`callr_function = NULL`) instead of starting a process each. Each part fails on its own. Base R
#' only, in `baseenv()`: it runs in another process.
#' @param script Path to the targets script.
#' @param known The last call's `dead`, so a value is read once per hash.
#' @param dead_kind dead_value_kind(), or NULL to read no values.
#' @return A list: `reasons` (`sitrep`, `vertices`, `edges`, `parents`) and
#'   `manifest`, each `NULL` if it failed; `cloud`, where the metadata lives
#'   when in a cloud bucket (`repository`, `bucket`, `prefix`), else `NULL`
#'   (#111); `controllers`, crew's controller names, the default first, or
#'   `NULL` (#137); `globals`, each global object's class, size and
#'   printout, by name (#305), and `dead`, dead_value_kind() of it, with
#'   `dead_kind` (#299, item 7); `dead`, each small stored value's
#'   dead_value_kind(), NA when fine (`name`, `parent`, `data`, `kind`), or
#'   `NULL` (#299); `settings`, the pipeline-wide settings (`name`, `value`
#'   as text, `changed` from targets' default, `where` they're set), or `NULL`
#'   (#477); and `errors`, the messages.
#' @noRd
poller_why <- function(script, known = NULL, dead_kind = NULL) {
  # The script runs in the global environment, as in tar_make(), emptied
  # before each read. In an environment of its own, a global holding a
  # closure (torch's nn_module(), an R6 class) hashes anew on each read, and
  # what uses it looks outdated.
  fresh <- function() {
    rm(list = ls(globalenv(), all.names = TRUE), envir = globalenv())
    globalenv()
  }
  targets::tar_option_reset() # options from a script read before don't carry over
  # The pipeline-wide settings (#477): targets' defaults, before the script sets any.
  option_names <- c("memory", "garbage_collection", "trust_timestamps", "format", "storage", "retrieval", "deployment", "controller")
  option_defaults <- lapply(stats::setNames(option_names, option_names), function(name) {
    tryCatch(targets::tar_option_get(name), error = function(e) NULL)
  })
  errors <- character()
  # Functions keep their source, for one the board can't find as written (#551).
  old_source <- options(keep.source = TRUE)
  on.exit(options(old_source), add = TRUE)
  # A project that hasn't run has no metadata: tar_meta() and tar_sitrep()
  # then print targets' "No local metadata" message, so the board doesn't
  # read it, and keeps that one message from tar_sitrep() (#562). Every other
  # message from targets still shows.
  has_meta <- file.exists(file.path(targets::tar_config_get("store"), "meta", "meta"))
  reasons <- tryCatch({
    network <- targets::tar_network(script = script, targets_only = FALSE, callr_function = NULL, envir = fresh())
    meta <- if (has_meta) targets::tar_meta(fields = "parent", targets_only = TRUE)
    sitrep <- withCallingHandlers(
      targets::tar_sitrep(script = script, callr_function = NULL, envir = fresh()),
      message = function(m) {
        if (!has_meta && startsWith(conditionMessage(m), "No local metadata")) invokeRestart("muffleMessage")
      }
    )
    list(
      sitrep = as.data.frame(sitrep),
      vertices = as.data.frame(network$vertices[, c("name", "type", "status")]),
      edges = as.data.frame(network$edges),
      parents = if (has_meta) {
        as.data.frame(meta[!is.na(meta$parent), c("name", "parent")])
      } else {
        data.frame(name = character(), parent = character())
      }
    )
  }, error = function(e) {
    errors <<- c(errors, paste("Why outdated failed:", conditionMessage(e)))
    NULL
  })
  manifest <- tryCatch(
    as.data.frame(targets::tar_manifest(script = script, callr_function = NULL, envir = fresh(), fields = c(
      "name", "format", "command", "cue_mode", "cue_command", "cue_depend",
      "cue_file", "cue_format", "cue_repository", "cue_iteration",
      "pattern", "iteration", "memory", "storage", "retrieval", "deployment",
      "error", "priority", "repository", "resources"
    ))),
    error = function(e) {
      errors <<- c(errors, paste("tar_manifest() failed:", conditionMessage(e)))
      NULL
    }
  )
  # Resources as text, the kinds set and crew's controller: the objects
  # themselves are environments, not for the app.
  if (!is.null(manifest) && "resources" %in% names(manifest)) {
    manifest$resources <- vapply(manifest$resources, function(r) {
      if (!length(r)) return(NA_character_)
      kinds <- names(r)
      controller <- tryCatch(r$crew$controller, error = function(e) NULL)
      if (is.character(controller) && length(controller) == 1) {
        kinds[kinds == "crew"] <- sprintf("crew (controller %s)", controller)
      }
      paste(kinds, collapse = ", ")
    }, character(1))
  }
  # The script's global objects, as tar_manifest() left them in the global
  # environment, printed for their Value pane (#305): the board never runs
  # the script itself. printed_text()'s way, inline: this runs in baseenv().
  show <- function(value) {
    old <- options(max.print = 200, width = 80)
    grDevices::pdf(NULL)
    device <- grDevices::dev.cur()
    on.exit({
      options(old)
      if (device %in% grDevices::dev.list()) grDevices::dev.off(device)
    })
    lines <- utils::capture.output(print(value))
    if (length(lines) > 40) lines <- c(lines[1:40], sprintf("... %d more lines", length(lines) - 40))
    out <- list(class = class(value)[1], bytes = as.numeric(utils::object.size(value)), printed = paste(lines, collapse = "\n"))
    # A global that is a connection (#299, item 7): it opens on every read.
    if (is.function(dead_kind)) out$dead <- tryCatch(dead_kind(value), error = function(e) NA_character_)
    out
  }
  objects <- reasons$vertices$name[reasons$vertices$type %in% c("object", "function")]
  globals <- list()
  # Each function's code as R kept it: its source, file and line, or else its
  # deparse and its package (#551).
  functions <- list()
  for (name in objects[vapply(objects, exists, logical(1), envir = globalenv(), inherits = FALSE)]) {
    value <- get(name, envir = globalenv(), inherits = FALSE)
    if (is.function(value)) {
      functions[[name]] <- tryCatch({
        ref <- attr(value, "srcref")
        if (!is.null(ref)) {
          list(code = paste(as.character(ref), collapse = "\n"), file = utils::getSrcFilename(value, full.names = TRUE),
               line = as.integer(utils::getSrcLocation(value, "line")))
        } else {
          package <- if (is.environment(environment(value))) environmentName(environment(value)) else "base"
          list(code = paste(deparse(value), collapse = "\n"), package = package)
        }
      }, error = function(e) NULL)
      next
    }
    globals[[name]] <- tryCatch(show(value), error = function(e) list(error = conditionMessage(e)))
  }
  # The script's options, set when tar_manifest() ran it above.
  cloud <- tryCatch({
    repository <- targets::tar_option_get("repository_meta")
    if (is.character(repository) && length(repository) == 1 && repository %in% c("aws", "gcp")) {
      where <- targets::tar_option_get("resources")[[repository]]
      list(repository = repository, bucket = where$bucket, prefix = where$prefix)
    }
  }, error = function(e) NULL)
  # crew's controllers, by name, the default first: tar_manifest() loaded the
  # script here, so its tar_option_set() holds (#137). NULL without crew.
  # Named by their settings, c("local, 2 workers" = "035e1aef"), for an
  # unnamed one's row (#390). Defined here: callr::r() runs this function
  # without its environment.
  controller_setup <- function(controller) {
    launcher <- controller$launcher
    kind <- gsub("_", " ", sub("^crew_class_launcher_", "", class(launcher)[1]))
    workers <- launcher$workers
    setup <- if (is.numeric(workers) && length(workers) == 1) {
      paste0(kind, ", ", workers, if (workers == 1) " worker" else " workers")
    } else {
      kind
    }
    stats::setNames(launcher$name, setup)
  }
  controller <- tryCatch(targets::tar_option_get("controller"), error = function(e) NULL)
  controllers <- if (inherits(controller, "crew_class_controller_group")) {
    unlist(lapply(unname(controller$controllers), controller_setup))
  } else if (inherits(controller, "crew_class_controller")) {
    controller_setup(controller)
  }
  # Values dead once stored (#299, item 5): connections and arrow objects.
  # Only small ones are read, a value of 64 KB at most in a local rds or qs
  # file (a duckdb connection takes 3 KB), and each once: `known` has the
  # last check's, by data hash. Nothing connects: dead_kind() reads classes.
  dead <- if (is.function(dead_kind) && has_meta) tryCatch({
    meta <- targets::tar_meta(fields = c("type", "parent", "format", "repository", "bytes", "data"), targets_only = TRUE)
    small <- meta[meta$type %in% c("stem", "branch") & meta$format %in% c("rds", "qs", "qs2") &
                    meta$repository %in% "local" & !is.na(meta$data) & !is.na(meta$bytes) & meta$bytes <= 65536, ]
    if (!nrow(small)) NULL else {
      key <- paste(small$name, small$data)
      kind <- if (!is.null(known)) known$kind[match(key, paste(known$name, known$data))] else rep(NA_character_, nrow(small))
      checked <- if (!is.null(known)) key %in% paste(known$name, known$data) else rep(FALSE, nrow(small))
      for (i in which(!checked)) {
        kind[i] <- tryCatch(dead_kind(targets::tar_read_raw(small$name[i])), error = function(e) NA_character_)
      }
      data.frame(name = small$name, parent = small$parent, data = small$data, kind = kind)
    }
  }, error = function(e) {
    errors <<- c(errors, paste("Reading stored values failed:", conditionMessage(e)))
    NULL
  })
  # The pipeline-wide settings (#477), as text: the script's options, read
  # now that tar_manifest() ran it, and tar_make()'s seconds_* from
  # _targets.yaml; each against targets' default.
  as_text <- function(value) {
    if (is.null(value)) return("not set")
    if (inherits(value, c("crew_class_controller", "crew_class_controller_group"))) {
      return(if (length(controllers)) paste(names(controllers), collapse = "; ") else "crew")
    }
    paste(format(value), collapse = ", ")
  }
  settings <- tryCatch({
    options <- lapply(option_names, function(name) {
      value <- targets::tar_option_get(name)
      data.frame(name = name, value = as_text(value), changed = !identical(value, option_defaults[[name]]),
                 where = "tar_option_set()")
    })
    config_names <- c("seconds_meta_append", "seconds_meta_upload", "seconds_reporter")
    none <- tempfile(fileext = ".yaml") # no file: targets' defaults
    config <- lapply(config_names, function(name) {
      value <- targets::tar_config_get(name)
      data.frame(name = name, value = as_text(value), changed = !identical(value, targets::tar_config_get(name, config = none)),
                 where = "_targets.yaml")
    })
    do.call(rbind, c(options, config))
  }, error = function(e) {
    errors <<- c(errors, paste("Reading the pipeline's settings failed:", conditionMessage(e)))
    NULL
  })
  list(reasons = reasons, manifest = manifest, cloud = cloud, controllers = controllers, globals = globals,
       functions = functions, dead = dead, settings = settings, errors = errors)
}
environment(poller_why) <- baseenv()

# Where the poller writes why its last recompute failed: see tar_visnetwork_bg().
poller_error_path <- function(tar_vis_path) sub("[.]rds$", ".error", tar_vis_path)

# Where the poller writes why outdated targets are: see tar_visnetwork_bg().
poller_reasons_path <- function(tar_vis_path) sub("[.]rds$", "_reasons.rds", tar_vis_path)

#' Why the script doesn't load, for the board's notification
#'
#' @param message The error message the poller wrote, or `NULL` when it loads.
#' @return A notification's text, or `NULL`.
#' @noRd
script_error_text <- function(script, message) {
  if (is.null(message) || !length(message)) return(NULL)
  message <- cli::ansi_strip(paste(message, collapse = " "))
  # duckdb's and SQLite's lock (#299, item 7): a connection made when the
  # script is read, on a file the run holds.
  if (grepl("being used by another process|Could not set lock on file|database is locked", message)) {
    return(paste0(
      script, " opens a database file the running pipeline holds, so it doesn't load while the run goes on. ",
      "Open the connection inside the targets that use it (a function such as db_connect()), not at the top of the script."
    ))
  }
  if (nchar(message) > 300) message <- paste0(substr(message, 1, 297), "...")
  paste0(
    script, " doesn't load, so the board still shows its last working graph. ",
    "The error: ", message
  )
}

#' The files and folders a targets script sources
#'
#' The literal paths of its `tar_source()` and `source()` calls, anywhere in
#' it, and `R/`, `tar_source()`'s default: the poller redraws when a `.R`
#' file in them changes. Also a folder sourced in a loop over a listing of
#' it (#423), as `lapply(fs::dir_ls("pipelines/"), tar_source)` or
#' `for (f in list.files("x", full.names = TRUE)) source(f)`: the folder,
#' whatever the listing's pattern. A path built from literals is followed
#' (#551): `file.path()`, `paste0()`, `paste()`, `dirname()` and
#' `here::here()` of literals, `tar_path_script()`, and a variable the script
#' sets to one at its top level. One built from anything else
#' (`file.path(Sys.getenv("HOME"), "f.R")`) isn't read. Base R only, in
#' `baseenv()`: it runs in the poller, another process, where this package's
#' internals aren't loaded.
#' @param script Path to the targets script.
#' @param unfollowed Give instead the sourcing calls whose path it can't
#'   follow, deparsed.
#' @return A character vector of paths, `"R"` first.
#' @noRd
sourced_paths <- function(script, unfollowed = FALSE) {
  exprs <- tryCatch(parse(script, keep.source = FALSE), error = function(e) expression(), warning = function(w) expression())
  found <- character()
  missed <- character()
  vars <- list()
  # The strings an argument stands for: "a", c("a", "b"), file.path() and
  # the like of those, a variable set to one, or nothing.
  literal <- function(arg) {
    if (is.character(arg)) return(arg)
    if (is.name(arg)) return(if (is.null(vars[[as.character(arg)]])) character() else vars[[as.character(arg)]])
    if (!is.call(arg)) return(character())
    head <- arg[[1]]
    name <- if (is.name(head)) {
      as.character(head)
    } else if (is.call(head) && length(head) == 3 && is.name(head[[3]])) {
      as.character(head[[3]])
    } else {
      ""
    }
    parts <- as.list(arg)[-1]
    if (name == "tar_path_script" && !length(parts)) return(script)
    if (!name %in% c("c", "file.path", "paste0", "paste", "dirname", "here") || !length(parts)) return(character())
    values <- lapply(parts, literal)
    if (!all(lengths(values))) return(character())
    do.call(if (name == "here") file.path else get(name, baseenv()), values)
  }
  # Variables set to a path at the top level, in order, as
  # `judicial <- file.path(dirname(tar_path_script()), "judicial")`.
  for (x in exprs) {
    if (is.call(x) && length(x) == 3 && (identical(x[[1]], as.name("<-")) || identical(x[[1]], as.name("="))) &&
        is.name(x[[2]]) && nzchar(as.character(x[[2]]))) {
      value <- literal(x[[3]])
      if (length(value)) vars[[as.character(x[[2]])]] <- value
    }
  }
  sourcers <- c("tar_source", "source", "sys.source")
  # Whether some code names a sourcing function: `tar_source`, as a
  # function passed on, or `source(f)` in a function or a formula.
  names_sourcer <- function(x) {
    if (is.name(x)) return(as.character(x) %in% sourcers)
    if (!is.call(x)) return(FALSE)
    if (length(x) == 3 && is.name(x[[1]]) && as.character(x[[1]]) %in% c("::", ":::")) {
      return(is.name(x[[3]]) && as.character(x[[3]]) %in% sourcers)
    }
    any(vapply(as.list(x), names_sourcer, logical(1)))
  }
  # The literal folder a listing reads: list.files("x"), dir("x"),
  # fs::dir_ls("x"), or Sys.glob("x/*.R")'s folder. "" for anything else.
  listed_folder <- function(x) {
    if (!is.call(x)) return("")
    head <- x[[1]]
    name <- if (is.name(head)) {
      as.character(head)
    } else if (is.call(head) && length(head) == 3 && is.name(head[[3]])) {
      as.character(head[[3]])
    } else {
      ""
    }
    if (!name %in% c("list.files", "dir", "dir_ls", "Sys.glob")) return("")
    args <- given(as.list(x)[-1])
    named <- if (is.null(names(args))) rep("", length(args)) else names(args)
    key <- if (name == "Sys.glob") "paths" else "path"
    arg <- if (key %in% named) args[[key]] else if (length(args) && !nzchar(named[[1]])) args[[1]]
    if (!is.character(arg) || length(arg) != 1 || !nzchar(arg)) return("")
    if (name == "Sys.glob") arg <- if (grepl("[*?[]", basename(arg))) dirname(arg) else ""
    if (arg %in% c("", ".")) return("") # the whole project: not a sourced folder
    sub("/+$", "", arg)
  }
  # Its arguments without the empty ones, as drop_empty() (#283): this
  # runs in the background process, which can't call it.
  given <- function(args) {
    args[vapply(seq_along(args), function(i) !identical(args[[i]], quote(expr = )), logical(1))]
  }
  visit <- function(x, name) {
    # A loop that sources each file of a listed folder (#423).
    if (name %in% c("lapply", "sapply", "vapply", "Map", "mapply", "walk", "map", "for")) {
      args <- given(as.list(x)[-1])
      folders <- vapply(args, listed_folder, character(1))
      others <- args[!nzchar(folders)]
      if (any(nzchar(folders)) && any(vapply(others, names_sourcer, logical(1)))) {
        found <<- c(found, folders[nzchar(folders)])
      }
    }
    # tar_tangle(path): a pipeline written as a document (#136).
    if (name == "tar_tangle") {
      args <- given(as.list(x)[-1])
      named <- if (is.null(names(args))) rep("", length(args)) else names(args)
      arg <- if ("path" %in% named) args[["path"]] else if (length(args) && !nzchar(named[[1]])) args[[1]]
      if (!is.null(arg)) found <<- c(found, literal(arg))
    }
    if (name %in% c("tar_source", "source", "sys.source")) {
      args <- given(as.list(x)[-1])
      named <- if (is.null(names(args))) rep("", length(args)) else names(args)
      arg <- if ("files" %in% named) {
        args[["files"]]
      } else if ("file" %in% named) {
        args[["file"]]
      } else if (length(args) && !nzchar(named[[1]])) {
        args[[1]]
      }
      paths <- if (is.null(arg) && name == "tar_source") "R" else if (!is.null(arg)) literal(arg)
      paths <- sub("^[.]/+", "", paths) # dirname("_targets.R") is "."
      if (!is.null(arg) && !length(paths)) missed <<- c(missed, paste(deparse(x), collapse = " "))
      found <<- c(found, paths)
    }
  }
  walk_calls(exprs, visit)
  if (unfollowed) return(unique(missed))
  unique(c("R", found))
}
# Base R, and walk_calls(): it runs in the poller.
environment(sourced_paths) <- list2env(list(walk_calls = walk_calls), parent = baseenv())
