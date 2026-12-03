# The pitch GIF: someone asks Claude for an ML pipeline on a DuckDB file;
# the board draws it as the script grows, the run turns it green, and the
# previews show the results. The terminal is drawn in post (assemble.py)
# from the events logged here. Uses the targetsboard in PITCH_LIB.
DEMO <- Sys.getenv("DEMO_DIR"); OUT <- Sys.getenv("DEMO_OUT"); SRC <- Sys.getenv("PITCH_SRC")
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
dir <- "C:/Users/Public/churn"
unlink(dir, recursive = TRUE); dir.create(file.path(dir, "R"), recursive = TRUE)
source(file.path(SRC, "make_db.R")); make_db(dir)
# The board reads _targetsboard.R at start (and on Refresh), so it's there
# first; Claude's terminal shows it written after _targets.R.
file.copy(file.path(SRC, "_targetsboard.R"), dir)

library(shinytest2)
SCALE <- 2
PAGE <- c(960, 864)
chromote::set_chrome_args(c(chromote::default_chrome_args(), sprintf("--force-device-scale-factor=%d", SCALE)))
writeLines(c("options(targetsboard.theme = 'Nord')", "targetsboard::tar_board_app()"), file.path(dir, "app.R"))
app <- AppDriver$new(dir, name = "pitch", width = PAGE[1], height = PAGE[2], load_timeout = 60000)
app$run_js("document.querySelector('bslib-input-dark-mode').setAttribute('mode', 'dark')")
app$wait_for_js("document.documentElement.dataset.bsTheme === 'dark'", timeout = 10000)
app$wait_for_js("document.querySelector('.tb-no-script') !== null", timeout = 60000)
s <- app$get_chromote_session()
Sys.sleep(1)
source(file.path(DEMO, "driver.R"))
pos <- c(700, 600)

