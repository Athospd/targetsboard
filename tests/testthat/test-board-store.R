# A board on a store given as an argument, as targets takes one (#531): every
# part of the board reads it, not only the graph's first drawing.

test_that("a store given to the board goes into a copy of the config, the author's file untouched", {
  dir <- withr::local_tempdir()
  withr::local_dir(dir)
  expect_null(board_config(NULL, "main"))
  writeLines(c("main:", "  reporter_make: silent", "other:", "  store: _other_store"), "_targets.yaml")
  before <- readLines("_targets.yaml")
  config <- board_config("_targets_x", "main")
  expect_identical(readLines("_targets.yaml"), before)
  with_config(config, {
    expect_equal(targets::tar_config_get("store"), "_targets_x")
    expect_equal(targets::tar_config_get("reporter_make"), "silent") # the rest kept
    expect_equal(targets::tar_config_get("store", project = "other"), "_other_store")
  })
  expect_equal(targets::tar_config_get("store"), "_targets") # restored
})

test_that("an argument the graph's filters don't take is an error, not dropped (#531)", {
  expect_error(visnetwork_filters(stroe = "x"), "stroe")
  expect_equal(visnetwork_filters(shortcut = TRUE), list(shortcut = TRUE))
})

test_that("tar_board_code() reads the store it's given", {
  dir <- local_pipeline()
  withr::local_dir(dir)
  targets::tar_make(store = "_other", reporter = "silent", callr_function = NULL)
  code <- tar_board_code("b", store = "_other")
  expect_match(code, "store = \"_other\"", fixed = TRUE)
  expect_match(code, "set.seed(", fixed = TRUE) # its seed, from _other's metadata
})

test_that("a board on another store shows that store's statuses and paths (#531)", {
  dir <- local_pipeline()
  withr::with_dir(dir, targets::tar_make(store = "_other", reporter = "silent", callr_function = NULL))
  app <- local_board_app(dir, "board-store", app = "targetsboard::tar_board_app(store = '_other')")
  app$wait_for_js("document.querySelector('.tb-script-read') !== null", timeout = 60000)
  # Past the first drawing: the poller's statuses, from _other, agree.
  Sys.sleep(4)
  statuses <- app$get_js("[...document.querySelectorAll('.react-flow__node [class*=tb-status-]')].map(e => [...e.classList].find(c => c.startsWith('tb-status-')))")
  expect_setequal(unique(unlist(statuses)), "tb-status-uptodate")
  app$run_js("document.querySelector(\"#board-view .nav-link[data-value='script']\")?.click()")
  app$wait_for_js("document.body.innerText.includes('_other')", timeout = 20000)
})
