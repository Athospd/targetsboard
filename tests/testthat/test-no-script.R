# A folder with no targets script yet (#190): the board says so, links the
# manual, writes nothing, and draws the pipeline once a script exists.

test_that("no_script_ui() is a quiet empty state: the path, use_targets() to copy, the manual (#342)", {
  html <- as.character(no_script_ui("C:/project/_targets.R"))
  expect_match(html, "No pipeline here yet", fixed = TRUE)
  expect_match(html, 'role="status"', fixed = TRUE)
  expect_no_match(html, "alert") # not an error box
  # The path breaks only after a slash, never mid-name.
  expect_match(html, '<span class="text-nowrap">C:</span>/<wbr><span class="text-nowrap">project</span>/<wbr><span class="text-nowrap">_targets.R</span>', fixed = TRUE)
  expect_match(html, 'data-copy="targets::use_targets()"', fixed = TRUE)
  expect_match(html, "href=\"https://books.ropensci.org/targets/walkthrough.html\"", fixed = TRUE)
  expect_match(html, "target=\"_blank\"", fixed = TRUE)
  expect_match(html, 'aria-hidden="true"', fixed = TRUE) # the icon
})

test_that("the board tells of a missing script, and draws the pipeline once it's there", {
  dir <- withr::local_tempdir()
  app <- local_board_app(dir, "no-script")
  app$wait_for_js("document.querySelector('.tb-no-script') !== null", timeout = 30000)
  expect_match(app$get_text(".tb-no-script"), "No pipeline here yet")
  expect_false(file.exists(file.path(dir, "_targets.R"))) # wrote nothing
  Sys.sleep(3) # the poller's first try, which fails on the missing script
  # The notice says it: no "doesn't load" notification on top.
  expect_false(app$get_js(
    "[...document.querySelectorAll('.shiny-notification')].some(n => n.textContent.includes(\"doesn't load\"))"
  ))

  writeLines(c("library(targets)", "list(tar_target(a, 1))"), file.path(dir, "_targets.R"))
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='a']\") !== null", timeout = 60000)
  app$wait_for_js("document.querySelector('.tb-no-script') === null", timeout = 10000)
  expect_true(TRUE)
})
