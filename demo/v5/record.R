# Take five: a first-timer's first targets pipeline, built with Claude next
# to the board. It replays a real Claude Code session (session.json, from
# session.py) against a fresh project, in real time: each tool call writes
# or edits the same files at the same moment, the runs happen where Claude
# ran them, and the user's own steps (a typo, two presses of Run all) are
# done with the cursor. The board is recorded; assemble.py draws Claude's
# terminal and the editor beside it from the events logged here.
#
# Uses the installed targetsboard and nycflights13: R CMD INSTALL . first.
# make-demo-v5.py runs it from the package folder, with DEMO_DIR and DEMO_OUT.
library(shinytest2)
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "v5", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
SCALE <- 2
chromote::set_chrome_args(c(chromote::default_chrome_args(), sprintf("--force-device-scale-factor=%d", SCALE)))

session <- jsonlite::read_json(file.path(DEMO, "v5", "session.json"))
# The board shows the project's path: keep it short and free of a user name.
dir <- normalizePath(Sys.getenv("DEMO_PROJECT", file.path(OUT, "project")), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir, recursive = TRUE)
writeLines(c("options(targetsboard.theme = 'Nord')", "targetsboard::tar_board_app()"), file.path(dir, "app.R"))

# The board's pane in the finished video: 1180 x 960.
app <- AppDriver$new(dir, name = "demo-v5", width = 1180, height = 960, load_timeout = 60000)
app$run_js("localStorage.setItem('targetsboard.mode', 'dark'); location.reload();")
Sys.sleep(4)
app$wait_for_js("document.documentElement.dataset.bsTheme === 'dark'", timeout = 30000)
s <- app$get_chromote_session()
source(file.path(DEMO, "driver.R"))

# ---- Replaying the session --------------------------------------------------------
# The lines each answer is quoted for: verbatim, highlighted in the terminal.
QUOTES <- list(
  "Each `tar_target(name, command)` is one box on the board.",
  c("All 10 targets built in about 10 seconds", "Frontier (F9) is worst at 20.2 min"),
  "Only the heatmap rebuilt; the other 9 targets were skipped as already up to date.",
  c("It's a typo in your new line: `dep_dealy` should be `dep_delay`.", "The data and the weather targets stay cached"),
  "The typical flight leaves on time or early.",
  "both documents have arrows from:",
  "What will rerun: 7 of the 12 targets."
)
CAPTIONS <- c(
  "A target is one step. The board draws your pipeline as soon as the script exists.",
  "targets runs each step and saves its result.",
  "Change one step: only what depends on it runs again.",
  "When a step fails, the board shows where, and why.",
  "Fixed in seconds: nothing upstream ran again.",
  "Reports are targets too: they update when their results do.",
  "The data and the weather model never ran again. That's the time targets saves."
)

relative <- function(path) sub("^\\./", "", gsub("\\\\", "/", path))
read_file <- function(path) if (file.exists(file.path(dir, path))) paste(readLines(file.path(dir, path), warn = FALSE), collapse = "\n") else ""
write_file <- function(path, content, user = FALSE) {
  dir.create(dirname(file.path(dir, path)), showWarnings = FALSE, recursive = TRUE)
  before <- read_file(path)
  writeLines(content, file.path(dir, path), useBytes = TRUE)
  ev("file", path = path, before = before, content = content, user = user)
}

# A run, as Claude's Rscript ran it: in the project, in its own process.
run <- NULL
start_run <- function() {
  run <<- callr::r_bg(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") },
                      args = list(dir = dir), env = c(callr::rcmd_safe_env(), R_LIBS = Sys.getenv("R_LIBS")))
}
run_done <- function() is.null(run) || !run$is_alive()
legend_has <- function(text) sprintf(
  "[...document.querySelectorAll('button')].some((b) => b.innerText.replace(/\\s+/g, ' ').includes('%s'))", text)
board_idle <- legend_has("Running 0")
# Show a run going for a moment, then cut to its end.
watch_run <- function(live = 3) {
  hold(live)
  skip(TRUE)
  while (!run_done()) hold(0.5)
  until(board_idle, 60)
  hold(0.15)
  skip(FALSE)
}

tool_label <- function(e) {
  input <- e$input
  arg <- switch(e$name,
    Write = , Read = , Edit = relative(input$file_path),
    Bash = sub("\\s*2>&1.*$", "", input$command),
    Skill = input$skill,
    Glob = input$pattern,
    Grep = input$pattern,
    ""
  )
  arg <- sub("^.*plugins/cache/[^ ]*?/(references|SKILL)", "<plugin>/\\1", relative(arg))
  sprintf("%s(%s)", e$name, arg)
}

