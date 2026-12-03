# Small stand-ins for targets::tar_visnetwork()$x$nodes / $edges.
fake_nodes <- function(ids = c("raw", "model", "report"),
                       status = c("uptodate", "dispatched", "outdated")) {
  data.frame(
    name = ids, type = "stem", description = NA_character_, status = status,
    seconds = NA_real_, bytes = NA_real_, branches = NA_integer_,
    label = ids, color = "#78B7C5", id = ids, level = seq_along(ids),
    shape = "dot"
  )
}

fake_edges <- function(from = c("raw", "model"), to = c("model", "report")) {
  data.frame(from = from, to = to, arrows = rep("to", length(from)))
}

# Writes a tiny pipeline into a temporary directory that becomes the working
# directory until the calling test ends. Returns the directory.
local_pipeline <- function(make = FALSE, .env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = .env)
  writeLines(
    c(
      "library(targets)",
      "list(tar_target(a, 1), tar_target(b, a + 1), tar_target(c, b * 2))"
    ),
    file.path(dir, "_targets.R")
  )
  withr::local_dir(dir, .local_envir = .env)
  if (make) targets::tar_make(reporter = "silent")
  dir
}

# app_server() for the pipeline in the working directory, with its shared
# poller killed when the calling test ends.
local_app_server <- function(.env = parent.frame()) {
  metadata <- targets::tar_visnetwork(targets_only = TRUE)$x
  server <- app_server(metadata, "_targets.R")
  withr::defer(backend_of(server)$stop_poller(), envir = .env)
  server
}

# board_server()'s arguments, for the pipeline in the working directory:
# testServer(board_server, args = ...) reaches the board's own reactives,
# board() or data$running(). Its backend is started, and its poller killed
# when the calling test ends.
local_board_args <- function(.env = parent.frame()) {
  metadata <- targets::tar_visnetwork(targets_only = TRUE)$x
  backend <- board_backend("_targets.R", targets_only = TRUE)
  withr::defer(backend$stop_poller(), envir = .env)
  backend$start_once()
  list(backend = backend, metadata = metadata, script = "_targets.R", color_mode = shiny::reactive("light"))
}

# The backend (board_backend()) of a server from app_server(), and its poller.
backend_of <- function(server) environment(server)$backend
poller_of <- function(server) backend_of(server)$poller

# Gives each file a modification time of its own, later than any before:
# file times can have a second's resolution, so a file rewritten within the
# second may keep its time, and the app would miss the change. In place of
# Sys.sleep(1.1) before the write (#283).
touch_later <- local({
  ahead <- 0
  function(...) {
    ahead <<- ahead + 2
    for (path in c(...)) Sys.setFileTime(path, Sys.time() + ahead)
    invisible()
  }
})

# The store's records, rewritten by tar_make() or tar_invalidate().
touch_records <- function(store = "_targets") {
  touch_later(Filter(file.exists, file.path(store, "meta", c("meta", "progress"))))
}

wait_for <- function(condition, timeout = 30) {
  deadline <- Sys.time() + timeout
  while (!condition()) {
    if (Sys.time() > deadline) stop("Timed out waiting for condition")
    Sys.sleep(0.25)
  }
  invisible(TRUE)
}

# The real board in headless Chrome, for the pipeline in `dir`: or, with
# `app`, the lines of another app.R. Skips when Chrome or shinytest2 is
# missing. Uses the installed targetsboard.
# `...` goes to the driver, e.g. `width = 700` for a narrow window.
local_board_app <- function(dir, name, app = "targetsboard::tar_board_app()", ..., .env = parent.frame()) {
  skip_on_cran()
  skip_if_not_installed("shinytest2")
  skip_if_not_installed("chromote")
  skip_if(is.null(chromote::find_chrome()), "Chrome not found")
  writeLines(app, file.path(dir, "app.R"))
  # Slow CI runners can take over a minute to start Chrome and the app.
  app <- new_app_driver(dir, name = name, load_timeout = 120 * 1000, ...)
  withr::defer(app$stop(), envir = .env)
  app
}

# Reloads the board's page and waits for the new one, connected (#447):
# location.reload() returns before the page goes, so a wait right after it
# can pass on the old page, and the next one throws on a half-built one.
reload_board <- function(app, timeout = 30000) {
  app$run_js("window.tbOldPage = true; location.reload();")
  app$wait_for_js(
    "window.tbOldPage === undefined && window.Shiny?.shinyapp?.isConnected() === true",
    timeout = timeout
  )
}

