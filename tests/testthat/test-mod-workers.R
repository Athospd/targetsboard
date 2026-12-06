# The Workers tab (#137): crew's controllers, live from the progress file,
# and the last run's targets and seconds from the store's crew file.

test_that("each target goes to its controller, main, or the default", {
  manifest <- data.frame(
    name = c("x", "y", "z", "w"),
    deployment = c("worker", "worker", "main", "worker"),
    resources = c(NA, "crew (controller b)", NA, "crew")
  )
  expect_equal(
    target_controllers(manifest, c("a", "b")),
    c(x = "a", y = "b", z = "main", w = "a")
  )
})

test_that("the table counts each controller's targets now, and the last run's totals", {
  manifest <- data.frame(name = c("x", "y", "z"), deployment = c("worker", "worker", "main"),
                         resources = c(NA, "crew (controller b)", NA))
  progress <- data.frame(
    name = c("x", "y", "y_1", "y_2", "y_3", "z"),
    type = c("stem", "pattern", "branch", "branch", "branch", "stem"),
    parent = c("x", "y", "y", "y", "y", "z"),
    progress = c("completed", "dispatched", "completed", "dispatched", "errored", "dispatched")
  )
  crew <- data.frame(controller = c("a", "b"), seconds = c(1.5, 12), targets = c(1L, 3L))
  table <- workers_table(progress, manifest, c("a", "b"), crew)
  expect_equal(table$controller, c("a", "b", "main"))
  expect_equal(table$running, c(0L, 1L, 1L))
  expect_equal(table$built, c(1L, 1L, 0L))
  expect_equal(table$errored, c(0L, 1L, 0L))
  expect_equal(table$targets, c(1L, 3L, NA))
  expect_equal(table$seconds, c(1.5, 12, NA))
  # No main targets: no main row. An unnamed controller's name changes each
  # time the script loads: a lone controller takes the crew file's row.
  table <- workers_table(progress[1, ], manifest[1, ], "c0ffee", crew[1, ])
  expect_equal(table$controller, "c0ffee")
  expect_equal(table$seconds, 1.5)
  expect_null(workers_table(progress, manifest, NULL, crew))
})

test_that("before any run finishes (no crew file), the last-run columns are empty (#354)", {
  manifest <- data.frame(name = "x", deployment = "worker", resources = NA)
  progress <- data.frame(name = "x", type = "stem", parent = "x", progress = "dispatched")
  table <- workers_table(progress, manifest, "a", NULL)
  expect_equal(table$controller, "a")
  expect_equal(table$running, 1L)
  expect_equal(table$targets, NA_integer_)
  expect_equal(table$seconds, NA_real_)
})

test_that("the poller says which controllers the script sets", {
  skip_on_cran()
  skip_if_not_installed("crew")
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_option_set(controller = crew::crew_controller_group(crew::crew_controller_local(name = 'a'), crew::crew_controller_local(name = 'b')))",
    "list(tar_target(x, 1))"
  ), "_targets.R")
  expect_equal(unname(poller_why("_targets.R")$controllers), c("a", "b"))
  writeLines(c("library(targets)", "list(tar_target(x, 1))"), "_targets.R")
  expect_null(poller_why("_targets.R")$controllers)
})

test_that("on the board: the Workers tab shows only with crew, and its table", {
  skip_if_not_installed("crew")
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_option_set(controller = crew::crew_controller_local(workers = 2))", # unnamed (#390)
    "list(tar_target(x, 1:2), tar_target(y, x, pattern = map(x)), tar_target(z, sum(y), deployment = 'main'))"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "workers")
  tab <- "document.querySelector(\"[data-value='workers']\")"
  app$wait_for_js(sprintf("%s && %s.offsetParent !== null", tab, tab), timeout = 60000)
  app$run_js(sprintf("%s.click()", tab))
  app$wait_for_js("document.querySelector('.tb-workers .rt-tbody')?.textContent.includes('main')", timeout = 30000)
  text <- app$get_text(".tb-workers .rt-tbody")
  expect_match(text, "local, 2 workers", fixed = TRUE) # by its settings, not crew's random name
  expect_match(text, "main", fixed = TRUE)

  # Without crew, no tab.
  dir2 <- local_pipeline()
  app2 <- local_board_app(dir2, "no-workers")
  app2$wait_for_js("document.querySelector(\".react-flow__node\") !== null", timeout = 30000)
  wait_script_read(app2) # the poller has read the script (#436)
  expect_false(app2$get_js(sprintf("!!(%s && %s.offsetParent !== null)", tab, tab)))
})

