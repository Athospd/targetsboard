# "Get started"'s GIF (#434, article 1): a board on a pipeline that never
# ran, Run all turns its targets green, and a click shows a target's value.
# The airquality example (inst/examples/pipelines/targets_airquality.R), as
# the article tells readers to copy it. ../../gif.py runs it from the
# package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "get-started", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir)
file.copy(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"), file.path(dir, "_targets.R"))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.2)

# Run all: every target builds, and turns green.
click("#board-run-all", dur = 0.6)
speed(3)
until(has(".tb-run-summary-running"), 20)  # run_over holds before the run starts too
until(run_over, 90)
speed(1)
dismiss()
hold(1.2)

# A double-click on a target opens its value.
click(node("ozone_plot"), double = TRUE)
preview_cut("!!p.querySelector('img')")
frame_on(c(node("ozone_plot"), preview), max_zoom = 1.6, dur = CUT)
hold(2.5)
home()
hold(1.2)

finish_take()
app$stop()
