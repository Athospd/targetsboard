test_that("the state names each target's status, its problems and why it's outdated", {
  skip_on_cran()
  local_pipeline(make = TRUE)
  writeLines(c(
    "library(targets)",
    "list(tar_target(a, 2), tar_target(b, a + 1), tar_target(c, b * 2), tar_target(d, stop('no data')), tar_target(w, {warning('odd'); 1}))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent", callr_arguments = list(stderr = NULL)) |> try(silent = TRUE) |> suppressWarnings()
  writeLines(c(
    "library(targets)",
    "list(tar_target(a, 3), tar_target(b, a + 1), tar_target(c, b * 2), tar_target(d, stop('no data')), tar_target(w, {warning('odd'); 1}))"
  ), "_targets.R")

  state <- tar_board_state()
  expect_s3_class(state, "tar_board_state")
  expect_equal(state$project, "main")
  expect_equal(state$store, "_targets")
  expect_null(state$board)
  expect_null(state$run)
  expect_setequal(state$targets$name, c("a", "b", "c", "d", "w"))
  expect_equal(state$targets$status[state$targets$name == "d"], "errored")
  expect_setequal(state$problems$name, c("d", "w"))
  expect_equal(state$problems$error[state$problems$name == "d"], "no data")
  expect_match(state$problems$warnings[state$problems$name == "w"], "odd")
  expect_match(state$outdated$a, "command", ignore.case = TRUE)
  expect_match(state$outdated$c, "Upstream", fixed = TRUE)

  printed <- cli::ansi_strip(paste(capture.output(print(state), type = "message"), collapse = "\n"))
  expect_match(printed, "Board: none open on this store.", fixed = TRUE)
  expect_match(printed, "`d`: no data", fixed = TRUE)
  expect_match(printed, "Outdated:", fixed = TRUE)
})

test_that("tar_board_state() and the Problems pane list the same targets (#400)", {
  skip_on_cran()
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_option_set(error = 'continue')",
    "list(",
    "  tar_target(x, 1:3),",
    "  tar_target(y, {if (x == 2) warning('odd branch'); x}, pattern = map(x)),",
    "  tar_target(d, stop('no data')),",
    "  tar_target(gone, stop('old'))",
    ")"
  ), "_targets.R")
  suppressWarnings(targets::tar_make(reporter = "silent", callr_arguments = list(stderr = NULL)))
  # `gone` leaves the script; its metadata stays in the store.
  writeLines(sub("  tar_target(gone, stop('old'))", "  NULL", readLines("_targets.R"), fixed = TRUE), "_targets.R")

  state <- tar_board_state()
  meta <- targets::tar_meta(targets_only = TRUE)
  pane <- problems_table(meta, state$targets$name)
  # The state names a branch by its own name; the pane by its pattern.
  parent <- meta$parent[match(state$problems$name, meta$name)]
  expect_setequal(unique(ifelse(is.na(parent), state$problems$name, parent)), pane$name)
  expect_setequal(pane$name, c("d", "y"))
  expect_false("gone" %in% state$problems$name)
  expect_equal(warned_targets_of(meta), "y") # the graph's mark, from the same reducer
})

test_that("the state follows a project of _targets.yaml", {
  skip_on_cran()
  local_projects()
  projects <- listed_projects()
  other <- setdiff(projects, "main")[1]
  skip_if(is.na(other))
  state <- tar_board_state(project = other)
  expect_equal(state$project, other)
  expect_equal(state$store, targets::tar_config_get("store", project = other))
  expect_error(tar_board_state(project = "no_such_project"))
})

test_that("a running board is found from its session file, and a stale one isn't", {
  skip_on_cran()
  local_pipeline(make = TRUE)
  # A live process stands in for the board.
  process <- callr::r_bg(function() Sys.sleep(60))
  withr::defer(process$kill())
  write_board_session(process$get_pid(), "http://127.0.0.1:1234", "_targets.R", "main", "_targets")
  board <- open_board()
  expect_equal(board$url, "http://127.0.0.1:1234")
  expect_equal(board$pid, process$get_pid())
  expect_equal(tar_board_state()$board$url, "http://127.0.0.1:1234")

  # The same pid, started at another time: not that board.
  session <- jsonlite::read_json(board_session_path())
  session$created <- "2000-01-01 00:00:00.000"
  jsonlite::write_json(session, board_session_path(), auto_unbox = TRUE)
  expect_null(open_board())

  # A board that has ended: recorded while alive, then killed and waited
  # for (a sleep can be too short on a busy runner, #648).
  write_board_session(process$get_pid(), "http://x", "_targets.R", "main", "_targets")
  expect_equal(open_board()$url, "http://x")
  process$kill()
  process$wait(30 * 1000)
  expect_null(open_board())
})

test_that("tar_board() records its session in the store", {
  skip_on_cran()
  local_pipeline(make = TRUE)
  app <- tar_board(browse = FALSE, verbose = FALSE)
  withr::defer(app$kill())
  board <- open_board()
  expect_equal(board$url, attr(app, "url"))
  expect_equal(board$pid, app$get_pid())
})

