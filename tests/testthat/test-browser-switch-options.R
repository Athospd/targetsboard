# Start values for the board's switches, as options (#636), in a browser.

test_that("options start the run modes and the badges on, whatever the browser remembers", {
  dir <- local_pipeline(make = TRUE)
  app <- local_board_app(dir, "switch-options", app = paste(
    "options(targetsboard.keep_going = TRUE, targetsboard.costs = c('time', 'size'))",
    "targetsboard::tar_board_app()", sep = "\n"
  ))
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length > 0", timeout = 30000)
  checked <- function(sel) app$get_js(sprintf("document.querySelector(\"%s\").checked", sel))
  expect_true(checked("#board-run-keep_going"))
  expect_false(checked("#board-run-stop_at_warnings"))
  expect_true(checked(".tb-legend-switch input[data-part='times']"))
  expect_true(checked(".tb-legend-switch input[data-part='sizes']"))

  # Switched off and remembered by the browser: the option still wins at the next start.
  app$click(selector = ".tb-legend-switch input[data-part='sizes']")
  app$wait_for_js("JSON.parse(localStorage.getItem('targetsboard.costs')).sizes === false")
  reload_board(app)
  app$wait_for_js("document.querySelector(\".tb-legend-switch input[data-part='sizes']\") !== null", timeout = 30000)
  expect_true(checked(".tb-legend-switch input[data-part='sizes']"))

  # A run from the board keeps going, and its Log says so.
  app$click(selector = "#board-run-all")
  app$click(selector = "#board-view .nav-link[data-value='log']")
  app$wait_for_js("/keep going after errors/.test(document.querySelector('#board-log-text').textContent)", timeout = 60000)
})
