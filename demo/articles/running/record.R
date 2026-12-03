# "Running your pipeline"'s GIF (#434, article 2): plot_trend() changed, so
# its three plots are outdated and a pane says why; two are selected and
# run, and the third stays outdated. The airquality example, built before the
# take, then plot_trend() edited. ../../gif.py runs it from the package
# folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "running", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir)
script <- readLines(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"))
writeLines(script, file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
stopifnot(sum(grepl("geom_line(linewidth = 0.9", script, fixed = TRUE)) == 1)
writeLines(sub("geom_line(linewidth = 0.9", "geom_line(linewidth = 1.6", script, fixed = TRUE), file.path(dir, "_targets.R"))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))
app$wait_for_js(status_is("trend_plot_Temp", "outdated"), timeout = 30000)

ctrl <- function(type) key(type, "Control", "ControlLeft", 17, modifiers = if (type == "keyDown") 2 else 0)
plots <- c(node("trend_plot_Solar.R"), node("trend_plot_Temp"), node("trend_plot_Wind"))

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# plot_trend() changed: its three plots are outdated, and a pane says why.
click(node("trend_plot_Solar.R"), double = TRUE)
preview_cut("!!p.querySelector('.tb-why') && !!p.querySelector('img')")
frame_on(c(plots, ".tb-preview-pane .tb-why"), max_zoom = 1.6, dur = CUT)
hold(2.4)
home()
click("button.collapse-toggle[aria-controls='board-preview-sidebar']", dur = 0.4)
hold(0.4)
fit()

# Two selected (a click, then Ctrl-click), run from their toolbar.
click(node("trend_plot_Temp"))
ctrl("keyDown")
click(node("trend_plot_Wind"), modifiers = 2)
ctrl("keyUp")
until(has(".tb-group-toolbar [data-action='run']"), 5)
frame_on(c(plots, ".tb-group-toolbar"), max_zoom = 1.8, dur = CUT)
hold(0.8)
click(".tb-group-toolbar [data-action='run']", dur = 0.5)
until(has(".tb-run-summary-running"), 20)
wait_cut(paste(status_is("trend_plot_Temp", "uptodate"), "&&", status_is("trend_plot_Wind", "uptodate")), 60)
skip(TRUE); until(run_over, 30); hold(0.2); skip(FALSE)
dismiss()
hold(2.2)  # two built, the third still outdated
home()
hold(1.2)

finish_take()
app$stop()
