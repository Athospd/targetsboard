# The poller redraws when a file the script sources changes, not only R/ (#152).

test_that("sourced_paths() reads the script's literal tar_source() and source() paths", {
  script <- withr::local_tempfile(fileext = ".R")
  writeLines(c(
    "library(targets)",
    "tar_source()",
    "targets::tar_source(c('functions', 'helpers'))",
    "source('utils.R')",
    "if (TRUE) base::source(file = 'more.R', local = TRUE)",
    "tar_source(files = 'lib')",
    "source(file.path(built, 'at_run_time.R'))",
    "x <- function() source('inside.R')",
    "list(tar_target(a, 1))"
  ), script)
  expect_equal(
    sourced_paths(script),
    c("R", "functions", "helpers", "utils.R", "more.R", "lib", "inside.R")
  )
  # Base R only: it runs in the poller, a process without this package.
  # It comes in as an argument, as poller_step() gets it.
  expect_equal(callr::r(function(f, script) f(script), list(sourced_paths, script)), sourced_paths(script))
})

test_that("sourced_paths() gives R/ alone for a script without them, or broken", {
  script <- withr::local_tempfile(fileext = ".R")
  writeLines("list(targets::tar_target(a, 1))", script)
  expect_equal(sourced_paths(script), "R")
  writeLines("list(tar_target(a, ", script)
  expect_equal(sourced_paths(script), "R")
})

test_that("the poller redraws when a function in a sourced folder outside R/ changes", {
  skip_on_cran()
  local_pipeline()
  dir.create("functions")
  writeLines("f <- function(x) x + 1", "functions/f.R")
  writeLines(c("library(targets)", "tar_source('functions')", "list(tar_target(a, f(1)))"), "_targets.R")
  targets::tar_make(reporter = "silent")
  poller <- tar_visnetwork_bg("_targets.R", interval = 0.2, settle = 0.5, targets_only = TRUE)
  withr::defer(poller$process$kill())
  wait_for(function() file.exists(poller$tar_vis_path))
  status <- function() {
    nodes <- readRDS(poller$tar_vis_path)$x$nodes
    nodes$status[nodes$id == "a"]
  }
  expect_equal(status(), "uptodate")
  first <- file.mtime(poller$tar_vis_path)
  writeLines("f <- function(x) x + 2", "functions/f.R")
  touch_later("functions/f.R")
  wait_for(function() !identical(file.mtime(poller$tar_vis_path), first))
  expect_equal(status(), "outdated")
})

test_that("sourced_paths() reads folders sourced in a loop over a listing (#423)", {
  script <- withr::local_tempfile(fileext = ".R")
  writeLines(c(
    "library(targets)",
    "lapply(fs::dir_ls('pipelines/', glob = '*.R'), tar_source)",
    "sapply(list.files('a', full.names = TRUE), source)",
    "purrr::walk(dir('b', pattern = 'R$', full.names = TRUE), source)",
    "Map(sys.source, list.files(path = 'c', full.names = TRUE))",
    "vapply(Sys.glob('d/*.R'), function(f) { source(f); TRUE }, logical(1))",
    "for (f in list.files('e', full.names = TRUE)) source(f)",
    "purrr::map(fs::dir_ls('g'), ~ targets::tar_source(.x))",
    # Not sourcing, or not a literal folder: not read.
    "lapply(list.files('h'), readRDS)",
    "lapply(list.files(root), source)",
    "lapply(list.files(), source)",
    "list(tar_target(x, 1))"
  ), script)
  expect_equal(sourced_paths(script), c("R", "pipelines", "a", "b", "c", "d", "e", "g"))
  # Base R only, as the poller runs it.
  expect_equal(callr::r(function(f, script) f(script), list(sourced_paths, script)), sourced_paths(script))
})

test_that("Open in editor and the Script tab find a target defined in a folder sourced in a loop (#423)", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  dir.create("pipelines")
  writeLines(c("pipe_data <- list(", "  targets::tar_target(raw_data, 1),", "  targets::tar_target(clean_data, raw_data)", ")"),
             "pipelines/01-pipe_data.R")
  writeLines(c("library(targets)", "lapply(fs::dir_ls('pipelines/', glob = '*.R'), tar_source)", "list(pipe_data)"), "_targets.R")
  where <- definition_location("clean_data", "_targets.R")
  expect_equal(basename(where$file), "01-pipe_data.R")
  expect_equal(where$line, 3)
})

test_that("sourced_paths() follows paths built from literals, variables and the script's folder (#551)", {
  dir <- withr::local_tempdir()
  script <- file.path(dir, "_targets.R")
  writeLines(c(
    "library(targets)",
    "judicial <- file.path(dirname(tar_path_script()), 'judicial')",
    "source(file.path(judicial, 'functions.R'))",
    "tar_source(file.path(dirname(targets::tar_path_script()), 'R'))",
    "source(paste0('lib', '/', 'a.R'))",
    "tar_source(file.path('C:/elsewhere', 'R'))",
    "source(here::here('x', 'b.R'))",
    "source(file.path(unknown, 'c.R'))",
    "source(file.path(Sys.getenv('HOME'), 'd.R'))",
    "list(tar_target(a, 1))"
  ), script)
  expect_equal(
    sourced_paths(script),
    c("R", file.path(dirname(script), "judicial", "functions.R"), file.path(dirname(script), "R"), "lib/a.R", "C:/elsewhere/R", "x/b.R")
  )
  # The ones it can't follow, for the Value pane's word why.
  expect_equal(
    sourced_paths(script, unfollowed = TRUE),
    c("source(file.path(unknown, \"c.R\"))", "source(file.path(Sys.getenv(\"HOME\"), \"d.R\"))")
  )
  expect_equal(callr::r(function(f, script) f(script), list(sourced_paths, script)), sourced_paths(script))
  # A script in the working folder: its folder is ".", left out.
  withr::with_dir(dir, expect_equal(sourced_paths("_targets.R")[1:3], c("R", "judicial/functions.R", "lib/a.R")))
})
