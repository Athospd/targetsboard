#' The value preview: a sidebar beside the board's graph
#'
#' Shows the focused target's value, in a frame of views (preview_frame()),
#' or its problem first if it errored or warned; and, above, why it is
#' outdated if it is. Opened on request, it
#' follows the focus; it closes with the focus, or by its own toggle.
#' @param id The module's id.
#' @noRd
preview_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::sidebar(
    id = ns("sidebar"), class = "tb-preview-pane",
    width = "40%",
    open = FALSE,
    position = "right",
    # Apart from the value's output: new reasons don't rebuild the value.
    shiny::uiOutput(ns("folded")),
    shiny::uiOutput(ns("description")),
    shiny::uiOutput(ns("rule")),
    shiny::uiOutput(ns("kind")),
    shiny::uiOutput(ns("stan_health")),
    shiny::uiOutput(ns("db_change")),
    shiny::uiOutput(ns("db_writes")),
    shiny::uiOutput(ns("why")),
    shiny::uiOutput(ns("branch_inputs")),
    # A target's error or warnings, then Debug, open for them (#387).
    shiny::uiOutput(ns("problem")),
    shiny::uiOutput(ns("debug")),
    # The same spinner card as Load's while a value is read and its preview
    # built, over the previous preview.
    shiny::tags$div(
      class = "tb-preview-loading tb-loading",
      shinycssloaders::withSpinner(
        shiny::uiOutput(ns("content")),
        type = 8, custom.css = TRUE, hide.ui = FALSE, id = ns("spinner"),
        caption = "Loading value\u2026"
      )
    )
  )
}

