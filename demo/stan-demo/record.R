# The stantargets showcase GIF (#452): the eight schools example
# (targets_stan_demo.R) with a typo in the non-centred model, built before
# the take, so it opens on a red fit. The Problems tab shows the failed compile;
# the typo is fixed and the board refreshed, and only the non-centred model's
# targets and the plot are outdated; Run all rebuilds just those (the
# compile is cut); then the fit's summary and the tau plot in the Value pane.
#
# Needs cmdstanr, stantargets, posterior and CmdStan: STAN_LIB, a library
# with the first three, and CMDSTAN, CmdStan's folder. Records in a folder
# that names no user, since stanc's error names the model's path.
# ../gif.py runs it from the package folder, with DEMO_DIR and DEMO_OUT set:
#   STAN_LIB=... CMDSTAN=... python demo/gif.py stan-demo
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "stan-demo", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
stan_lib <- Sys.getenv("STAN_LIB")
stopifnot(nzchar(stan_lib), nzchar(Sys.getenv("CMDSTAN")))
# The board's runs and the prebuild are other processes: they get these too.
Sys.setenv(R_LIBS = paste(c(Sys.getenv("R_LIBS"), stan_lib), collapse = .Platform$path.sep))
.libPaths(c(.libPaths(), stan_lib))

dir <- if (.Platform$OS.type == "windows") "C:/tbgif/stan-demo" else "/tmp/tbgif/stan-demo"
unlink(dir, recursive = TRUE)
dir.create(file.path(dir, "stan"), recursive = TRUE)
pipelines <- file.path(DEMO, "..", "inst", "examples", "pipelines")
script <- readLines(file.path(pipelines, "targets_stan_demo.R"))
stopifnot(sum(grepl("inst/examples/pipelines/stan", script, fixed = TRUE)) == 1)
writeLines(sub("inst/examples/pipelines/stan", "stan", script, fixed = TRUE), file.path(dir, "_targets.R"))
file.copy(file.path(pipelines, "stan", "schools_centered.stan"), file.path(dir, "stan"))
model <- file.path(dir, "stan", "schools_noncentered.stan")
good <- readLines(file.path(pipelines, "stan", "schools_noncentered.stan"))
stopifnot(sum(grepl("std_normal()", good, fixed = TRUE)) == 1)
writeLines(good, model)
build <- function(dir) callr::r(function(dir) { setwd(dir); try(targets::tar_make(reporter = "silent")) }, list(dir = dir))
build(dir) # compiles and fits both, clean
writeLines(sub("std_normal()", "std_norml()", good, fixed = TRUE), model)
build(dir) # the non-centred fit fails to compile
min_nodes <- 12
source(file.path(DEMO, "gif-take.R"))

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.2)

# The non-centred fit is red.
cam_on(node("schools_mcmc_noncentered"), 1.6, CUT)
hold(1.4)
home()

# The Problems tab: the compile failed.
click(tab("problems"))
until(has("#board-problems-table .rt-tbody .rt-tr"), 10)
hold(0.3)
frame_on("#board-problems-table", max_zoom = 1.8, dur = CUT)
hold(2.2)
home()
click(tab("board"))
hold(0.6)

# The typo fixed, the board refreshed: only that model's targets and the
# plot are outdated; the data and the centred fit stay up to date.
writeLines(good, model)
click("#board-script-refresh", dur = 0.5)
wait_cut("!!document.querySelector(\".react-flow__node[data-id='schools_file_noncentered'] .tb-status-outdated\")", 60)
hold(1.8)

# Run all: just those rebuild (the compile is cut).
click("#board-run-all", dur = 0.5)
until(has(".tb-run-summary-running"), 30)
hold(0.8)
wait_cut(run_over, 300)
hold(1.6)

# The fit's summary, then the plot.
click(node("schools_summary_noncentered"), double = TRUE)
preview_cut("p.innerText.includes('schools_summary_noncentered') && !!p.querySelector('.rt-table')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-preview", max_zoom = 1.6, dur = CUT)
hold(2.2)
home()
fit() # the open pane covers the plot's node: fit the graph beside it
click(node("tau_plot"), double = TRUE)
preview_cut("p.innerText.includes('tau_plot') && !!p.querySelector('img')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-preview", max_zoom = 1.6, dur = CUT)
hold(2.4)
home()
hold(0.8)

finish_take()
app$stop()
