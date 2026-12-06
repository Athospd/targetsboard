# The board's own tables share one setup: board_table() (#400, item 4).

test_that("a board table has the board's theme, one line per row, and the caller's arguments", {
  attribs <- board_table(data.frame(name = "a"), defaultPageSize = 5)$x$tag$attribs
  expect_true(attribs$nowrap)
  expect_false(is.null(attribs$theme))
  expect_equal(attribs$defaultPageSize, 5)
  expect_null(attribs$onClick) # not clickable unless asked
  expect_null(attribs$rowStyle)
})

test_that("a board table shows 50 rows a page, with a choice of 25 to 200 (#607)", {
  attribs <- board_table(data.frame(name = "a"))$x$tag$attribs
  expect_equal(attribs$defaultPageSize, 50)
  expect_true(attribs$showPageSizeOptions)
  expect_equal(unlist(attribs$pageSizeOptions), c(25, 50, 100, 200))
})

test_that("clickable rows send their target's name to the given input", {
  attribs <- board_table(data.frame(name = "a"), on_row_click = "board-meta-row_clicked")$x$tag$attribs
  expect_match(attribs$onClick, "Shiny.setInputValue('board-meta-row_clicked', row.values.name", fixed = TRUE)
  expect_equal(attribs$rowStyle, list(cursor = "pointer"))
})
