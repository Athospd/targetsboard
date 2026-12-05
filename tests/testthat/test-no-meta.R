# A project that hasn't run: the board doesn't print targets' "No local
# metadata. Did you remember to run tar_meta_download()?" (#562).

test_that("read_meta() is silent, and an empty table, on a store with no metadata", {
  dir <- withr::local_tempdir()
  expect_silent(meta <- read_meta(store = file.path(dir, "_targets")))
  # Empty, not NULL: the run summary's time left is there from a run's start.
  expect_equal(nrow(meta), 0)
  expect_false(is.null(time_left(data.frame(name = character(), type = character(), progress = character()), "a", meta)))
  dir.create(file.path(dir, "_targets", "meta"), recursive = TRUE) # a store, still without its records
  expect_silent(read_meta(targets_only = TRUE, store = file.path(dir, "_targets")))
})

test_that("the poller's read of a project that hasn't run prints nothing, and still says what's outdated", {
  skip_on_cran()
  dir <- withr::local_tempdir()
  writeLines(c("library(targets)", "list(tar_target(a, 1), tar_target(b, a + 1))"), file.path(dir, "_targets.R"))
  found <- withr::with_dir(dir, expect_no_message(callr::r(poller_why, list(script = "_targets.R"))))
  expect_setequal(found$reasons$sitrep$name, c("a", "b"))
  expect_equal(nrow(found$reasons$parents), 0)
  expect_length(found$errors, 0)
})

test_that("tar_board_state() on a project that hasn't run prints nothing", {
  skip_on_cran()
  dir <- withr::local_tempdir()
  writeLines(c("library(targets)", "list(tar_target(a, 1))"), file.path(dir, "_targets.R"))
  state <- withr::with_dir(dir, expect_no_message(tar_board_state()))
  expect_equal(state$targets$status, "outdated")
})
