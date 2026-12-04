# "Why a target reruns, or doesn't"'s GIF (#434, article 10): an up-to-date
# target says why a run skips it; raw, a tar_age() target, says when it is
# due; then ozone_plot, outdated since plot_ozone() changed, names the
# function and shows its code. The airquality example with raw as a
# tar_age() target, built before the take, then plot_ozone() edited.
# ../../gif.py runs it from the package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "why-it-reruns", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir)

script <- readLines(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"))
raw <- '  tar_target(raw, datasets::airquality, description = "Daily air quality, New York, 1973"),'
stopifnot(sum(script == raw) == 1)
script[script == raw] <- '  tar_age(raw, datasets::airquality, age = as.difftime(1, units = "days"), description = "Daily air quality, New York, 1973"),'
writeLines(script, file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
point <- "    geom_point(alpha = 0.7, size = 2.5) +"
stopifnot(sum(script == point) == 1)
script[script == point] <- "    geom_point(alpha = 0.7, size = 3.5) +"
writeLines(script, file.path(dir, "_targets.R"))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))
app$wait_for_js(status_is("ozone_plot", "outdated"), timeout = 30000)

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# hot_share is up to date: why a run skips it.
click(node("hot_share"), double = TRUE)
preview_cut("!!p.querySelector('.tb-skipped')")
frame_on(c(node("hot_share"), ".tb-preview-pane .tb-skipped"), max_zoom = 1.8, dur = CUT)
hold(2.4)
home()

# raw is a tar_age() target: its rule, and when it is due.
click(node("raw"), double = TRUE)
preview_cut("p.innerText.includes('Runs again once its last build is older than')")
frame_on(c(node("raw"), ".tb-preview-pane .tb-rule"), max_zoom = 1.8, dur = CUT)
hold(2.4)
home()

# ozone_plot is outdated: plot_ozone changed, with its code.
click(node("ozone_plot"), double = TRUE)
preview_cut("!!p.querySelector('.tb-why') && p.innerText.includes('plot_ozone')")
js("const d = document.querySelector('.tb-preview-pane details.tb-function'); if (d && !d.open) d.querySelector('summary').click()")
until("(() => { const d = document.querySelector('.tb-preview-pane details.tb-function'); return !!d && d.open; })()", 10)
hold(0.3)
frame_on(c(node("ozone_plot"), ".tb-preview-pane .tb-why"), max_zoom = 1.8, dur = CUT)
hold(3.0)
home()
hold(1.0)

finish_take()
app$stop()
