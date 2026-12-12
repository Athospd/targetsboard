# The Export button in headless Chrome (#309): the dialog, a real build in
# a background process, then the page to save. Uses the installed
# targetsboard.

test_that("Export opens its dialog, builds the page, and offers it to save", {
  skip_on_cran()
  dir <- withr::local_tempdir()
  writeLines(c(
    "library(targets)",
    "list(tar_target(data, data.frame(x = 1:3)), tar_target(total, sum(data$x)))"
  ), file.path(dir, "_targets.R"))
  withr::local_dir(dir)
  targets::tar_make(reporter = "silent")
  app <- local_board_app(dir, "export")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length > 0", timeout = 60000)
  wait_script_read(app) # the panel redraws when the read lands: a click then hits a stale node (#554)
  app$click(selector = "[id$='export-open']")
  app$wait_for_js("document.querySelector('.modal [id$=export-summary]')?.textContent.includes('2 targets')", timeout = 30000)
  text <- app$get_js("document.querySelector('.modal').textContent")
  expect_match(text, "The page holds your data", fixed = TRUE)
  expect_match(text, 'targetsboard::tar_board_export("', fixed = TRUE)
  app$click(selector = "[id$='export-build']")
  app$wait_for_js("document.querySelector('.modal a[id$=export-save]') !== null", timeout = 120000)
  # Shiny gives the link its URL once the download binds: wait for it.
  app$wait_for_js("document.querySelector('.modal a[id$=export-save]').href.includes('export-save')", timeout = 30000)
  expect_match(app$get_js("document.querySelector('.modal a[id$=export-save]').href"), "export-save", fixed = TRUE)
})

test_that("an exported page opened from disk logs no errors (#351)", {
  skip_on_cran()
  skip_if_not_installed("chromote")
  skip_if(is.null(chromote::find_chrome()), "Chrome not found")
  dir <- withr::local_tempdir()
  writeLines(c(
    "library(targets)",
    "list(tar_target(data, data.frame(x = 1:3)), tar_target(total, sum(data$x)))"
  ), file.path(dir, "_targets.R"))
  withr::local_dir(dir)
  targets::tar_make(reporter = "silent")
  suppressMessages(tar_board_export("board.html", callr_function = NULL))
  b <- chromote::ChromoteSession$new()
  withr::defer(b$close())
  # Listening before the page's own scripts run: bslib's errors come at load.
  b$Page$addScriptToEvaluateOnNewDocument(source = paste(
    "window.__errors = [];",
    "addEventListener('error', e => window.__errors.push(String(e.message)));",
    "addEventListener('unhandledrejection', e => window.__errors.push(String(e.reason)));"
  ))
  loaded <- b$Page$loadEventFired(wait_ = FALSE)
  b$Page$navigate(paste0("file:///", normalizePath("board.html", winslash = "/")), wait_ = FALSE)
  b$wait_for(loaded)
  Sys.sleep(1) # bslib sets up its tooltips once the page is ready
  errors <- b$Runtime$evaluate("JSON.stringify(window.__errors)")$result$value
  expect_equal(jsonlite::fromJSON(errors), list())
  expect_gt(b$Runtime$evaluate("document.querySelectorAll('[data-tb-export-target]').length")$result$value, 0)
})

test_that("a problem in the page's run header shows its target (#634)", {
  skip_on_cran()
  skip_if_not_installed("chromote")
  skip_if(is.null(chromote::find_chrome()), "Chrome not found")
  dir <- withr::local_tempdir()
  writeLines(c(
    "library(targets)",
    "tar_option_set(error = 'continue')",
    "list(tar_target(data, 1), tar_target(boom, stop('kaboom')), tar_target(total, data + 1))"
  ), file.path(dir, "_targets.R"))
  withr::local_dir(dir)
  try(targets::tar_make(reporter = "silent"), silent = TRUE)
  suppressMessages(tar_board_export("board.html", callr_function = NULL))
  b <- chromote::ChromoteSession$new()
  withr::defer(b$close())
  loaded <- b$Page$loadEventFired(wait_ = FALSE)
  b$Page$navigate(paste0("file:///", normalizePath("board.html", winslash = "/")), wait_ = FALSE)
  b$wait_for(loaded)
  js <- function(code) b$Runtime$evaluate(code)$result$value
  shown <- "(() => { const p = document.querySelector('[data-tb-export-target=\"boom\"]'); return !!p && !p.hidden; })()"
  for (i in 1:50) if (isTRUE(js("!!document.querySelector('.react-flow__node')"))) break else Sys.sleep(0.1)
  expect_false(js(shown))
  js("document.querySelector('.tb-export-problem').click()")
  for (i in 1:30) if (isTRUE(js(shown))) break else Sys.sleep(0.1)
  expect_true(js(shown))
})

test_that("an exported page styles a file target's HTML report", {
  skip_on_cran()
  skip_if_not_installed("chromote")
  skip_if(is.null(chromote::find_chrome()), "Chrome not found")
  dir <- withr::local_tempdir()
  writeLines(c(
    "library(targets)",
    "list(tar_target(report, {",
    "  dir.create('report_files', showWarnings = FALSE)",
    "  writeLines('body { background-color: rgb(1, 2, 3); }', 'report_files/style.css')",
    "  writeLines('<html><head><link rel=\"stylesheet\" href=\"report_files/style.css\"></head><body><h1>A report</h1></body></html>', 'report.html')",
    "  'report.html'",
    "}, format = 'file'))"
  ), file.path(dir, "_targets.R"))
  withr::local_dir(dir)
  targets::tar_make(reporter = "silent")
  suppressMessages(tar_board_export("board.html", callr_function = NULL))
  b <- chromote::ChromoteSession$new()
  withr::defer(b$close())
  loaded <- b$Page$loadEventFired(wait_ = FALSE)
  b$Page$navigate(paste0("file:///", normalizePath("board.html", winslash = "/")), wait_ = FALSE)
  b$wait_for(loaded)
  js <- function(code) b$Runtime$evaluate(code)$result$value
  js("window.dispatchEvent(new CustomEvent('targetsboard:focus', {detail: {node: 'report'}}))")
  frame <- paste(
    "(() => {",
    "  const f = document.querySelector('iframe.tb-preview-document');",
    "  if (!f || !f.contentDocument) return null;",
    "  const d = f.contentDocument;",
    "  return JSON.stringify({",
    "    sheets: d.styleSheets.length,",
    "    background: getComputedStyle(d.body).backgroundColor",
    "  });",
    "})()"
  )
  styles <- NULL
  for (i in 1:50) if (!is.null(styles <- js(frame))) break else Sys.sleep(0.1)
  expect_false(is.null(styles))
  styles <- jsonlite::fromJSON(styles)
  expect_gt(styles$sheets, 0)
  expect_equal(styles$background, "rgb(1, 2, 3)") # its own stylesheet, inlined
})
