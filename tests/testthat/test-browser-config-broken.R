# A _targets.yaml that stops parsing while the board is open (#579): the
# board stays, greyed, says why, holds back Run and Invalidate, and comes
# back once the file parses.

test_that("a broken _targets.yaml greys the board, and fixing it brings it back", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(tar_target(a, 1))"), file.path(dir, "_targets.R"))
  writeLines(c("main:", "  store: _targets"), file.path(dir, "_targets.yaml"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "config-broken")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 1", timeout = 30000)
  notice <- "[...document.querySelectorAll('.shiny-notification')].some(n => n.innerText.includes(\"doesn't parse\"))"

  for (broken in list(c("main:", "  store: a", "main:", "  store: b"), c("main:", "\tstore: a"))) {
    writeLines(broken, file.path(dir, "_targets.yaml"))
    app$wait_for_js(paste(notice, "&& document.getElementById('board-run-all').disabled"), timeout = 20000)
    expect_true(app$get_js("document.getElementById('board-run-invalidate_all').disabled"))
    expect_equal(app$get_js("getComputedStyle(document.querySelector('.react-flow')).opacity"), "0.5")
    expect_true(app$get_js("window.Shiny.shinyapp.isConnected()"))

    writeLines(c("main:", "  store: _targets"), file.path(dir, "_targets.yaml"))
    app$wait_for_js(paste0("!(", notice, ") && !document.getElementById('board-run-all').disabled"), timeout = 20000)
    expect_equal(app$get_js("getComputedStyle(document.querySelector('.react-flow')).opacity"), "1")
  }

  # The poller lived through it: a new target shows.
  writeLines(c("library(targets)", "list(tar_target(a, 1), tar_target(b, a))"), file.path(dir, "_targets.R"))
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 2", timeout = 30000)
  expect_true(app$get_js("window.Shiny.shinyapp.isConnected()"))
})

test_that("an empty _targets.yaml is valid: no notice", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(tar_target(a, 1))"), file.path(dir, "_targets.R"))
  writeLines(character(), file.path(dir, "_targets.yaml"))
  app <- local_board_app(dir, "config-empty")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 1", timeout = 30000)
  Sys.sleep(2)
  expect_false(app$get_js("[...document.querySelectorAll('.shiny-notification')].some(n => n.innerText.includes(\"doesn't parse\"))"))
  expect_false(app$get_js("document.getElementById('board-run-all').disabled"))
})

test_that("a board started by tar_board() lives through a broken _targets.yaml (#579)", {
  skip_on_cran()
  dir <- local_pipeline()
  writeLines(c("main:", "  store: _targets"), file.path(dir, "_targets.yaml"))
  withr::local_dir(dir)
  # Its later() check records the board: outside any session, an error there
  # stopped the app.
  app <- tar_board(port = parallelly::freePort(), browse = FALSE, verbose = FALSE)
  withr::defer(if (app$is_alive()) app$kill())
  Sys.sleep(5)
  writeLines(c("main:", "  store: a", "main:", "  store: b"), "_targets.yaml")
  Sys.sleep(6)
  expect_true(app$is_alive())
})