replay_turn <- function(n) {
  turn <- session[[n]]
  caption(CAPTIONS[[n]])
  for (e in turn) {
    switch(e$kind,
      prompt = { ev("prompt", turn = n, text = e$text); hold(min(3, 0.4 + nchar(e$text) * 0.018)); speed(2.5) },
      say = { ev("say", turn = n, text = e$text); hold(0.8) },
      result = { ev("result", id = e$id, text = e$text); hold(0.2) },
      tool = {
        ev("tool", turn = n, id = e$id, label = tool_label(e))
        path <- if (!is.null(e$input$file_path)) relative(e$input$file_path)
        if (e$name == "Write") write_file(path, e$input$content)
        if (e$name == "Edit") {
          content <- read_file(path)
          write_file(path, sub(e$input$old_string, e$input$new_string, content, fixed = TRUE))
        }
        hold(0.6)
        if (e$name == "Bash" && grepl("tar_make", e$input$command)) {
          speed(1)
          zoom_on(NODES)
          start_run()
          watch_run()
          speed(2.5)
        }
      },
      answer = {
        speed(1)
        ev("answer", turn = n, text = e$text, quotes = as.list(QUOTES[[n]]))
        hold(6)
      }
    )
  }
}

# ---- Narration beats and zooms ------------------------------------------------------------
# beat(n): where narration clip n starts (assemble.py fits each beat to its
# clip). zoom: the part of the page the board pane shows, in CSS pixels.
beat <- function(n) ev("beat", n = n)
NODES <- ".react-flow__node"
zoom_on <- function(sels, pad = 30) {
  r <- unlist(js(sprintf(
    "(() => { let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
       for (const s of %s) for (const e of document.querySelectorAll(s)) {
         const r = e.getBoundingClientRect(); if (!r.width) continue;
         x0 = Math.min(x0, r.left); y0 = Math.min(y0, r.top); x1 = Math.max(x1, r.right); y1 = Math.max(y1, r.bottom); }
       return x1 < x0 ? null : [x0, y0, x1 - x0, y1 - y0]; })()", jsonlite::toJSON(sels))))
  if (length(r) == 4) ev("zoom", x = r[1] - pad, y = r[2] - pad, w = r[3] + 2 * pad, h = r[4] + 2 * pad)
}
zoom_home <- function() ev("zoom", x = 0, y = 0, w = 1180, h = 960)

# A target's value in the preview: double-click, cut to it shown, then close
# the preview and click the empty canvas, so the board isn't left focused on it.
look_at <- function(id, what = "p.innerText.trim().length > 0", sec = 3.5) {
  click(node(id), double = TRUE)
  preview_cut(what)
  zoom_on(".tb-preview-pane", pad = 10)
  hold(sec)
  toggle(left = FALSE)
  escape()
  click(at = c(620, 830), dur = 0.4)
  hold(0.5)
  zoom_on(NODES)
}
run_all <- function() {
  zoom_home()
  hold(0.8)
  click("button[id$='-all']")
  run <<- NULL
  hold(1)
  zoom_on(NODES)
}

# ---- The take ---------------------------------------------------------------------------
startScreencast <- function() s$Page$startScreencast(format = "jpeg", quality = 85, everyNthFrame = 1)
startScreencast()
beat(1)
zoom_on(".tb-no-script", pad = 120)
hold(2.5) # the empty board: "No pipeline here yet"

beat(2)
zoom_home() # back from the empty state, before the graph appears
replay_turn(1) # the script; the board draws 10 targets, all outdated
until(legend_has("Outdated 10"), 30)
hold(2.5) # the board fits the new graph first
zoom_on(NODES)
hold(1.5)

beat(3)
replay_turn(2) # the first run
look_at("delay_by_airline", "!!p.querySelector('.rt-table, table')")

beat(4)
replay_turn(3) # hide the small groups: the heatmap alone rebuilds
look_at("airline_month_plot", "!!p.querySelector('img')")

# The user's own edit, with a typo, and Run all on the board.
beat(5)
caption("Your turn: add a median, by hand...", kicker = "You")
functions <- read_file("R/functions.R")
write_file("R/functions.R", sub("mean_delay = mean(dep_delay), ", "mean_delay = mean(dep_delay), median_delay = median(dep_dealy), ",
                                functions, fixed = TRUE), user = TRUE)
hold(3.5)
until(legend_has("Outdated"), 20)
run_all()
until(legend_has("Errored 1"), 60)
zoom_on(c(NODES, ".shiny-notification"))
hold(2)
look_at("delay_by_airline", "p.innerText.includes('Traceback')", 4)

beat(6)
replay_turn(4) # what did I break?
replay_turn(5) # fix it and run: the failure notification goes
hold(1)

beat(7)
replay_turn(6) # the report and the slides
until(has(node("report")), 30)
zoom_on(NODES)
hold(1)
look_at("report", sec = 5)

beat(8)
replay_turn(7) # the share late: what will rerun?
wait_cut(legend_has("Outdated 7"), 90) # the board may take a moment to see the edits
caption("Run it: 7 rebuilt, 5 never ran again.", kicker = "You")
run_all()
hold(2)
# Done when nothing is outdated or running, and the panel says "Last run" again.
wait_cut(paste(legend_has("Outdated 0"), "&&", board_idle, "&& document.body.innerText.includes('Last run')"), timeout = 180)
zoom_on(".tb-run-summary-output > *", pad = 40) # the payoff: 7 built, 5 skipped
hold(3)

finish_take()
app$stop()
