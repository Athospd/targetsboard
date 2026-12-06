#' A board: one pipeline's controls, graph and tabs
#'
#' board_sidebar_ui() holds its run controls and the run's summary, for the
#' page's sidebar;
#' board_ui() its script bar, as a browser's address bar, above its card of
#' tabs: Board, the graph with the value preview beside it;
#' Problems, what errored or warned, with a count in its title; Log, the
#' output of the board's latest run, under the last run's targets over time
#' (#478); Script, the script as it is on disk and
#' where things are; Workers, crew's controllers, when the pipeline uses
#' crew; tar_visnetwork(), the graph as that
#' function draws it; and tar_meta(). With `options(targetsboard.dev =
#' TRUE)`, an Internals tab shows the board's own inputs. Each tab's `value`
#' is its snake_case id.
#' @param id The module's id.
#' @noRd
board_sidebar_ui <- function(id) {
  # Collapsed, an icon rail (#403): CSS orders its groups, the run's
  # buttons, its modes, then the view and Export, between these lines.
  shiny::tagList(
    run_ui(shiny::NS(id, "run")),
    rail_separator("modes"), rail_separator("view"),
    functions_switch(shiny::NS(shiny::NS(id, "script"), "functions")),
    export_ui(shiny::NS(id, "export")),
    run_summary_ui(shiny::NS(id, "run_summary")),
    shiny::uiOutput(shiny::NS(id, "other_run")),
    shiny::uiOutput(shiny::NS(id, "script_reading"), class = "tb-script-reading-output"),
    run_queue_ui(shiny::NS(shiny::NS(id, "run"), "queue"))
  )
}

#' Whether the board has read the script yet (#436)
#'
#' The graph comes from the store's metadata at once, but why targets are
#' outdated, their kinds and crew's workers wait on the poller's first read
#' of the script, seconds on a large one. Until then the sidebar says so.
#' @param read Whether the poller's first result is in.
#' @param error Why the script doesn't load, or NULL: its notification says
#'   so, and this stops.
#' @return A line, or once read a hidden mark that tests wait on.
#' @noRd
script_reading_ui <- function(read, error = NULL) {
  if (read) return(shiny::tags$span(class = "tb-script-read", hidden = NA))
  if (!is.null(error)) return(NULL)
  shiny::tags$p(
    class = "tb-script-reading text-muted small", role = "status",
    shiny::icon("spinner", class = "fa-spin"), " Reading the script\u2026"
  )
}

#' @param metadata `targets::tar_visnetwork()$x`, for the first render.
#' @param script Path to the targets script.
#' @param scripts Other scripts the script bar suggests.
#' @param layout The board's saved layout, from `read_board_layout()`, or NULL.
#' @noRd
board_ui <- function(id, metadata, script, scripts = NULL, layout = NULL) {
  ns <- shiny::NS(id)
  shiny::tagList(
    script_ui(ns("script"), script, scripts, search_ui(ns("search"))),
    shiny::uiOutput(ns("config_broken")),
    shiny::uiOutput(ns("project_hint")),
    board_tabs_ui(ns, metadata, layout)
  )
}

