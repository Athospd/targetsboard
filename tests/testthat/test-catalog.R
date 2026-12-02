# The catalog: every target's stored value in one table (#380).

test_that("a row per target, built or not, with a pattern's branches folded in", {
  skip_on_cran()
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  writeLines("1", "data.csv")
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(raw_file, 'data.csv', format = 'file'),",
    "  tar_target(raw, c(readLines(raw_file), 2:3)),",
    "  tar_target(sq, as.numeric(raw)^2, pattern = map(raw)),",
    "  tar_target(total, sum(sq))",
    ")"
  ), "_targets.R")
  targets::tar_make(names = c("raw_file", "raw", "sq"), reporter = "silent", callr_function = NULL)
  graph <- targets::tar_visnetwork(targets_only = TRUE, callr_function = NULL)
  meta <- targets::tar_meta()
  catalog <- catalog_table(graph$x$nodes, graph$x$edges, meta)
  row <- function(name) catalog[catalog$name == name, ]

  expect_setequal(catalog$name, c("raw_file", "raw", "sq", "total"))
  # The pattern: one row, its branches' sizes and times summed.
  branches <- meta[meta$parent %in% "sq", ]
  expect_equal(row("sq")$branches, 3)
  expect_equal(row("sq")$bytes, sum(branches$bytes))
  expect_equal(row("sq")$seconds, sum(branches$seconds))
  expect_equal(as.numeric(row("sq")$built), as.numeric(max(branches$time)))
  expect_true(is.na(row("raw")$branches))
  # Who reads what.
  expect_equal(row("raw")$made_from, "raw_file")
  expect_equal(row("raw")$used_by, "sq")
  expect_equal(row("sq")$used_by, "total")
  # A file target's path; nothing for a local rds.
  expect_equal(row("raw_file")$path, "data.csv")
  expect_equal(row("raw_file")$format, "file")
  expect_equal(row("raw")$path, "")
  # Not built: no size, no date.
  expect_true(is.na(row("total")$bytes))
  expect_true(is.na(row("total")$built))
})

test_that("functions and globals are left out; no metadata yet is fine", {
  nodes <- data.frame(id = c("a", "f", "g"), type = c("stem", "function", "object"), status = "outdated")
  edges <- data.frame(from = c("f", "g"), to = c("a", "a"))
  catalog <- catalog_table(nodes, edges, NULL)
  expect_equal(catalog$name, "a")
  expect_equal(catalog$made_from, "") # f and g are not targets
  expect_true(is.na(catalog$bytes))
  expect_true(is.na(catalog$format))
})
