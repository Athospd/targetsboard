# Every pattern the board meets with stantargets (#443): fits, a broken fit,
# simulation studies, variational inference, compiling alone, several models
# in one call, a fit read by another call, custom summaries, SBC ranks and a
# model that doesn't compile. The models are in stan/.
#
# Needs cmdstanr and stantargets (neither is on CRAN), posterior, and
# CmdStan:
#
#   install.packages(c("cmdstanr", "stantargets"),
#     repos = c("https://stan-dev.r-universe.dev", "https://ropensci.r-universe.dev", getOption("repos")))
#   # or: remotes::install_github(c("stan-dev/cmdstanr", "ropensci/stantargets"))
#   cmdstanr::install_cmdstan()
#
#   Sys.setenv(TAR_CONFIG = "inst/examples/pipelines/_targets.yaml", TAR_PROJECT = "stan")
#   targets::tar_make()
#   targetsboard::tar_board()
#
# The models are copied to stan_files/ next to the store, and compiled there.
# The first run compiles five models, a minute or two.
#
# Try:
# - good: a healthy MCMC fit. Its targets: good_file_x (the model's path),
#   good_data, good_mcmc_x (the fit, compiled here), good_draws_x,
#   good_summary_x and good_diagnostics_x.
# - bad: Neal's funnel, centred. It builds, and targets calls it up to date,
#   but it has divergences, an R-hat far above 1.01 and a low E-BFMI.
# - sim: a simulation study, 2 batches of 2 reps, with rhat in its summaries.
# - vb: variational inference: no diagnostics target.
# - comp: compiling alone (tar_stan_compile()).
# - example: two models in one call, sharing example_data; each model's
#   targets get its suffix (_x, _y).
# - postpred: generated quantities from good's fit, another call's target.
# - custom_summary: a summary of good's fit with quantiles only (no rhat).
# - quant: a two-model simulation study whose summaries are quantiles only,
#   as in stantargets' simulation article: no rhat to judge reps by.
# - sbc: simulation-based calibration ranks (transform = get_ranks).
# - default_sum: a simulation study with no summaries =, so cmdstanr's
#   default summary (with rhat and ESS) applies.
# - broken: a model with a syntax error; stanc's message is the fit's error.
#   error = "continue" lets the rest build.
library(targets)
library(stantargets)

# The models, copied from stan/ next to this script into stan_files/ next to
# the store: Stan compiles where the model is, and this script may be in the
# installed package (#530), which may be read-only and which an update
# replaces (#541). A copy is refreshed when its source is newer, so an edit
# to either sticks.
stan_dir <- file.path(dirname(tar_config_get("store")), "stan_files")
stan <- function(file) {
  source <- file.path(dirname(tar_path_script()), "stan", file)
  copy <- file.path(stan_dir, file)
  if (!file.exists(copy) || file.mtime(source) > file.mtime(copy)) {
    dir.create(stan_dir, recursive = TRUE, showWarnings = FALSE)
    file.copy(source, copy, overwrite = TRUE, copy.date = TRUE)
  }
  copy
}

# SBC ranks (as stantargets' simulation article does): for each parameter in
# the data's .join_data, how many draws fall below its true value.
get_ranks <- function(data, draws) {
  draws <- draws[, colnames(draws) %in% names(data$.join_data), drop = FALSE]
  out <- lapply(colnames(draws), function(name) sum(draws[[name]] < data$.join_data[[name]]))
  as.data.frame(stats::setNames(out, colnames(draws)), check.names = FALSE)
}

# Few iterations (300 + 300): an example, not an analysis.
list(
  tar_stan_mcmc(
    good, stan("x.stan"), data = tar_stan_example_data(),
    iter_warmup = 300, iter_sampling = 300, refresh = 0, quiet = TRUE
  ),
  tar_stan_mcmc(
    bad, stan("funnel.stan"), data = list(),
    iter_warmup = 300, iter_sampling = 300, refresh = 0, quiet = TRUE
  ),
  tar_stan_mcmc_rep_summary(
    sim, stan("x.stan"), data = tar_stan_example_data(), batches = 2, reps = 2, variables = "beta",
    summaries = list(~posterior::quantile2(.x, probs = c(0.025, 0.975)), rhat = posterior::rhat),
    iter_warmup = 300, iter_sampling = 300, refresh = 0, quiet = TRUE
  ),
  tar_stan_vb(vb, stan("x.stan"), data = tar_stan_example_data(), quiet = TRUE),
  tar_stan_compile(comp, stan("x.stan"), quiet = TRUE),
  tar_stan_mcmc(
    example, c(x = stan("x.stan"), y = stan("y.stan")), data = tar_stan_example_data(),
    iter_warmup = 300, iter_sampling = 300, refresh = 0, quiet = TRUE
  ),
  tar_stan_gq_rep_summary(
    postpred, stan("gen.stan"), data = tar_stan_example_data(), fitted_params = good_mcmc_x,
    batches = 2, reps = 2, variables = "y_rep", quiet = TRUE
  ),
  tar_stan_summary(
    custom_summary, fit = good_mcmc_x, variables = "beta",
    summaries = list(~posterior::quantile2(.x, probs = c(0.25, 0.75)))
  ),
  tar_stan_mcmc_rep_summary(
    quant, c(x = stan("x.stan"), y = stan("y.stan")), data = tar_stan_example_data(),
    batches = 2, reps = 2, variables = "beta",
    summaries = list(~posterior::quantile2(.x, probs = c(0.025, 0.25, 0.75, 0.975))),
    iter_warmup = 300, iter_sampling = 300, refresh = 0, quiet = TRUE
  ),
  tar_stan_mcmc_rep_draws(
    sbc, stan("x.stan"), data = tar_stan_example_data(), batches = 2, reps = 2,
    variables = "beta", transform = get_ranks,
    iter_warmup = 300, iter_sampling = 300, refresh = 0, quiet = TRUE
  ),
  tar_stan_mcmc_rep_summary(
    default_sum, stan("x.stan"), data = tar_stan_example_data(), batches = 2, reps = 2,
    variables = "beta", iter_warmup = 300, iter_sampling = 300, refresh = 0, quiet = TRUE
  ),
  tar_stan_mcmc(broken, stan("broken.stan"), data = list(), quiet = TRUE, error = "continue")
)