test_that("a board opened before the store exists records itself once it does (#362)", {
  skip_on_cran()
  local_pipeline() # no store yet
  app <- tar_board(browse = FALSE, verbose = FALSE)
  withr::defer(app$kill())
  expect_null(open_board())
  printed <- cli::ansi_strip(paste(capture.output(print(tar_board_state()), type = "message"), collapse = " "))
  expect_match(printed, "can't tell yet", fixed = TRUE)
  targets::tar_make(reporter = "silent")
  found <- NULL
  for (i in 1:40) {
    found <- open_board()
    if (!is.null(found)) break
    Sys.sleep(0.5)
  }
  expect_equal(found$url, attr(app, "url"))
  expect_equal(found$pid, app$get_pid())
})

test_that("a target's code: read, reproduce with its inputs and seed, and debug run", {
  skip_on_cran()
  local_pipeline(make = TRUE)
  expect_equal(tar_board_code("b", "read"), "targets::tar_read(b)")
  code <- tar_board_code("b")
  expect_match(code, "targets::tar_load(c(a))", fixed = TRUE)
  expect_match(code, "set.seed(", fixed = TRUE)
  expect_match(code, "a + 1", fixed = TRUE)
  expect_true(!inherits(try(parse(text = code), silent = TRUE), "try-error"))
  # It runs as pasted, from the pipeline's folder.
  expect_equal(callr::r(function(code, dir) {
    setwd(dir)
    eval(parse(text = code), envir = globalenv())
  }, args = list(code = code, dir = getwd())), 2)
  debug <- tar_board_code("b", "debug_run")
  expect_match(debug, "names = \"b\"", fixed = TRUE)
  expect_match(debug, "targetsboard::mark_run_ended(", fixed = TRUE)
  expect_error(tar_board_code("nope"), "no target")
  expect_error(tar_board_code(c("a", "b")), "one target")
})

test_that("a branch reproduces from its workspace, or from its slice (#332)", {
  skip_on_cran()
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(x, 1:2), tar_target(y, if (x == 2) stop('two') else x, pattern = map(x)))"
  ), "_targets.R")
  try(suppressWarnings(targets::tar_make(reporter = "silent", callr_arguments = list(stderr = NULL))), silent = TRUE)
  meta <- targets::tar_meta(fields = c("parent", "error"))
  failed <- meta$name[!is.na(meta$parent) & !is.na(meta$error)]
  ok <- meta$name[!is.na(meta$parent) & is.na(meta$error)]
  expect_match(tar_board_code(failed), sprintf("tar_workspace(%s)", failed), fixed = TRUE)
  # Its pattern stopped with the run, unrecorded: its slices can't be known.
  expect_error(tar_board_code(ok), "its pattern didn't finish")
  expect_match(tar_board_code(ok, "debug_run"), "names = \"y\"", fixed = TRUE)
  # Invalidated, it has no metadata row: its pattern comes from progress (#575).
  targets::tar_invalidate(targets::all_of(failed))
  expect_match(tar_board_code(failed, "debug_run"), "names = \"y\"", fixed = TRUE)

  # A pattern that finished: a branch without a workspace reproduces from
  # its slice (#332), and as pasted gives the branch's value.
  writeLines(c(
    "library(targets)",
    "list(tar_target(x, 1:2), tar_target(y, x * 10L, pattern = map(x)))"
  ), "_targets.R")
  targets::tar_destroy("workspaces", ask = FALSE) # the failed branch's, under the same name
  targets::tar_make(reporter = "silent", callr_arguments = list(stderr = NULL))
  second <- targets::tar_meta(fields = "children")$children[[which(targets::tar_meta()$name == "y")]][2]
  code <- tar_board_code(second)
  expect_match(code, "x <- vctrs::vec_slice(targets::tar_read(x), 2) # its slice", fixed = TRUE)
  expect_equal(callr::r(function(code, dir) {
    setwd(dir)
    eval(parse(text = code), envir = globalenv())
  }, args = list(code = code, dir = getwd())), 20L)
})

test_that("tar_board_state() gives the performance hints, for agents (#475)", {
  skip_on_cran()
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(report, { writeLines('x', 'report.txt'); normalizePath('report.txt') }, format = 'file'))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  state <- tar_board_state()
  expect_equal(state$hints$name, "report")
  expect_equal(state$hints$rule, "relative")
  expect_match(state$hints$why, "e.g. to report.txt", fixed = TRUE)
  expect_match(paste(cli::ansi_strip(capture.output(print(state), type = "message")), collapse = "\n"), "Hints:", fixed = TRUE)
  # Hidden on the board: still here, marked (#489).
  expect_false(state$hints$hidden)
  write_hidden_hints("report:relative")
  state <- tar_board_state()
  expect_true(state$hints$hidden)
  expect_match(paste(cli::ansi_strip(capture.output(print(state), type = "message")), collapse = "\n"), "`report` (hidden)", fixed = TRUE)
})
