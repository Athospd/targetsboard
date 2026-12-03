# The Control Panel collapsed: an icon rail, not gone (#403).

test_that("the panel's switches carry an icon for the rail, their label still read", {
  html <- as.character(run_mode_switches(supported = TRUE))
  expect_match(html, 'fa-forward[^"]*tb-rail-icon', perl = TRUE)
  expect_match(html, '<span class="tb-rail-label">Keep going after errors</span>', fixed = TRUE)
  expect_match(html, 'title="Keep going after errors: Build the other targets after one errors."', fixed = TRUE)
  # Unsupported: its title still names it, and says why.
  expect_match(as.character(run_mode_switches(supported = FALSE)), 'title="Stop at warnings: Not available', fixed = TRUE)
  html <- as.character(functions_switch("f"))
  expect_match(html, 'class="tb-rail-view"', fixed = TRUE)
  expect_match(html, '<span class="tb-rail-label">Functions and globals</span>', fixed = TRUE)
})

test_that("the panel's buttons say what they do, and the rail's groups are marked", {
  html <- as.character(board_sidebar_ui("board"))
  for (title in c("Run all: build the outdated targets", "Stop the run going",
                  "Invalidate all: every target runs again next time",
                  "Export: save the board as one HTML page, with its values")) {
    expect_match(html, paste0('title="', title, '"'), fixed = TRUE)
  }
  expect_equal(lengths(regmatches(html, gregexpr("tb-rail-run", html, fixed = TRUE))), 3)
  expect_match(html, 'class="tb-rail-sep tb-rail-sep-modes" aria-hidden="true"', fixed = TRUE)
  expect_match(html, 'class="tb-rail-sep tb-rail-sep-view" aria-hidden="true"', fixed = TRUE)
  expect_match(html, "tb-run-queue-output", fixed = TRUE)
})

test_that("collapsed, the panel is a rail of the same controls, remembered on reload", {
  skip_on_cran()
  dir <- local_pipeline(make = TRUE)
  app <- local_board_app(dir, "sidebar-rail")
  app$wait_for_js("document.querySelector('.tb-run-summary') !== null", timeout = 30000)
  panel <- "document.querySelector('.bslib-page-sidebar > .bslib-sidebar-layout')"
  collapse <- function() {
    app$run_js(sprintf("%s.querySelector(':scope > .collapse-toggle').click()", panel))
    app$wait_for_js(sprintf("%s.classList.contains('sidebar-collapsed') && !%s.classList.contains('transitioning')", panel, panel))
  }
  width <- function(selector) {
    app$get_js(sprintf("document.querySelector(%s).getBoundingClientRect().width", jsonlite::toJSON(selector, auto_unbox = TRUE)))
  }
  app$run_js("try { localStorage.removeItem('targetsboard.sidebar'); } catch (e) {}")
  collapse()
  # A slim rail, its buttons shown as icons.
  expect_gt(width(".bslib-page-sidebar > .bslib-sidebar-layout > .sidebar"), 40)
  expect_lt(width(".bslib-page-sidebar > .bslib-sidebar-layout > .sidebar"), 80)
  expect_gt(width("[id$='run-all']"), 30)
  expect_equal(width("[id$='run-all'] .action-label"), 1) # unseen, still read
  # Its Functions icon is the same switch.
  app$run_js("document.querySelector(\"label[for$='script-functions']\").click()")
  app$wait_for_js("document.querySelector(\"input[id$='script-functions']\").checked")
  # The server gets it a moment after the page (#466).
  expect_true(app$wait_for_value(input = "board-script-functions", ignore = list(NULL, FALSE)))
  # Remembered: a reload comes back as a rail.
  expect_equal(app$get_js("localStorage.getItem('targetsboard.sidebar')"), "collapsed")
  reload_board(app)
  app$wait_for_js("document.querySelector('.tb-run-summary') !== null", timeout = 30000)
  app$wait_for_js(sprintf("%s.classList.contains('sidebar-collapsed')", panel), timeout = 10000)
  # Its status dot opens the panel.
  app$wait_for_js(sprintf("!%s.classList.contains('transitioning')", panel))
  app$run_js("document.querySelector('.tb-run-summary').click()")
  app$wait_for_js(sprintf("!%s.classList.contains('sidebar-collapsed')", panel))
  expect_equal(app$get_js("localStorage.getItem('targetsboard.sidebar')"), "open")
})
