# "When a target fails"'s GIF (#434, article 4): a red target, the Problems
# tab, its error and traceback, then copying the code that reproduces it.
# The airquality example with forecast broken (wind for Wind), built before
# the take. It shows the Debug section, so it records in a folder whose path
# names no user (gif-take.R hides Debug otherwise). ../../gif.py runs it from
# the package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "when-a-target-fails", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- if (.Platform$OS.type == "windows") "C:/tbgif/when-a-target-fails" else "/tmp/tbgif/when-a-target-fails"
unlink(dir, recursive = TRUE)
dir.create(dir, recursive = TRUE)
script <- readLines(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"))
stopifnot(sum(grepl("Temp = 90, Wind = 8", script, fixed = TRUE)) == 1)
writeLines(sub("Temp = 90, Wind = 8", "Temp = 90, wind = 8", script, fixed = TRUE), file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# forecast is red.
cam_on(node("forecast"), 1.8, CUT)
hold(1.2)
home()

# The Problems tab lists it, and clean's warning.
click(tab("problems"))
until(has("#board-problems-table .rt-tbody .rt-tr"), 10)
hold(0.3)
frame_on("#board-problems-table", max_zoom = 1.8, dur = CUT)
hold(1.8)
home()

# A click on its row: its error and traceback, in its pane.
row <- js("[...document.querySelectorAll('#board-problems-table .rt-tbody .rt-tr-group')].findIndex(r => r.innerText.includes('forecast')) + 1")
click(sprintf("#board-problems-table .rt-tbody .rt-tr-group:nth-child(%d)", row))
preview_cut("p.innerText.includes('Traceback')")
frame_on(c(sprintf("%s .tb-problem-title", preview), sprintf("%s .tb-traceback", preview)), max_zoom = 2.0, dur = CUT)
hold(2.2)
home()

# Debug's Reproduce: the code that brings back its inputs and runs it, copied.
js("document.querySelector('.tb-preview-pane .tb-code-reproduce').scrollIntoView({block: 'center'})")
hold(0.4)
frame_on(".tb-preview-pane .tb-code-reproduce", max_zoom = 2.0, dur = CUT)
hold(1.2)
click(".tb-preview-pane .tb-code-reproduce .tb-copy", dur = 0.5)
hold(1.6)
home()
hold(1.0)

finish_take()
app$stop()