NODES <- ".react-flow__node"
zoom_on <- function(sels, pad = 24) {
  r <- unlist(js(sprintf(
    "(() => { let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
       for (const s of %s) for (const e of document.querySelectorAll(s)) {
         const r = e.getBoundingClientRect(); if (!r.width) continue;
         x0 = Math.min(x0, r.left); y0 = Math.min(y0, r.top); x1 = Math.max(x1, r.right); y1 = Math.max(y1, r.bottom); }
       return x1 < x0 ? null : [x0, y0, x1 - x0, y1 - y0]; })()", jsonlite::toJSON(sels))))
  if (length(r) == 4) ev("zoom", x = r[1] - pad, y = r[2] - pad, w = r[3] + 2 * pad, h = r[4] + 2 * pad)
}
zoom_home <- function() ev("zoom", x = 0, y = 0, w = PAGE[1], h = PAGE[2])
node_ids <- function() unlist(js("[...document.querySelectorAll('.react-flow__node')].map(n => n.dataset.id)"))
node_rect <- function(id) unlist(js(sprintf(
  "(() => { const r = document.querySelector(\".react-flow__node[data-id='%s']\").getBoundingClientRect(); return [r.x, r.y, r.width, r.height]; })()", id)))
all_built <- "document.querySelectorAll('.react-flow__node .tb-status-uptodate').length >= 12"

# ---- The script, target by target ------------------------------------------------------
script <- readLines(file.path(SRC, "_targets.R"))
head_end <- grep("^list[(]$", script)
# Each target's lines: from its "tar_target(" to the next one.
starts <- grep("^  tar_target[(]", script)
ends <- c(starts[-1] - 1, length(script) - 1)
version <- function(k) {
  body <- unlist(lapply(seq_len(k), function(i) script[starts[i]:ends[i]]))
  body[length(body)] <- sub(",$", "", body[length(body)])
  c(script[1:head_end], body, ")")
}
STAGES <- c(2, 4, 7, 8, 12) # what each write adds: data, prep, the three models, predictions, results

start_run <- function() {
  run <<- callr::r_bg(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") },
                      args = list(dir = dir), env = c(callr::rcmd_safe_env(), R_LIBS = Sys.getenv("R_LIBS")))
}

# Close the preview and leave the canvas, so the next node isn't under it.
close_preview <- function() {
  toggle(left = FALSE)
  escape()
  click(at = c(300, 760), dur = 0.3)
  hold(0.3)
}
look_at <- function(id, what, sec, zoom = NULL) {
  zoom_home()
  click(node(id), double = TRUE, dur = 0.35)
  preview_cut(what)
  # Full-screen: the card's expand button, and the value redrawn to fill it.
  click(".tb-preview .bslib-full-screen-enter", dur = 0.35)
  skip(TRUE); hold(1.2); preview_shows(what); hold(0.4); skip(FALSE)
  if (!is.null(zoom)) zoom_on(zoom, pad = 30)
  hold(sec)
  skip(TRUE); zoom_home(); escape(); hold(0.6); close_preview(); skip(FALSE)
}

# ---- The take ------------------------------------------------------------------------------
toggle(left = TRUE) # the Control Panel folds away: the canvas gets the room
Sys.sleep(1)
s$Page$startScreencast(format = "jpeg", quality = 90, maxWidth = PAGE[1] * SCALE, maxHeight = PAGE[2] * SCALE, everyNthFrame = 1)
track(pos)
hold(0.6)
ev("prompt", text = "Build an ML pipeline that predicts customer churn from data/churn.duckdb. Compare a few models.")
hold(2.6)
ev("say", text = "I'll look at the database first.")
hold(0.5)
ev("tool", label = "Bash(duckdb data/churn.duckdb -c \"DESCRIBE customers\")")
hold(0.6)
ev("result", text = "customers: 5,000 rows, 20 columns, churn yes/no")
hold(0.5)
ev("tool", label = "Write(R/functions.R)")
file.copy(file.path(SRC, "functions.R"), file.path(dir, "R"), overwrite = TRUE)
hold(0.4)
ev("tool", label = "Write(_targets.R)")
seen <- character()
for (k in STAGES) {
  writeLines(version(k), file.path(dir, "_targets.R"))
  skip(TRUE)
  until(sprintf("document.querySelectorAll('.react-flow__node').length >= %d", k), 30)
  hold(0.8)
  # Top to bottom: the graph fills the board's near-square pane.
  js("[...document.querySelectorAll('button')].find(b => b.innerText.trim() === 'Tidy vertically').click()")
  hold(1.0) # the layout and the fit settle
  skip(FALSE)
  ids <- setdiff(node_ids(), seen)
  for (id in ids) { r <- node_rect(id); ev("pop", id = id, x = r[1], y = r[2], w = r[3], h = r[4]) }
  seen <- c(seen, ids)
  zoom_on(NODES, pad = 60)
  hold(0.6)
}
ev("result", text = "12 targets, from the database to the model comparison")
hold(0.4)
ev("tool", label = "Write(_targetsboard.R)")
hold(0.3)
ev("result", text = "gt tables preview as tables on the board")
hold(0.6)
ev("tool", label = "Bash(Rscript -e \"targets::tar_make()\")")
start_run()
speed(5)
while (run$is_alive()) hold(0.2)
until(all_built, 30)
hold(0.4)
speed(1)
ev("result", text = "12 targets built in 16 s")
hold(0.3)
ev("answer", text = "Gradient boosting wins: AUC 0.926 on held-out customers, ahead of the random forest (0.915) and logistic regression (0.833).")
hold(1.2)

look_at("metrics_table", "p.innerText.includes('Which model')", 2.4, zoom = ".tb-preview .gt_table")
look_at("roc_plot", "!!p.querySelector('img')", 2.0)
look_at("importance_plot", "!!p.querySelector('img')", 2.0)
zoom_home()
hold(0.8)

finish_take()
app$stop()
