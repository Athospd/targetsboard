# A Stan fit's health (#443, phase 2): Stan's own checks, from the stored
# diagnostics and summary targets, never by running Stan. Fixtures from
# phase 0's run: the funnel (bad_*) and the package's example (good_*).

stan_fixture <- function(name) readRDS(test_path("fixtures", "stan", paste0(name, ".rds")))

test_that("stan_health() finds the funnel's problems, in Stan's words, with what to try", {
  health <- stan_health(stan_fixture("bad_diagnostics"), stan_fixture("bad_summary"))
  expect_equal(health$check, c("divergences", "treedepth", "ebfmi", "rhat", "ess"))
  expect_match(health$problem[1], "^2 divergent transitions after warmup, of 1,200")
  expect_match(health$problem[2], "17 transitions hit the maximum tree depth, 10.", fixed = TRUE)
  expect_match(health$problem[3], "E-BFMI below 0.3 in 4 of 4 chains", fixed = TRUE)
  expect_match(health$problem[4], "R-hat up to 1.10, above 1.01, for 11 of 11 variables", fixed = TRUE)
  expect_match(health$problem[5], "as low as 30, below 400 (100 per chain, 4 chains)", fixed = TRUE)
  expect_match(health$advice[1], "adapt_delta", fixed = TRUE)
  expect_match(health$advice[1], "non-centred", fixed = TRUE)
  expect_true(all(nzchar(health$advice)))
  expect_equal(attr(health, "checked"), c("divergences", "treedepth", "ebfmi", "rhat", "ess"))
})

test_that("a good fit has no problems, and says what was checked", {
  health <- stan_health(stan_fixture("good_diagnostics"), stan_fixture("good_summary"))
  expect_equal(nrow(health), 0)
  expect_equal(attr(health, "checked"), c("divergences", "treedepth", "ebfmi", "rhat", "ess"))
})

test_that("tree depth: hits of the fit's max_treedepth", {
  diagnostics <- stan_fixture("good_diagnostics")
  health <- stan_health(diagnostics, NULL, max_treedepth = min(diagnostics$treedepth__))
  expect_equal(health$check, "treedepth")
  expect_match(health$problem, sprintf("%s transitions hit the maximum tree depth, %d", format(nrow(diagnostics), big.mark = ","), min(diagnostics$treedepth__)), fixed = TRUE)
  expect_match(health$advice, "max_treedepth", fixed = TRUE)
})

test_that("only what the stored targets allow: a vb summary, no diagnostics, no chains; never healthy by default", {
  health <- stan_health(NULL, stan_fixture("vb_summary"))
  expect_false(any(c("divergences", "treedepth", "ebfmi", "ess") %in% attr(health, "checked")))
  summary <- stan_fixture("good_summary")
  expect_equal(attr(stan_health(NULL, summary[c("variable", "mean")]), "checked"), character())
  expect_equal(attr(stan_health(NULL, NULL), "checked"), character())
})

test_that("stan_health_targets() finds a fit's diagnostics and summary, from any of the three, and its max_treedepth", {
  commands <- stats::setNames(stan_fixture("manifest")$command, stan_fixture("manifest")$name)
  for (name in c("good_mcmc_x", "good_summary_x", "good_diagnostics_x")) {
    expect_equal(
      stan_health_targets(name, commands),
      list(fit = "good_mcmc_x", diagnostics = "good_diagnostics_x", summary = "good_summary_x", max_treedepth = 10)
    )
  }
  vb <- stan_health_targets("vb_vb_x", commands)
  expect_equal(vb[c("fit", "diagnostics", "summary")], list(fit = "vb_vb_x", diagnostics = NULL, summary = "vb_summary_x"))
  # A tar_stan_summary() of the fit: itself when in focus, the fit's own otherwise.
  expect_equal(stan_health_targets("custom_summary", commands)$summary, "custom_summary")
  expect_null(stan_health_targets("good_draws_x", commands)) # draws aren't checked
  expect_null(stan_health_targets("good_data", commands))
  commands[["good_mcmc_x"]] <- sub("stan_file = good_file_x", "stan_file = good_file_x, max_treedepth = 12", commands[["good_mcmc_x"]])
  expect_equal(stan_health_targets("good_mcmc_x", commands)$max_treedepth, 12)
})

test_that("the Value pane's card: the problems with their advice, or what was checked", {
  bad <- as.character(stan_health_ui(stan_health(stan_fixture("bad_diagnostics"), stan_fixture("bad_summary"))))
  expect_match(bad, "Stan's checks: 5 problems", fixed = TRUE)
  expect_match(bad, "divergent transitions", fixed = TRUE)
  good <- as.character(stan_health_ui(stan_health(stan_fixture("good_diagnostics"), stan_fixture("good_summary"))))
  expect_match(good, "No problems in what was checked: divergences, tree depth, E-BFMI, R-hat and ESS.", fixed = TRUE)
  expect_null(stan_health_ui(stan_health(NULL, NULL)))
})