#' @param backend The board's backend (board_backend()): its preview cache
#'   and its script.
#' @param focused Reactive: the focused target's name, or `NULL`.
#' @param open_request Reactive event: opens the preview on the focused
#'   target, each time it changes; `NULL` until the first request.
#' @param board Reactive: the graph the board draws, for a target's inputs.
#' @param running Reactive: whether the pipeline is running.
#' @param tar_meta Reactive: `targets::tar_meta()`, polled.
#' @param methods Reactive: changes when the project's preview methods are
#'   loaded again.
#' @param outdated Reactive: why outdated targets are (outdated_reasons()).
#' @param skipped Reactive: why up-to-date targets are (skipped_reasons()).
#' @param settings Reactive: each target's settings (target_settings()).
#' @param db_unchecked Reactive: the targets that read a database with no
#'   change check (db_unchecked()).
#' @param db_writes Reactive: what the targets write to a database
#'   (target_db_writes()).
#' @param branch_request Reactive event: `list(pattern, position)`, a branch
#'   clicked on the canvas, for the preview to show.
#' @param log `function(code)`: logs the value's tar_read() (console_log()).
#' @param branch_labels Reactive: branch_labeller(), a branch by its input
#'   (#479).
#' @param hints Reactive: performance_hints(), for the Settings tab (#475),
#'   with a `hidden` column (#489).
#' @param folded Reactive: what each folded family's node stands for, by
#'   its id (the widget's `folded_nodes`, #606), or NULL.
#' @param hint_input The input a hint's "Don't show this hint" and "Show"
#'   send to (hints_ui()), or NULL.
#' @return A list of reactives: `target_link`, the target a link in the
#'   problem pane asks to show.
#' @noRd
preview_server <- function(id, backend, focused, open_request, board, running, tar_meta, methods,
                           outdated = shiny::reactive(list()), commands = shiny::reactive(character()),
                           rules = shiny::reactive(NULL), skipped = shiny::reactive(list()),
                           settings = shiny::reactive(NULL), kinds = shiny::reactive(character()),
                           globals = shiny::reactive(NULL), function_code = shiny::reactive(NULL),
                           branch_request = shiny::reactive(NULL),
                           db_unchecked = shiny::reactive(character()), db_writes = shiny::reactive(list()),
                           log = function(code) NULL, branch_labels = shiny::reactive(function(name) NULL),
                           hints = shiny::reactive(NULL), hint_input = NULL,
                           folded = shiny::reactive(NULL)) {
  stopifnot(
    !shiny::is.reactive(backend), shiny::is.reactive(focused), shiny::is.reactive(open_request),
    shiny::is.reactive(board), shiny::is.reactive(running), shiny::is.reactive(tar_meta),
    shiny::is.reactive(methods), shiny::is.reactive(outdated), shiny::is.reactive(commands),
    shiny::is.reactive(rules), shiny::is.reactive(skipped), shiny::is.reactive(settings),
    shiny::is.reactive(kinds), shiny::is.reactive(globals), shiny::is.reactive(function_code), shiny::is.reactive(branch_request),
    shiny::is.reactive(db_unchecked), shiny::is.reactive(db_writes), shiny::is.reactive(branch_labels), shiny::is.reactive(hints),
    shiny::is.reactive(folded)
  )
  shiny::moduleServer(id, function(input, output, session) {
    previews <- backend$previews
    store <- function() config_get("store")
    # The target, its branch named by its input when that's short (#479).
    # The labels change with the metadata, which these renders follow anyway.
    labels_of <- function(name) shiny::isolate(branch_labels())(name)
    labelled_target <- function(name, branch) {
      target <- preview_target(name, store(), branch = branch)
      i <- target$pattern$branch
      labels <- if (!is.null(target$pattern)) labels_of(name)
      if (isTRUE(i >= 1 && i <= length(labels)) && !is.na(labels[[i]])) target$pattern$label <- labels[[i]]
      target
    }

    is_open <- shiny::reactiveVal(FALSE)
    shiny::observeEvent(open_request(), is_open(TRUE))
    shiny::observeEvent(focused(), {
      if (is.null(focused())) is_open(FALSE)
    }, ignoreNULL = FALSE)
    shiny::observeEvent(input$sidebar, {
      if (isFALSE(input$sidebar)) is_open(FALSE)
    })
    shiny::observe({
      bslib::toggle_sidebar("sidebar", open = is_open() && !is.null(focused()))
    })

    # The value it shows, as the console reads it (#185).
    shiny::observe({
      shiny::req(is_open(), focused())
      target <- labelled_target(focused(), branch())
      if (!is.null(target)) log(read_code(read_name(target), store(), branch_arg(target)))
    })

    # A pattern's preview opens on its first branch, or on the branch asked
    # for on the canvas (#147), which may come before its focus does; the
    # picker changes it.
    branch <- shiny::reactiveVal(1L)
    asked <- NULL # list(pattern, position)
    shiny::observeEvent(branch_request(), {
      asked <<- branch_request()
      if (identical(shiny::isolate(focused()), asked$pattern)) {
        branch(as.integer(asked$position))
        asked <<- NULL
      }
    })
    picked <- FALSE # whether this focus asked for its branch (the canvas, Debug this branch)
    shiny::observeEvent(focused(), {
      picked <<- identical(asked$pattern, focused())
      branch(if (picked) as.integer(asked$position) else 1L)
      asked <<- NULL
    }, priority = 10, ignoreNULL = FALSE)
    shiny::observeEvent(input$branch, branch(shiny::req(input_index(input$branch))))

    # A large value is read only when asked: it can take long and fill the
    # board's memory.
    read_anyway <- shiny::reactiveVal(character())
    # A store whose custom R code the author trusted, this session (#237).
    trusted <- shiny::reactiveVal(character())
    shiny::observeEvent(input$trust, {
      trusted(union(trusted(), normalizePath(store(), winslash = "/", mustWork = FALSE)))
      # The card said this value may download, too: its click goes ahead (#674).
      target <- labelled_target(focused(), branch())
      if (!is.null(target) && trust_covers_download(target)) read_anyway(union(read_anyway(), preview_key(target)))
    })
    is_trusted <- function() normalizePath(store(), winslash = "/", mustWork = FALSE) %in% trusted()

    shiny::observeEvent(input$read, {
      target <- labelled_target(focused(), branch())
      if (!is.null(target)) read_anyway(union(read_anyway(), preview_key(target)))
    })

    # The preview follows the focused target's records in tar_meta(), its
    # branches' too: it changes when the target is invalidated or built
    # again. Only its own: a run writes new metadata for each target it
    # builds, which shouldn't redraw a preview whose target didn't change.
    seen_records <- NULL
    shiny::observeEvent(focused(), {
      seen_records <<- focused_records(shiny::isolate(tar_meta()), focused())
    }, ignoreNULL = FALSE)
    records_changed <- shiny::reactiveVal(0)
    shiny::observeEvent(tar_meta(), {
      records <- focused_records(tar_meta(), shiny::isolate(focused()))
      if (identical(records, seen_records)) return()
      seen_records <<- records
      records_changed(shiny::isolate(records_changed()) + 1)
    }, ignoreNULL = FALSE, ignoreInit = TRUE)

    # The pipeline's functions as written (function_definitions()), read
    # again with each new graph: the poller redraws when their files change.
    functions <- shiny::reactive({
      board()
      function_definitions(backend$poller$script)
    })
    # A function or a global on the canvas (targets_only = FALSE): code, not
    # a stored value.
    is_type <- function(name, type) {
      nodes <- shiny::isolate(board())$x$nodes
      "type" %in% names(nodes) && name %in% nodes$id[nodes$type %in% type]
    }
    is_function <- function(name) is_type(name, "function")

    # A folded family's node is its first target: the pane says so (#606).
    output$folded <- shiny::renderUI({
      shiny::req(is_open(), focused())
      folded_ui(focused(), folded(), session$ns)
    })

    # tar_target(description = ), or tar_map(descriptions = )'s.
    output$description <- shiny::renderUI({
      shiny::req(is_open(), focused())
      description_ui(target_description(board()$x$nodes, focused()))
    })

    # The command that runs (target_commands()): after tar_map() and friends,
    # not always what the author wrote.
    output$command <- shiny::renderUI({
      shiny::req(is_open(), focused())
      command_and_query_ui(commands()[focused()])
    })
    # The Value pane's Open in editor icons (#415): the client sends a name,
    # the server finds its file.
    editor_here <- function() !is.null(board_editor())
    shiny::observeEvent(input$open_editor, {
      name <- input$open_editor
      if (is.character(name) && length(name) == 1) open_definition(name, backend$poller$script, commands = commands())
    })

    # Its memory, storage, deployment and the rest (target_settings()),
    # and the manual's advice that fits it (#475).
    output$settings <- shiny::renderUI({
      shiny::req(is_open(), focused())
      all <- settings()
      found <- hints()
      shiny::tagList(
        settings_ui(if (!is.null(all)) all[all$name %in% focused(), , drop = FALSE]),
        hints_ui(if (!is.null(found)) found[found$name %in% focused(), , drop = FALSE], input_id = hint_input)
      )
    })

    # The slices a pattern's branch ran on (#142), worked out when its
    # Inputs section opens: tar_branches() on its pattern reads the store.
    output$branch_inputs <- shiny::renderUI({
      shiny::req(is_open(), focused())
      target <- labelled_target(focused(), branch())
      branch_inputs_section(target$pattern$branch_name, ns = session$ns)
    })
    # tar_branches() per pattern, read again for a branch it doesn't know.
    # The Inputs section and Debug's Reproduce (#332) share it.
    branches_of <- new.env(parent = emptyenv())
    pattern_branches <- function(name, branch) {
      known <- branches_of[[name]]
      if (is.null(known) || !branch %in% known[[1]]) {
        all <- shiny::isolate(settings())
        pattern <- if (!is.null(all) && "pattern" %in% names(all)) all$pattern[match(name, all$name)] else NA
        known <- pattern_grid(name, pattern, script = backend$poller$script, store = store())
        branches_of[[name]] <- known
      }
      known
    }
    output$inputs <- shiny::renderUI({
      branch <- shiny::req(input$inputs_open)
      name <- shiny::isolate(focused())
      known <- pattern_branches(name, branch)
      meta <- read_meta(c("type", "children", "bytes", "format", "repository"), store = store())
      # A store with custom R code: the slices are read once it is trusted
      # (#237), as the preview's value is; until then, only their code shows.
      custom <- store_needs_trust(has_custom_code(meta))
      all <- settings()
      iterations <- if (!is.null(all) && "iteration" %in% names(all)) stats::setNames(all$iteration, all$name)
      branch_inputs_ui(
        branch_inputs(known, branch, meta), iterations, store = store(),
        read = if (!custom || is_trusted()) function(code) read_trusted(eval(parse(text = code), envir = baseenv()))
      )
    })

    # The focused target, once per change: focused() fires again with each
    # redraw, its value seldom (#242).
    focused_target <- shiny::reactiveVal(NULL)
    shiny::observe(focused_target(focused()), priority = 1)

    # The focused target's command, once per change: commands() changes with
    # every recompute of the poller, the target's command seldom.
    focused_command <- shiny::reactiveVal(NULL)
    shiny::observe({
      command <- if (!is.null(focused())) unname(commands()[focused()])
      focused_command(if (length(command) == 1 && !is.na(command)) command)
    }, priority = 1) # before the outputs that read it: they render once
    # Its problem follows the target, its records and its command, not the
    # graph: a redraw or a run starting doesn't build it again.
    focused_problem <- shiny::reactive({
      shiny::req(focused_target())
      records_changed()
      target_problem(focused_target(), command = focused_command())
    })

    # The focused target's inputs, once per change: the board redraws often.
    focused_inputs <- shiny::reactiveVal(character())
    shiny::observe({
      edges <- board()$x$edges
      name <- focused()
      focused_inputs(if (!is.null(name)) intersect(edges$from[edges$to == name], board_targets(board()$x$nodes)) else character())
    }, priority = 1)

    # Reproduce and debug any target. One that errored or warned gets it open
    # (#387): its problem part keeps the messages, not the code. It follows
    # its target, not the board: a redraw or a run starting would build it
    # again (#242). The debug run's block follows the run.
    debug_target <- shiny::reactive({
      shiny::req(is_open(), focused_target())
      name <- focused_target()
      records_changed()
      # A global object or function (targets_only = FALSE) isn't a target (#243).
      if (!debuggable(shiny::isolate(board())$x$nodes, name)) return(NULL)
      target <- labelled_target(name, branch())
      # No record (never built, or invalidated): its debug run still builds
      # it, and its Reproduce needs only its inputs built (#277).
      if (is.null(target)) {
        nodes <- shiny::isolate(board())$x$nodes
        pattern <- "type" %in% names(nodes) && any(nodes$type[nodes$id %in% name] %in% "pattern")
        return(list(name = name, own = name, branch = FALSE, recorded = FALSE, pattern = pattern))
      }
      # A pattern: the branch picked, if one is (not all of them, branch 0).
      own <- target$pattern$branch_name %||% if (is.null(target$pattern)) name
      if (is.null(own)) return(NULL)
      list(name = name, own = own, branch = !is.null(target$pattern), recorded = TRUE, pattern = FALSE,
           label = target$pattern$label %||% own)
    })
    # What the Debug section's code needs: its seed and workspace too.
    debug_details <- shiny::reactive({
      debug <- debug_target()
      if (is.null(debug)) return(NULL)
      # records_changed() in debug_target() follows this target's records:
      # another target's new metadata doesn't read the store again.
      meta <- shiny::isolate(tar_meta())
      row <- if (!is.null(meta)) meta[meta$name %in% debug$own, , drop = FALSE][1, , drop = FALSE]
      field <- function(f) if (!is.null(row) && f %in% names(row)) na_null(row[[f]])
      problem <- focused_problem()
      inputs <- focused_inputs()
      workspaces <- workspaces_now(store())
      workspace <- debug$own %in% workspaces$current
      # A branch without its workspace reproduces from its slices (#332).
      slices <- if (debug$branch && !workspace) {
        branch_slices(pattern_branches(debug$name, debug$own), debug$own, meta, store())
      }
      unbuilt <- setdiff(inputs, meta$name)
      c(debug, list(
        # A pattern's own record has no error: its failed branch's has (#573).
        problem = has_problem(problem), error = !is.null(problem$error) || !is.null(field("error")),
        command = focused_command(), inputs = inputs, seconds = field("seconds"),
        overwrites = inputs_writing_files(meta, inputs),
        # Unrecorded: the seed targets gives it, from its name and the
        # pipeline's global seed, which tar_load_globals() sets.
        seed = field("seed") %||% if (!debug$recorded) sprintf("targets::tar_seed_create(%s)", deparse(debug$own)),
        note = unbuilt_note(debug$pattern, unbuilt),
        workspace = workspace, stale = debug$own %in% workspaces$stale, slices = slices
      ))
    })
    # Debug's open or closed: one choice for every target, kept in the board's
    # settings (#565). Before any, it opens for a problem (#387). `shown` is
    # what the last render drew: a <details> drawn open reports a toggle too,
    # which isn't the user's.
    debug_choice <- NULL # this session's, before the settings file: a store not made yet keeps none
    shown <- NULL
    shiny::observeEvent(input$debug_toggle, {
      open <- isTRUE(input$debug_toggle$open)
      if (identical(open, shown)) return()
      shown <<- open
      debug_choice <<- open
      write_debug_open(open, board_settings_path(store()))
    })
    output$debug <- shiny::renderUI({
      debug_poke()
      debug <- debug_details()
      if (is.null(debug)) return(NULL)
      open <- debug_choice %||% read_debug_open(board_settings_path(store())) %||% debug$problem
      shown <<- open
      scroll <- scroll_debug
      scroll_debug <<- FALSE
      shiny::tagList(debug_ui(
        title = if (debug$branch) paste("Debug", intToUtf8(183), debug$label),
        debug$own, run = debug$name, command = debug$command, inputs = debug$inputs,
        seed = debug$seed, workspace = debug$workspace, stale = debug$stale, note = debug$note, slices = debug$slices,
        branch = debug$branch, script = backend$poller$script,
        store = store(), dir = normalizePath(getwd(), winslash = "/"),
        run_block = shiny::uiOutput(session$ns("debug_run")),
        profile_block = profile_ui(session$ns("profile")),
        open = open, toggle_input = session$ns("debug_toggle")
      ),
      if (scroll) shiny::tags$script("document.querySelector('.tb-debug')?.scrollIntoView({block: 'start', behavior: 'smooth'});"))
    })
    # Profile it (#141): what Reproduce gives, under profvis. Not one that
    # errored: its profile would stop at the error.
    profile_server("profile", shiny::reactive({
      debug <- debug_details()
      if (is.null(debug) || debug$error || is.null(debug$command) || !is.null(debug$note) ||
          (debug$branch && !debug$workspace && is.null(debug$slices))) return(NULL)
      dir <- normalizePath(getwd(), winslash = "/")
      list(
        name = debug$own, seconds = debug$seconds, dir = dir, overwrites = debug$overwrites,
        code = profile_code(debug$own, debug$command, debug$workspace, debug$inputs, debug$seed, slices = debug$slices,
                            script = backend$poller$script, store = store(), dir = dir)
      )
    }))
    output$debug_run <- shiny::renderUI({
      debug <- debug_target()
      if (is.null(debug)) return(NULL)
      debug_run_block(debug$own, running(), backend$poller$script, run = debug$name,
                      store = store(), dir = normalizePath(getwd(), winslash = "/"))
    })

    # What its kind means, for kinds whose icon doesn't say enough (#157).
    output$kind <- shiny::renderUI({
      shiny::req(is_open(), focused())
      hint <- kind_hint(unname(kinds()[focused()]), focused(), commands())
      shiny::tagList(
        if (!is.null(hint)) shiny::tags$p(class = "tb-rule tb-kind-hint", hint),
        if (focused_compiled()) {
          shiny::tags$p(
            class = "tb-rule tb-kind-hint tb-stan-compiled",
            "Its last build includes compiling the Stan model: a guess, from its executable, written while it ran."
          )
        }
      )
    })
    # A Stan fit whose last build compiled its model (#443, phase 1c): a
    # reactiveVal, so a tar_meta() poll that changes nothing draws nothing.
    focused_compiled <- shiny::reactiveVal(FALSE)
    shiny::observe({
      name <- focused()
      focused_compiled(!is.null(name) && length(stan_compiled(name, commands(), tar_meta())) > 0)
    })

    # A Stan fit's health (#443, phase 2), on the fit, its summary and its
    # diagnostics: read from the stored targets, once per build of them.
    output$stan_health <- shiny::renderUI({
      shiny::req(is_open(), focused())
      stan_health_ui(shiny::req(stan_fit_health(focused(), commands(), tar_meta(), stan_read(store()))))
    })

    # It reads a database with no change check (#299, item 6).
    output$db_change <- shiny::renderUI({
      shiny::req(is_open(), focused(), focused() %in% db_unchecked())
      db_change_ui(focused(), focused_built()$own, unname(commands()[focused()]))
    })

    # What it writes to a database, and whether its value only marks it (#299, item 9).
    marker <- shiny::reactiveVal(FALSE) # set by the value's render
    output$db_writes <- shiny::renderUI({
      shiny::req(is_open(), focused())
      writes <- db_writes()[[focused()]]
      shiny::req(writes)
      db_writes_ui(writes, marker())
    })

    # The focused target's build times, once per change: tar_meta() is read
    # again on every metadata write during a run, which would redraw the
    # lines below and reset their Copy (#243). `own`, its record's; `latest`,
    # its or its branches' latest.
    focused_built <- shiny::reactiveVal(list(own = NA, latest = NA))
    shiny::observe(focused_built(build_times(tar_meta(), focused())), priority = 1)

    # A tarchetypes rerun rule (cue_rules()), whatever the status: a skipped
    # target looks up to date, an aged one gives no hint of when it is due.
    output$rule <- shiny::renderUI({
      shiny::req(is_open(), focused())
      rule <- target_rule(rules(), focused())
      shiny::req(rule)
      rule_ui(rule_sentence(rule, focused_built()$own))
    })

    # Why it is outdated, or why a run skips it.
    output$why <- shiny::renderUI({
      shiny::req(is_open(), focused())
      name <- focused()
      reasons <- outdated()[[name]]
      if (length(reasons)) return(reasons_ui(reasons, functions()))
      sentences <- skipped()[[name]]
      shiny::req(sentences)
      skipped_ui(sentences, focused_built()$latest)
    })

    # A target that errored or warned: its problem, above Debug and the value
    # (#387). It follows its target and its records, as Debug does.
    output$problem <- shiny::renderUI({
      shiny::req(is_open(), focused_target())
      name <- focused_target()
      problem <- focused_problem()
      if (!has_problem(problem)) return(NULL)
      graph <- shiny::isolate(board())$x
      inputs <- intersect(graph$edges$from[graph$edges$to == name], board_targets(graph$nodes))
      problem_ui(problem, inputs, ns = session$ns, labels = labels_of(name))
    })
    # A pattern with failed branches opens on the first, unless the user
    # asked for a branch (#565).
    shiny::observeEvent(focused_problem(), {
      positions <- vapply(focused_problem()$branches, function(b) as.integer(b$position %||% NA), integer(1))
      positions <- positions[!is.na(positions)]
      if (!picked && length(positions)) branch(positions[[1]])
      picked <<- TRUE # once per focus: a new record doesn't move it
    })
    # "Debug this branch": Debug follows that branch, open, scrolled to.
    scroll_debug <- FALSE
    debug_poke <- shiny::reactiveVal(0) # draws Debug again for the branch it already shows
    shiny::observeEvent(input$debug_branch, {
      branch(as.integer(input$debug_branch))
      picked <<- TRUE
      debug_choice <<- TRUE
      write_debug_open(TRUE, board_settings_path(store()))
      scroll_debug <<- TRUE
      debug_poke(debug_poke() + 1)
    })

    # The pane hides an empty block (index.css), and Shiny doesn't render a
    # hidden output: these render anyway, or a block once empty stays so.
    # Each waits for the pane to be open (is_open()).
    for (id in c("folded", "description", "rule", "kind", "stan_health", "db_change", "db_writes", "why", "branch_inputs", "problem", "debug", "debug_run")) {
      shiny::outputOptions(output, id, suspendWhenHidden = FALSE)
    }

    # The tab the user last picked in the value's card, kept across targets
    # where it exists (target_tabs(), tab_memory()).
    tabs <- tab_memory()
    shiny::observeEvent(input$value_tab, tabs$picked(input$value_tab))
    tabs_for <- tabs$tabs_for

    output$content <- shiny::renderUI({
      # The deduplicated focus: focused() fires again with each redraw, which
      # rebuilt the pane and closed what was open in it (#242, #264).
      shiny::req(is_open(), focused_target())
      name <- focused_target()
      marker(FALSE)
      if (is_function(name)) {
        script <- backend$poller$script
        found <- function_found(name, functions(), function_code(), function_definitions(script, functions = FALSE))
        return(function_ui(found, open = TRUE, editor_input = if (editor_here()) session$ns("open_editor")) %||%
          shiny::p(code_missing_message(script)))
      }
      if (is_type(name, "object")) {
        graph <- shiny::isolate(board())$x
        meta <- read_meta("data", store = store())
        defs <- function_definitions(backend$poller$script, functions = FALSE)
        def <- defs[defs$name == name, , drop = FALSE]
        if (!nrow(def)) attr(def, "missing") <- code_missing_message(backend$poller$script, "Its definition")
        return(global_ui(
          def, name,
          users = graph$edges$to[graph$edges$from == name],
          hash = meta$data[meta$name == name],
          value = globals()[[name]],
          editor_input = if (editor_here()) session$ns("open_editor")
        ))
      }
      # A target that errored has no value to show: its problem (output$problem)
      # says why.
      problem <- focused_problem()
      if (!is.null(problem$error)) return(target_tabs_card(tabs_for, session$ns))
      methods()
      records_changed()
      # The problem says why there is no value: a pattern whose branches
      # errored. Without one, say it plainly.
      no_value <- function() {
        shiny::tagList(
          if (!has_problem(problem)) shiny::p("No value stored for this target yet."),
          target_tabs_card(tabs_for, session$ns)
        )
      }
      target <- labelled_target(name, branch())
      if (is.null(target)) return(no_value())
      key <- preview_key(target)
      # Never read, so nothing to trust or to download first (#674).
      if (preview_writes_files(target)) {
        return(shiny::tagList(preview_gate(target, store = store(), ns = session$ns),
                              target_tabs_card(tabs_for, session$ns)))
      }
      if (store_needs_trust(target$custom_code) && !is_trusted()) {
        return(shiny::tagList(trust_gate(target, store = store(), ns = session$ns),
                              target_tabs_card(tabs_for, session$ns)))
      }
      if ((preview_too_large(target) || preview_in_cloud(target)) && !key %in% read_anyway()) {
        return(shiny::tagList(preview_gate(target, store = store(), ns = session$ns),
                              target_tabs_card(tabs_for, session$ns)))
      }
      built <- previews$get(key)
      if (is.null(built)) {
        missing <- new.env() # a value can be NULL itself
        failed <- NULL
        value <- tryCatch(suppressWarnings(read_trusted(read_preview_value(target, store()))), error = function(e) {
          failed <<- conditionMessage(e)
          missing
        })
        # A format whose package isn't installed here: say which (#228).
        needed <- if (identical(value, missing)) missing_format_package(target$format)
        # A value from any repository but "local" that doesn't read: why, a
        # package, credentials or the CAS's own code (#131, #674).
        if (identical(value, missing) && !(target$repository %||% "local") %in% "local" &&
            (is.null(needed) || !is_cas_repository(target$repository))) {
          return(shiny::tagList(shiny::tags$div(
            class = "tb-preview-download-error alert alert-warning",
            paste0("Couldn't ", if (preview_in_cloud(target)) "download" else "read", " the value from ",
                   repository_name(target$repository), ": ", cli::ansi_strip(failed))
          ), target_tabs_card(tabs_for, session$ns)))
        }
        if (identical(value, missing)) {
          if (!is.null(needed)) {
            return(shiny::tagList(missing_package_card(target, needed, store(), session$ns),
                                  target_tabs_card(tabs_for, session$ns)))
          }
          return(no_value())
        }
        built <- previews$set(key, c(build_preview(value, target), list(marker = write_marker(value))))
      }
      marker(isTRUE(built$marker))
      # Plots are drawn by the board, at the size of the preview. Reusing
      # the ids replaces the previous renderers instead of piling them up.
      plots <- Filter(function(view) inherits(view, "tar_board_preview_plot"), built$views)
      plot_ids <- sprintf("plot_%d", seq_along(plots))
      for (i in seq_along(plots)) {
        local({
          view <- plots[[i]]
          output[[plot_ids[[i]]]] <- render_preview_plot(view, plot_ids[[i]], session)
        })
      }
      # A file's view is built here, in the session, when its section
      # opens: the first now, the others on input$file_open.
      files <- Find(function(view) inherits(view, "tar_board_preview_files"), built$views)
      file_views(list(paths = files$paths, target = target))
      if (!is.null(files)) render_file_section(1)
      # Open in editor beside the tar_read() chip, when its tar_*() call is found.
      found <- editor_here() && !is.null(definition_location(target$name, backend$poller$script))
      # A lazy table's glimpse in its database (#299, item 2), under the value.
      # A tar_sql() query's, too, read again live (part 2).
      glimpse <- built$glimpse %||% sql_glimpse(tar_sql_query(unname(shiny::isolate(commands())[name])))
      glimpse_of(if (!is.null(glimpse)) list(target = target, glimpse = glimpse))
      shiny::tagList(preview_frame(target, built, session$ns(plot_ids), store(), ns = session$ns,
                                   tabs_for = tabs_for, open_input = if (found) session$ns("open_editor")),
                     if (!is.null(glimpse)) shiny::tags$div(class = "tb-glimpse mt-2", remote_read_ui(session$ns("glimpse"))))
    })

    glimpse_of <- shiny::reactiveVal(NULL)
    remote_read_server("glimpse", actions = c("rows", "count"), request = shiny::reactive({
      g <- glimpse_of()
      methods() # _targetsboard.R read again: its tar_board_connect() may be new
      if (!is.null(g)) glimpse_request(g$target, g$glimpse, store())
    }))

    file_views <- shiny::reactiveVal(NULL)
    render_file_section <- function(i) {
      files <- shiny::isolate(file_views())
      if (is.null(files) || i > length(files$paths)) return()
      path <- files$paths[[i]]
      # With the target's paths: a document's rendered file may be one.
      target <- c(files$target, list(files = files$paths))
      output[[file_output_id(i)]] <- shiny::renderUI({
        view <- file_section_view(path, target)
        # A file a run holds (a database): again when the run ends.
        if (isTRUE(attr(view, "tb_retry"))) running()
        view
      })
    }
    shiny::observeEvent(input$file_open, {
      i <- input_index(input$file_open)
      if (!is.null(i)) render_file_section(i)
    })

    # A list-column cell's value, opened from the Rows tab, in a dialog
    # (#298): built on click, cell within cell, Back up one level. The
    # target's value is read once per cell opened from the pane.
    cell <- new.env()
    cell_path <- shiny::reactiveVal(list())
    show_cell <- function(path) {
      element <- tryCatch(cell_value(cell$value, path), error = function(e) e)
      if (inherits(element, "error")) {
        return(shiny::showNotification(conditionMessage(element), type = "warning"))
      }
      built <- build_preview(element, cell$target)
      plots <- Filter(function(view) inherits(view, "tar_board_preview_plot"), built$views)
      plot_ids <- sprintf("cell_plot_%d", seq_along(plots))
      for (i in seq_along(plots)) {
        local({
          view <- plots[[i]]
          output[[plot_ids[[i]]]] <- render_preview_plot(view, plot_ids[[i]], session)
        })
      }
      cell_path(path)
      shiny::showModal(cell_dialog(cell$target$name, path, built, session$ns, session$ns(plot_ids)))
    }
    shiny::observeEvent(input$cell_open, {
      target <- labelled_target(focused_target(), branch())
      shiny::req(target)
      value <- tryCatch(suppressWarnings(read_trusted(read_preview_value(target, store()))), error = function(e) e)
      if (inherits(value, "error")) {
        return(shiny::showNotification(paste("Couldn't read the value:", conditionMessage(value)), type = "warning"))
      }
      cell$target <- target
      cell$value <- value
      shiny::req(input_list(input$cell_open))
      show_cell(list(cell_step(input$cell_open)))
    })
    shiny::observeEvent(input$cell_drill, {
      shiny::req(input_list(input$cell_drill))
      path <- c(cell_path(), list(cell_step(input$cell_drill)))
      if (length(path) > cell_depth) {
        return(shiny::showNotification(sprintf("Cells open %d levels deep at most.", cell_depth), type = "warning"))
      }
      show_cell(path)
    })
    shiny::observeEvent(input$cell_back, show_cell(utils::head(cell_path(), -1)))

    list(target_link = shiny::reactive(input_name(input$target_link)))
  })
}

