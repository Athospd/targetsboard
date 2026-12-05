#' What changes on the board's graph, for one browser session
#'
#' A module with only a server: reactives polled from the poller's files
#' and the store. The graph as the poller last recomputed it
#' (`poller_board`), why the script doesn't load (`script_error`), the run's
#' live `progress`, whether a run is going (`running`), `tar_meta()`
#' (`tar_meta`), the targets that warned (`warned_targets`), each built
#' target's time and size (`costs`, target_costs()) and why the
#' outdated ones are outdated (`outdated`, outdated_reasons()) and the
#' targets that are files or reports (`kinds`, target_kinds()), and the
#' pipeline-wide settings (`pipeline_settings`, #477).
#'
#' @param id The module's id.
#' @param backend `board_backend()`: shared by every session, not reactive.
#' @return A list of those reactives.
#' @noRd
graph_data_server <- function(id, backend) {
  stopifnot(!shiny::is.reactive(backend))
  shiny::moduleServer(id, function(input, output, session) {
    # The graph, as last recomputed by the poller: re-read only when the
    # poller rewrites its file. The server draws it once Load accepts it.
    poller_board <- shiny::reactivePoll(
      500, session,
      checkFunc = function() {
        path <- backend$rds_path()
        if (is.null(path)) NA else file.mtime(path)
      },
      valueFunc = function() {
        path <- backend$rds_path()
        if (is.null(path) || !file.exists(path)) return(NULL)
        read_rds_retry(path)
      }
    )

    # A script that stops loading (a typo while editing it): say so, for as
    # long as it lasts, rather than silently keep the last graph.
    script_error <- shiny::reactivePoll(
      500, session,
      checkFunc = function() {
        path <- backend$rds_path()
        if (is.null(path)) NA else file.mtime(poller_error_path(path))
      },
      valueFunc = function() {
        path <- backend$rds_path()
        error_path <- if (!is.null(path)) poller_error_path(path)
        if (is.null(error_path) || !file.exists(error_path)) return(NULL)
        tryCatch(readLines(error_path, warn = FALSE), error = function(e) NULL)
      }
    )

    # Live statuses, from the progress file targets writes during a run:
    # cheap to check, so every half second.
    progress <- shiny::reactivePoll(
      500, session,
      checkFunc = progress_mtime,
      valueFunc = function() {
        list(
          mtime = progress_mtime(),
          # type and parent: the run summary counts as tar_progress_summary().
          data = tryCatch(targets::tar_progress(fields = c("type", "parent", "progress")), error = function(e) NULL)
        )
      }
    )

    # Whether a run is going, whoever started it: checked twice a second.
    running <- shiny::reactivePoll(500, session, checkFunc = backend$busy, valueFunc = backend$busy)

    # Re-read tar_meta() only when targets writes new metadata; checking the
    # file's modification time every second is cheap.
    tar_meta_data <- shiny::reactivePoll(
      1000, session,
      checkFunc = function() file.mtime(store_file("meta")),
      valueFunc = function() {
        read_meta(targets_only = TRUE)
      }
    )

    # Targets whose last build raised warnings, for the warning marks.
    warned_targets <- shiny::reactive(warned_targets_of(tar_meta_data()))
    # Each built target's time and size, for its badge (target_costs()).
    costs <- shiny::reactive(target_costs(tar_meta_data()))

    # What the poller writes after the graph: why the outdated targets are,
    # and each target's definition, for its icon.
    after_graph <- shiny::reactivePoll(
      1000, session,
      checkFunc = function() {
        path <- backend$rds_path()
        if (is.null(path)) NA else file.mtime(poller_reasons_path(path))
      },
      valueFunc = function() {
        path <- backend$rds_path()
        reasons_path <- if (!is.null(path)) poller_reasons_path(path)
        if (is.null(reasons_path) || !file.exists(reasons_path)) return(NULL)
        read_rds_retry(reasons_path)
      }
    )
    # tarchetypes' rerun rules, from the script's text (cue_rules()): read
    # again when the poller redraws, as it does when the script changes.
    rules <- shiny::reactive({
      after_graph()
      cue_rules(backend$loaded_script())
    })
    # What changed, remembered for the targets a partial run leaves outdated
    # (#457): plain memory, not reactive, kept per script.
    named <- list(script = NULL, changed = list())
    outdated <- shiny::reactive({
      script <- backend$loaded_script()
      remembered <- if (identical(named$script, script)) named$changed else list()
      reasons <- outdated_reasons(after_graph(), rules(), remembered)
      named <<- list(script = script, changed = attr(reasons, "changed") %||% list())
      attr(reasons, "changed") <- NULL
      reasons
    })
    skipped <- shiny::reactive(skipped_reasons(after_graph(), rules()))
    # The targets that read a database with no change check (#299, item 6).
    db_unchecked_targets <- shiny::reactive(db_unchecked(
      after_graph()$manifest, after_graph()$edges, rules(), function_definitions(backend$loaded_script())
    ))
    # What each target writes to a database (#299, item 9).
    db_writes_targets <- shiny::reactive(target_db_writes(
      after_graph()$manifest, function_definitions(backend$loaded_script())
    ))
    kinds <- shiny::reactive(target_kinds(after_graph()$manifest))
    stan_calls <- shiny::reactive(stan_families(after_graph()$manifest)) # their boxes (#443)
    commands <- shiny::reactive(target_commands(after_graph()$manifest))
    # The script's targets, NULL until the manifest is read.
    script_targets <- shiny::reactive(after_graph()$manifest$name)
    settings <- shiny::reactive(target_settings(after_graph()$manifest))
    cloud <- shiny::reactive(after_graph()$cloud) # metadata in a bucket (#111)
    # crew (#137): its controllers, as the script sets them, and the last
    # run's totals, which targets writes to the store when the run ends.
    manifest <- shiny::reactive(after_graph()$manifest)
    # A pattern's branches by their input (#479): worked out when a pattern
    # is shown, once per change to its input or its branches.
    labels_cache <- new.env(parent = emptyenv())
    branch_labels <- shiny::reactive(branch_labeller(manifest(), tar_meta_data(), labels_cache))
    controllers <- shiny::reactive(after_graph()$controllers)
    # The manual's performance advice, applied to these targets (#475).
    hints <- shiny::reactive(performance_hints(tar_meta_data(), manifest(), crew = length(controllers()) > 0))
    globals <- shiny::reactive(after_graph()$globals) # their values, for their pane (#305)
    function_code <- shiny::reactive(after_graph()$functions) # as R kept them (#551)
    pipeline_settings <- shiny::reactive(after_graph()$settings) # the pipeline-wide ones (#477)
    # The whole network, functions and globals included, for the search (#381).
    network <- shiny::reactive(after_graph()[c("vertices", "edges")])
    # Values dead once stored, and globals that are connections (#299, items 5 and 7).
    dead <- shiny::reactive(rbind(dead_targets(after_graph()$dead), dead_globals(after_graph()$globals)))
    crew <- shiny::reactivePoll(
      1000, session,
      checkFunc = function() file.mtime(store_file("crew")),
      valueFunc = function() tryCatch(as.data.frame(targets::tar_crew()), error = function(e) NULL)
    )

    list(
      poller_board = poller_board,
      script_error = script_error,
      script_read = shiny::reactive(!is.null(after_graph())), # its first result is in (#436)
      progress = progress,
      running = running,
      tar_meta = tar_meta_data,
      warned_targets = warned_targets,
      costs = costs,
      outdated = outdated,
      skipped = skipped,
      db_unchecked = db_unchecked_targets,
      db_writes = db_writes_targets,
      kinds = kinds,
      stan_calls = stan_calls,
      commands = commands,
      script_targets = script_targets,
      settings = settings,
      cloud = cloud,
      rules = rules,
      manifest = manifest,
      branch_labels = branch_labels,
      controllers = controllers,
      hints = hints,
      globals = globals,
      function_code = function_code,
      pipeline_settings = pipeline_settings,
      network = network,
      dead = dead,
      crew = crew
    )
  })
}

# A file in the targets store's meta folder, e.g. "progress" or "meta".
store_file <- function(name) {
  file.path(targets::tar_config_get("store"), "meta", name)
}

progress_mtime <- function() file.mtime(store_file("progress"))

#' Targets whose last build raised warnings
#'
#' targets records a branch's warnings on the branch alone: its pattern
#' carries the mark.
#' @param meta `tar_meta(targets_only = TRUE)`.
#' @noRd
warned_targets_of <- function(meta) {
  meta <- meta_problems(meta)
  sort(unique(meta$target[!is.na(meta$warnings)]))
}
