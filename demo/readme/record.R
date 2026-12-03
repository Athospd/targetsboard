# The README's GIF (#438), also the site's home page: an error found, fixed
# and rebuilt, nothing else rerunning. Take four's pipeline (../v4/
# pipeline.R) and fix, in Nord dark (#434's GIF theme), driven through
# ../gif-take.R; ../gif.py renders it and cuts the GIF.
#
# Uses the installed targetsboard: R CMD INSTALL . first. ../gif.py runs
# it from the package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "readme", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

source(file.path(DEMO, "v4", "pipeline.R"))
dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
write_demo_v4(dir)
min_nodes <- 16
source(file.path(DEMO, "gif-take.R"))

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(0.8)

# A run: the targets build, one errors.
click("#board-run-all", dur = 0.6)
speed(4)
until(status_is("forecast", "errored"), 60)
speed(1)
cam_on(node("forecast"), 1.8, CUT)
hold(1.0)
skip(TRUE); until(run_over, 40); hold(0.2); skip(FALSE)
dismiss()
home()

# The Problems tab lists it.
click(tab("problems"))
hold(0.4)
cam(480, 190, 2.1, CUT)
hold(1.4)
home()
click(tab("board"), dur = 0.4)
hold(0.3)

# Its error and traceback in the Value pane.
click(node("forecast"), double = TRUE)
preview_cut("p.innerText.includes('Traceback')")
fit()
frame_on(c(sprintf("%s .tb-problem-title", preview), sprintf("%s .tb-traceback", preview)), max_zoom = 2.2, dur = CUT)
hold(2.0)
home()

# The fix, in the script.
ev("code", on = TRUE, file = "_targets.R",
   before = "tar_target(forecast, predict(model, newdata = cbind(",
   old = "  data.frame(Temp = 90, wind = 8),",
   new = "  data.frame(Temp = 90, Wind = 8),",
   after = "  Solar.R = 200, month = 'July')))")
hold(1.4)
write_demo_v4(dir, fixed = TRUE)
ev("code_saved")
hold(0.8)
ev("code", on = FALSE)

# Rebuild only that target: nothing else reruns.
click(node("forecast"))
until(has(".tb-node-toolbar [data-action='run']"), 5)
frame_on(c(".tb-node-toolbar", node("forecast"), node("model")), max_zoom = 1.9, dur = CUT)
hold(0.4)
click(".tb-node-toolbar [data-action='run']", dur = 0.4)
hold(0.4)
wait_cut(status_is("forecast", "uptodate"), 40)
hold(0.4)
skip(TRUE); until(run_over, 30); hold(0.2); skip(FALSE)  # the summary says it: 1 built
home()
hold(2.0)

finish_take()
app$stop()
