# What every GIF take shares (#438's README GIF, #434's articles): the board
# on the take's project in Nord dark, the Debug section hidden, the driver
# (driver.R), and the moves the stories use. A take's record.R sets OUT and
# writes its project to `dir`, then sources this, then plays its story
# between startScreencast() (`start_take()`) and finish_take().
#
# Uses the installed targetsboard: R CMD INSTALL . first.
library(shinytest2)
SCALE <- 2
chromote::set_chrome_args(c(chromote::default_chrome_args(), sprintf("--force-device-scale-factor=%d", SCALE)))
if (!exists("min_nodes")) min_nodes <- 10

writeLines(c("options(targetsboard.theme = 'Nord')", "targetsboard::tar_board_app()"), file.path(dir, "app.R"))
app <- AppDriver$new(dir, name = basename(OUT), width = 1280, height = 720, load_timeout = 60000)
app$wait_for_js(sprintf("document.querySelectorAll('.react-flow__node').length >= %d", min_nodes), timeout = 30000)
app$run_js("document.querySelector('bslib-input-dark-mode').setAttribute('mode', 'dark')")
app$wait_for_js("document.documentElement.dataset.bsTheme === 'dark'", timeout = 10000)
app$wait_for_js("document.querySelector('.tb-script-read') !== null", timeout = 60000)
# The Debug section's code says where the take's folder is: hidden when
# that path has the recording machine's user in it, since the GIFs are
# public. A take that shows Debug records in a folder that names no user.
user <- Sys.getenv("USERNAME", Sys.getenv("USER"))
if (nzchar(user) && grepl(user, dir, fixed = TRUE)) {
  app$run_js("const st = document.createElement('style'); st.textContent = '.tb-debug { display: none !important; }'; document.head.appendChild(st);")
}
s <- app$get_chromote_session()
Sys.sleep(1.5)
app$run_js("document.querySelector('.react-flow__controls-fitview').click()")
Sys.sleep(1.5)
source(file.path(DEMO, "driver.R"))

status_is <- function(id, status) has(sprintf(".react-flow__node[data-id='%s'] .tb-status-%s", id, status))
preview <- "#board-preview-sidebar"
tab <- function(value) sprintf("#board-view .nav-link[data-value='%s']", value)
run_over <- "!document.querySelector('.tb-run-summary-running') && !document.querySelector('#board-run-all').disabled"
# The camera cuts rather than glides: a GIF pays for every frame a move
# repaints, and reads as well with hard cuts.
CUT <- 0.05
home <- function(dur = CUT) cam(640, 360, 1, dur)

start_take <- function() {
  s$Page$startScreencast(format = "jpeg", quality = 90, maxWidth = 1280 * SCALE, maxHeight = 720 * SCALE, everyNthFrame = 1)
  track(pos)
}
