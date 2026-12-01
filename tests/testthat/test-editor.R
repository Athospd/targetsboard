# Open a target's definition in the editor (#189).

local_definitions <- function() {
  dir <- withr::local_tempdir(.local_envir = parent.frame())
  dir.create(file.path(dir, "R"))
  writeLines(c(
    "library(targets)",
    "tar_source()",
    "list(",
    "  tar_target(raw, read_data()),",
    "  tar_target(",
    "    clean,",
    "    tidy(raw)",
    "  ),",
    "  tarchetypes::tar_map(values = list(k = 1:2), tar_target(model, fit(clean, k))),",
    "  tar_target(name = 'quoted', 1)",
    ")"
  ), file.path(dir, "_targets.R"))
  writeLines(c("# helpers", "", "tidy <- function(x) {", "  x", "}", "read_data = function() 1"), file.path(dir, "R", "helpers.R"))
  dir
}

test_that("definition_location() finds a target's tar_*() call, and a function's definition", {
  dir <- local_definitions()
  script <- file.path(dir, "_targets.R")
  where <- function(name) definition_location(name, script)
  expect_equal(where("raw"), list(file = normalizePath(script, winslash = "/"), line = 4L))
  expect_equal(where("clean")$line, 5L) # the call, not the name's line
  expect_equal(where("quoted")$line, 10L)
  expect_equal(where("tidy"), list(file = normalizePath(file.path(dir, "R", "helpers.R"), winslash = "/"), line = 3L))
  expect_equal(where("read_data")$line, 6L)
})

test_that("definition_location() gives a tar_map() copy its template's line, and NULL when it can't tell", {
  dir <- local_definitions()
  script <- file.path(dir, "_targets.R")
  expect_equal(definition_location("model_1", script)$line, 9L)
  expect_null(definition_location("nowhere", script))
  expect_null(definition_location("raw", file.path(dir, "missing.R")))
  writeLines("list(tar_target(broken", file.path(dir, "bad.R"))
  expect_null(definition_location("broken", file.path(dir, "bad.R")))
})

test_that("definition_location() finds globals, and what a sourced file outside R/ defines (#414)", {
  dir <- withr::local_tempdir()
  dir.create(file.path(dir, "R"))
  dir.create(file.path(dir, "code"))
  writeLines(c(
    "library(targets)",
    "source(\"code/helpers.R\")",
    "threshold <- 5",
    "f_in_script <- function(x) { local_x <- 1; x + local_x }",
    "10 -> right_global",
    "assign(\"assigned\", 3)",
    "names(threshold) <- \"t\"",
    "list(tar_target(a, { in_command <- f_in_r(threshold); in_command }), tar_target(b, g_sourced(a)))"
  ), file.path(dir, "_targets.R"))
  writeLines("f_in_r <- function(x) x * 2", file.path(dir, "R", "f.R"))
  writeLines(c("# helpers", "g_sourced <- function(x) x - 1", "cfg = list(alpha = 0.05)"), file.path(dir, "code", "helpers.R"))
  writeLines("r_global <- 1", file.path(dir, "R", "globals.R"))
  script <- file.path(dir, "_targets.R")
  where <- function(name) definition_location(name, script)
  helpers <- normalizePath(file.path(dir, "code", "helpers.R"), winslash = "/")

  expect_equal(where("threshold"), list(file = normalizePath(script, winslash = "/"), line = 3L))
  expect_equal(where("right_global")$line, 5L)
  expect_equal(where("assigned")$line, 6L)
  expect_equal(where("r_global")$file, normalizePath(file.path(dir, "R", "globals.R"), winslash = "/"))
  expect_equal(where("g_sourced"), list(file = helpers, line = 2L))
  expect_equal(where("cfg"), list(file = helpers, line = 3L))
  # Still found as before: a target, a function in the script and in R/.
  expect_equal(where("a")$line, 8L)
  expect_equal(where("f_in_script")$line, 4L)
  expect_equal(where("f_in_r")$line, 1L)
  # Inside a function or a command, an assignment isn't a global.
  expect_null(where("local_x"))
  expect_null(where("in_command"))
})

test_that("the editor bridge opens what the board asks, in the session that has the editor", {
  skip_if_not_installed("later")
  requests <- tempfile()
  opened <- NULL
  stop_bridge <- editor_bridge(requests, open = function(file, line) opened <<- list(file, line), alive = function() TRUE)
  withr::defer(stop_bridge())
  request_editor(requests, "a.R", 3L)
  later::run_now(2) # the loop's next turn
  for (i in 1:20) if (is.null(opened)) later::run_now(0.5)
  expect_equal(opened, list("a.R", 3L))
  expect_false(file.exists(requests)) # taken
})

test_that("Open in editor is in the target menu only with an editor", {
  withr::local_options(targetsboard.editor = NULL)
  withr::local_envvar(TERM_PROGRAM = NA, POSITRON = NA) # no IDE in this test's session
  expect_false("open_editor" %in% vapply(board_options()$node_actions, `[[`, "", "id"))
  withr::local_options(targetsboard.editor = tempfile())
  expect_true("open_editor" %in% vapply(board_options()$node_actions, `[[`, "", "id"))
})

