# Readable branch labels: a branch by its input (#479).

test_that("a pattern's first map() variable, and none for cross() or an expression", {
  expect_equal(pattern_input("map(files)"), "files")
  expect_equal(pattern_input("map(files, settings)"), "files")
  expect_null(pattern_input("cross(a, b)"))
  expect_null(pattern_input("map(head(files, 3))"))
  expect_null(pattern_input(NA_character_))
  expect_null(pattern_input(NULL))
})

test_that("short values make labels; a path shows its base name; long or many don't", {
  expect_equal(short_label("C:/blog/posts/404.rmd"), "404.rmd")
  expect_equal(short_label("posts/404.rmd"), "404.rmd")
  expect_equal(short_label("setosa"), "setosa")
  expect_equal(short_label(3L), "3")
  expect_equal(short_label(factor("b", c("a", "b"))), "b")
  expect_equal(short_label(as.Date("2025-01-08")), "2025-01-08")
  expect_equal(short_label(list("a")), "a") # a list's element, as a list iteration slices it
  expect_equal(nchar(short_label(strrep("x", 100))), 40)
  expect_true(is.na(short_label(1:3)))
  expect_true(is.na(short_label(data.frame(x = 1))))
  expect_true(is.na(short_label(NA)))
})

test_that("branches over files, strings and file branches read as their input; a data frame keeps numbers", {
  skip_on_cran()
  local_pipeline()
  dir.create("posts")
  writeLines("a", "posts/404.rmd")
  writeLines("b", "posts/about.rmd")
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(post_paths, c('posts/404.rmd', 'posts/about.rmd')),",
    "  tar_target(post_files, post_paths, pattern = map(post_paths), format = 'file'),",
    "  tar_target(post_fuse, toupper(post_files), pattern = map(post_files)),",
    "  tar_target(species, c('setosa', 'virginica')),",
    "  tar_target(by_species, nchar(species), pattern = map(species)),",
    "  tar_target(rows, data.frame(x = 1:2)),",
    "  tar_target(by_row, rows$x, pattern = map(rows)),",
    "  tar_target(crossed, paste(species, post_paths), pattern = cross(species, post_paths))",
    ")"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  manifest <- targets::tar_manifest(fields = c("name", "pattern"))
  meta <- targets::tar_meta(targets_only = TRUE)

  expect_equal(branch_labels("post_fuse", manifest, meta), c("404.rmd", "about.rmd")) # file branches' paths
  expect_equal(branch_labels("post_files", manifest, meta), c("404.rmd", "about.rmd")) # paths as strings
  expect_equal(branch_labels("by_species", manifest, meta), c("setosa", "virginica"))
  expect_null(branch_labels("by_row", manifest, meta)) # a data frame's rows: numbers
  expect_null(branch_labels("crossed", manifest, meta))
  expect_null(branch_labels("species", manifest, meta)) # not a pattern

  # Large or custom-format values aren't read.
  read <- function(name) stop("read")
  big <- meta
  big$bytes[big$name == "species"] <- 1e7
  expect_null(branch_labels("by_species", manifest, big, read))
  expect_equal(branch_labels("post_fuse", manifest, big, read), c("404.rmd", "about.rmd")) # paths, no read

  # Once per change to the input or the branches.
  reads <- 0
  counting <- function(name) { reads <<- reads + 1; targets::tar_read_raw(name) }
  cache <- new.env()
  labeller <- branch_labeller(manifest, meta, cache, counting)
  expect_equal(labeller("by_species"), c("setosa", "virginica"))
  expect_equal(labeller("by_species"), c("setosa", "virginica"))
  expect_equal(reads, 1)
  expect_null(labeller("species"))
})

test_that("the canvas, the branch picker and a problem's branches show the labels", {
  meta <- data.frame(
    name = c("p", "p_a", "p_b"), type = c("pattern", "branch", "branch"), error = c(NA, NA, "boom")
  ) |> transform(children = I(list(c("p_a", "p_b"), NA, NA)))
  out <- pattern_branches("p", meta, labels = c("404.rmd", NA))
  expect_equal(out$branches[[2]]$label, "404.rmd") # p_a, after the errored p_b
  expect_null(out$branches[[1]]$label) # no label: its number
  expect_null(pattern_branches("p", meta, labels = "too few")$branches[[2]]$label)

  html <- as.character(branch_picker(list(branches = 2L, branch = 1L, branch_name = "p_a", label = "404.rmd")))
  expect_match(html, '<span class="tb-branch-input" title="What this branch ran on">404.rmd</span>', fixed = TRUE)
  expect_no_match(as.character(branch_picker(list(branches = 2L, branch = 1L, branch_name = "p_a"))), 'class="tb-branch-input', fixed = TRUE)

  problem <- list(
    name = "p", type = "pattern", error = NULL, warnings = NULL, functions = list(),
    branches = list(list(name = "p_b", position = 2, of = 2, error = "boom", warnings = NULL, workspace = FALSE))
  )
  html <- as.character(problem_ui(problem, labels = c("404.rmd", "about.rmd")))
  expect_match(html, '<span class="tb-branch-input me-2">about.rmd</span>', fixed = TRUE)
  expect_no_match(as.character(problem_ui(problem)), 'class="tb-branch-input', fixed = TRUE)
})
