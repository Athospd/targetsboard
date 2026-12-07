#' Launch the targets board
#'
#' `tar_board()` starts the board in a background R process and returns at
#' once, so your session stays free to run `tar_make()` and friends while the
#' board follows along. `tar_board_app()` returns the board as a Shiny app
#' object instead, to run in the foreground or deploy.
#'
#' Like `targets::tar_watch()`, the board needs no arguments: it shows the
#' pipeline of the current project, with the script and store set in its
#' configuration (`_targets.R` and `_targets/` unless `_targets.yaml`, or the
#' `TAR_CONFIG` and `TAR_PROJECT` environment variables, say otherwise). The
#' graph comes from the script: the store only records the targets' statuses.
#' Without a script yet, the board starts empty and draws the pipeline once the
#' script appears.
#'
#' Also like `targets::tar_watch()`, `tar_board()` serves the board on a random
#' free port, waits until it is up, opens it in your browser and prints its
#' url.
#'
#' @section Projects:
#' A `_targets.yaml` can define several projects, each with its own script
#' and store, and the `TAR_PROJECT` environment variable chooses one
#' (`"main"` unless set): see the targets manual's chapter on projects. The
#' board starts on that project, or on `project`, and a Project field left of
#' the Script field switches it, when `_targets.yaml` has more than one
#' project or the board isn't on `"main"`. Loading another project's script
#' switches to that project too. The board's project is its own: your R
#' session's `TAR_PROJECT` is never changed, and the Script tab gives the
#' line to make it follow.
#'
#' @section Large pipelines:
#' The page keeps every target on the graph in memory, so very large graphs
#' can make the browser slow or crash the tab. When a script loaded from the
#' Script field has more than 500 targets on its graph, the board asks
#' before drawing it, and Cancel keeps the current graph. Set the limit with
#' `options(targetsboard.confirm_nodes = )` before starting the board, e.g.
#' `Inf` never to ask.
#'
#' @section Runs:
#' Run uses [targets::tar_make()], unless the script sets up future
#' (`future::plan()`) or clustermq (`options(clustermq.scheduler = )`): then
#' [targets::tar_make_future()] or [targets::tar_make_clustermq()], and the
#' run summary says which. Their workers are a literal `workers =` in the
#' `plan()` call, or 1; set them with `options(targetsboard.workers = )`.
#' The script is read for these calls, never run.
#'
#' @section Your editor:
#' Started from RStudio, Positron (with the rstudioapi package) or VS Code's
#' terminal (with its `code` command), a target's right-click menu has "Open
#' in editor": its `tar_*()` call, or a function's definition, in the script
#' or the `R/` folder, opened at its line. The board runs in the background,
#' so it asks this session to open it: this works while the session is idle
#' at its prompt (it needs the later package). Without an editor, the menu
#' has no such item.
#'
#' @section Value previews:
#' A double-click on a target opens its value in a frame, with a tab per view
#' of it and a last tab with what `print()` shows. A class gets its own views
#' with a [tar_board_preview()] method, from a package or from the project's
#' `_targetsboard.R`. A value larger than 100 MB in the store is read only
#' when asked; set the limit with `options(targetsboard.preview_bytes = )`.
#'
#' @section Profiling:
#' The Value pane's Debug section can profile a target with profvis: re-run
#' it once, with its inputs from the store, in a background process, and
#' open its flame graph. It's off by default: a switch there turns it on for
#' the session, and `options(targetsboard.profile = TRUE)` turns it on from
#' the start. The section also gives the code, to run in the console.
#' The manual's performance advice that fits your targets shows as hints;
#' `options(targetsboard.hints = FALSE)` turns them off.
#'
#' @section Themes:
#' The board's look is the "Targets board" theme. A few Bootstrap themes
#' from Bootswatch, checked for readable text in light and dark mode, can
#' replace it: pick one in the top bar, and the browser remembers it. A dark
#' theme, such as Darkly, keeps the page in dark mode and hides the switch.
#' To start the board with a theme, whatever the browser remembers, set
#' `options(targetsboard.theme = )` to its name, e.g. `"Cosmo"`.
#'
#' A theme of your own: set the option to a Bootstrap 5
#' [bslib::bs_theme()], e.g. `bslib::bs_theme(version = 5, primary =
#' "#7b2cbf")`, or your project's brand,
#' `bslib::bs_theme(version = 5, brand = "_brand.yml")` (with the `brand.yml`
#' package). It comes first in
#' the picker as "Your theme", and the board takes its colours from it. The
#' board's own themes are checked for readable text everywhere; yours only
#' warns when its page text reads under 4.5:1 on its background.
#'
#' @section Files it writes:
#' Outside your session's temporary folder, the board writes only in the
#' store's `user/` folder (`_targets/user/`), which targets leaves to its
#' users, and only once the store exists:
#' - `targetsboard_layout.json`: where you left the targets on the graph,
#'   and the view, so the board opens as you left it;
#' - `targetsboard_settings.json`: whether each script was last drawn with
#'   its functions and globals;
#' - `targetsboard_session.json`: the running board's address and process,
#'   for [tar_board_state()]. A board opened before the store exists
#'   writes it once the first run makes the store. It stays after the board
#'   stops, read as closed.
#'
#' Run, Stop and Invalidate change the store as `targets::tar_make()` and
#' `targets::tar_invalidate()` do, and only when you click them.
#'
#' @param script Path to the targets script. Defaults to the project's, as
#'   `targets::tar_config_get("script", project = project)` gives it. A Quarto
#'   or R Markdown document (`.qmd`, `.Rmd`) is a pipeline written as one:
#'   the board loads it through `tarchetypes::tar_tangle()`, which needs the
#'   parsermd package.
#' @param port Port to serve the board on. Defaults to the `shiny.port` option
#'   or, without one, 8765: a fixed port, so the browser keeps the board's
#'   settings (theme, mode, legend) from one start to the next. When 8765 is
#'   in use, often by a board already running, the next free port up from
#'   it. A port you give that is in use is an error.
#' @param host Host to serve the board on. Defaults to the `shiny.host` option
#'   or, without one, `"127.0.0.1"`: only your own machine can reach it.
#' @param browse Open the board in your browser once it is up.
#' @param verbose Show a spinner while the board starts, and print its url.
#' @param targets_only Show only targets, without functions and globals, at
#'   first: the board's "Functions and globals" switch draws them, or not,
#'   and remembers it per script in the store. `NULL`, the default, is as
#'   the switch was left for `script`, else `TRUE`.
#' @param metadata Optional: `targets::tar_visnetwork()$x` for the first
#'   render. Computed from `script` when `NULL`, and empty when there is no
#'   script yet.
#' @param options Passed on to [shiny::shinyApp()], e.g. `list(port = 8080)`.
#' @param scripts Optional: other targets scripts to switch to, offered in the
#'   board's Script field. The field lists them under `script` and filters
#'   them as you type; only these can be chosen. Pick one and press Load.
#' @param project The project of `_targets.yaml` to start on. Defaults to
#'   the `TAR_PROJECT` environment variable, or `"main"`.
#' @param store Path to the data store, as `targets::tar_make(store = )`
#'   takes it. Defaults to the project's, from `_targets.yaml`. Every part
#'   of the board reads it, and the runs it starts write to it (#531).
#' @param ... Passed on to [targets::tar_visnetwork()] on every redraw of
#'   `script`'s graph, e.g. `names = starts_with("model")`, `allow`,
#'   `exclude`, `shortcut = TRUE`, `degree_from`. tidyselect expressions are
#'   kept as written. Another script loaded from the board is drawn whole.
#'   Anything `tar_visnetwork()` doesn't take is an error.
#'
#' @return `tar_board()`: the background process, a [callr::r_bg()] object,
#'   invisibly. Use `$is_alive()` and `$kill()` on it, read the board's log
#'   with `readLines(app$get_output_file())`, and reopen the board with
#'   `browseURL(attr(app, "url"))`.
#'   `tar_board_app()`: a [shiny::shinyApp()] object.
#'
#' @examples
#' if (interactive()) {
#' app <- tar_board()                 # opens the board in your browser
#' targets::tar_make()                # the board follows along
#' browseURL(attr(app, "url"))        # reopen it after closing the tab
#' app$kill()
#'
#' # switch between scripts from the board's Script field:
#' tar_board(scripts = c("_targets.R", "pipelines/other.R"))
#'
#' # or in the foreground:
#' shiny::runApp(tar_board_app())
#' }
#' @export
tar_board <- function(script = targets::tar_config_get("script", project = project),
                      port = getOption("shiny.port"),
                      targets_only = NULL, metadata = NULL,
                      host = getOption("shiny.host", "127.0.0.1"),
                      browse = TRUE, verbose = TRUE, scripts = NULL,
                      project = Sys.getenv("TAR_PROJECT", "main"), store = NULL, ...) {
  if (!nzchar(project)) project <- "main"
  check_project(project) # in your session, before anything starts
  config <- board_config(store, project) # what this session reads below
  # A pipeline written as a document: through a script that tangles it (#136).
  if (is_tangle_document(script)) script <- tangle_script(script)
  script_choices(script, scripts) # check them in your session
  chosen <- is.null(port) # by us, so another one will do
  if (chosen) port <- board_port(host)
  # Else the background board dies at once on "address already in use" and
  # the page at the port is whatever was there, often an older board.
  # One we chose was free a moment ago: a board that loses it moves on, below.
  if (!chosen && port_in_use(port, host)) {
    stop(
      "Port ", port, " is already in use, maybe by a board you started before: ",
      "`$kill()` it, or pick another `port`.",
      call. = FALSE
    )
  }
  # Computed here, so that a broken script errors in your session at once.
  filters <- visnetwork_filters(...)
  # A bad switch option errors here, in your session, not in the board (#636).
  switches <- board_switches()
  targets_only <- targets_only %||% switches$targets_only %||% with_config(config, saved_targets_only(script, project))
  if (is.null(metadata)) metadata <- with_config(config, with_project(project, initial_metadata(script, targets_only, filters)))
  board_theme_option() # an unknown theme errors here, not in the board

  log_file <- tempfile("targetsboard_", fileext = ".log")
  # Your IDE, if any: the board asks this session to open definitions in it.
  opener <- editor_opener()
  editor <- if (!is.null(opener) && requireNamespace("later", quietly = TRUE)) {
    tempfile("targetsboard_editor_", fileext = ".rds")
  }
  start_board <- function(port) callr::r_bg(
    \(metadata, script, scripts, project, store, host, port, targets_only, dev, confirm_nodes, preview_bytes, theme,
      profile, workers, hints, filters, editor, url, switches) {
      options(switches)
      options(
        targetsboard.url = url,
        targetsboard.dev = dev, targetsboard.confirm_nodes = confirm_nodes,
        targetsboard.preview_bytes = preview_bytes, targetsboard.theme = theme,
        targetsboard.editor = editor, targetsboard.profile = profile,
        targetsboard.workers = workers, targetsboard.hints = hints
      )
      # The filters as arguments again: values, or expressions for tidyselect.
      print(do.call(targetsboard::tar_board_app, c(list(
        script = script,
        scripts = scripts,
        project = project,
        store = store,
        targets_only = targets_only,
        metadata = metadata,
        options = list(host = host, port = port)
      ), filters)))
    },
    args = list(
      metadata = metadata,
      script = script,
      scripts = scripts,
      project = project,
      store = store,
      host = host,
      port = port,
      targets_only = targets_only,
      dev = board_dev_mode(),
      confirm_nodes = confirm_nodes_limit(),
      preview_bytes = preview_bytes_limit(),
      theme = getOption("targetsboard.theme"),
      profile = isTRUE(getOption("targetsboard.profile")),
      workers = getOption("targetsboard.workers"),
      hints = hints_on(),
      filters = filters,
      editor = editor,
      url = board_url(host, port),
      switches = switch_options(switches)
    ),
    supervise = TRUE,
    poll_connection = TRUE,
    stdout = log_file,
    stderr = "2>&1"
  )
  # A board just stopped can still hold a free-looking port: one we chose,
  # we move past (#465).
  for (attempt in 1:10) {
    bg_process <- start_board(port)
    url <- board_url(host, port)
    attr(bg_process, "url") <- url
    # Where tar_board_state() finds it, from any R process (#286).
    with_config(config, with_project(project, {
      write_board_session(bg_process$get_pid(), url, script, project, targets::tar_config_get("store"))
    }))
    # Always: the url it prints must answer, with or without a browser (#391).
    up <- tryCatch(wait_for_board(bg_process, host, port, log_file, verbose), error = identity)
    if (!inherits(up, "error")) break
    taken <- file.exists(log_file) && any(grepl("address already in use", readLines(log_file, warn = FALSE)))
    if (!chosen || !taken || attempt == 10) stop(up)
    cli::cli_inform("Port {port} was taken as the board started: using {port + 1L}.")
    port <- port + 1L
  }
  if (!is.null(editor)) editor_bridge(editor, opener, alive = bg_process$is_alive)
  if (browse) open_url(url)
  if (verbose) {
    cli::cli_ul()
    cli::cli_li("url: {.url {url}}")
    cli::cli_li("log: {.path {log_file}}")
    # A run mode on from an option: said once, as it changes the board's runs.
    modes <- switch_run_modes(switches)
    if (length(modes)) cli::cli_li("runs from the board {modes}, from {.code options()}")
    cli::cli_end()
  }
  invisible(bg_process)
}

