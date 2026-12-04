# A small stantargets showcase (#452): the eight schools (Rubin 1981),
# centred and non-centred, fitted on the same data, and a plot that compares
# their posteriors of tau, the spread between schools. 12 targets.
#
# Needs cmdstanr and stantargets (neither is on CRAN), posterior, ggplot2,
# and CmdStan:
#
#   install.packages(c("cmdstanr", "stantargets"),
#     repos = c("https://stan-dev.r-universe.dev", "https://ropensci.r-universe.dev", getOption("repos")))
#   cmdstanr::install_cmdstan()
#
#   Sys.setenv(TAR_CONFIG = "inst/examples/pipelines/_targets.yaml", TAR_PROJECT = "stan_demo")
#   targets::tar_make()
#   targetsboard::tar_board()
#
# The first run compiles both models, a minute or so; then a run takes
# seconds. The models are copied to stan_files/ next to the store, and
# compiled there.
#
# Try: break a line of stan_files/schools_noncentered.stan (std_normal() as
# std_norml()). Only that model's targets and the plot go outdated; Run, and
# its fit fails with stanc's error while the centred fit stays up to date.
# Fix it and Run again: only those targets rebuild.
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

# tau's posterior draws from each fit, side by side.
plot_tau <- function(centered, noncentered) {
  draws <- rbind(
    data.frame(model = "centred", tau = centered$tau),
    data.frame(model = "non-centred", tau = noncentered$tau)
  )
  ggplot2::ggplot(draws, ggplot2::aes(tau, fill = model)) +
    ggplot2::geom_density(alpha = 0.5, colour = NA) +
    ggplot2::coord_cartesian(xlim = c(0, 25)) +
    ggplot2::labs(
      title = "Eight schools: tau",
      subtitle = "Posterior, per parametrisation",
      x = "tau", y = NULL, fill = NULL
    ) +
    ggplot2::theme_minimal(base_size = 13)
}

list(
  tar_stan_mcmc(
    schools,
    c(centered = stan("schools_centered.stan"), noncentered = stan("schools_noncentered.stan")),
    data = list(
      J = 8,
      y = c(28, 8, -3, 7, -1, 1, 18, 12),
      sigma = c(15, 10, 16, 11, 9, 11, 10, 18)
    ),
    chains = 2, iter_warmup = 500, iter_sampling = 500,
    refresh = 0, quiet = TRUE, seed = 1
  ),
  tar_target(tau_plot, plot_tau(schools_draws_centered, schools_draws_noncentered))
)
