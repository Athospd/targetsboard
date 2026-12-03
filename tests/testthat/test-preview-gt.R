# A gt table previews as the table gt draws (#472).

test_that("a gt table previews as its HTML, styles inline, in a scrolling box", {
  skip_if_not_installed("gt")
  x <- gt::tab_header(gt::gt(head(datasets::mtcars, 3)), title = "Three cars")
  built <- build_preview(x, list(name = "metrics_table"))
  expect_equal(names(built$views)[[1]], "Preview")
  html <- as.character(built$views$Preview)
  expect_match(html, "tb-preview-gt", fixed = TRUE)
  expect_match(html, "<table", fixed = TRUE)
  expect_match(html, "Three cars", fixed = TRUE)
  expect_match(html, "style=", fixed = TRUE) # its CSS inline: none leaks into the page
  expect_no_match(html, "<style", fixed = TRUE)
})
