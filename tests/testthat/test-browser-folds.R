# Every fold of the board looks alike (#400, item 8): one of each kind (the
# Value pane's Debug, a problem's branch, the Log tab's Timeline, a hint),
# each a fold() with a pointer and the browser's marker on its title.

test_that("the folds of the Value pane, Problems, Timeline and hints look alike", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)", "tar_option_set(error = 'continue')",
    "list(",
    "  tar_target(report, { writeLines('x', 'report.txt'); normalizePath('report.txt') }, format = 'file'),",
    "  tar_target(x, c(1, 2, 3)),",
    "  tar_target(p, if (x > 1) stop('too big') else x, pattern = map(x))",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, try(targets::tar_make(reporter = "silent"), silent = TRUE))
  app <- local_board_app(dir, "folds")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='p']\") !== null", timeout = 30000)

  # How a fold's title looks: what every fold shares.
  look <- function(selector) {
    app$get_js(sprintf(
      "(() => {
        const fold = document.querySelector('%s');
        const title = getComputedStyle(fold.querySelector(':scope > summary'));
        return [fold.tagName, fold.classList.contains('tb-fold'), title.cursor, title.display].join(' ');
      })()",
      selector
    ))
  }
  looks <- list()

  # A problem's branch, in the Value pane, with its Debug.
  mouse_event(app, "p", "dblclick")
  app$wait_for_js("document.querySelector('.tb-problem-branch') !== null", timeout = preview_timeout)
  looks$branch <- look(".tb-problem-branch")
  app$wait_for_js("document.querySelector('.tb-debug') !== null", timeout = preview_timeout)
  looks$debug <- look(".tb-debug")

  # The Log tab's Timeline.
  app$click(selector = "#board-view .nav-link[data-value='log']")
  app$wait_for_js("document.querySelector('.tb-log-timeline') !== null", timeout = 10000)
  looks$timeline <- look(".tb-log-timeline")

  # A hint, in the run summary's dialog.
  app$wait_for_js("document.querySelector('.tb-run-hints') !== null", timeout = 30000)
  app$click(selector = ".tb-run-hints")
  app$wait_for_js("document.querySelector('.modal .tb-hint') !== null", timeout = 10000)
  looks$hint <- look(".modal .tb-hint")

  expect_equal(unique(unlist(looks)), "DETAILS true pointer list-item")
})
