# The court-data showcase GIF (#522): the judicial example
# (targets_judicial.R) from an empty store. Run all fills a branch per
# process; one download times out, and its branch is red, named by its CNJ
# number; then a decision's PDF, its chunks, a glimpse of the chunks' table
# in the database, and the two searches side by side.
#
# The decisions are fictitious. Records in a folder that names no user. The
# report needs Quarto: set QUARTO_R if Quarto doesn't find R by itself.
# ../gif.py runs it from the package folder, with DEMO_DIR and DEMO_OUT set:
#   python demo/gif.py judicial
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "judicial", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- if (.Platform$OS.type == "windows") "C:/tbgif/judicial" else "/tmp/tbgif/judicial"
unlink(dir, recursive = TRUE)
dir.create(dir, recursive = TRUE)
pipelines <- file.path(DEMO, "..", "inst", "examples", "pipelines")
script <- readLines(file.path(pipelines, "targets_judicial.R"))
stopifnot(sum(grepl("inst/examples/pipelines/judicial", script, fixed = TRUE)) == 1)
writeLines(sub("inst/examples/pipelines/judicial", "judicial", script, fixed = TRUE), file.path(dir, "_targets.R"))
file.copy(file.path(pipelines, "judicial"), dir, recursive = TRUE)
file.copy(file.path(dir, "judicial", "_targetsboard.R"), dir) # the board's glimpse hook
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))
# Opens a target's pane: the pane may cover its node, so from JS.
open_pane <- function(id) js(sprintf("document.querySelector(\"%s\").dispatchEvent(new MouseEvent('dblclick', {bubbles: true}))", node(id)))
branch <- function(label) sprintf("[...document.querySelectorAll('.tb-branches .tb-branch')].find(b => b.innerText.includes('%s')).click()", label)

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.2)

# Run all: a branch per process downloads, and the patterns fill.
click("#board-run-all", dur = 0.45)
until(has(".tb-run-summary-running"), 20)
hold(4.5)
wait_cut(run_over, 120)
hold(1.6)
dismiss() # the run's notification would cover the pane's lower buttons

# One download timed out: pdf_file's branches, named by CNJ number, the
# red one first; its error.
click(node("pdf_file"))
until(has(".tb-node-toolbar [data-action='unfold']"), 5)
click(".tb-node-toolbar [data-action='unfold']", dur = 0.45)
until(has(".tb-branches .tb-branch.tb-status-errored"), 15)
frame_on(c(node("pdf_file"), ".tb-branches"), max_zoom = 2.0, dur = CUT)
hold(2.2)
click(".tb-branches .tb-branch.tb-status-errored", dur = 0.45)
preview_cut("p.innerText.includes('Timeout')")
frame_on(c(".tb-preview-pane .tb-problem-branches"), max_zoom = 1.8, dur = CUT)
hold(2.6)
home()

# A decision's PDF, as it was downloaded (the pattern's problems come first
# in its pane, so the camera goes to its value).
js(branch("1023456-50"))
preview_cut("!!p.querySelector('.tb-preview-document') && p.innerText.includes('1023456-50')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-preview", max_zoom = 1.6, dur = CUT)
hold(2.6)
home()

# Its chunks: a row per chunk.
escape()
click(node("chunks"), double = TRUE)
preview_cut("!!p.querySelector('.tb-preview-widget') && p.innerText.includes('chunk')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-preview", max_zoom = 1.6, dur = CUT)
hold(2.4)
home()

# The chunks' table, glimpsed in the database: asks first, with the SQL.
open_pane("db_tables")
preview_cut("!!document.querySelector('[id$=\"-glimpse-ask_rows\"]')")
until("(() => { const b = document.querySelector('[id$=\"-glimpse-ask_rows\"]'); return !!b && !b.disabled; })()", 30)
js("document.querySelector('.tb-glimpse').scrollIntoView({block: 'center'})")
hold(0.3)
click("[id$='-glimpse-ask_rows']", dur = 0.45)
until(has(".modal [id$='-glimpse-run_rows']"), 15)
frame_on(".modal-dialog", max_zoom = 1.6, dur = CUT)
hold(1.8)
click(".modal [id$='-glimpse-run_rows']", dur = 0.45)
wait_cut("!document.querySelector('.modal') && !!document.querySelector('.tb-remote-banner')", 60)
js("document.querySelector('.tb-remote-banner').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-remote-read", max_zoom = 1.6, dur = CUT)
hold(2.6)
home()

# The two searches, by meaning and by words, side by side.
open_pane("search_demo")
preview_cut("!!p.querySelector('.tb-preview-widget') && p.innerText.includes('meaning')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-preview-body", max_zoom = 1.6, dur = CUT)
hold(3.0)
home()
hold(1.0)

finish_take()
app$stop()