board_tabs_ui <- function(ns, metadata, layout) {
  tabs <- bslib::navset_card_underline(
    id = ns("view"),
    full_screen = TRUE,
    bslib::nav_panel(
      "Board", value = "board",
      # The value preview belongs to the board's own graph: it follows
      # the focused target. While Load loads another script, a spinner
      # over both keeps the old graph from being used. One unpadded body
      # holds them, so the board fills the card as before.
      bslib::card_body(
        class = "tb-board-pane", padding = 0, gap = 0,
        script_loading_ui(ns("script")),
        no_script_output(ns("no_script")),
        cloud_meta_ui(ns("cloud_meta")),
        bslib::layout_sidebar(
          class = "p-0",
          sidebar = preview_ui(ns("preview")),
          graph_ui(ns("graph"), metadata, layout)
        )
      )
    ),
    bslib::nav_panel(
      shiny::tags$span("Problems", problems_count_ui(ns("problems"))), value = "problems",
      problems_ui(ns("problems"))
    ),
    # The last run's timeline above its output (#478): a section, not a tab
    # of its own, so the tab row keeps its width.
    bslib::nav_panel("Log", value = "log", shiny::tags$div(
      class = "tb-log-tab", timeline_ui(ns("timeline")), log_ui(ns("log"))
    )),
    bslib::nav_panel("Console", value = "console", console_ui(ns("console"))),
    bslib::nav_panel("Script", value = "script", script_view_ui(ns("script_view"))),
    # Shown only when the pipeline uses crew (#137).
    bslib::nav_panel("Workers", value = "workers", workers_ui(ns("workers"))),
    bslib::nav_panel("tar_visnetwork()", value = "tar_visnetwork", visnetwork_ui(ns("visnetwork"))),
    bslib::nav_panel("Metadata", value = "tar_meta", meta_ui(ns("meta"))),
    if (board_dev_mode()) {
      bslib::nav_panel("Internals", value = "internals", internals_ui(ns("internals")))
    }
  )
  # Workers starts hidden, as nav_hide() leaves it, until the poller finds
  # crew: shown from the page's first moment, it could be opened before the
  # first hide, which left the board blank (#597). Run as the page parses.
  htmltools::tagList(tabs, shiny::tags$script(shiny::HTML(sprintf(
    "(function () { var a = document.querySelector('#%s .nav-link[data-value=\"workers\"]'); if (a) a.parentElement.style.display = 'none'; })();",
    ns("view")
  ))))
}

