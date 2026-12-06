# "Watching a run"'s GIF (#434, articles 12 and 13): Run all on two crew
# workers; the run summary counts as nodes build two at a time; the Workers
# tab mid-run; after it, the Log tab's timeline on two lanes. A small
# pipeline written here, the article's own. ../../gif.py runs it from the
# package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "watching-a-run", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir)
writeLines(c(
  "library(targets)",
  "tar_option_set(controller = crew::crew_controller_local(workers = 2))",
  "nap <- function(...) { Sys.sleep(1); 1 }",
  "list(",
  "  tar_target(n, 1:6),",
  "  tar_target(step, nap(n), pattern = map(n)),",
  "  tar_target(total, sum(step)),",
  "  tar_target(report, nap(total))",
  ")"
), file.path(dir, "_targets.R"))
min_nodes <- 4
source(file.path(DEMO, "gif-take.R"))
# The Workers tab shows once the poller has found crew.
until(sprintf("document.querySelector(\"%s\")?.offsetParent != null", tab("workers")), 60)

summary <- ".tb-run-summary"

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# Run all: the run summary counts while two targets build at a time.
click("#board-run-all", dur = 0.5)
until(has(".tb-run-summary-running"), 30)
frame_on(c(summary, node("step")), max_zoom = 1.6, dur = CUT)
hold(2.6)
home()

# The Workers tab, mid-run: the controller by its settings, 2 running.
click(tab("workers"), dur = 0.4)
until("(document.querySelector('.tb-workers .rt-tbody')?.textContent || '').includes('local, 2 workers')", 30)
frame_on(".tb-workers", max_zoom = 1.8, dur = CUT)
hold(2.4)
home()

# After the run: the Log tab's timeline, overlapping targets on two lanes.
skip(TRUE); until(run_over, 60); hold(0.3); skip(FALSE)
dismiss()
click(tab("log"), dur = 0.4)
until("document.querySelectorAll('.tb-log-timeline .tb-timeline-lane').length >= 2", 30)
frame_on(".tb-log-timeline", max_zoom = 1.8, dur = CUT)
hold(3.2)
home()
hold(0.8)

finish_take()
app$stop()