# How long a browser test waits for a value preview, in ms: the first one in
# a fresh app reads the store and loads packages, which took over
# shinytest2's default 4 s on a CI runner.
preview_timeout <- 20000

# Waits until the board has read the script once (#436): why targets are
# outdated, their kinds and crew's workers come with the poller's first
# result, which a slow runner gives well after the graph is drawn.
wait_script_read <- function(app, timeout = 60000) {
  app$wait_for_js("document.querySelector('.tb-script-read') !== null", timeout = timeout)
}

# JS: whether the value preview shows target `id`'s value, in its frame.
preview_of <- function(id) {
  sprintf(
    "(() => { const n = document.querySelector('.tb-preview-name'); return n !== null && n.textContent === '%s' && document.querySelector('.tb-preview-printed') !== null; })()",
    id
  )
}

# JS for the board's node of target `id`.
node_js <- function(id) sprintf("document.querySelector(\".react-flow__node[data-id='%s']\")", id)

# Presses a key in the page as a person would: a synthetic KeyboardEvent
# doesn't reach React Flow's key handling, a DevTools key event does.
press_key <- function(app, key, code = c(Backspace = 8, Delete = 46, Escape = 27)[[key]]) {
  chrome <- app$get_chromote_session()
  for (type in c("rawKeyDown", "keyUp")) {
    chrome$Input$dispatchKeyEvent(type = type, key = key, code = key, windowsVirtualKeyCode = code)
    Sys.sleep(0.3)
  }
}

# app.R lines for a bare app with just the widget, as "dag", with the
# given targetsboard() arguments: to test the widget outside the board.
widget_app <- function(args = "") {
  c(
    "library(shiny)",
    "net <- targets::tar_visnetwork(targets_only = TRUE)$x",
    sprintf(
      "ui <- fluidPage(targetsboard::targetsboard('dag', net$nodes, net$edges, height = '500px'%s))",
      if (nzchar(args)) paste0(", ", args) else ""
    ),
    "server <- function(input, output, session) {}",
    "shinyApp(ui, server)"
  )
}

# Sends a message to the widget as Shiny would, e.g. "targetsboard:options".
send_widget_message <- function(app, type, detail) {
  app$run_js(sprintf(
    "window.dispatchEvent(new CustomEvent('%s', {detail: %s}))",
    type, jsonlite::toJSON(detail, auto_unbox = TRUE)
  ))
}

# A pipeline of `n` targets in a chain, t1 to tn, in the working directory.
local_chain_pipeline <- function(n, .env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = .env)
  commands <- c("1", paste0("t", seq_len(n - 1)))
  writeLines(
    c(
      "library(targets)",
      "list(",
      paste0("  tar_target(t", seq_len(n), ", ", commands, ")", collapse = ",\n"),
      ")"
    ),
    file.path(dir, "_targets.R")
  )
  withr::local_dir(dir, .local_envir = .env)
  dir
}

# Fires a mouse event ("dblclick", "contextmenu") on the node of target `id`,
# at its centre, as React sees a real one.
mouse_event <- function(app, id, type) {
  app$run_js(sprintf(
    "const n = %s; const r = n.getBoundingClientRect();
     n.dispatchEvent(new MouseEvent('%s', {bubbles: true, cancelable: true, button: %d,
       clientX: r.x + r.width / 2, clientY: r.y + r.height / 2}));",
    node_js(id), type, if (type == "contextmenu") 2L else 0L
  ))
}

# Closes the open modal with its Cancel button. Bootstrap ignores a hide while
# the modal is still fading in, which a test can click into: on CI's faster
# runners it did, and the modal stayed open. So click until it is gone.
dismiss_modal <- function(app, attempts = 10) {
  for (i in seq_len(attempts)) {
    app$run_js(
      "const b = document.querySelector('.modal-footer [data-bs-dismiss], .modal-footer [data-dismiss]');
       if (b) b.click();"
    )
    closed <- tryCatch({
      app$wait_for_js("document.querySelector('.modal-dialog') === null", timeout = 1000)
      TRUE
    }, error = function(e) FALSE)
    if (closed) return(invisible())
  }
  stop("The modal did not close.")
}

