# The search box (#381), in a browser.

test_that("a query lights its targets, lists where it matched, and a pick shows the target", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "tidy_rows <- function(x) x[!is.na(x)]",
    "list(",
    "  tar_target(raw, c(1, NA, 3)),",
    "  tar_target(clean, tidy_rows(raw)),",
    "  tar_target(total, sum(clean))",
    ")"
  ), file.path(dir, "_targets.R"))
  app <- local_board_app(dir, "search")
  box <- "document.getElementById(document.querySelector('[data-tb-search]').dataset.tbSearch).selectize"
  type <- function(text) app$run_js(sprintf("{ const b = %s; b.focus(); b.$control_input.val(%s).trigger('input'); }", box, jsonlite::toJSON(text, auto_unbox = TRUE)))
  hits <- sprintf("Array.from(%s.$dropdown_content[0].querySelectorAll('.tb-search-hit'), (h) => h.textContent).join('|')", box)
  node_class <- function(id) app$get_js(sprintf("document.querySelector(\".react-flow__node[data-id='%s']\").className", id))
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3 && !!document.querySelector('[data-tb-search]')", timeout = 60000)
  wait_script_read(app) # functions come with the poller's network (#554)

  # The function's code counts for the target that uses it: a "function"
  # badge, its full field as the tooltip.
  type("is.na")
  badge <- sprintf("%s.$dropdown_content[0].querySelector('.tb-search-field')", box)
  app$wait_for_js(sprintf("%s?.title === 'function tidy_rows'", badge), timeout = 20000)
  expect_match(app$get_js(hits), "^clean")
  expect_equal(app$get_js(sprintf("%s.textContent", badge)), "function")
  app$wait_for_js("document.querySelectorAll('.react-flow__node.tb-dimmed').length === 2", timeout = 20000)
  expect_match(node_class("clean"), "tb-focused")
  expect_match(node_class("total"), "tb-dimmed")

  # One row per target (#576): clean is its name, total's inputs and command,
  # raw's outputs; total's command shows as "+1".
  type("clean")
  app$wait_for_js(sprintf("%s.split('|').length === 3", hits), timeout = 20000)
  expect_match(app$get_js(hits), "^clean")
  more <- sprintf("Array.from(%s.$dropdown_content[0].querySelectorAll('.tb-search-more'), (m) => m.textContent + ' ' + m.title).join('|')", box)
  expect_equal(app$get_js(more), "+1 Also in: command")

  # A prefix narrows it: sum( is code in total's command only.
  type("code: sum(")
  app$wait_for_js(sprintf("%s.startsWith('total')", hits), timeout = 20000)
  names <- app$get_js(sprintf("Array.from(%s.$dropdown_content[0].querySelectorAll('.tb-search-name'), (h) => h.textContent).join('|')", box))
  expect_equal(unique(strsplit(names, "|", fixed = TRUE)[[1]]), "total")

  # Enter shows a match, keeps the query, and makes the next target's hit
  # the active one: Enter again steps on.
  type("raw")
  app$wait_for_js(sprintf("%s.startsWith('raw') && %s.includes('clean')", hits, hits), timeout = 20000)
  enter <- sprintf("{ const b = %s; b.addItem(b.$activeOption.attr('data-value')); }", box)
  selected <- "Array.from(document.querySelectorAll('.react-flow__node.selected'), (n) => n.dataset.id).join('|')"
  app$run_js(enter)
  app$wait_for_js(sprintf("%s === 'raw'", selected), timeout = 20000)
  expect_equal(app$get_js(sprintf("%s.$control_input.val()", box)), "raw")
  expect_match(app$get_js(sprintf("%s.$activeOption.attr('data-value')", box)), "^clean")
  app$run_js(enter)
  app$wait_for_js(sprintf("%s === 'clean'", selected), timeout = 20000)

  # Clearing the box brings the graph back: clean focused, its neighbours lit.
  type("")
  app$wait_for_js("document.querySelectorAll('.react-flow__node.tb-dimmed').length === 0", timeout = 20000)
  expect_match(node_class("clean"), "tb-focused")
})
