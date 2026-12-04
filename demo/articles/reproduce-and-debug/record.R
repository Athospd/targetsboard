# "Reproduce and debug a target"'s GIF (#434, article 8): clean warned, with
# no traceback; Stop at warnings on, clean invalidated and run again, red now,
# with a traceback through clean_air(); then its Debug run code. The
# airquality example as it is, built before the take. It shows the Debug
# section, so it records in a folder whose path names no user (gif-take.R
# hides Debug otherwise). ../../gif.py runs it from the package folder, with
# DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "reproduce-and-debug", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- if (.Platform$OS.type == "windows") "C:/tbgif/reproduce-and-debug" else "/tmp/tbgif/reproduce-and-debug"
unlink(dir, recursive = TRUE)
dir.create(dir, recursive = TRUE)
file.copy(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"), file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# clean warned: its pane has the warning, and no traceback.
click(node("clean"), double = TRUE)
preview_cut("p.innerText.includes('days with no ozone reading dropped')")
frame_on(c(node("clean"), sprintf("%s .tb-problem-title", preview)), max_zoom = 1.8, dur = CUT)
hold(2.0)
home()

# Stop at warnings, in the Control Panel.
frame_on(".tb-run-modes", max_zoom = 2.0, dur = CUT)
hold(0.4)
click("#board-run-stop_at_warnings", dur = 0.45)
hold(1.0)
home()

# Up to date, it would be skipped: invalidate it, then run it.
click(node("clean"))
until(has(".tb-node-toolbar [data-action='invalidate']"), 5)
frame_on(c(node("clean"), ".tb-node-toolbar"), max_zoom = 1.8, dur = CUT)
click(".tb-node-toolbar [data-action='invalidate']", dur = 0.45)
until(has("#board-run-invalidate_confirm"), 5)
hold(0.3)
click("#board-run-invalidate_confirm", dur = 0.45)
wait_cut("!document.querySelector('.modal.show')", 10)
until(has(".tb-node-toolbar [data-action='run']"), 5)
click(".tb-node-toolbar [data-action='run']", dur = 0.45)
until(has(".tb-run-summary-running"), 20)
wait_cut(status_is("clean", "errored"), 60)
skip(TRUE); until(run_over, 30); hold(0.2); skip(FALSE)
dismiss()
hold(1.0)
home()

# Red now: stopped at its warning, with a traceback through clean_air().
click(node("clean"), double = TRUE)
preview_cut("p.innerText.includes('Traceback')")
frame_on(c(sprintf("%s .tb-problem-title", preview), sprintf("%s .tb-traceback", preview)), max_zoom = 2.0, dur = CUT)
hold(2.4)
home()

# Its Debug section: the run that stops inside it, in your console.
js("document.querySelector('.tb-preview-pane .tb-code-debug_run').scrollIntoView({block: 'center'})")
hold(0.4)
frame_on(".tb-preview-pane .tb-code-debug_run", max_zoom = 2.0, dur = CUT)
hold(2.4)
home()
hold(1.0)

finish_take()
app$stop()
