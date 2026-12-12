# "Finding your way in a large graph"'s second GIF (#661, #662): three
# tar_map() families; one target of two of them selected, folded from the
# toolbar, then Tidy packs the graph; the menu unfolds them, Tidy spreads it.
# ../../gif.py runs it from the package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "large-graph-fold", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- normalizePath(file.path(OUT, "project"), winslash = "/", mustWork = FALSE)
unlink(dir, recursive = TRUE)
dir.create(dir)
writeLines(c(
  "library(targets)",
  "library(tarchetypes)",
  "months <- tar_map(",
  "  values = list(month = 5:9),",
  "  tar_target(fit, mean(air$Ozone[air$Month == month], na.rm = TRUE)),",
  "  tar_target(check, is.finite(fit))",
  ")",
  "boot <- tar_map(values = list(rep = 1:6), tar_target(resample, mean(sample(air$Temp, replace = TRUE))))",
  "list(",
  "  tar_target(air, datasets::airquality),",
  "  months, boot,",
  "  tar_combine(fits, months[[1]]),",
  "  tar_combine(spread, boot)",
  ")"
), file.path(dir, "_targets.R"))
callr::r(function(dir) { setwd(dir); targets::tar_make(reporter = "silent") }, list(dir = dir))
min_nodes <- 19
source(file.path(DEMO, "gif-take.R"))

ctrl <- function(type) key(type, "Control", "ControlLeft", 17, modifiers = if (type == "keyDown") 2 else 0)
tidy_lr <- ".tb-layout-buttons:not(.tb-nudge-buttons) button:nth-child(2)"
folded <- function(n) sprintf("document.querySelectorAll('.tb-family-folded').length === %d", n)

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.4)

# One target of two families: their toolbar folds both at once.
click(node("fit_5"))
ctrl("keyDown")
click(node("resample_1"), modifiers = 2)
ctrl("keyUp")
until(has(".tb-group-toolbar [data-action='fold_families']"), 5)
hold(0.8)
click(".tb-group-toolbar [data-action='fold_families']", dur = 0.5)
until(folded(2), 10)
hold(1.6)  # folded, the gaps left where their targets were

# Tidy lays out what is shown: the gaps close.
click(tidy_lr, dur = 0.5)
hold(0.8)
fit()
hold(2.0)

# And back: the menu unfolds them, Tidy spreads them again. Escape first:
# a click on a selected node keeps the selection, and Ctrl-click would drop it.
escape()
hold(0.3)
click(node("fit_5"))
ctrl("keyDown")
click(node("resample_1"), modifiers = 2)
ctrl("keyUp")
click(node("resample_1"), button = "right", dur = 0.4)
until(has(".tb-node-menu [data-action='unfold_families']"), 5)
hold(0.7)
click(".tb-node-menu [data-action='unfold_families']", dur = 0.4)
until(folded(0), 10)
hold(0.8)
click(tidy_lr, dur = 0.5)
hold(0.8)
fit()
hold(1.6)

finish_take()
app$stop()
