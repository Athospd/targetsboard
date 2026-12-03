# The board refits when its canvas changes size after its own fit, never
# over the person's view (#490).

# set_window_size() waits for Shiny to idle, which the board's pollers never do.
resize <- function(app, width, height) {
  app$get_chromote_session()$Emulation$setDeviceMetricsOverride(
    width = width, height = height, deviceScaleFactor = 1, mobile = FALSE
  )
  Sys.sleep(0.5)
}

# A pan by the person: a drag on the empty pane, near its top-left corner.
drag_pane <- function(app, dx = 60, dy = 40) {
  box <- app$get_js("(() => { const r = document.querySelector('.react-flow').getBoundingClientRect(); return {x: r.left + 20, y: r.top + 20}; })()")
  input <- app$get_chromote_session()$Input
  input$dispatchMouseEvent(type = "mousePressed", x = box$x, y = box$y, button = "left", clickCount = 1)
  for (step in 1:5) {
    input$dispatchMouseEvent(type = "mouseMoved", x = box$x + dx * step / 5, y = box$y + dy * step / 5, button = "left")
  }
  input$dispatchMouseEvent(type = "mouseReleased", x = box$x + dx, y = box$y + dy, button = "left", clickCount = 1)
}

test_that("a canvas that grows after the fit is fitted again, until the person moves the view", {
  dir <- local_pipeline()
  writeLines(c("library(targets)", "list(tar_target(a, 1), tar_target(b, a))"), file.path(dir, "_targets.R"))
  # At 860 px the tab row wraps to two lines until the server hides Workers
  # (no crew here), which grows the canvas after the board fitted it.
  app <- local_board_app(dir, "refit", width = 860, height = 900)
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 2", timeout = 30000)
  app$wait_for_js("document.querySelector('.nav-link[data-value=\"workers\"]').offsetParent === null", timeout = 30000)
  expect_lt(app$get_js("document.querySelector('.nav').getBoundingClientRect().height"), 60) # one line now
  expect_fitted(app)

  # The window resized: fitted again.
  resize(app, 1100, 700)
  expect_fitted(app)

  # Moved by the person: the view stays theirs through a resize.
  before <- viewport_numbers(app)
  drag_pane(app)
  Sys.sleep(0.5)
  view <- viewport_numbers(app)
  expect_equal(view[1:2] - before[1:2], c(60, 40), tolerance = 1e-3) # panned
  resize(app, 950, 850)
  expect_equal(viewport_numbers(app), view)
})
