# Until the poller has read the script once, the board says so (#436).

test_that("the board says it is reading the script until the poller's first result", {
  reading <- as.character(script_reading_ui(read = FALSE, error = NULL))
  expect_match(reading, "Reading the script", fixed = TRUE)
  expect_match(reading, "tb-script-reading", fixed = TRUE)
  # Read: a hidden mark, for what waits on it (the browser tests).
  read <- htmltools::renderTags(script_reading_ui(read = TRUE, error = NULL))$html
  expect_match(read, "tb-script-read\"", fixed = TRUE)
  expect_match(read, "hidden", fixed = TRUE)
  expect_no_match(read, "Reading the script", fixed = TRUE)
  # A script that doesn't load: its notification says why, this stops.
  expect_no_match(as.character(script_reading_ui(read = FALSE, error = "boom")), "Reading the script", fixed = TRUE)
})