#' The board's default port: 8765, or the next free one (#465)
#'
#' Fixed rather than random: the browser keeps the board's settings in
#' localStorage, which is per address, port included.
#' @return An integer port; says so when 8765 was in use.
#' @noRd
board_port <- function(host = "127.0.0.1", first = 8765L, tries = 10L) {
  for (port in first + seq_len(tries) - 1L) {
    if (port_in_use(port, host)) next
    if (port != first) cli::cli_inform("Port {first} is in use, maybe by another board: using {port}.")
    return(port)
  }
  port <- targets::tar_random_port()
  cli::cli_inform("Ports {first} to {first + tries - 1L} are in use: using {port}.")
  port
}

# The address to browse: a board listening on every interface is reached
# through this machine's own address.
board_url <- function(host, port) {
  if (host %in% c("0.0.0.0", "::")) host <- "127.0.0.1"
  paste0("http://", host, ":", port)
}

#' Wait until the board answers on its port
#'
#' Spin until the app serves its page, not only until the port takes
#' connections (as `targets::tar_watch()` does): a socket alone once let
#' the first page be refused (#391). Fail with the board's log if its
#' process dies first.
#' @noRd
wait_for_board <- function(process, host, port, log_file, verbose = TRUE) {
  spinner <- cli::make_spinner(template = "{spin} Starting the board")
  url <- board_url(host, port)
  while (!(port_in_use(port, host) && board_answers(url, process$get_pid()))) {
    if (!process$is_alive()) {
      if (verbose) spinner$finish()
      log <- if (file.exists(log_file)) readLines(log_file, warn = FALSE)
      stop(
        "The board stopped before it was up. Its log:
",
        paste(utils::tail(log, 20), collapse = "
"),
        call. = FALSE
      )
    }
    if (verbose) spinner$spin()
    Sys.sleep(0.05)
  }
  if (verbose) spinner$finish()
  invisible(TRUE)
}

# Whether the board at `url` serves a page: an HTTP request that succeeds
# within ten seconds: the first one waits while the app starts. With `pid`,
# the page must come from that process: a board just stopped can still answer
# on the port its successor is about to take (#465).
board_answers <- function(url, pid = NULL) {
  old <- options(timeout = 10)
  on.exit(options(old))
  con <- tryCatch(suppressWarnings(url(url, open = "rb")), error = function(e) NULL)
  if (is.null(con)) return(FALSE)
  on.exit(close(con), add = TRUE)
  if (is.null(pid)) return(TRUE)
  page <- tryCatch(readLines(con, warn = FALSE), error = function(e) character())
  identical(board_page_pid(page), as.integer(pid))
}

# The pid in a board page's <meta name="targetsboard-pid">, or NA.
board_page_pid <- function(page) {
  found <- regmatches(page, regexpr('name="targetsboard-pid" content="[0-9]+"', page))
  if (!length(found)) return(NA_integer_)
  as.integer(gsub("[^0-9]", "", found[[1]]))
}

# A seam for the tests: they can't mock utils::browseURL() itself.
open_url <- function(url) utils::browseURL(url)

#' The graph for the board's first render
#'
#' `targets::tar_visnetwork()$x` of the script, or an empty graph when there is
#' no script yet: the board then waits for one, as `targets::tar_watch()` does.
#' A script that exists but is broken still errors.
#' @noRd
# As the board's switch was left for `script`, in its project's store (#305).
saved_targets_only <- function(script, project) {
  !isTRUE(with_project(project, read_functions_shown(script)))
}

initial_metadata <- function(script, targets_only = TRUE, filters = list()) {
  if (!file.exists(script)) {
    message("No targets script at ", script, " yet: the board will draw it once it exists.")
    return(empty_metadata())
  }
  x <- do.call(targets::tar_visnetwork, c(list(script = script, targets_only = targets_only), filters))$x
  x$nodes <- add_families(clear_invalidated_errors(x$nodes, recorded_errors()), script)
  x
}

# tar_visnetwork()'s filters, as given to tar_board() or tar_board_app(), for
# each tar_visnetwork() of the poller, another process (#239). A named list,
# for do.call().
# - names, allow, exclude are tidyselect: a call stays an expression, its bare
#   names target names (`c(raw, data)`), with the caller's values inlined
#   where tidyselect reads them, in any_of(my_targets) or starts_with(prefix).
#   A bare variable is its value when that is a character vector.
# - The others (`shortcut = TRUE`, `degree_from = n`) are their values.
visnetwork_filters <- function(...) {
  quos <- rlang::enquos(...)
  # Not dropped without a word: `store` once went here, and the board read
  # another store than the one asked for (#531).
  given <- names(quos) %||% rep("", length(quos))
  if (any(!nzchar(given))) stop("The board's `...` take named arguments of targets::tar_visnetwork().", call. = FALSE)
  unknown <- setdiff(given, names(formals(targets::tar_visnetwork)))
  if (length(unknown)) {
    stop("`", unknown[1], "` isn't an argument of the board, nor of targets::tar_visnetwork().", call. = FALSE)
  }
  filters <- lapply(names(quos), function(arg) {
    quo <- quos[[arg]]
    expr <- rlang::quo_get_expr(quo)
    if (!arg %in% c("names", "allow", "exclude")) return(rlang::eval_tidy(quo))
    if (is.call(expr)) return(inline_selection(expr, rlang::quo_get_env(quo)))
    value <- tryCatch(rlang::eval_tidy(quo), error = function(e) NULL)
    if (is.character(value)) value else expr
  })
  stats::setNames(filters, names(quos))
}

# The arguments tidyselect evaluates, as values: any_of(x), starts_with(x), ...
inline_selection <- function(expr, env) {
  if (!is.call(expr)) return(expr)
  head <- expr[[1]]
  fun <- if (is.name(head)) as.character(head) else if (is.call(head) && length(head) == 3) as.character(head[[3]])
  if (isTRUE(fun %in% c("any_of", "all_of", "starts_with", "ends_with", "contains", "matches", "num_range"))) {
    for (i in seq_along(expr)[-1]) {
      if (!rlang::is_missing(expr[[i]]) && (is.name(expr[[i]]) || is.call(expr[[i]]))) expr[[i]] <- eval(expr[[i]], env)
    }
    return(expr)
  }
  for (i in seq_along(expr)[-1]) if (!rlang::is_missing(expr[[i]])) expr[[i]] <- inline_selection(expr[[i]], env)
  expr
}

# The shape of tar_visnetwork()$x, without targets.
empty_metadata <- function() {
  list(
    nodes = data.frame(
      id = character(), label = character(), description = character(),
      type = character(), status = character(), level = integer(),
      color = character()
    ),
    edges = data.frame(from = character(), to = character(), arrows = character())
  )
}

#' Is something already listening on this port?
#'
#' Tries to connect rather than to bind: on Windows, binding succeeds even
#' while another process listens on 127.0.0.1 at that port.
#' @noRd
port_in_use <- function(port, host = "127.0.0.1") {
  if (host %in% c("0.0.0.0", "::")) host <- "127.0.0.1"
  con <- tryCatch(
    suppressWarnings(socketConnection(host, port, open = "r+b", timeout = 1)),
    error = function(e) NULL
  )
  if (is.null(con)) return(FALSE)
  close(con)
  TRUE
}

#' @rdname tar_board
#' @export
tar_board_app <- function(script = targets::tar_config_get("script", project = project), targets_only = NULL,
                          metadata = NULL, options = list(), scripts = NULL,
                          project = Sys.getenv("TAR_PROJECT", "main"), store = NULL, ...) {
  if (!nzchar(project)) project <- "main"
  check_project(project)
  config <- board_config(store, project)
  script_choices(script, scripts)
  filters <- visnetwork_filters(...)
  targets_only <- targets_only %||% board_switches()$targets_only %||% with_config(config, saved_targets_only(script, project))
  if (is.null(metadata)) metadata <- with_config(config, with_project(project, initial_metadata(script, targets_only, filters)))

  shiny::shinyApp(
    # A function of the request: each page load opens the board with the
    # layout saved last, not the one there was when the app started.
    function(request) app_ui(metadata, script, layout = read_board_layout(), scripts = scripts),
    app_server(metadata, script, targets_only, scripts, project, filters),
    # The board's project, in the process that serves it, for as long as it
    # runs: then TAR_PROJECT is as it was, for a board run in your session.
    onStart = function() {
      old <- Sys.getenv("TAR_PROJECT", NA)
      set_active_project(project)
      # A store given as an argument: the board's config copy, for as long as
      # it serves; the Script tab still shows the author's file (#531).
      old_config <- Sys.getenv("TAR_CONFIG", NA)
      if (!is.null(config)) {
        options(targetsboard.config = user_config())
        Sys.setenv(TAR_CONFIG = config)
      }
      # Started by tar_board(): record the board once the store exists (#362).
      url <- getOption("targetsboard.url")
      if (!is.null(url)) record_board_later(url, script, project)
      shiny::onStop(function() {
        if (is.na(old)) Sys.unsetenv("TAR_PROJECT") else Sys.setenv(TAR_PROJECT = old)
        if (!is.null(config)) {
          options(targetsboard.config = NULL)
          if (is.na(old_config)) Sys.unsetenv("TAR_CONFIG") else Sys.setenv(TAR_CONFIG = old_config)
        }
      })
    },
    options = options
  )
}