test_that("an unnamed controller's row is named by its settings (#390)", {
  controllers <- c("local, 2 workers" = "035e1aef", "local, 4 workers" = "big")
  expect_equal(controller_labels(c("035e1aef", "big", "main"), controllers), c("local, 2 workers", "big", "main"))
  # Named or not, its targets and last-run totals still go to it.
  manifest <- data.frame(name = "x", deployment = "worker", resources = NA)
  progress <- data.frame(name = "x", type = "stem", parent = "x", progress = "completed")
  crew <- data.frame(controller = "9d3e0c1a", seconds = 85.8, targets = 54L)
  table <- workers_table(progress, manifest, controllers[1], crew)
  expect_equal(table$controller, "local, 2 workers")
  expect_equal(table$built, 1L)
  expect_equal(table$targets, 54L)
})

test_that("the poller names a group's unnamed controllers by their settings (#390)", {
  skip_on_cran()
  skip_if_not_installed("crew")
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_option_set(controller = crew::crew_controller_group(crew::crew_controller_local(workers = 2), crew::crew_controller_local(name = 'b')))",
    "list(tar_target(x, 1))"
  ), "_targets.R")
  controllers <- poller_why("_targets.R")$controllers
  expect_equal(names(controllers), c("local, 2 workers", "local, 1 worker"))
  expect_equal(controller_labels(c(controllers, "main"), controllers)[c(1, 2)], c("local, 2 workers", "b"))
})

test_that("a manifest without resources sends every target to the default", {
  manifest <- data.frame(name = c("x", "z"), deployment = c("worker", "main"))
  expect_equal(target_controllers(manifest, "a"), c(x = "a", z = "main"))
})

test_that("the Workers tab hidden while it's open leaves the Board open, not a blank page (#597)", {
  dir <- local_pipeline()
  app <- local_board_app(dir, "workers-hidden-open")
  app$wait_for_js("document.querySelector('.react-flow__node') !== null", timeout = 30000)
  wait_script_read(app)
  # Workers open while the board hides it: shown and clicked here by hand,
  # as it would be after Load of a crew script, then Load of one without.
  link <- "document.querySelector(\".nav-link[data-value='workers']\")"
  app$run_js(sprintf("%s.parentElement.style.display = ''; %s.click();", link, link))
  app$wait_for_js(sprintf("%s.classList.contains('active')", link))
  # The poller reads again: no crew, so the tab hides, and Board opens.
  app$click(selector = "#board-script-refresh")
  active <- "document.querySelector('.nav-link.active')?.dataset.value"
  app$wait_for_js(sprintf("%s === 'board'", active), timeout = 30000)
  pane <- "document.querySelector(\".tab-pane[data-value='board']\")"
  expect_true(app$get_js(sprintf("getComputedStyle(%s).display !== 'none'", pane)))
})

test_that("the last run's time is the workers' summed time, in m:ss, and says so (#591)", {
  manifest <- data.frame(name = "x", deployment = "worker", resources = NA)
  progress <- data.frame(name = "x", type = "stem", parent = "x", progress = "completed")
  shiny::testServer(workers_server, args = list(
    progress = shiny::reactive(list(data = progress)), manifest = shiny::reactive(manifest),
    controllers = shiny::reactive(c("local, 2 workers" = "9d3e0c1a")),
    crew = shiny::reactive(data.frame(controller = "9d3e0c1a", seconds = 84.5, targets = 54L))
  ), {
    html <- output$table
    expect_match(html, "Last run: worker time", fixed = TRUE)
    expect_match(html, "summed over workers", fixed = TRUE)
    expect_match(html, '"1:24"', fixed = TRUE)
    expect_false(grepl("Last run: seconds", html, fixed = TRUE))
  })
})
