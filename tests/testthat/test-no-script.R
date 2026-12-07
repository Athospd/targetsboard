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
  expect_match(html, 'data-copy="C:/project/_targets.R" aria-label="Copy path"', fixed = TRUE) # #401
  expect_match(html, "href=\"https://books.ropensci.org/targets/walkthrough.html\"", fixed = TRUE)
  expect_match(html, "target=\"_blank\"", fixed = TRUE)
  expect_match(html, 'aria-hidden="true"', fixed = TRUE) # the icon
})

test_that("no_script_server() shows the notice while the script is gone, and drops it once it's back (#385)", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  writeLines("list()", "_targets.R")
  for (path in c("_targets.R", file.path(normalizePath(dir, winslash = "/"), "_targets.R"))) {
    shiny::testServer(no_script_server, args = list(loaded_script = shiny::reactive(path)), {
      session$flushReact()
      expect_null(output$notice$html)
      file.remove("_targets.R")
      session$elapse(1100)
      expect_match(output$notice$html, "No pipeline here yet", fixed = TRUE)
      writeLines("list()", "_targets.R")
      session$elapse(1100)
      expect_null(output$notice$html)
    })
  }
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

test_that("a script gone after its pipeline was drawn clears the canvas until it's back (#385)", {
  dir <- withr::local_tempdir()
  script <- file.path(dir, "_targets.R")
  writeLines(c("library(targets)", "list(tar_target(a, 1))"), script)
  app <- local_board_app(dir, "no-script-gone")
  node <- "document.querySelector(\".react-flow__node[data-id='a']\")"
  visible <- "(el => !!el && el.checkVisibility({visibilityProperty: true}))"
  app$wait_for_js(paste0(visible, "(", node, ")"), timeout = 60000)

  file.remove(script)
  app$wait_for_js("document.querySelector('.tb-no-script') !== null", timeout = 10000)
  # Never a drawn graph under the notice.
  expect_false(app$get_js(paste0(visible, "(", node, ")")))
  expect_false(app$get_js(paste0(visible, "(document.querySelector('.react-flow'))")))

  writeLines(c("library(targets)", "list(tar_target(a, 1), tar_target(b, a))"), script)
  app$wait_for_js("document.querySelector('.tb-no-script') === null", timeout = 10000)
  app$wait_for_js(paste0(visible, "(document.querySelector(\".react-flow__node[data-id='b']\"))"), timeout = 60000)
  expect_true(app$get_js(paste0(visible, "(", node, ")")))
})
