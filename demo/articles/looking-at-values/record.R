# "Looking at values"'s GIF (#434, article 3): a double-click on a data
# frame shows its rows, then its columns; a double-click on a plot shows
# the plot. The airquality example, built before the take. ../../gif.py
# runs it from the package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "looking-at-values", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir)
file.copy(file.path(DEMO, "..", "inst", "examples", "pipelines", "targets_airquality.R"), file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
min_nodes <- 14
source(file.path(DEMO, "gif-take.R"))
app$wait_for_js(status_is("forecast", "uptodate"), timeout = 30000)
value_tab <- function(title) sprintf(".tb-preview-pane a[data-value='%s']", title)

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.0)

# A data frame: its rows, then a summary of its columns.
click(node("hot_days"), double = TRUE)
preview_cut("p.innerText.includes('hot_days') && !!p.querySelector('.rt-table')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-preview", max_zoom = 1.6, dur = CUT)
hold(1.8)
click(value_tab("Columns"), dur = 0.5)
preview_cut("p.querySelector('.tb-preview .tab-pane.active')?.innerText.includes('Ozone')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(2.0)
home()

# A plot.
click(node("ozone_plot"), double = TRUE)
preview_cut("p.innerText.includes('ozone_plot') && !!p.querySelector('img')")
js("document.querySelector('.tb-preview-pane .tb-preview').scrollIntoView({block: 'start'})")
hold(0.3)
frame_on(".tb-preview-pane .tb-preview", max_zoom = 1.6, dur = CUT)
hold(2.4)
home()
hold(1.0)

finish_take()
app$stop()