#' A target's records in tar_meta(), its branches' too
#' @noRd
focused_records <- function(meta, name) {
  if (is.null(meta) || is.null(name)) return(NULL)
  parent <- if ("parent" %in% names(meta)) meta$parent else NA_character_
  meta[meta$name %in% name | parent %in% name, ]
}

#' A target's description, from the graph's nodes (tar_visnetwork()), or NULL
#' when it has none
#' @noRd
target_description <- function(nodes, id) {
  if (is.null(nodes) || !all(c("id", "description") %in% names(nodes))) return(NULL)
  text <- nodes$description[nodes$id %in% id]
  if (length(text) != 1 || is.na(text) || !nzchar(trimws(text))) return(NULL)
  text
}

#' A target's description, a neutral pane_card() above Why (#386)
#' @noRd
description_ui <- function(text) {
  if (is.null(text)) return(NULL)
  pane_card(
    "Description", "align-left", class = "tb-description", variant = "neutral",
    shiny::tags$p(class = "tb-description-text", backticks_html(text))
  )
}

#' The Command and Settings tabs of the value's card (#217)
#'
#' Their own outputs, filled apart from the value: the poller's recomputes
#' don't build the value again.
#' @noRd
target_tabs <- function(ns = identity) {
  list(
    bslib::nav_panel("Command", shiny::tags$div(class = "tb-preview-view", shiny::uiOutput(ns("command")))),
    bslib::nav_panel("Settings", shiny::tags$div(class = "tb-preview-view", shiny::uiOutput(ns("settings"))))
  )
}

