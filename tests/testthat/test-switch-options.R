# Start values for the board's switches, as options (#636).

test_that("board_switches() reads each switch's option and checks it", {
  withr::local_options(
    targetsboard.keep_going = TRUE, targetsboard.stop_at_warnings = NULL, targetsboard.mode = "dark",
    targetsboard.costs = c("time", "size"), targetsboard.legend = FALSE, targetsboard.sidebar = "collapsed",
    targetsboard.targets_only = FALSE
  )
  s <- board_switches()
  expect_true(s$keep_going)
  expect_null(s$stop_at_warnings)
  expect_equal(s[c("mode", "costs", "legend", "sidebar", "targets_only")],
               list(mode = "dark", costs = c("time", "size"), legend = FALSE, sidebar = "collapsed", targets_only = FALSE))
  # As options for the board's process: only those set.
  expect_setequal(names(switch_options(s)), paste0("targetsboard.", c("keep_going", "mode", "costs", "legend", "sidebar", "targets_only")))
  # None set: no options, and tar_board()'s options(switch_options()) is a no-op.
  expect_identical(switch_options(board_switches()[0]), list())
  expect_identical(switch_options(lapply(board_switches(), function(x) NULL)), list())

  withr::local_options(targetsboard.mode = "blue")
  expect_error(board_switches(), "targetsboard.mode", fixed = TRUE)
  withr::local_options(targetsboard.mode = NULL, targetsboard.costs = "memory")
  expect_error(board_switches(), "targetsboard.costs", fixed = TRUE)
  withr::local_options(targetsboard.costs = character(), targetsboard.keep_going = "yes")
  expect_error(board_switches(), "targetsboard.keep_going", fixed = TRUE)
})

test_that("the run modes start as their options say, off without them", {
  html <- function(...) as.character(run_mode_switches(supported = TRUE, ...))
  expect_no_match(html(), "checked")
  on <- html(values = list(keep_going = TRUE))
  expect_match(on, "id=\"keep_going\"[^>]*checked")
  expect_no_match(on, "id=\"stop_at_warnings\"[^>]*checked")
  # Without the internals they rely on, never on.
  expect_no_match(as.character(run_mode_switches(supported = FALSE, values = list(keep_going = TRUE))), "checked")
})

test_that("the page gets the browser's switches' start values, only those set", {
  expect_null(switch_start_script(list()))
  js <- as.character(switch_start_script(list(costs = "time", legend = FALSE, sidebar = "open", mode = "dark")))
  expect_match(js, 'window.tbStart = {"costs":{"times":true,"sizes":false},"legend":false,"sidebar":"open"};', fixed = TRUE)
})

test_that("a bad option errors in your session, before the board starts", {
  skip_on_cran()
  local_pipeline()
  withr::local_options(targetsboard.mode = "blue")
  expect_error(tar_board(browse = FALSE, verbose = FALSE), "targetsboard.mode", fixed = TRUE)
})
