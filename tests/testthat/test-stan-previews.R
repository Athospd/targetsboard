# Previews in Stan's terms (#443, phase 3): a summary's convergence, and a
# fit's card, from stored values only. No Stan needed.

stan_fixture <- function(name) readRDS(test_path("fixtures", "stan", paste0(name, ".rds")))
widget_json <- function(view) paste(as.character(htmltools::renderTags(view)$html), collapse = "\n")

test_that("a summary with R-hat or ESS is a Stan summary; others aren't", {
  expect_true(is_stan_summary(stan_fixture("good_summary")))
  expect_true(is_stan_summary(stan_fixture("sim"))) # a rep summary with rhat
  expect_false(is_stan_summary(stan_fixture("quant"))) # quantiles only
  expect_false(is_stan_summary(data.frame(variable = "a", rhat = "x")))
  expect_false(is_stan_summary(mtcars))
})

test_that("a Stan summary opens on its convergence, worst R-hat first, past thresholds marked", {
  bad <- stan_fixture("bad_summary")
  views <- tar_board_preview(bad, list(name = "bad_summary_funnel"))
  expect_equal(names(views), c("Convergence", "Rows", "Columns"))
  html <- widget_json(views$Convergence)
  expect_match(html, "R-hat above 1.01", fixed = TRUE)
  # Rows by R-hat, highest first: y before lp__ before x[2].
  expect_lt(regexpr("\"y\"", html), regexpr("\"lp__\"", html))
  flagged <- sum(bad$rhat > 1.01, na.rm = TRUE) + sum(bad$ess_bulk < 400, na.rm = TRUE) + sum(bad$ess_tail < 400, na.rm = TRUE)
  expect_equal(lengths(regmatches(html, gregexpr("tb-stan-flag", html))), flagged)

  good <- tar_board_preview(stan_fixture("good_summary"), list(name = "good_summary_x"))
  expect_false(grepl("tb-stan-flag", widget_json(good$Convergence)))
  expect_equal(names(tar_board_preview(mtcars, list(name = "cars"))), c("Rows", "Columns"))
})

# A stored CmdStanMCMC, as far as the card reads it: an R6 object carries
# $metadata() and $time() with it, so the card needs no cmdstanr.
fake_fit <- function(fit = stan_fixture("good_fit")) {
  env <- new.env()
  env$metadata <- function() fit$metadata
  env$time <- function() fit$time
  structure(env, class = c("CmdStanMCMC", "CmdStanFit", "R6"))
}

test_that("a fit's card says how it was sampled, from its metadata", {
  view <- tar_board_preview(fake_fit(), list(name = "good_mcmc_x"))
  text <- paste(as.character(htmltools::renderTags(view)$html), collapse = " ")
  # A real fit's metadata()$num_chains is a CSV file's, 1: its chains are its ids.
  real <- stan_fixture("good_fit")
  real$metadata$num_chains <- 1
  real$metadata$id <- 1:4
  expect_match(paste(as.character(htmltools::renderTags(tar_board_preview(fake_fit(real), list()))$html), collapse = " "),
               "4 chains", fixed = TRUE)
  for (fact in c("MCMC", "x_model", "4 chains", "300 warmup", "300 sampling", "0.8", "10", "2.40.0", "lp__, beta, y_rep")) {
    expect_match(text, fact, fixed = TRUE)
  }
  broken <- new.env()
  broken$metadata <- function() stop("no")
  expect_null(tar_board_preview(structure(broken, class = c("CmdStanMCMC", "CmdStanFit", "R6")), list()))
})

test_that("the Convergence caption says it assumes 4 chains, and where the fit's own checks are (#588)", {
  summary <- data.frame(variable = c("mu", "tau"), rhat = c(1.002, 1.09), ess_bulk = c(900, 22), ess_tail = c(800, 25))
  caption <- as.character(stan_summary_view(summary)[[1]])
  expect_match(caption, "assuming 4 chains", fixed = TRUE)
  expect_match(caption, "the fit's own Value pane count its chains", fixed = TRUE)
  expect_false(grepl("checks above", caption, fixed = TRUE))
})
