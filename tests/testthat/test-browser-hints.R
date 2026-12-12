# The hints in a browser (#489): a button, folds closed, a hint hidden and
# shown again, remembered in the store.

test_that("the hints open closed, and a hidden one stays hidden until shown", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(report, { writeLines('x', 'report.txt'); normalizePath('report.txt') }, format = 'file'))"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "hints")
  button <- "document.querySelector('.tb-run-hints')"
  app$wait_for_js(paste0(button, " !== null"), timeout = 60000)
  expect_equal(app$get_js(paste0(button, ".tagName")), "BUTTON")
  expect_match(app$get_js(paste0(button, ".innerText")), "1 hint")
  expect_match(app$get_js(paste0(button, ".title")), "1 target with absolute paths", fixed = TRUE)

  # The dialog: each hint folded, closed; open, its code and the manual.
  app$click(selector = ".tb-run-hints")
  app$wait_for_js("document.querySelector('.modal .tb-hint') !== null", timeout = 10000)
  expect_false(app$get_js("document.querySelector('.modal .tb-hint').open"))
  app$click(selector = ".modal .tb-hint > summary")
  expect_true(app$get_js("document.querySelector('.modal .tb-hint').open"))
  expect_true(app$get_js("document.querySelector('.modal .tb-hint .tb-code-hint').offsetHeight > 0"))
  expect_match(app$get_js("document.querySelector('.modal .tb-hint-manual').title"), "External files", fixed = TRUE)

  # Hidden: gone from the dialog and the button, remembered in the store.
  app$click(selector = ".modal .tb-hint-hide:not(.tb-hint-hide-kind)")
  app$wait_for_js("document.querySelector('.modal .tb-hint') === null && document.querySelector('.modal .tb-hints-hidden') !== null", timeout = 10000)
  app$wait_for_js(paste0("/1 hidden hint/.test(", button, ".innerText)"), timeout = 10000)
  expect_equal(read_hidden_hints(file.path(dir, "_targets", "user", "targetsboard_settings.json")), "report:relative")

  # Shown again.
  app$click(selector = ".modal .tb-hints-hidden a")
  app$wait_for_js("document.querySelector('.modal .tb-hint') !== null", timeout = 10000)
  app$wait_for_js(paste0("/^\\s*1 hint\\s*$/.test(", button, ".innerText)"), timeout = 10000)
  expect_equal(read_hidden_hints(file.path(dir, "_targets", "user", "targetsboard_settings.json")), character())

  # The whole kind hidden at once (#663).
  app$click(selector = ".modal .tb-hint > summary")
  app$click(selector = ".modal .tb-hint-hide-kind")
  app$wait_for_js("document.querySelector('.modal .tb-hint') === null", timeout = 10000)
  expect_equal(read_hidden_hints(file.path(dir, "_targets", "user", "targetsboard_settings.json")), "*:relative")
})

test_that("options(targetsboard.hints = FALSE) turns the hints off", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(report, { writeLines('x', 'report.txt'); normalizePath('report.txt') }, format = 'file'))"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "hints_off", app = "options(targetsboard.hints = FALSE); targetsboard::tar_board_app()")
  app$wait_for_js("document.querySelector('.tb-run-summary') !== null", timeout = 60000)
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 1", timeout = 30000)
  expect_null(app$get_js("document.querySelector('.tb-run-hints')"))
})
