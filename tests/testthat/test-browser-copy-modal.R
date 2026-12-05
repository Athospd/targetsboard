# A copy button inside a dialog, where the Clipboard API is refused (an IDE
# viewer's iframe): the fallback's textarea must keep focus against
# Bootstrap's focus trap, or nothing is copied (#577).

test_that("the Profile the whole run dialog copies its code when the Clipboard API refuses", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(tar_target(a, 1))"), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "copy-modal")
  app$wait_for_js("document.querySelector('.tb-run-profile') !== null", timeout = 30000)
  app$click(selector = ".tb-run-profile")
  app$wait_for_js("document.querySelector('.modal.show [data-copy]') !== null", timeout = 20000)
  # Refused, as in the IDE; record what is focused and selected when the
  # fallback copies.
  app$run_js(paste(
    "navigator.clipboard.writeText = () => Promise.reject(new Error('NotAllowed'));",
    "window.tbTried = false; window.tbCopied = null;",
    "const exec = document.execCommand.bind(document);",
    "document.execCommand = (c, ...a) => { window.tbTried = true; const el = document.activeElement;",
    "  window.tbCopied = el && el.tagName === 'TEXTAREA' ? el.value.slice(el.selectionStart, el.selectionEnd) : null;",
    "  return exec(c, ...a); };"
  ))
  app$run_js("document.querySelector('.modal.show [data-copy]').click()")
  app$wait_for_js("window.tbTried", timeout = 10000)
  code <- app$get_js("document.querySelector('.modal.show [data-copy]').dataset.copy")
  expect_true(nzchar(code))
  expect_identical(app$get_js("window.tbCopied"), code)
})