test_that("Open in editor, in the browser: the board asks the bridge for the target's line", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(", "  tar_target(a, 1),", "  tar_target(b, a + 1)", ")"), file.path(dir, "_targets.R"))
  requests <- normalizePath(tempfile("editor_", fileext = ".rds"), winslash = "/", mustWork = FALSE)
  app <- local_board_app(dir, "open-editor", sprintf(
    "options(targetsboard.editor = '%s'); targetsboard::tar_board_app()", requests
  ))
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='b']\") !== null", timeout = 30000)
  mouse_event(app, "b", "contextmenu")
  app$wait_for_js("document.querySelector(\".tb-node-menu [data-action='open_editor']\") !== null", timeout = 10000)
  expect_equal(app$get_text(".tb-node-menu [data-action='open_editor']"), "Open in editor")
  app$click(selector = ".tb-node-menu [data-action='open_editor']")
  for (i in 1:50) if (!file.exists(requests)) Sys.sleep(0.2)
  request <- readRDS(requests)
  expect_equal(basename(request$file), "_targets.R")
  expect_equal(request$line, 4L)
})

test_that("an IDE's variables, inherited by a script's process, aren't an IDE (#263)", {
  withr::local_envvar(POSITRON = "1", TERM_PROGRAM = "vscode")
  skip_if(interactive()) # as a script runs: tests do
  expect_null(editor_opener())
})

test_that("the bridge stops when it can't tell whether the board runs (#263)", {
  skip_if_not_installed("later")
  ticks <- 0
  stop_bridge <- editor_bridge(tempfile(), open = function(file, line) NULL, alive = function() {
    ticks <<- ticks + 1
    stop("no process")
  })
  withr::defer(stop_bridge())
  for (i in 1:4) later::run_now(0.6)
  expect_equal(ticks, 1)
})

test_that("code_block() puts an Open in editor icon beside the copy one only when asked (#415)", {
  plain <- as.character(code_block("As written", "function", "f <- function() 1"))
  expect_no_match(plain, "tb-open", fixed = TRUE)
  expect_match(plain, "tb-copy", fixed = TRUE)
  html <- as.character(code_block("As written", "function", "f <- function() 1", open = list(input = "x-open_editor", name = "f")))
  expect_match(html, "aria-label=\"Open in editor\"", fixed = TRUE)
  expect_match(html, "data-tb-input=\"x-open_editor\"", fixed = TRUE)
  expect_match(html, "data-tb-value=\"&quot;f&quot;\"", fixed = TRUE)
  expect_lt(regexpr("tb-open", html), regexpr("tb-copy", html)) # the open icon first
})

test_that("a target's tar_read() chip, a function's and a global's blocks get it; Command, Reproduce, Debug run and the export don't (#415)", {
  header <- as.character(preview_header(list(name = "a"), open_input = "x-open_editor"))
  expect_match(header, "data-tb-value=\"&quot;a&quot;\"", fixed = TRUE)
  expect_lt(regexpr("tb-copy-code", header), regexpr("tb-open", header)) # beside the chip, after it
  expect_no_match(as.character(preview_header(list(name = "a"))), "tb-open", fixed = TRUE)
  expect_no_match(as.character(command_ui("f(x)")), "tb-open", fixed = TRUE)
  fn <- data.frame(name = "f", file = "R/f.R", line = 1L, code = "f <- function() 1")
  expect_match(as.character(function_ui(fn, editor_input = "x-open_editor")), "data-tb-value=\"&quot;f&quot;\"", fixed = TRUE)
  expect_no_match(as.character(function_ui(fn)), "tb-open", fixed = TRUE)
  def <- data.frame(name = "k", file = "_targets.R", line = 2L, code = "k <- 5")
  expect_match(as.character(global_ui(def, "k", editor_input = "x-open_editor")), "data-tb-value=\"&quot;k&quot;\"", fixed = TRUE)
  expect_no_match(as.character(global_ui(def, "k")), "tb-open", fixed = TRUE)
  debug <- as.character(debug_ui("a", command = "f(x)", inputs = "x"))
  expect_match(debug, "tb-code-reproduce", fixed = TRUE)
  expect_no_match(debug, "tb-open", fixed = TRUE)
  expect_no_match(as.character(export_panel("data", "_targets", max_bytes = 1e7, command = c(data = "make_data()"))), "tb-open", fixed = TRUE)
})

test_that("Open in editor, beside the Value pane's tar_read() chip: the board asks the bridge for the target's line (#415)", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(", "  tar_target(a, 1),", "  tar_target(b, a + 1)", ")"), file.path(dir, "_targets.R"))
  targets::tar_make(reporter = "silent")
  requests <- normalizePath(tempfile("editor_", fileext = ".rds"), winslash = "/", mustWork = FALSE)
  app <- local_board_app(dir, "open-editor-value", sprintf(
    "options(targetsboard.editor = '%s'); targetsboard::tar_board_app()", requests
  ))
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='b']\") !== null", timeout = 30000)
  mouse_event(app, "b", "dblclick")
  app$wait_for_js("document.querySelector('.tb-preview-read .tb-open') !== null", timeout = 30000)
  expect_null(app$get_js("document.querySelector('.tb-code-reproduce .tb-open')"))
  app$run_js("document.querySelector('.tb-preview-read .tb-open').click()")
  for (i in 1:50) if (!file.exists(requests)) Sys.sleep(0.2)
  request <- readRDS(requests)
  expect_equal(basename(request$file), "_targets.R")
  expect_equal(request$line, 4L)
})

test_that("without an editor, the Value pane has no Open in editor icon (#415)", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(", "  tar_target(a, 1),", "  tar_target(b, a + 1)", ")"), file.path(dir, "_targets.R"))
  targets::tar_make(reporter = "silent")
  app <- local_board_app(dir, "no-editor-value", "options(targetsboard.editor = NULL); targetsboard::tar_board_app()")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='b']\") !== null", timeout = 30000)
  mouse_event(app, "b", "dblclick")
  app$wait_for_js("document.querySelector('.tb-preview-read .tb-copy-code') !== null", timeout = 30000)
  expect_null(app$get_js("document.querySelector('.tb-preview-read .tb-open')"))
})
