# Copy path (#401): a file target's path in the Value pane, copied as is.

test_that("a file target's path copies from its button in the Value pane", {
  dir <- local_pipeline()
  writeLines("hello", file.path(dir, "notes.txt"))
  writeLines(c("library(targets)", "list(tar_target(notes, \"notes.txt\", format = \"file\"))"), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "copy-path")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='notes']\") !== null", timeout = 30000)

  app$click(selector = ".react-flow__node[data-id='notes']")
  app$wait_for_js("document.querySelector(\".tb-node-toolbar [data-action='value']\") !== null")
  app$click(selector = ".tb-node-toolbar [data-action='value']")
  app$wait_for_js("document.querySelector('.tb-file-facts .tb-copy-path') !== null", timeout = preview_timeout)
  # The clipboard, stubbed: a headless browser has none to read back.
  app$run_js("window.tbCopied = null; navigator.clipboard.writeText = t => { window.tbCopied = t; return Promise.resolve(); };")
  shown <- app$get_js("document.querySelector('.tb-file-facts code').textContent")
  app$click(selector = ".tb-file-facts .tb-copy-path")
  app$wait_for_js("window.tbCopied !== null")
  expect_equal(app$get_js("window.tbCopied"), shown)
  expect_match(shown, "notes.txt", fixed = TRUE)
  expect_equal(app$get_js("document.querySelector('.tb-file-facts .tb-copy-path').getAttribute('aria-label')"), "Copy path")
})
