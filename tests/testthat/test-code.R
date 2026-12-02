# The R code the board writes: one way to write a name, a script, a store
# and a read (R/code.R, #400).

test_that("names are written as R code, backquoted only when they must be", {
  expect_equal(name_code("a"), "a")
  expect_equal(name_code("my target"), "`my target`")
  expect_equal(name_code("if"), "`if`")
  expect_equal(name_code(""), "``")
  expect_equal(names_code("a"), "a")
  expect_equal(names_code(c("a", "my target")), "c(a, `my target`)")
})

test_that("the script and store are named only when not targets' defaults", {
  expect_null(script_arg(NULL))
  expect_null(script_arg("_targets.R"))
  expect_equal(script_arg("pipelines/a.R"), 'script = "pipelines/a.R"')
  expect_null(store_arg("_targets"))
  expect_equal(store_arg("_targets_a"), 'store = "_targets_a"')
  expect_null(folder_comment(NULL))
  expect_equal(folder_comment("/p"), "# Run from /p, the board's folder.\n")
})

test_that("every builder reads a value with read_code()'s words", {
  expect_equal(read_code("x"), "targets::tar_read(x)")
  expect_equal(read_code("x", "_targets_a", "branches = 2"), 'targets::tar_read(x, branches = 2, store = "_targets_a")')
  # A branch's input, as branch_inputs.R writes it.
  expect_equal(slice_code(list(input = "xs", type = "pattern", index = 2), store = "_targets_a"),
               'targets::tar_read(xs, branches = 2, store = "_targets_a")')
  # The run and export calls name targets the same way.
  expect_match(run_code(c("a", "my target")), "names = c(a, `my target`)", fixed = TRUE)
  expect_match(run_code("a", script = "p.R"), 'script = "p.R"', fixed = TRUE)
  expect_match(export_code("b.html", c("a", "my target"), 10e6), "names = c(a, `my target`)", fixed = TRUE)
})