# Starts a shinytest2 app. When test files run in parallel, several start
# Chrome at once, and chromote's 10 s limits can pass: for Chrome to start
# (the chromote.timeout option, read when Chrome launches) and for each
# command, such as the first page load (the Chromote object's
# default_timeout). Both get a minute. A test that hangs still fails, a
# minute later. Waits (wait_for_js() and the like) default to 20 s, not
# 4 s: macOS CI runners are often slower than that.
new_app_driver <- function(..., timeout = 20000) {
  withr::local_options(chromote.timeout = 60)
  chrome <- chromote::default_chromote_object()
  chrome$default_timeout <- 60
  shinytest2::AppDriver$new(..., timeout = timeout)
}

# Waits until no CSS transition runs on the page: a colour measured mid-fade
# (a mode switch fades Bootstrap's buttons over 0.15s) is neither mode's.
# Spinners are animations, not transitions: they don't count.
wait_for_settled <- function(app, timeout = 10000) {
  app$wait_for_js(
    "document.getAnimations().filter(a => a instanceof CSSTransition).length === 0",
    timeout = timeout
  )
}

# Waits until the widget follows the page's mode: it learns it from the
# server, a round trip after the page's switch.
wait_for_widget_mode <- function(app, mode, timeout = 10000) {
  app$wait_for_js(sprintf(
    "document.querySelector('.reactflow-wrapper').classList.contains('tb-dark') === %s",
    if (mode == "dark") "true" else "false"
  ), timeout = timeout)
}

# script_server()'s arguments, with a real backend (its poller stopped at the
# end) and the poller's graphs, script errors and runs as reactiveVals.
script_args <- function(script = "_targets.R", .env = parent.frame()) {
  backend <- board_backend(script, targets_only = TRUE)
  withr::defer(backend$stop_poller(), envir = .env)
  list(
    backend = backend,
    metadata = list(nodes = fake_nodes(), edges = fake_edges()),
    script = script,
    poller_board = shiny::reactiveVal(NULL),
    script_error = shiny::reactiveVal(NULL),
    running = shiny::reactiveVal(FALSE)
  )
}

# A folder with three projects: main (_targets.R), a (a.R, store_a), and b
# (b.R, store_b, inheriting a's other settings). TAR_PROJECT unset, and put
# back as it was at the end.
local_projects <- function(.env = parent.frame()) {
  dir <- local_pipeline(.env = .env)
  writeLines(c("library(targets)", "list(tar_target(a1, 1))"), "a.R")
  writeLines(c("library(targets)", "list(tar_target(b1, 2), tar_target(b2, b1))"), "b.R")
  writeLines(
    c("a:", "  script: a.R", "  store: store_a", "b:", "  inherits: a", "  script: b.R", "  store: store_b"),
    "_targets.yaml"
  )
  withr::local_envvar(TAR_PROJECT = NA, .local_envir = .env)
  dir
}

# Whether targets, in a fresh process, still sees the store's lock as held:
# it matches the recorded start time to the microsecond, and on a CI VM whose
# clock is still being set, two processes can disagree on it (#466).
lock_seen_by_targets <- function(store = "_targets") {
  info <- targets::tar_process(store = store)
  pid <- as.integer(info$value[info$name == "pid"])
  now <- callr::r(function(pid) targets:::time_stamp_pid(pid), list(pid = pid))
  identical(now, info$value[info$name == "created"])
}

# wait() as is; on a timeout, a skip when targets no longer sees the lock.
wait_for_lock_refusal <- function(wait, store = "_targets") {
  tryCatch(wait, error = function(e) {
    if (!lock_seen_by_targets(store)) testthat::skip("targets doesn't see the lock here: its holder's start time reads differently from another process")
    stop(e)
  })
}

# preview_server()'s arguments, for the pipeline in the working directory.
preview_args <- function(.env = parent.frame()) {
  backend <- board_backend("_targets.R", targets_only = TRUE)
  withr::defer(backend$stop_poller(), envir = .env)
  list(
    backend = backend,
    focused = shiny::reactiveVal(NULL),
    open_request = shiny::reactiveVal(NULL),
    board = shiny::reactiveVal(list(x = targets::tar_visnetwork(targets_only = TRUE)$x)),
    running = shiny::reactiveVal(FALSE),
    tar_meta = shiny::reactiveVal(targets::tar_meta()),
    methods = shiny::reactiveVal(0)
  )
}
