# A run in another store (#580): tar_make(script = ) with TAR_PROJECT unset
# builds into targets' default store, not the board's project's.

# A store whose meta/process names this R session: a run going there.
fake_run <- function(store, targets = c("a", "b")) {
  dir.create(file.path(store, "meta"), recursive = TRUE, showWarnings = FALSE)
  created <- format(ps::ps_create_time(ps::ps_handle()), "%Y-%m-%d %H:%M:%OS6", tz = "UTC")
  writeLines(c("name|value", paste0("pid|", Sys.getpid()), paste0("created|", created)),
             file.path(store, "meta", "process"))
  writeLines(c("name|type|parent|branches|progress", paste0(targets, "|stem|", targets, "|0|dispatched")),
             file.path(store, "meta", "progress"))
}

test_that("a run in another store of the folder is found, and followable when its targets are the script's", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  withr::local_envvar(TAR_PROJECT = "stan", TAR_CONFIG = NA)
  writeLines(c("stan:", "  store: _targets_stan", "judicial:", "  store: _targets_judicial"), "_targets.yaml")
  dir.create("_targets_stan")
  expect_identical(targets::tar_config_get("store"), "_targets_stan")
  # Nothing elsewhere.
  expect_null(other_runs("_targets_stan", c("a", "b")))
  # A console tar_make(script = ) without TAR_PROJECT: targets' default store.
  fake_run("_targets")
  expect_identical(other_stores("_targets_stan"), "_targets")
  runs <- other_runs("_targets_stan", c("a", "b"))
  expect_equal(runs$store, "_targets")
  expect_true(runs$follow)
  # Another pipeline's targets: no Follow.
  expect_false(other_runs("_targets_stan", c("x"))$follow)
  # A finished run (its process gone) isn't one.
  writeLines(c("name|value", "pid|999999", "created|2001-01-01 00:00:00"), file.path("_targets", "meta", "process"))
  expect_null(other_runs("_targets_stan", c("a", "b")))
  # The board's own store is never "other".
  fake_run("_targets_stan")
  expect_false("_targets_stan" %in% other_stores("_targets_stan"))
})

test_that("the notice names the store and gives this project's console line; the hint shows off main only", {
  runs <- data.frame(store = "_targets", follow = TRUE)
  html <- as.character(other_run_ui(runs, "stan", "_targets_stan", "follow"))
  expect_match(html, "A run is going in <code>_targets</code>, not in this project's store <code>_targets_stan</code>", fixed = TRUE)
  expect_match(html, "Sys.setenv(TAR_PROJECT = &quot;stan&quot;); targets::tar_make()", fixed = TRUE)
  expect_match(html, "Follow this run", fixed = TRUE)
  expect_no_match(as.character(other_run_ui(transform(runs, follow = FALSE), "stan", "_targets_stan", "f")), "Follow")
  expect_null(other_run_ui(NULL, "stan", "_targets_stan", "f"))
  expect_null(project_hint_ui("main", "h"))
  expect_match(as.character(project_hint_ui("stan", "h")), "Sys.setenv(TAR_PROJECT = &quot;stan&quot;)", fixed = TRUE)
  # Hidden once, remembered in the board's settings.
  store <- withr::local_tempdir()
  path <- board_settings_path(store)
  expect_false(read_project_hint_hidden(path))
  write_project_hint_hidden(path)
  expect_true(read_project_hint_hidden(path))
})

test_that("after Follow, the board still reads the author's _targets.yaml, not its copy (#580)", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  withr::local_envvar(TAR_PROJECT = "stan", TAR_CONFIG = NA)
  withr::local_options(targetsboard.config = NULL)
  writeLines(c("stan:", "  store: _targets_stan"), "_targets.yaml")
  # Follow: the board's own copy, as the observer does.
  options(targetsboard.config = user_config())
  Sys.setenv(TAR_CONFIG = board_config("_targets", "stan"))
  expect_identical(targets::tar_config_get("store"), "_targets")
  expect_identical(listed_projects(), "stan")
  # The author adds a project to their file: the board sees it.
  writeLines(c("stan:", "  store: _targets_stan", "judicial:", "  store: _targets_judicial"), "_targets.yaml")
  expect_setequal(listed_projects(), c("stan", "judicial"))
  dir.create("_targets_judicial")
  expect_true("_targets_judicial" %in% other_stores("_targets"))
})
