# tar_board_example(): an example pipeline copied to edit, run with no
# setwd() and no arguments when copied to the working folder.

test_that("with no name, it lists the examples", {
  names <- tar_board_example()
  expect_true(all(c("airquality", "judicial", "database", "stan_demo") %in% names))
})

test_that("it copies the script as _targets.R, with the files it reads, and it runs from there", {
  skip_on_cran()
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  withr::local_envvar(TAR_CONFIG = NA, TAR_PROJECT = NA)
  script <- suppressMessages(tar_board_example("database"))
  expect_equal(script, "./_targets.R")
  expect_true(file.exists("_targets.R"))
  expect_true(file.exists(file.path("sql", "top_cars.sql")))
  # A plain tar_manifest() reads the copy, and the copy's sql/.
  manifest <- targets::tar_manifest(callr_function = NULL)
  expect_true("top_cars_sql" %in% manifest$name)
})

test_that("the judicial example brings its folder and its _targetsboard.R", {
  dir <- withr::local_tempdir()
  suppressMessages(tar_board_example("judicial", dir))
  expect_true(file.exists(file.path(dir, "judicial", "functions.R")))
  expect_true(file.exists(file.path(dir, "judicial", "pdfs", "1023456-50.2023.8.26.0100.pdf")))
  expect_true(file.exists(file.path(dir, "_targetsboard.R")))
})

test_that("it never overwrites a file, and copies nothing then", {
  dir <- withr::local_tempdir()
  writeLines("# mine", file.path(dir, "_targets.R"))
  expect_error(tar_board_example("database", dir), "_targets.R")
  expect_equal(readLines(file.path(dir, "_targets.R")), "# mine")
  expect_false(dir.exists(file.path(dir, "sql")))
})

test_that("it refuses an unknown example, and one that reads files outside its folder", {
  expect_error(tar_board_example("nope", withr::local_tempdir()), "airquality")
  expect_error(tar_board_example("randomly_breaking", withr::local_tempdir()), "outside")
})

test_that("every folder an example reads is there to copy", {
  for (name in setdiff(tar_board_example(), "randomly_breaking")) {
    dir <- withr::local_tempdir()
    expect_no_error(suppressMessages(tar_board_example(name, dir)))
  }
})
