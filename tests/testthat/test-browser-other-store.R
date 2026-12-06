# A console run that goes into another store (#580): the board says where,
# gives this project's console line, and follows it when asked.

test_that("a run in targets' default store shows a notice, and Follow this run follows it", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(a, {Sys.sleep(2); 1}), tar_target(b, {Sys.sleep(2); a}), tar_target(c, {Sys.sleep(20); b}))"
  ), file.path(dir, "_targets.R"))
  # No main: TAR_PROJECT unset gives targets' defaults, store _targets.
  writeLines(c("stan:", "  script: _targets.R", "  store: _targets_stan"), file.path(dir, "_targets.yaml"))
  app <- local_board_app(dir, "other-store", app = "targetsboard::tar_board_app(project = 'stan')")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3", timeout = 30000)
  # Off main: the console line, in the script bar.
  app$wait_for_js("document.querySelector('.tb-project-hint')?.innerText.includes('TAR_PROJECT = \"stan\"') === true",
                  timeout = 20000)

  run <- callr::r_bg(function(dir) {
    setwd(dir)
    targets::tar_make(script = "_targets.R", reporter = "silent")
  }, list(dir = dir), env = c(callr::rcmd_safe_env(), TAR_PROJECT = "main"))
  withr::defer(if (run$is_alive()) run$kill())

  notice <- "document.querySelector('.tb-other-run')"
  app$wait_for_js(paste0(notice, "?.innerText.includes('A run is going in _targets, not in this project') === true"),
                  timeout = 30000)
  expect_match(app$get_js(paste0(notice, ".innerText")), 'Sys.setenv(TAR_PROJECT = "stan"); targets::tar_make()', fixed = TRUE)
  # The notice goes when the run ends: the run is long enough for a slow
  # runner to see it and click (#623).
  app$wait_for_js("document.querySelector('.tb-follow-run') !== null", timeout = 10000)
  app$click(selector = ".tb-follow-run")
  # Followed: the notice goes, and the run's results show on the board.
  app$wait_for_js(paste0(notice, " === null"), timeout = 20000)
  run$wait(60000)
  legend <- function() app$get_js("document.querySelector('.tb-legend, [class*=legend]')?.innerText || ''")
  for (i in 1:30) if (grepl("Up to date[[:space:]]+3", legend())) break else Sys.sleep(1)
  expect_match(legend(), "Up to date[[:space:]]+3")
  expect_true(app$get_js("window.Shiny.shinyapp.isConnected()"))
})
