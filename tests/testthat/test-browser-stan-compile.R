# The compile note (#443, phase 1c): a fit whose model's executable was
# written while it ran says it includes compiling, in its Value pane and
# in the run summary. A stand-in for stantargets' fit writes the executable
# as cmdstanr does, next to the .stan file: no CmdStan needed.

test_that("a fit that compiled its model says so, in the Value pane and the run summary", {
  dir <- local_pipeline()
  writeLines("parameters { real y; }", file.path(dir, "x.stan"))
  writeLines(c(
    "library(targets)",
    "tar_stan_mcmc_run <- function(stan_file, data) {",
    "  Sys.sleep(1)",
    "  writeLines('', sub('[.]stan$', '.exe', stan_file))",
    "  Sys.sleep(1)",
    "  list(data)",
    "}",
    "list(",
    "  tar_target(good_file_x, \"x.stan\", format = \"file\"),",
    "  tar_target(good_mcmc_x, tar_stan_mcmc_run(stan_file = good_file_x, data = 1)),",
    "  tar_target(other, 1)",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "stan-compile")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='good_mcmc_x']\") !== null", timeout = 30000)

  app$wait_for_js("(document.querySelector('.tb-run-summary')?.innerText ?? '').includes('Includes compiling the Stan model of good_mcmc_x')", timeout = 30000)
  open_preview(app, "good_mcmc_x")
  app$wait_for_js("document.querySelector('.tb-stan-compiled') !== null", timeout = preview_timeout)
  expect_match(app$get_js("document.querySelector('.tb-stan-compiled').innerText"), "includes compiling the Stan model", fixed = TRUE)

  # A target that isn't a fit: no note.
  open_preview(app, "other")
  app$wait_for_js("document.querySelector('.tb-stan-compiled') === null", timeout = preview_timeout)
  succeed()
})
