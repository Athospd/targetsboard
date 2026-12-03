# "Finding your way in a large graph"'s GIF (#434, article 5): 64 targets;
# a search for "warning: ties" lists and lights up the three that warned,
# and Enter shows the first, zoomed in, with its pane.
# The test_scale_static example at 30 reps, a warning every 10, built
# before the take. ../../gif.py runs it from the package folder, with
# DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "large-graph", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir)
script <- readLines(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_test_scale_static.R"))
setting <- "n_reps <- 1000; warn_every <- 100; error_every <- 1000"
stopifnot(sum(script == setting) == 1)
script[script == setting] <- "n_reps <- 30; warn_every <- 10; error_every <- 1000"
writeLines(script, file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
min_nodes <- 60
source(file.path(DEMO, "gif-take.R"))

type_text <- function(text) {
  for (ch in strsplit(text, "")[[1]]) { s$Input$insertText(text = ch); hold(0.08) }
}
enter <- function() { key("keyDown", "Enter", "Enter", 13); key("keyUp", "Enter", "Enter", 13) }
search_box <- ".tb-search .selectize-input"

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.2)

# A search: the three targets that warned light up, the rest dims.
click(search_box, dur = 0.5)
type_text("warning: ties")
until("document.querySelectorAll('.react-flow__node.tb-focused').length >= 3", 10)
hold(1.6)
# Enter shows the first one, with its pane.
enter()
preview_cut("p.innerText.includes('ties')")
hold(2.6)
home()
hold(1.0)

finish_take()
app$stop()
