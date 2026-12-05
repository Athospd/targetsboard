# The graph's mark on a target that writes to a database (#299, item 9).

test_that("a target that writes to a database carries the database mark; the others don't", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(cars, mtcars),",
    "  tar_target(export, DBI::dbWriteTable(DBI::dbConnect(RSQLite::SQLite(), 'w.sqlite'), 'cars', cars))",
    ")"
  ), file.path(dir, "_targets.R"))
  app <- local_board_app(dir, "db_writes")
  node <- function(id) sprintf("document.querySelector('.react-flow__node[data-id=\"%s\"]')", id)
  wait_script_read(app, timeout = 120000) # the mark comes from the poller's manifest (#554)
  app$wait_for_js(sprintf("%s !== null && %s.querySelector('.writes-mark') !== null", node("export"), node("export")), timeout = 60000)
  expect_false(app$get_js(sprintf("%s.querySelector('.writes-mark') !== null", node("cars"))))
})
