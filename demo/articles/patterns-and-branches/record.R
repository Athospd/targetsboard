# "Patterns and branches"'s GIF (#434, article 9): ozone_model, a pattern over
# months, failed on one month. Its toolbar's Branches shows them under it,
# named by month, the failing one first; the failing branch's pane has its
# error and the slice it ran on; then August, a branch that built, previewed alone.
# The airquality example with fit_month() failing on September, built before
# the take. It shows the Debug section, so it records in a folder whose path
# names no user. ../../gif.py runs it from the package folder, with DEMO_DIR
# and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "patterns-and-branches", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- if (.Platform$OS.type == "windows") "C:/tbgif/patterns-and-branches" else "/tmp/tbgif/patterns-and-branches"
unlink(dir, recursive = TRUE)
dir.create(dir, recursive = TRUE)
script <- readLines(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"))
fit <- "  fit <- lm(Ozone ~ Temp + Wind, data = clean[clean$month == month, ])"
stopifnot(sum(script == fit) == 1)
script <- append(script, '  if (month == "September") stop("too few hot days in ", month)', after = which(script == fit) - 1)
writeLines(script, file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# ozone_model failed on one of its branches.
click(node("ozone_model"))
until(has(".tb-node-toolbar [data-action='unfold']"), 5)
frame_on(c(node("ozone_model"), ".tb-node-toolbar"), max_zoom = 2.0, dur = CUT)
hold(1.0)

# Branches: under it, named by month, the failing one first.
click(".tb-node-toolbar [data-action='unfold']", dur = 0.45)
until(has(".tb-branches .tb-branch"), 10)
frame_on(c(node("ozone_model"), ".tb-branches"), max_zoom = 2.0, dur = CUT)
hold(2.0)

# The failing branch, in the pattern's problems: its error, and the slice
# of months it ran on.
click(".tb-branches .tb-branch.tb-status-errored", dur = 0.45)
preview_cut("!!p.querySelector('.tb-problem-branch')")
js("document.querySelector('.tb-problem-branch details.tb-branch-inputs > summary').click()")
until("(() => { const d = document.querySelector('.tb-problem-branch details.tb-branch-inputs'); return !!d && d.open && d.innerText.includes('slice'); })()", 20)
js("document.querySelector('.tb-problem-branches').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-problem-branches", max_zoom = 2.0, dur = CUT)
hold(3.0)
home()

# A branch that built, August: its value alone, with the picker to step
# through the others. Its button is under the pane, so it's clicked from JS.
js("[...document.querySelectorAll('.tb-branches .tb-branch')].find(b => b.innerText === 'August').click()")
preview_cut("!!p.querySelector('.tb-preview-branches') && !!p.querySelector('.tb-preview-widget')")
js("document.querySelector('.tb-preview-pane .tb-preview-header').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(c(".tb-preview-pane .tb-preview-header", ".tb-preview-pane .tb-preview-branches", ".tb-preview-pane .tb-preview-widget"), max_zoom = 1.8, dur = CUT)
hold(2.6)
home()
hold(1.0)

finish_take()
app$stop()
