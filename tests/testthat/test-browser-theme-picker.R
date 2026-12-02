# The theme picker on the real board: a pick restyles the page and its
# canvas, a dark-only theme takes the dark mode switch, and the browser
# remembers the pick.

canvas_js <- "getComputedStyle(document.querySelector('.react-flow')).backgroundColor"
# Rules of ours that win by coming after Bootstrap's: a pick must keep them.
layout_js <- paste(
  "[getComputedStyle(document.body).fontFamily,",
  "getComputedStyle(document.querySelector('.bslib-sidebar-layout > .main')).padding,",
  "getComputedStyle(document.documentElement).getPropertyValue('--bslib-spacer').trim()]"
)
beige <- "rgb(240, 229, 215)"

# Waits for `js`; on a timeout, fails with what the page shows instead.
wait_or_show <- function(app, js, timeout = 20000) {
  tryCatch(app$wait_for_js(js, timeout = timeout), error = function(e) {
    state <- app$get_js(paste(
      "JSON.stringify({ canvas: getComputedStyle(document.querySelector('.react-flow')).backgroundColor,",
      "wrapper: document.querySelector('.reactflow-wrapper').className,",
      "bsTheme: document.documentElement.dataset.bsTheme,",
      "themeCanvas: getComputedStyle(document.querySelector('.reactflow-wrapper')).getPropertyValue('--tb-theme-canvas-bg'),",
      "picker: document.querySelector('#theme-pick').value,",
      "css: [...document.head.querySelectorAll('link[rel=stylesheet], style')].map(el => el.href ? el.href.split('/').slice(-2).join('/') : 'style') })"
    ))
    testthat::fail(paste0("Timed out waiting for ", js, "
The page: ", state))
  })
}

# As a user picks: the select's value, then its change event.
pick_theme <- function(app, name) {
  app$run_js(sprintf(
    "const s = document.querySelector('#theme-pick'); s.value = '%s'; s.dispatchEvent(new Event('change', {bubbles: true}));",
    name
  ))
}

test_that("a pick restyles the board, and dark-only themes take the switch", {
  dir <- local_pipeline(make = TRUE)
  app <- local_board_app(dir, "picker")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3")
  app$run_js("localStorage.removeItem('targetsboard.theme')")
  expect_equal(app$get_js(canvas_js), beige)
  layout <- app$get_js(layout_js)

  pick_theme(app, "Pulse")
  app$wait_for_js(sprintf("%s !== '%s'", canvas_js, beige), timeout = 20000)
  expect_equal(app$get_js("localStorage.getItem('targetsboard.theme')"), "Pulse")
  expect_true(app$get_js("document.querySelector('.tb-mode-button').offsetParent !== null"))

  pick_theme(app, "Darkly")
  app$wait_for_js("document.querySelector('.tb-mode-button')?.offsetParent === null", timeout = 20000)
  app$wait_for_js("document.documentElement.dataset.bsTheme === 'dark'", timeout = 20000)
  wait_for_widget_mode(app, "dark")

  pick_theme(app, "Targets board")
  app$wait_for_js("(document.querySelector('.tb-mode-button')?.offsetParent ?? null) !== null", timeout = 20000)
  app$wait_for_js("document.documentElement.dataset.bsTheme === 'light'", timeout = 20000) # the mode before Darkly
  wait_for_widget_mode(app, "light")
  wait_or_show(app, sprintf("%s === '%s'", canvas_js, beige))
  expect_equal(app$get_js(layout_js), layout) # as on load

  # Quick picks: only the last theme's CSS stays (no preset's canvas left).
  pick_theme(app, "Pulse")
  pick_theme(app, "Vapor")
  pick_theme(app, "Targets board")
  wait_or_show(app, "(document.querySelector('.tb-mode-button')?.offsetParent ?? null) !== null")
  wait_or_show(app, sprintf("%s === '%s'", canvas_js, beige))
  wait_or_show(app, paste(
    "[...document.head.querySelectorAll('link[href*=\"bootstrap.min.css\"]')].length === 1"
  ))
})

test_that("the browser remembers the pick, unless the option chose the theme", {
  dir <- local_pipeline(make = TRUE)
  app <- local_board_app(dir, "picker-remember")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3")
  app$run_js("localStorage.setItem('targetsboard.theme', 'Vapor')")
  reload_board(app)
  app$wait_for_js("document.querySelector('#theme-pick')?.value === 'Vapor'", timeout = 20000)
  # The picker can show the theme before the mode button is drawn: ?. waits for it.
  app$wait_for_js("document.querySelector('.tb-mode-button')?.offsetParent === null", timeout = 20000)
  app$run_js("localStorage.removeItem('targetsboard.theme')")

  dir2 <- local_pipeline(make = TRUE)
  app2 <- local_board_app(dir2, "picker-option", c(
    "options(targetsboard.theme = 'Cosmo')", "targetsboard::tar_board_app()"
  ))
  app2$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3")
  app2$run_js("localStorage.setItem('targetsboard.theme', 'Vapor')")
  reload_board(app2)
  # The remembered theme comes a moment after the page connects: time for it
  # to apply, wrongly, before the check that it didn't.
  Sys.sleep(3)
  app2$wait_for_js("document.querySelector('#theme-pick')?.value === 'Cosmo'", timeout = 20000)
  # The mode button shows once the page has applied the theme: a slow runner
  # can still be drawing it when the picker's value is set.
  shown <- "document.querySelector('.tb-mode-button')?.offsetParent != null"
  app2$wait_for_js(shown, timeout = 20000)
  expect_true(app2$get_js(shown))
  app2$run_js("localStorage.removeItem('targetsboard.theme')")
})

test_that("the browser remembers the user's dark mode across a reload (#216)", {
  dir <- local_pipeline(make = TRUE)
  app <- local_board_app(dir, "mode-remember")
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3")
  app$run_js("localStorage.removeItem('targetsboard.theme'); localStorage.removeItem('targetsboard.mode')")
  app$wait_for_js("document.querySelector('.tb-mode-button')?.offsetParent != null", timeout = 20000)
  app$click(selector = ".tb-mode-button")
  app$wait_for_js("document.documentElement.dataset.bsTheme === 'dark'", timeout = 20000)
  expect_equal(app$get_js("localStorage.getItem('targetsboard.mode')"), "dark")

  reload_board(app)
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 3", timeout = 30000)
  app$wait_for_js("document.documentElement.dataset.bsTheme === 'dark'", timeout = 20000)
  wait_for_widget_mode(app, "dark")
  app$run_js("localStorage.removeItem('targetsboard.mode')")
})
