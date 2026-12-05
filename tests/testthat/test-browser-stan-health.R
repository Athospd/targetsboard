# A Stan fit's health in the Value pane (#443, phase 2). No CmdStan: a fake
# tar_stan_mcmc_run() gives a "fit" whose $sampler_diagnostics() and
# $summary() return phase 0's funnel, so the commands read as stantargets'.

test_that("the fit's and its summary's Value pane show Stan's checks, with what to try", {
  fixtures <- normalizePath(test_path("fixtures", "stan"), winslash = "/") # before local_pipeline() moves
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_stan_mcmc_run <- function(stan_file) list(",
    sprintf("  sampler_diagnostics = function() readRDS('%s/bad_diagnostics.rds'),", fixtures),
    sprintf("  summary = function() readRDS('%s/bad_summary.rds')", fixtures),
    ")",
    "list(",
    "  tar_target(bad_mcmc_funnel, tar_stan_mcmc_run(stan_file = 1)),",
    "  tar_target(bad_diagnostics_funnel, bad_mcmc_funnel$sampler_diagnostics()),",
    "  tar_target(bad_summary_funnel, bad_mcmc_funnel$summary())",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "stan-health")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='bad_mcmc_funnel']\") !== null", timeout = 30000)
  wait_script_read(app) # the checks card needs the targets' kinds (#554)

  for (name in c("bad_mcmc_funnel", "bad_summary_funnel")) {
    app$click(selector = sprintf(".react-flow__node[data-id='%s']", name))
    app$wait_for_js("document.querySelector(\".tb-node-toolbar [data-action='value']\") !== null")
    app$click(selector = ".tb-node-toolbar [data-action='value']")
    app$wait_for_js("document.querySelector('.tb-stan-health') !== null", timeout = preview_timeout)
    expect_match(app$get_js("document.querySelector('.tb-stan-health .card-header').innerText"), "Stan's checks: 5 problems", fixed = TRUE)
    checks <- app$get_js("[...document.querySelectorAll('.tb-stan-problem')].map(p => p.dataset.check)")
    expect_equal(unlist(checks), c("divergences", "treedepth", "ebfmi", "rhat", "ess"))
    expect_match(app$get_js("document.querySelector('.tb-stan-problem').innerText"), "adapt_delta", fixed = TRUE)
  }
  # Its diagnostics too.
  app$click(selector = ".react-flow__node[data-id='bad_diagnostics_funnel']")
  app$wait_for_js("document.querySelector(\".tb-node-toolbar [data-action='value']\") !== null")
  app$click(selector = ".tb-node-toolbar [data-action='value']")
  app$wait_for_js("document.querySelector('.tb-stan-health .card-header')?.innerText.includes('5 problems')", timeout = preview_timeout)
})

test_that("the Problems pane lists a fit that fails Stan's checks; its row opens the fit's card (#443, phase 2)", {
  fixtures <- normalizePath(test_path("fixtures", "stan"), winslash = "/")
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_stan_mcmc_run <- function(stan_file) list(",
    sprintf("  sampler_diagnostics = function() readRDS('%s/bad_diagnostics.rds'),", fixtures),
    sprintf("  summary = function() readRDS('%s/bad_summary.rds')", fixtures),
    ")",
    "list(",
    "  tar_target(bad_mcmc_funnel, tar_stan_mcmc_run(stan_file = 1)),",
    "  tar_target(bad_diagnostics_funnel, bad_mcmc_funnel$sampler_diagnostics()),",
    "  tar_target(bad_summary_funnel, bad_mcmc_funnel$summary())",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "stan-health-problems")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='bad_mcmc_funnel']\") !== null", timeout = 30000)

  app$click(selector = "#board-view .nav-link[data-value='problems']")
  app$wait_for_js("(document.querySelector('#board-problems-table')?.innerText ?? '').includes('bad_mcmc_funnel')", timeout = 30000)
  row <- app$get_js("document.querySelector('#board-problems-table .rt-tbody .rt-tr-group').innerText")
  expect_match(row, "Stan", fixed = TRUE)
  expect_match(row, "2 divergent transitions", fixed = TRUE)
  app$click(selector = "#board-problems-table .rt-tbody .rt-td") # a cell: reactable sends the row click from one
  app$wait_for_js("(document.querySelector('.tb-stan-health .card-header')?.innerText ?? '').includes('5 problems')", timeout = preview_timeout)
  succeed()
})
