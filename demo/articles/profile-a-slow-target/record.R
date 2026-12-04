# "Profile a slow target"'s GIF (#434, article 11): the legend's Times show
# each target's last build time, the slowest with a warm dot; model, the
# slow one, is profiled from its Debug section, and the board links its
# flame graph. The airquality example as it is, built before the take. It
# shows the Debug section, so it records in a folder whose path names no
# user. Needs profvis. ../../gif.py runs it from the package folder, with
# DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "profile-a-slow-target", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
stopifnot(requireNamespace("profvis", quietly = TRUE))

dir <- if (.Platform$OS.type == "windows") "C:/tbgif/profile-a-slow-target" else "/tmp/tbgif/profile-a-slow-target"
unlink(dir, recursive = TRUE)
dir.create(dir, recursive = TRUE)
file.copy(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"), file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))
# Times off at the start, whatever the browser remembered.
js("const t = document.querySelector(\".tb-legend-switch input[data-part='times']\"); if (t && t.checked) t.click()")

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# Times: each target's last build time; the slowest tenth get a warm dot.
frame_on(".tb-legend", max_zoom = 2.0, dur = CUT)
click(".tb-legend-switch input[data-part='times']", dur = 0.45)
hold(0.4)
home()
frame_on(c(node("model"), node("ozone_model"), node("clean")), max_zoom = 1.9, dur = CUT)
hold(2.2)
home()

# model, the slow one: its Debug section's Profile.
click(node("model"), double = TRUE)
preview_cut("!!p.querySelector('details.tb-debug')")
js("const d = document.querySelector('.tb-preview-pane details.tb-debug'); if (!d.open) d.querySelector('summary').click()")
until("!!document.querySelector('.tb-preview-pane .tb-profile input')", 10)
js("document.querySelector('.tb-preview-pane .tb-profile').scrollIntoView({block: 'center'})")
hold(0.4)
click(".tb-preview-pane .tb-profile input", dur = 0.45)
until("!!document.querySelector('.tb-preview-pane .tb-profile button.action-button')", 10)
js("document.querySelector('.tb-preview-pane .tb-profile').scrollIntoView({block: 'center'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-profile", max_zoom = 1.8, dur = CUT)
hold(1.8)
home()

# Profile: it runs model once more, in the background, and links the flame graph.
click(".tb-preview-pane .tb-profile button.action-button", dur = 0.45)
hold(0.8)
wait_cut("[...document.querySelectorAll('.shiny-notification a')].some(a => a.innerText.includes('Open the flame graph'))", 120)
hold(0.4)
frame_on(".shiny-notification", max_zoom = 2.0, dur = CUT)
hold(2.4)
home()
hold(1.0)

finish_take()
app$stop()
