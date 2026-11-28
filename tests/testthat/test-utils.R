test_that("count_label() puts a count and its noun together (#259)", {
  expect_equal(count_label(1, "target"), "1 target")
  expect_equal(count_label(0, "target"), "0 targets")
  expect_equal(count_label(1234, "target"), "1,234 targets")
  expect_equal(count_label(2, "branch", "branches"), "2 branches")
  expect_equal(count_label(1e6, "element"), "1,000,000 elements") # never 1e+06
})
