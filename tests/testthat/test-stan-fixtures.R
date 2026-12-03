# Stored targets from inst/examples/pipelines/targets_stan.R (#443, phase 0),
# so the Stan features are tested with no Stan installed.

stan_fixture <- function(name) readRDS(test_path("fixtures", "stan", paste0(name, ".rds")))

test_that("the good fit is healthy and the funnel is not", {
  good <- stan_fixture("good_summary")
  bad <- stan_fixture("bad_summary")
  expect_true(all(c("variable", "rhat", "ess_bulk", "ess_tail") %in% names(good)))
  expect_lt(max(good$rhat, na.rm = TRUE), 1.01)
  expect_gt(max(bad$rhat, na.rm = TRUE), 1.01)
  diagnostics <- stan_fixture("bad_diagnostics")
  expect_true(all(c(".chain", "divergent__", "treedepth__", "energy__") %in% names(diagnostics)))
  expect_gt(sum(diagnostics$divergent__), 0)
  expect_equal(stan_fixture("good_fit")$metadata$max_treedepth, 10)
})

test_that("rep summaries carry rhat only when asked for", {
  expect_true("rhat" %in% names(stan_fixture("sim")))
  expect_true("rhat" %in% names(stan_fixture("default_sum")))
  quant <- stan_fixture("quant")
  expect_false("rhat" %in% names(quant))
  expect_true(all(c("q2.5", "q25", "q75", "q97.5", ".join_data", ".rep", ".seed", ".name") %in% names(quant)))
  expect_setequal(unique(quant$.name), c("x", "y"))
  expect_false("rhat" %in% names(stan_fixture("custom_summary")))
})

test_that("the manifest has every call's targets", {
  manifest <- stan_fixture("manifest")
  expect_true(all(c(
    "good_mcmc_x", "good_summary_x", "good_diagnostics_x", "bad_mcmc_funnel", "vb_vb_x", "comp",
    "example_mcmc_x", "example_mcmc_y", "postpred", "custom_summary", "quant", "sbc_x", "broken_mcmc_broken"
  ) %in% manifest$name))
  expect_match(manifest$command[manifest$name == "good_mcmc_x"], "tar_stan_mcmc_run", fixed = TRUE)
})
