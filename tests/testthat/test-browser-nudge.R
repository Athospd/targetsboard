# Nudge (#550): targets moved a little at random, on x, y or both, as
# ggplot2::geom_jitter() does; the selection only, when there is one; never
# onto another target; saved as a drag is.

test_that("Nudge x moves only x, at most 15% of the spacing, without overlaps; a selection moves alone; a reload keeps it", {
  dir <- withr::local_tempdir()
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(a1, 1), tar_target(a2, 2), tar_target(a3, 3),",
    "  tar_target(b1, a1 + a2 + a3), tar_target(b2, a1 + a2 + a3), tar_target(b3, a1 + a2 + a3)",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent")) # a store to save the layout in
  app <- local_board_app(dir, "nudge")
  layout <- "Shiny.shinyapp.$inputValues['board-graph-flow_layout']"
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 6")
  app$click(selector = ".tb-layout-buttons button:first-child") # Tidy vertically
  app$wait_for_js(paste0(layout, "?.direction === 'TB'"))
  app$wait_for_js(paste0("(() => { const p = ", layout, ".positions; return Math.abs(p.a1.y - p.a2.y) < 1; })()"))
  Sys.sleep(0.5)
  positions <- function() app$get_js(paste0(layout, ".positions"))
  # Sizes on the canvas, unzoomed: offsetWidth/Height.
  sizes <- app$get_js("Object.fromEntries([...document.querySelectorAll('.react-flow__node')].map(n => [n.dataset.id, [n.offsetWidth, n.offsetHeight]]))")
  reach_x <- 0.15 * (max(vapply(sizes, `[[`, 0, 1)) + 20)
  no_overlap <- function(p) {
    ids <- names(p)
    for (i in ids) for (j in ids) if (i < j) {
      apart <- p[[i]]$x + sizes[[i]][[1]] <= p[[j]]$x || p[[j]]$x + sizes[[j]][[1]] <= p[[i]]$x ||
        p[[i]]$y + sizes[[i]][[2]] <= p[[j]]$y || p[[j]]$y + sizes[[j]][[2]] <= p[[i]]$y
      if (!apart) return(FALSE)
    }
    TRUE
  }
  tidy <- positions()
  expect_match(app$get_js("document.querySelector(\".tb-nudge-buttons [data-axis='x']\").title"), "every target on x", fixed = TRUE)

  app$click(selector = ".tb-nudge-buttons [data-axis='x']")
  app$wait_for_js(paste0("(() => { const p = ", layout, ".positions; return Object.keys(p).some(k => Math.abs(p[k].x - ", jsonlite::toJSON(lapply(tidy, `[[`, "x"), auto_unbox = TRUE), "[k]) > 0.01); })()"))
  nudged <- positions()
  for (id in names(tidy)) {
    expect_equal(nudged[[id]]$y, tidy[[id]]$y)
    expect_lte(abs(nudged[[id]]$x - tidy[[id]]$x), reach_x + 1e-6)
  }
  expect_true(no_overlap(nudged))

  # A selection: only it moves.
  app$click(selector = ".react-flow__node[data-id='b2']")
  app$wait_for_js("document.querySelector(\".tb-nudge-buttons [data-axis='y']\").title.includes('1 selected target on y')")
  app$click(selector = ".tb-nudge-buttons [data-axis='y']")
  app$wait_for_js(paste0(layout, ".positions.b2.y !== ", nudged$b2$y))
  again <- positions()
  for (id in setdiff(names(again), "b2")) expect_equal(again[[id]], nudged[[id]])
  expect_equal(again$b2$x, nudged$b2$x)
  expect_true(no_overlap(again))

  # Saved as a drag is: a reload puts b2 back where the nudge left it.
  path <- file.path(dir, "_targets", "user", "targetsboard_layout.json")
  wait_for(function() {
    saved <- tryCatch(jsonlite::read_json(path), error = function(e) NULL, warning = function(w) NULL)
    !is.null(saved) && isTRUE(abs(saved$positions$b2$y - again$b2$y) < 0.5)
  }, timeout = 15)
  reload_board(app)
  app$wait_for_js("document.querySelectorAll('.react-flow__node').length === 6")
  wait_for(function() {
    p <- tryCatch(node_position(app, "b2"), error = function(e) NULL)
    !is.null(p) && abs(p[["y"]] - again$b2$y) < 0.5
  }, timeout = 30)
  expect_equal(unname(node_position(app, "b2")), c(again$b2$x, again$b2$y), tolerance = 0.5)
})

test_that("targetsboard_nudge() sends the nudge command, checking its axis", {
  sent <- NULL
  session <- list(sendCustomMessage = function(type, message) sent <<- list(type = type, message = message), ns = identity)
  local_mocked_bindings(send_command = function(session, inputId, command, ...) sent <<- list(command = command, ...))
  targetsboard_nudge(session, "dag", "x")
  expect_equal(sent, list(command = "nudge", axis = "x"))
  targetsboard_nudge(session, "dag")
  expect_equal(sent$axis, "both")
  expect_error(targetsboard_nudge(session, "dag", "z"))
})