#' The value's tab row: its views, then Command and Settings
#'
#' @param panels The value's views, as `bslib::nav_panel()`s.
#' @param tabs_for A function of the row's titles, giving the tab to select
#'   (the last one picked), or `NULL` for the first.
#' @noRd
value_tabs <- function(panels = list(), tabs_for = function(titles) NULL, ns = identity, own_tabs = target_tabs(ns)) {
  panels <- c(panels, own_tabs)
  titles <- vapply(panels, nav_title, "")
  selected <- tabs_for(titles)
  do.call(bslib::navset_underline, c(
    list(id = ns("value_tab"), selected = if (isTRUE(selected %in% titles)) selected),
    panels
  ))
}

#' The tab the user last picked, across the cards of targets
#'
#' A card without it, or any card before a pick, falls back to its first
#' tab, which the browser then reports as selected: that one report isn't a
#' pick, the user's next are (#241, #453).
#' @return A list: `picked(title)`, for each tab the browser reports; and
#'   `tabs_for(titles)`, for value_tabs(), the tab to select.
#' @noRd
tab_memory <- function() {
  kept <- NULL
  fallback <- NULL
  list(
    picked = function(title) {
      ignore <- identical(title, fallback)
      fallback <<- NULL
      if (!ignore) kept <<- title
      invisible()
    },
    tabs_for = function(titles) {
      fallback <<- if (is.null(kept) || !kept %in% titles) titles[1]
      kept
    }
  )
}

