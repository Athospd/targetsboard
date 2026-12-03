# "Scripts, projects and your editor"'s GIF (#434, article 6): a folder with
# two targets projects in _targets.yaml, the airquality example as "main"
# and an eight-target chain as "chain"; the Project field switches to the
# chain, store and all, and the Script tab shows where everything is.
# Records in a folder that names no user, since the Script tab shows paths.
# ../../gif.py runs it from the package folder, with DEMO_DIR and DEMO_OUT set.
DEMO <- Sys.getenv("DEMO_DIR", "demo")
OUT <- Sys.getenv("DEMO_OUT", file.path(DEMO, "articles", "scripts-and-projects", "build"))
dir.create(OUT, showWarnings = FALSE, recursive = TRUE)

dir <- "C:/tbgif/scripts-and-projects"
unlink(dir, recursive = TRUE)
dir.create(dir, recursive = TRUE)
file.copy(system.file("examples", "pipelines", "targets_airquality.R", package = "targetsboard"), file.path(dir, "_targets.R"))
writeLines(c(
  "library(targets)",
  "list(",
  paste0("  tar_target(t", 1:7, ", ", c("1", paste0("t", 1:6, " + 1")), "),"),
  "  tar_target(t8, t7 + 1)",
  ")"
), file.path(dir, "chain.R"))
writeLines(c(
  "main:",
  "  script: _targets.R",
  "  store: _targets",
  "",
  "chain:",
  "  script: chain.R",
  "  store: _targets_chain"
), file.path(dir, "_targets.yaml"))
for (project in c("main", "chain")) {
  callr::r(function(dir, project) {
    setwd(dir)
    Sys.setenv(TAR_PROJECT = project)
    targets::tar_make(reporter = "silent")
  }, list(dir = dir, project = project))
}
source(file.path(DEMO, "gif-take.R"))

picker <- "#board-script-project"

# ---- The story ----------------------------------------------------------------------------
start_take()
hold(1.4)

# The Project field: the chain, with its own script and store.
click(picker, dur = 0.6)
js(sprintf("const el = document.querySelector('%s'); el.value = 'chain'; el.dispatchEvent(new Event('change', {bubbles: true}));", picker))
until("!!document.querySelector(\".react-flow__node[data-id='t8']\") && !document.querySelector(\".react-flow__node[data-id='clean']\")", 30)
hold(0.4)
fit()
hold(2.0)

# The Script tab: the script as it is on disk, and where things are.
click(tab("script"), dur = 0.6)
until("!!document.querySelector('.tb-paths')", 15)
hold(0.4)
frame_on(".tb-paths", max_zoom = 1.6, dur = CUT)
hold(3.0)
home()
hold(1.0)

finish_take()
app$stop()
