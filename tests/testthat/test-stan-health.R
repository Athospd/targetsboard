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

# #443, phase 2, part 2: every fit's health, for the Problems pane and
# tar_board_state(), read once per build of its targets.

health_case <- function() {
  commands <- c(
    bad_mcmc_x = "stantargets::tar_stan_mcmc_run(stan_file = bad_file_x, data = bad_data)",
    bad_diagnostics_x = "tibble::as_tibble(posterior::as_draws_df(bad_mcmc_x$sampler_diagnostics()))",
    bad_summary_x = "stantargets::tar_stan_summary_join_data(summaries = tibble::tibble(bad_mcmc_x$summary()), data = bad_data)",
    good_mcmc_x = "stantargets::tar_stan_mcmc_run(stan_file = good_file_x, data = good_data)",
    good_diagnostics_x = "tibble::as_tibble(posterior::as_draws_df(good_mcmc_x$sampler_diagnostics()))",
    good_summary_x = "stantargets::tar_stan_summary_join_data(summaries = tibble::tibble(good_mcmc_x$summary()), data = good_data)",
    other = "f(1)"
  )
  meta <- data.frame(name = names(commands), data = paste0("hash_", names(commands)))
  reads <- character()
  read <- function(name) {
    reads <<- c(reads, name)
    stan_fixture(sub("_x$", "", name))
  }
  list(commands = commands, meta = meta, read = read, reads = function() reads)
}

test_that("stan_fits_health(): a row per check made on each built fit, its problem NA when it passed", {
  case <- health_case()
  health <- stan_fits_health(case$commands, case$meta, read = case$read)
  expect_equal(names(health), c("fit", "check", "ok", "problem", "advice"))
  bad <- health[health$fit == "bad_mcmc_x", ]
  expect_equal(bad$check, c("divergences", "treedepth", "ebfmi", "rhat", "ess"))
  expect_false(any(bad$ok))
  expect_match(bad$advice[1], "adapt_delta", fixed = TRUE)
  good <- health[health$fit == "good_mcmc_x", ]
  expect_true(all(good$ok))
  expect_true(all(is.na(good$problem)))
  # A fit whose targets aren't built: not checked, so not listed.
  unbuilt <- case$meta[case$meta$name != "good_summary_x", ]
  unbuilt$data[unbuilt$name == "good_diagnostics_x"] <- NA
  expect_false("good_mcmc_x" %in% stan_fits_health(case$commands, unbuilt, read = case$read)$fit)
  # Nothing Stan: an empty table of the same columns.
  none <- stan_fits_health(c(a = "f(1)"), data.frame(name = "a", data = "h"), read = case$read)
  expect_equal(nrow(none), 0)
  expect_equal(names(none), names(health))
})

test_that("a fit's health is read once per build of its targets", {
  case <- health_case()
  local_mocked_bindings(stan_health_cache = new.env(parent = emptyenv()))
  stan_fits_health(case$commands, case$meta, read = case$read)
  n <- length(case$reads())
  stan_fits_health(case$commands, case$meta, read = case$read)
  expect_equal(length(case$reads()), n) # cached
  rebuilt <- case$meta
  rebuilt$data[rebuilt$name == "bad_summary_x"] <- "new_hash"
  stan_fits_health(case$commands, rebuilt, read = case$read)
  expect_gt(length(case$reads()), n)
})

test_that("the Problems pane lists a fit that fails Stan's checks, in Stan's words", {
  case <- health_case()
  stan <- stan_fits_health(case$commands, case$meta, read = case$read)
  table <- problems_table(data.frame(name = "other", error = "no data", warnings = NA), stan = stan)
  expect_equal(table$name, c("other", "bad_mcmc_x")) # errors first
  row <- table[table$name == "bad_mcmc_x", ]
  expect_equal(row$problem, "Stan")
  expect_match(row$message, "^2 divergent transitions after warmup")
  expect_match(row$message, "And 4 more: tree depth, E-BFMI, R-hat and ESS.", fixed = TRUE)
  # A healthy fit has no row.
  expect_false("good_mcmc_x" %in% table$name)
})

test_that("tar_board_state() names a fit that fails Stan's checks, and prints it", {
  skip_on_cran()
  fixtures <- normalizePath(test_path("fixtures", "stan"), winslash = "/") # before local_pipeline() moves
  local_pipeline()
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
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  state <- tar_board_state()
  expect_equal(unique(state$stan$fit), "bad_mcmc_funnel")
  expect_equal(state$stan$check, c("divergences", "treedepth", "ebfmi", "rhat", "ess"))
  expect_false(any(state$stan$ok))
  printed <- cli::ansi_strip(paste(capture.output(print(state), type = "message"), collapse = "\n"))
  expect_match(printed, "Stan's checks failed:", fixed = TRUE)
  expect_match(printed, "`bad_mcmc_funnel`: 2 divergent transitions", fixed = TRUE)
})