nav_title <- function(panel) as.character(panel$attribs$`data-value` %||% "")

#' Command and Settings in a card of their own, for a target without a
#' value to show: the same place as beside a value
#' @noRd
target_tabs_card <- function(tabs_for = function(titles) NULL, ns = identity) {
  bslib::card(class = "tb-preview tb-target-tabs", value_tabs(tabs_for = tabs_for, ns = ns))
}

#' A target's command, highlighted and copyable, for its Command tab
#' @noRd
command_ui <- function(command) {
  command <- unname(command)
  if (length(command) != 1 || is.na(command) || !nzchar(command)) {
    return(shiny::p(class = "tb-preview-note", "Its command isn't known yet."))
  }
  code_block("As it runs, from tar_manifest()", "command", command)
}

#' A target's settings, for its Settings tab
#'
#' Every setting it has, those that differ from targets' defaults
#' (`setting_defaults`) in bold; a note when it runs on a worker but the
#' main process stores or retrieves its value.
#' @param row Its row of target_settings().
#' @noRd
settings_ui <- function(row) {
  unknown <- shiny::p(class = "tb-preview-note", "Its settings aren't known yet.")
  if (is.null(row) || nrow(row) != 1) return(unknown)
  fields <- setdiff(names(row), "name")
  values <- vapply(fields, function(f) as.character(row[[f]][[1]]), character(1))
  shown <- fields[!is.na(values) & nzchar(values)]
  if (!length(shown)) return(unknown)
  changed <- function(f) is.na(setting_defaults[[f]]) || !identical(values[[f]], setting_defaults[[f]])
  rows <- lapply(shown, function(f) {
    # A CAS is 240 characters or more of encoded code (#674).
    value <- shiny::tags$code(if (identical(f, "repository")) repository_name(values[[f]]) else values[[f]])
    shiny::tags$tr(shiny::tags$th(f), shiny::tags$td(if (changed(f)) shiny::tags$strong(value, .noWS = "inside") else value))
  })
  main <- intersect(c("storage", "retrieval"), shown[values[shown] %in% "main"])
  note <- if (length(main) && !identical(unname(values["deployment"]), "main")) {
    sprintf(
      "It runs on a worker, but the main process %s its value (%s main): with a slow network file system, a large value makes it slow.",
      paste(c(storage = "writes", retrieval = "reads")[main], collapse = " and "),
      paste(main, collapse = " and ")
    )
  }
  shiny::tags$div(
    class = "tb-settings",
    shiny::tags$table(class = "tb-settings-table", shiny::tags$tbody(rows)),
    if (!is.null(note)) shiny::tags$p(class = "tb-preview-note", note)
  )
}

