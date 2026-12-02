# The Catalog tab (#380), in a browser.

test_that("the catalog lists every target, filters by column, and a click shows the target", {
  skip_on_cran() # before tar_make(): local_board_app() skips the rest
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(raw, 1:3),",
    "  tar_target(sq, raw^2, pattern = map(raw)),",
    "  tar_target(stored, {writeLines(as.character(sum(sq)), 'stored.txt'); 'stored.txt'}, format = 'file'),",
    "  tar_target(later, length(stored))",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(names = c("raw", "sq", "stored"), reporter = "silent", callr_function = NULL))
  app <- local_board_app(dir, "catalog")
  rows <- "Array.from(document.querySelectorAll('#board-catalog-table .rt-tbody .rt-tr'))"
  cells <- function(name) {
    app$get_js(sprintf("%s.find(r => r.querySelector('.rt-td').innerText.trim() === '%s').innerText", rows, name))
  }
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 4", timeout = 60000)
  app$click(selector = "a[data-value='catalog']")
  app$wait_for_js(sprintf("%s.length === 4", rows), timeout = 30000)

  # The pattern folds its three branches; a target not built says so.
  expect_match(cells("sq"), "\\b3\\b")
  expect_match(cells("later"), "not built", fixed = TRUE)
  expect_match(cells("stored"), "file", fixed = TRUE)
  expect_match(cells("sq"), "raw", fixed = TRUE) # made from

  # A column's filter: Format, file (no extra package, unlike qs).
  app$run_js(paste(
    "const input = document.querySelector('#board-catalog-table .rt-filter[aria-label*=\"Format\"]');",
    "const set = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;",
    "set.call(input, 'file'); input.dispatchEvent(new Event('input', { bubbles: true }));"
  ))
  app$wait_for_js(sprintf("%s.length === 1", rows), timeout = 20000)

  # A click shows the target on the board.
  app$run_js(sprintf("%s[0].querySelector('.rt-td').click()", rows))
  app$wait_for_js("document.querySelector(\"a[data-value='board']\").classList.contains('active')", timeout = 20000)
  app$wait_for_value(input = "board-graph-flow_focused_node")
  expect_equal(app$get_value(input = "board-graph-flow_focused_node"), "stored")
})
