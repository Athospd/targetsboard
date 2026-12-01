# The Console tab (#185): every board action's R code, in order, to copy one
# by one or as a script.

test_that("run_code() is the tar_make() call a run makes", {
  expect_equal(run_code(), "targets::tar_make()")
  expect_equal(run_code("a"), "targets::tar_make(names = a)")
  expect_equal(run_code(c("a", "my target")), "targets::tar_make(names = c(a, `my target`))")
  expect_equal(
    run_code("a", maker = list(fun = "tar_make_future", workers = 2L), script = "other.R"),
    "targets::tar_make_future(names = a, workers = 2, script = \"other.R\")"
  )
  with_modes <- run_code(modes = list(keep_going = TRUE))
  expect_match(with_modes, "^# .*keep going after errors.*\ntargets::tar_make[(][)]$")
})

test_that("invalidate_code() is the tar_invalidate() call", {
  expect_equal(invalidate_code("a"), "targets::tar_invalidate(names = a)")
  expect_equal(invalidate_code(c("a", "b")), "targets::tar_invalidate(names = c(a, b))")
})

test_that("the console log keeps the actions in order, once each in a row", {
  log <- console_log()
  shiny::isolate({
    log$add("targets::tar_make()")
    log$add("targets::tar_read(a)")
    log$add("targets::tar_read(a)") # the same again: once
    log$add("targets::tar_make()")
    expect_equal(vapply(log$entries(), `[[`, "", "code"), c("targets::tar_make()", "targets::tar_read(a)", "targets::tar_make()"))
  })
})

test_that("console_script() is the session as a script, and the tab copies each and all", {
  entries <- list(
    list(time = as.POSIXct("2026-11-27 10:00:01"), code = "targets::tar_make()"),
    list(time = as.POSIXct("2026-11-27 10:00:09"), code = "targets::tar_read(a)")
  )
  # A script to run: oldest first, each call under its date and time (#399).
  script <- console_script(entries)
  expect_equal(script, "# 2026-11-27 10:00:01\ntargets::tar_make()\n\n# 2026-11-27 10:00:09\ntargets::tar_read(a)\n")
  html <- as.character(console_entries_ui(entries))
  expect_match(html, "Copy all", fixed = TRUE)
  expect_match(as.character(console_entries_ui(list())), "Nothing yet", fixed = TRUE)
})

test_that("the Console shows one compact row per entry, newest first, dated (#399)", {
  entries <- list(
    list(time = as.POSIXct("2026-11-27 23:59:58"), code = "targets::tar_make()"),
    list(time = as.POSIXct("2026-11-28 00:00:03"), code = "targets::tar_read(a)")
  )
  rows <- htmltools::tagQuery(console_entries_ui(entries))$find(".tb-console-row")$selectedTags()
  expect_length(rows, 2)
  text <- function(row, selector) {
    trimws(gsub("<[^>]+>", "", as.character(htmltools::tagQuery(row)$find(selector)$selectedTags()[[1]])))
  }
  # Newest first; the date clear across midnight.
  expect_equal(text(rows[[1]], ".tb-console-time"), "2026-11-28 00:00:03")
  expect_equal(text(rows[[1]], "pre"), "targets::tar_read(a)")
  expect_equal(text(rows[[2]], ".tb-console-time"), "2026-11-27 23:59:58")
  expect_equal(text(rows[[2]], "pre"), "targets::tar_make()")
  # Each row: its time, its code as R to colour, its copy icon.
  row <- as.character(rows[[1]])
  expect_match(row, "<pre class=\"language-r\">", fixed = TRUE)
  expect_match(row, 'data-copy="targets::tar_read(a)" aria-label="Copy code"', fixed = TRUE)
  expect_match(row, "<time", fixed = TRUE)
})

test_that("the Console tab lists the board's run and value reads, as R code", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(tar_target(a, 1), tar_target(b, a + 1))"), file.path(dir, "_targets.R"))
  app <- local_board_app(dir, "console")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='b']\") !== null", timeout = 30000)
  app$click(input = "board-run-all")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='b'] .base-node.tb-status-uptodate\") !== null", timeout = 90000)
  mouse_event(app, "b", "dblclick")
  app$wait_for_js("document.querySelector('.tb-preview-pane') !== null", timeout = preview_timeout)
  app$run_js("document.querySelector('.nav-link[data-value=\"console\"]').click()")
  app$wait_for_js("document.querySelectorAll('.tb-console-row').length === 2", timeout = 20000)
  codes <- app$get_js("[...document.querySelectorAll('.tb-console-row pre')].map(e => e.textContent.trim())")
  expect_equal(unlist(codes), c("targets::tar_read(b)", "targets::tar_make()")) # newest first
  # One line each: the time beside the code, not above it (#399).
  tops <- app$get_js("[...document.querySelector('.tb-console-row').children].map(e => Math.round(e.getBoundingClientRect().top))")
  expect_lt(diff(range(unlist(tops))), 12)
  copy_all <- app$get_js("document.querySelector('.tb-console-copy-all').dataset.copy")
  expect_match(copy_all, "targets::tar_make()\n\n# ", fixed = TRUE)
})