#' Reproduce and debug-run code for a target, in a section
#'
#' reproduce_code() and debug_run_block(), for any target: one that errored
#' or warned, or one that runs but may give a wrong value. A branch's inputs
#' are slices of its upstream targets: its workspace loads them, or, without
#' one, the code that cuts each slice (`slices`, #332); when neither is known,
#' it gets the debug run alone.
#' @param name The target, or the branch.
#' @param run The target the debug run builds: the branch's pattern.
#' @param open Whether it starts open: closed, but for a problem (#387).
#' @param note Why it has no Reproduce yet (unbuilt_note()), said in its place.
#' @param slices A branch without a workspace: branch_slices(), or NULL.
#' @param stale Whether its workspace is stale (workspaces_now(), #512).
#' @param toggle_input An input that gets `list(value = name, open)` when
#'   the user opens or closes it (send_on_toggle()), to keep that through a
#'   rebuild.
#' @param title Its title: "Debug", or for a branch "Debug" and the branch's
#'   label (#565).
#' @noRd
debug_ui <- function(name, run = name, command = NULL, inputs = character(), seed = NULL,
                     workspace = FALSE, stale = FALSE, branch = FALSE, note = NULL, slices = NULL, running = FALSE,
                     script = NULL,
                     store = NULL, dir = NULL, run_block = NULL, profile_block = NULL,
                     open = FALSE, toggle_input = NULL, title = NULL) {
  if (length(command) != 1 || is.na(command)) command <- NULL
  details <- fold(
    title %||% "Debug",
    class = "tb-command tb-fold-muted tb-debug", open = open,
    if (!is.null(note)) {
      shiny::tags$p(class = "tb-preview-note", note)
    } else if (!branch || workspace || !is.null(slices)) {
      code_block("Reproduce", "reproduce",
                 reproduce_code(name, command, workspace, inputs, seed, script = script, store = store, dir = dir,
                                slices = slices, stale = stale))
    },
    run_block %||% debug_run_block(name, running, script, run = run, store = store, dir = dir),
    profile_block
  )
  if (is.null(toggle_input)) details else send_on_toggle(details, toggle_input, name)
}