#' @param backend The board's backend (board_backend()).
#' @param scripts Other scripts the script bar suggests.
#' @param color_mode Reactive: `"light"` or `"dark"`, the page's mode.
#' @return A list of reactives: `focused`, the target focused on its graph.
#' @noRd
board_server <- function(id, backend, metadata, script, scripts = NULL, color_mode) {
  stopifnot(!shiny::is.reactive(backend), shiny::is.reactive(color_mode))
  shiny::moduleServer(id, function(input, output, session) {
    # What changes on the graph, polled from the store and the poller's files.
    data <- graph_data_server("graph_data", backend)
    output$script_reading <- shiny::renderUI(script_reading_ui(data$script_read(), data$script_error()))
    # A _targets.yaml that stops parsing (#579): the board keeps its last
    # state (config_get()), greyed, says why, and holds back Run, Invalidate
    # and the project switch until the file parses again.
    config_error <- watch_changes(config_problem)
    shiny::observeEvent(config_error(), ignoreNULL = FALSE, {
      problem <- config_error()
      if (is.null(problem)) {
        shiny::removeNotification("config_error", session)
      } else {
        shiny::showNotification(config_error_text(problem), id = "config_error", duration = NULL,
                                type = "error", session = session)
      }
    })
    output$config_broken <- shiny::renderUI({
      if (!is.null(config_error())) shiny::tags$style(".react-flow { opacity: 0.5; pointer-events: none; }")
    })

    # The script the board draws, Load and Refresh: the accepted graph, and
    # when the preview methods load again.
    loaded <- script_server(
      "script", backend, metadata, script, scripts,
      poller_board = data$poller_board, script_error = data$script_error,
      running = data$running, config_error = config_error
    )
    board <- loaded$board

    # A run in another store (#580): where it goes, the console line for
    # this project, and Follow this run, which points the board at that
    # store with the same script (board_config(), as tar_board(store = )).
    current_store <- function() tryCatch(targets::tar_config_get("store"), error = function(e) NULL)
    other <- watch_changes(function() {
      store <- current_store()
      if (is.null(store)) return(NULL)
      other_runs(store, board_targets(board()$x$nodes))
    }, ms = 2000)
    output$other_run <- shiny::renderUI({
      other_run_ui(other(), backend$project(), current_store(), session$ns("follow_run"))
    })
    shiny::observeEvent(input$follow_run, {
      store <- input_name(input$follow_run)
      shiny::req(store, store %in% other()$store)
      if (is.null(getOption("targetsboard.config"))) options(targetsboard.config = user_config())
      Sys.setenv(TAR_CONFIG = board_config(store, backend$project()))
      backend$switch_project(backend$project(), backend$poller$script)
    })
    # Off main, the console line that runs this project, until hidden.
    hint_hidden <- shiny::reactiveVal(FALSE)
    shiny::observeEvent(backend$project(), {
      store <- current_store()
      hint_hidden(!is.null(store) && read_project_hint_hidden(board_settings_path(store)))
    })
    output$project_hint <- shiny::renderUI({
      if (!hint_hidden()) project_hint_ui(backend$project(), session$ns("hide_project_hint"))
    })
    shiny::observeEvent(input$hide_project_hint, {
      hint_hidden(TRUE)
      store <- current_store()
      if (!is.null(store)) write_project_hint_hidden(board_settings_path(store))
    })

    # A target to show on the graph: from a table, a problem's links, or a
    # run's notification.
    shown <- shiny::reactiveVal(NULL)
    # Every action's R code, for the Console tab (#185).
    console <- console_log()
    # The search box (#381): its index, read while a query is typed.
    search <- search_server("search", shiny::reactive(search_index(
      board()$x$nodes, data$network(), data$commands(),
      function_definitions(backend$poller$script), data$kinds(), data$tar_meta(), data$branch_labels()
    )))
    graph <- graph_server(
      "graph", board, data$progress, data$running, data$warned_targets, search = search$matches,
      show = shiny::reactive(shown()), color_mode = color_mode, outdated = data$outdated,
      kinds = data$kinds, costs = data$costs, tar_meta = data$tar_meta,
      script = backend$loaded_script,
      queued = shiny::reactive(run$queued()), # run is made below: read when the graph runs
      db_writes = data$db_writes,
      stan_calls = data$stan_calls,
      branch_labels = data$branch_labels
    )

    # The tabs beside the board. The tables' clicks show a target on it.
    # Stan fits' health, for the Problems pane (#443, phase 2).
    stan <- shiny::reactive(stan_fits_health(data$commands(), data$tar_meta()))
    problem_clicked <- problems_server("problems", board, data$tar_meta, data$dead, stan = stan)
    log_server("log", backend)
    timeline_clicked <- timeline_server(
      "timeline", data$tar_meta, data$progress, data$running, data$branch_labels,
      # Unknown until the script is read (no manifest yet): pack, as with crew.
      crew = shiny::reactive(is.null(data$manifest()) || length(data$controllers()) > 0)
    )
    console_server("console", console$entries)
    script_view_server("script_view", backend$loaded_script, settings = data$pipeline_settings)
    no_script_server("no_script", backend$loaded_script)
    cloud_meta_server("cloud_meta", data$cloud, backend$loaded_script, refresh = backend$request_refresh)
    visnetwork_server("visnetwork", board, color_mode)
    meta_clicked <- meta_server("meta", data$tar_meta, data$script_targets, loaded$store_others, board = board,
                                branch_labels = data$branch_labels)
    # Workers shows only when the pipeline uses crew (#137).
    uses_crew <- workers_server("workers", data$progress, data$manifest, data$controllers, data$crew)
    shiny::observe({
      if (uses_crew()) return(bslib::nav_show("view", "workers"))
      # Hidden while open (Refresh, or Load of a script without crew), its
      # pane would stay inactive and the board blank (#597): open Board first.
      if (identical(shiny::isolate(input$view), "workers")) bslib::nav_select("view", "board")
      bslib::nav_hide("view", "workers")
    })
    internals_server("internals", board, shiny::reactive(shiny::reactiveValuesToList(input)))

    # The value preview: opened by a double-click on a target, its Value, or
    # a link to its problem, on the focused target.
    preview_request <- shiny::reactiveVal(0)
    request_preview <- function() preview_request(shiny::isolate(preview_request()) + 1)
    shiny::observeEvent(graph$double_clicked(), request_preview())
    shiny::observeEvent(graph$node_action(), {
      if (identical(graph$node_action()$action, "value")) request_preview()
    })
    # A target's or a function's definition, in the author's editor (#189).
    shiny::observeEvent(graph$node_action(), {
      chosen <- graph$node_action()
      if (!identical(chosen$action, "open_editor")) return()
      open_definition(shiny::req(input_name(chosen$node)), backend$loaded_script(),
                      commands = target_commands(data$manifest()))
    })
    # The hints (#475), less those turned off: all with an option, one at a
    # time by "Don't show this hint", remembered in the store (#489).
    hints_changed <- shiny::reactiveVal(0)
    hints <- shiny::reactive({
      hints_changed()
      if (hints_on()) mark_hidden(data$hints(), read_hidden_hints())
    })
    shiny::observeEvent(input$hint, {
      hidden <- if (!is.null(input$hint$hide)) c(read_hidden_hints(), input$hint$hide) else character()
      write_hidden_hints(hidden)
      hints_changed(hints_changed() + 1)
    })
    preview <- preview_server(
      "preview", backend, branch_labels = data$branch_labels, hints = hints, hint_input = session$ns("hint"),
      focused = graph$focused,
      open_request = shiny::reactive(if (preview_request() > 0) preview_request()),
      board = board, running = data$running, tar_meta = data$tar_meta,
      methods = loaded$methods, outdated = data$outdated, commands = data$commands,
      rules = data$rules, skipped = data$skipped, settings = data$settings, kinds = data$kinds,
      globals = data$globals, function_code = data$function_code, branch_request = graph$branch_clicked, db_unchecked = data$db_unchecked,
      db_writes = data$db_writes, folded = graph$folded,
      log = console$add
    )

    # Run all, Stop, Invalidate all, and the graph's Run and Invalidate.
    run <- run_server("run", backend, board, data$running, action = graph$node_action, log = console$add,
                      tar_meta = data$tar_meta, config_error = config_error)
    # Export: the board as one HTML page (#309).
    export_server("export", board, graph$selected, data$running, data$tar_meta, backend$loaded_script)
    # Under the run buttons: the run going, or the last one.
    run_summary_server("run_summary", board, data$running, data$progress, data$tar_meta, scope = run$scope, maker = run$maker, stopped = run$stopped,
                       script = backend$loaded_script, hints = hints, hint_input = session$ns("hint"),
                       commands = shiny::reactive(target_commands(data$manifest())))
    # The switch set before the first run, saved once a run makes the store (#349).
    shiny::observeEvent(data$progress(), backend$save_pending(), ignoreInit = TRUE)

    # A target picked in the Metadata table or a problem's links: on the
    # Board tab, focused; a problem picked, with its Problem in the preview.
    show_on_board <- function(name, preview = FALSE) {
      bslib::nav_select("view", "board")
      if (preview) request_preview()
      # Counted, so showing the same target again brings it back into view.
      shown(list(name = name, n = (shiny::isolate(shown())$n %||% 0) + 1))
    }
    shiny::observeEvent(meta_clicked(), show_on_board(meta_clicked()))
    # A bar of the Timeline: its target, or a branch's pattern (#478).
    shiny::observeEvent(timeline_clicked(), {
      name <- timeline_clicked()
      meta <- shiny::isolate(data$tar_meta())
      parent <- if (!is.null(meta) && "parent" %in% names(meta)) meta$parent[match(name, meta$name)]
      show_on_board(if (length(parent) && !is.na(parent)) parent else name)
    })
    shiny::observeEvent(preview$target_link(), show_on_board(preview$target_link()))
    shiny::observeEvent(problem_clicked(), show_on_board(problem_clicked(), preview = TRUE))
    shiny::observeEvent(search$picked(), show_on_board(search$picked(), preview = TRUE))
    # A branch of the unfolded pattern: the pattern, its preview on that branch.
    shiny::observeEvent(graph$branch_clicked(), show_on_board(graph$branch_clicked()$pattern, preview = TRUE))
    shiny::observeEvent(run$show_problem(), show_on_board(run$show_problem(), preview = TRUE))

    list(focused = graph$focused)
  })
}
