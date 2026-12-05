# The Debug section holds the code, once (#565): the problem part keeps the
# messages and lists failed branches with a "Debug this branch" link; one
# open-or-closed choice for every target, kept in the board's settings.

local_debug_pipeline <- function(.env = parent.frame()) {
  dir <- local_pipeline(.env = .env)
  writeLines(c(
    "library(targets)",
    "tar_option_set(error = 'continue')",
    "list(",
    "  tar_target(nums, 1:3),",
    "  tar_target(branch, if (nums > 1) stop('bad ', nums) else nums, pattern = map(nums)),",
    "  tar_target(boom, stop('boom')),",
    "  tar_target(warned, {warning('careful'); 1}),",
    "  tar_target(ok, 1 + 1)",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, suppressWarnings(targets::tar_make(reporter = "silent")))
  dir
}

count <- function(app, selector) app$get_js(sprintf("document.querySelectorAll('%s').length", selector))
debug_title <- function(app) app$get_js("document.querySelector('.tb-debug > summary')?.innerText.trim()")
debug_is_open <- function(app) app$get_js("document.querySelector('.tb-debug')?.open === true")
wait_debug_for <- function(app, text) {
  app$wait_for_js(sprintf("(document.querySelector('.tb-debug > summary')?.innerText || '').includes(%s)",
                          jsonlite::toJSON(text, auto_unbox = TRUE)), timeout = preview_timeout)
}

test_that("an errored pattern: branches without code, one Reproduce and Debug run, and Debug this branch", {
  dir <- local_debug_pipeline()
  app <- local_board_app(dir, "debug-section-pattern")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='branch']\") !== null", timeout = 30000)
  wait_script_read(app)
  open_preview(app, "branch")
  app$wait_for_js("document.querySelectorAll('.tb-problem-branch').length === 2 && document.querySelector('.tb-debug') !== null",
                  timeout = preview_timeout)

  # The error section: both branches, their messages, no code.
  expect_equal(count(app, ".tb-problem .tb-code"), 0)
  expect_match(app$get_js("document.querySelector('.tb-problem').innerText"), "bad 2", fixed = TRUE)
  expect_equal(count(app, ".tb-problem .tb-debug-branch"), 2)

  # Debug: open, on the first failed branch, each block once, no Profile.
  names <- unlist(app$get_js("[...document.querySelectorAll('.tb-problem-branch')].map(b => b.querySelector('.tb-branch-input')?.innerText || b.dataset.branch)"))
  wait_debug_for(app, names[[1]])
  expect_true(debug_is_open(app))
  expect_match(debug_title(app), "^Debug")
  app$wait_for_js("document.querySelector('.tb-debug .tb-code-debug_run') !== null", timeout = preview_timeout)
  expect_equal(count(app, ".tb-code-reproduce"), 1)
  expect_equal(count(app, ".tb-code-debug_run"), 1)
  # Profile is an output of its own: it may follow Debug's switch from
  # branch 1 a flush later.
  app$wait_for_js("document.querySelectorAll('.tb-profile').length === 0", timeout = preview_timeout)
  expect_equal(count(app, ".tb-profile"), 0)

  # Debug this branch: the second.
  app$run_js("document.querySelectorAll('.tb-problem .tb-debug-branch')[1].click()")
  wait_debug_for(app, names[[2]])
  expect_true(debug_is_open(app))
  expect_equal(count(app, ".tb-code-reproduce"), 1)
  expect_equal(count(app, ".tb-code-debug_run"), 1)
})

test_that("closing Debug once keeps it closed on every target and after a reload; opening it keeps it open", {
  dir <- local_debug_pipeline()
  app <- local_board_app(dir, "debug-section-open")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='boom']\") !== null", timeout = 30000)
  wait_script_read(app)
  open_preview(app, "boom")
  app$wait_for_js("document.querySelector('.tb-debug[open]') !== null", timeout = preview_timeout)
  app$click(selector = ".tb-debug > summary")
  app$wait_for_js("document.querySelector('.tb-debug').open === false")

  # Another target with a problem: still closed.
  open_preview(app, "warned")
  app$wait_for_js("document.querySelector('.tb-problem')?.dataset.target === 'warned' && document.querySelector('.tb-debug') !== null",
                  timeout = preview_timeout)
  Sys.sleep(0.5) # the section's toggle, if it were drawn open, would have come
  expect_false(debug_is_open(app))

  # A reload: still closed.
  reload_board(app)
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='boom']\") !== null", timeout = 30000)
  wait_script_read(app)
  open_preview(app, "boom")
  app$wait_for_js("document.querySelector('.tb-problem')?.dataset.target === 'boom' && document.querySelector('.tb-debug') !== null",
                  timeout = preview_timeout)
  expect_false(debug_is_open(app))

  # Opened: open on the next target, even one without a problem.
  app$click(selector = ".tb-debug > summary")
  app$wait_for_js("document.querySelector('.tb-debug').open === true")
  open_preview(app, "ok")
  app$wait_for_js("document.querySelector('.tb-problem') === null && document.querySelector('.tb-debug .tb-code-reproduce') !== null",
                  timeout = preview_timeout)
  Sys.sleep(0.5)
  expect_true(debug_is_open(app))
})

test_that("a warned target and one without a problem: one Reproduce, one Debug run, and Profile", {
  dir <- local_debug_pipeline()
  app <- local_board_app(dir, "debug-section-plain")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='ok']\") !== null", timeout = 30000)
  wait_script_read(app)
  for (name in c("warned", "ok")) {
    open_preview(app, name)
    app$wait_for_js(sprintf("document.querySelector('.tb-preview-name')?.textContent === '%s' && document.querySelector('.tb-debug .tb-profile') !== null && document.querySelector('.tb-debug .tb-code-debug_run') !== null", name),
                    timeout = preview_timeout)
    expect_equal(count(app, ".tb-code-reproduce"), 1)
    expect_equal(count(app, ".tb-code-debug_run"), 1)
    expect_equal(count(app, ".tb-profile"), 1)
    expect_equal(debug_title(app), "Debug")
  }
})