#' Why a target with no record has no Reproduce yet, or NULL when it can
#' have one: a pattern's branches, and its inputs, must be built first (#277).
#' @param unbuilt Its inputs with no record.
#' @noRd
unbuilt_note <- function(pattern, unbuilt) {
  if (pattern) return("Its branches don't exist until it runs: Debug run builds the pattern.")
  if (length(unbuilt)) {
    sprintf("Reproduce loads its inputs, and %s %s built yet: Debug run builds them first.",
            paste(unbuilt, collapse = ", "), if (length(unbuilt) == 1) "isn't" else "aren't")
  }
}

#' Whether the Value pane offers Reproduce and Debug run: for a target, not
#' a function or global object the canvas shows with `targets_only = FALSE`
#' @noRd
debuggable <- function(nodes, name) {
  !("type" %in% names(nodes) && any(nodes$type[nodes$id %in% name] %in% c("function", "object")))
}

#' A target's build times in tar_meta(): `own`, its record's, and `latest`,
#' its or its branches' latest; NA when unknown
#' @noRd
build_times <- function(meta, name) {
  out <- list(own = NA, latest = NA)
  if (is.null(meta) || is.null(name) || !"time" %in% names(meta)) return(out)
  out$own <- meta$time[meta$name %in% name][1]
  parent <- if ("parent" %in% names(meta)) meta$parent else NA_character_
  times <- meta$time[meta$name %in% name | parent %in% name]
  times <- times[!is.na(times)]
  if (length(times)) out$latest <- max(times)
  out
}

# The note on a folded family's node (#606): the node is its first target,
# `name`, 1 of the family's; links show the others, which unfolds it.
# `folded`: the widget's folded_nodes, `list(<id> = list(name, members))`.
#' @noRd
folded_ui <- function(name, folded, ns = identity) {
  entry <- folded[[name]]
  if (is.null(entry)) return(NULL)
  members <- as.character(unlist(entry$members))
  others <- setdiff(members, name)
  shiny::tags$p(
    class = "tb-rule tb-folded-note",
    sprintf(
      "%s is 1 of %s's %d targets, folded into one node on the graph%s",
      name, as.character(unlist(entry$name)), length(members), if (length(others)) ". The others: " else "."
    ),
    lapply(others, function(id) {
      shiny::tags$button(
        type = "button", class = "tb-input-link btn btn-link btn-sm p-0 me-2", `data-target` = id, id
      ) |>
        send_on_click(ns("target_link"), id)
    })
  )
}
