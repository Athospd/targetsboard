# tar_map() families on the canvas (#113).

families_script <- function(.env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = .env)
  script <- file.path(dir, "_targets.R")
  writeLines(c(
    "library(targets)",
    "library(tarchetypes)",
    "mapped <- tar_map(",
    "  values = list(method = c('lm', 'loess'), span = c(1, 2)),",
    "  names = method,",
    "  tar_target(fit, f(method)),",
    "  tar_target_raw('score', quote(g(fit)))",
    ")",
    "list(",
    "  tar_target(data, 1),",
    "  mapped,",
    "  tar_combine(fit_all, mapped[[1]]),",
    "  tarchetypes::tar_map(values = list(k = 1:2), tar_target(x, k))",
    ")"
  ), script)
  script
}

test_that("tar_map_templates() reads the targets tar_map() copies, and the others", {
  found <- tar_map_templates(families_script())
  expect_setequal(found$templates, c("fit", "score", "x"))
  expect_setequal(found$others, c("data", "fit_all"))
  expect_equal(tar_map_templates(tempfile()), list(templates = character(), others = character()))
})

test_that("map_families() gives each copy its template, and nothing to the others", {
  found <- list(templates = c("fit", "fit_score", "x", "y"), others = c("data", "fit_all"))
  ids <- c("data", "fit_lm", "fit_loess", "fit_score_lm", "fit_score_loess", "fit_all", "x_1", "x_2", "y_1", "fit")
  expect_equal(
    map_families(ids, found),
    c(NA, "fit", "fit", "fit_score", "fit_score", NA, "x", "x", NA, NA)
  )
  # A family of one isn't one; nor is a target the script names itself.
  expect_equal(map_families(character(), found), character())
})

test_that("the board's nodes carry their family", {
  skip_on_cran()
  skip_if_not_installed("tarchetypes")
  script <- families_script()
  withr::local_dir(dirname(script))
  x <- initial_metadata(script)
  family <- stats::setNames(x$nodes$family, x$nodes$id)
  expect_equal(unname(family[c("fit_lm", "fit_loess", "score_lm", "x_1", "data", "fit_all")]),
               c("fit", "fit", "score", "x", NA, NA))
  nodes <- dataframe_to_reactflow_node_data(x$nodes)
  expect_equal(nodes[[match("fit_lm", x$nodes$id)]]$data$family, "fit")
  expect_null(nodes[[match("data", x$nodes$id)]]$data$family)
})

test_that("on the board, a family has a box that folds it into one node and back", {
  skip_if_not_installed("tarchetypes")
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "library(tarchetypes)",
    "mapped <- tar_map(values = list(k = c('a', 'b', 'c')), tar_target(fit, paste(data, k)))",
    "list(tar_target(data, 1), mapped, tar_combine(all, mapped))"
  ), file.path(dir, "_targets.R"))
  app <- local_board_app(dir, "families")
  node <- function(id) sprintf("document.querySelector(\".react-flow__node[data-id='%s']\")", id)
  app$wait_for_js(sprintf("%s !== null", node("fit_c")), timeout = 30000)
  app$wait_for_js("document.querySelector('.tb-family') !== null", timeout = 20000)
  expect_equal(app$get_text(".tb-family-label"), "fit")
  # The box holds the family's three targets.
  inside <- app$get_js(paste0(
    "(() => { const box = document.querySelector('.tb-family').getBoundingClientRect();",
    " return ['fit_a', 'fit_b', 'fit_c', 'data'].map((id) => {",
    " const r = document.querySelector('.react-flow__node[data-id=\"' + id + '\"]').getBoundingClientRect();",
    " return r.left >= box.left && r.right <= box.right && r.top >= box.top && r.bottom <= box.bottom; }); })()"
  ))
  expect_equal(unlist(inside), c(TRUE, TRUE, TRUE, FALSE))

  app$click(selector = ".tb-family-toggle")
  app$wait_for_js(sprintf("%s === null", node("fit_b")), timeout = 20000)
  expect_match(app$get_js(sprintf("%s.innerText", node("fit_a"))), "fit (3)", fixed = TRUE)
  # Its edges: data into it and it into all, once each.
  edges <- "[...document.querySelectorAll('.react-flow__edge')].map((e) => e.dataset.testid).sort().join(',')"
  expect_equal(app$get_js(edges), "rf__edge-data_to_fit_a,rf__edge-fit_a_to_all")
  expect_equal(app$get_js("document.querySelector('.tb-family-toggle').getAttribute('aria-expanded')"), "false")

  app$click(selector = ".tb-family-toggle")
  app$wait_for_js(sprintf("%s !== null && %s !== null", node("fit_b"), node("fit_c")), timeout = 20000)
  expect_no_match(app$get_js(sprintf("%s.innerText", node("fit_a"))), "(3)", fixed = TRUE)
})

test_that("a folded family's node says, in its Value pane, that it is 1 of the family (#606)", {
  folded <- list(fit_a = list(name = "fit", members = list("fit_a", "fit_b", "fit_c")))
  note <- as.character(folded_ui("fit_a", folded))
  expect_match(note, "fit_a is 1 of fit's 3 targets, folded into one node on the graph. The others:", fixed = TRUE)
  expect_match(note, "data-target=\"fit_b\"", fixed = TRUE)
  expect_match(note, "data-target=\"fit_c\"", fixed = TRUE)
  expect_null(folded_ui("data", folded))
  expect_null(folded_ui("fit_a", NULL))
})

test_that("a folded family's node acts on all its targets, two folded families adding up (#606)", {
  skip_if_not_installed("tarchetypes")
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "library(tarchetypes)",
    "mapped <- tar_map(values = list(k = c('a', 'b', 'c')), tar_target(fit, paste(data, k)))",
    "other <- tar_map(values = list(j = 1:2), tar_target(x, j))",
    "list(tar_target(data, 1), mapped, other, tar_combine(all, mapped))"
  ), file.path(dir, "_targets.R"))
  app <- local_board_app(dir, "foldedacts")
  app$wait_for_js(sprintf("%s !== null && %s !== null", node_js("fit_c"), node_js("x_2")), timeout = 30000)
  app$wait_for_js("document.querySelectorAll('.tb-family-toggle').length === 2", timeout = 20000)
  app$run_js("document.querySelectorAll('.tb-family-toggle').forEach((b) => b.click())")
  app$wait_for_js(sprintf("%s === null && %s === null", node_js("fit_b"), node_js("x_2")), timeout = 20000)
  # The commands it sends, caught before they reach the server.
  app$run_js(
    "window.tbSent = []; const set = Shiny.setInputValue;
     Shiny.setInputValue = (name, value, opts) => /_node_action$/.test(name) ? window.tbSent.push(value) : set(name, value, opts);"
  )
  toolbar <- "Array.from(document.querySelectorAll('.tb-group-toolbar button')).map(b => b.innerText.trim()).join(',')"

  # One folded node, clicked: its toolbar is its 3 targets'.
  app$click(selector = ".react-flow__node[data-id='fit_a']")
  app$wait_for_js("document.querySelector('.tb-group-toolbar') !== null")
  expect_equal(app$get_js(toolbar), "Run 3,Invalidate 3,Unfold")
  app$click(selector = ".tb-group-toolbar [data-action='run']")
  expect_equal(sort(unlist(app$get_js("window.tbSent[0].nodes"))), c("fit_a", "fit_b", "fit_c"))

  # Two folded nodes selected: 3 and 2, 5 targets, in the toolbar and the menu.
  send_widget_message(app, "targetsboard:command",
                      list(id = "board-graph-flow", command = "select", nodes = c("fit_a", "x_1")))
  app$wait_for_js(sprintf("document.querySelector('.tb-group-toolbar') !== null && (%s) === 'Run 5,Invalidate 5,Unfold'", toolbar))
  app$click(selector = ".tb-group-toolbar [data-action='invalidate']")
  expect_equal(sort(unlist(app$get_js("window.tbSent[1].nodes"))), c("fit_a", "fit_b", "fit_c", "x_1", "x_2"))
  mouse_event(app, "x_1", "contextmenu")
  app$wait_for_js("document.querySelector('.tb-node-menu') !== null")
  expect_match(app$get_text(".tb-node-menu"), "Copy 5 names", fixed = TRUE)
  press_key(app, "Escape")

  # Its Value pane is its first target's, and says so; a link to another
  # unfolds the family and focuses it.
  mouse_event(app, "fit_a", "dblclick")
  app$wait_for_js(
    "document.querySelector('.tb-folded-note')?.innerText.includes(\"fit_a is 1 of fit's 3 targets\")",
    timeout = preview_timeout
  )
  app$click(selector = ".tb-folded-note [data-target='fit_b']")
  app$wait_for_js(paste0(node_js("fit_b"), " !== null && ", node_js("fit_b"), ".classList.contains('tb-focused')"), timeout = 20000)
  expect_equal(app$get_value(input = "board-graph-flow_focused_node"), "fit_b")

  # Folding it again moves the focus to its node.
  app$run_js("[...document.querySelectorAll('.tb-family')].find((b) => b.querySelector('.tb-family-label').textContent === 'fit').querySelector('.tb-family-toggle').click()")
  app$wait_for_js(sprintf("%s === null", node_js("fit_b")), timeout = 20000)
  app$wait_for_value(input = "board-graph-flow_focused_node", ignore = list("fit_b"))
  expect_equal(app$get_value(input = "board-graph-flow_focused_node"), "fit_a")
})

test_that("a family box takes in its target's toolbar, so the header and fold button stay clear (#610)", {
  skip_if_not_installed("tarchetypes")
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "library(tarchetypes)",
    "mapped <- tar_map(values = list(k = c('a', 'b', 'c')), tar_target(fit, paste(data, k)))",
    "list(tar_target(data, 1), mapped, tar_combine(all, mapped))"
  ), file.path(dir, "_targets.R"))
  app <- local_board_app(dir, "familyheader")
  app$wait_for_js(sprintf("%s !== null", node_js("fit_c")), timeout = 30000)
  app$wait_for_js("document.querySelector('.tb-family-header') !== null", timeout = 20000)
  # Whether the shown toolbar overlaps the family's header.
  overlaps <- paste0(
    "(() => { const t = document.querySelector('.tb-node-toolbar').getBoundingClientRect();",
    " const h = document.querySelector('.tb-family-header').getBoundingClientRect();",
    " return !(t.right <= h.left || h.right <= t.left || t.bottom <= h.top || h.bottom <= t.top); })()"
  )
  # Whether the family's box holds the toolbar.
  inside <- paste0(
    "(() => { const t = document.querySelector('.tb-node-toolbar').getBoundingClientRect();",
    " const b = document.querySelector('.tb-family').getBoundingClientRect();",
    " return t.left >= b.left - 1 && t.right <= b.right + 1 && t.top >= b.top - 1 && t.bottom <= b.bottom + 1; })()"
  )
  # Every target in the box's top row: one at a time, focused.
  top <- unlist(app$get_js(paste0(
    "(() => { const y = (id) => document.querySelector(\".react-flow__node[data-id='\" + id + \"']\").getBoundingClientRect().top;",
    " const ids = ['fit_a', 'fit_b', 'fit_c']; const m = Math.min(...ids.map(y)); return ids.filter((id) => Math.abs(y(id) - m) < 2); })()"
  )))
  expect_true(length(top) >= 1)
  for (id in top) {
    app$click(selector = sprintf(".react-flow__node[data-id='%s']", id))
    app$wait_for_js("document.querySelector('.tb-node-toolbar') !== null")
    app$wait_for_js(inside, timeout = 5000)
    expect_false(app$get_js(overlaps), label = paste(id, "toolbar over the header"))
  }
  # Zoomed in, the header grows with the canvas and the toolbar doesn't:
  # it still clears it.
  for (i in 1:3) app$click(selector = ".react-flow__controls-zoomin")
  app$click(selector = sprintf(".react-flow__node[data-id='%s']", top[[1]]))
  app$wait_for_js("document.querySelector('.tb-node-toolbar') !== null")
  Sys.sleep(0.5) # the zoom's animation
  app$wait_for_js(inside, timeout = 5000)
  expect_false(app$get_js(overlaps), label = "zoomed in, toolbar over the header")

  # The fold button still takes the click while a toolbar shows.
  app$click(selector = ".tb-family-toggle")
  app$wait_for_js(sprintf("%s === null", node_js("fit_b")), timeout = 20000)
  # The folded node, clicked: its group toolbar clears the header too.
  app$click(selector = ".react-flow__node[data-id='fit_a']")
  app$wait_for_js("document.querySelector('.tb-group-toolbar') !== null")
  app$wait_for_js(inside, timeout = 5000)
  expect_false(app$get_js(overlaps))
})

test_that("a selection folds and unfolds its families at once, and Tidy packs the folded graph (#661, #662)", {
  skip_if_not_installed("tarchetypes")
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "library(tarchetypes)",
    "mapped <- tar_map(values = list(k = c('a', 'b', 'c', 'd')), tar_target(fit, paste(data, k)))",
    "other <- tar_map(values = list(j = 1:3), tar_target(x, j))",
    "list(tar_target(data, 1), mapped, other, tar_combine(all, mapped))"
  ), file.path(dir, "_targets.R"))
  app <- local_board_app(dir, "foldselection")
  app$wait_for_js(sprintf("%s !== null && %s !== null", node_js("fit_d"), node_js("x_3")), timeout = 30000)
  toolbar <- "Array.from(document.querySelectorAll('.tb-group-toolbar button')).map(b => b.innerText.trim()).join(',')"
  # The height the shown targets take, from the reported layout.
  span <- function(ids) {
    y <- vapply(ids, function(id) app$get_value(input = "board-graph-flow_layout")$positions[[id]]$y, numeric(1))
    max(y) - min(y)
  }
  # Tidy vertically, then horizontally, each waiting for its new layout.
  tidy <- function() {
    for (b in 1:2) {
      before <- app$get_value(input = "board-graph-flow_layout")
      app$click(selector = sprintf(".tb-layout-buttons:not(.tb-nudge-buttons) button:nth-child(%d)", b))
      app$wait_for_value(input = "board-graph-flow_layout", ignore = list(before))
    }
  }

  # One of each family selected: Fold, nothing to unfold yet.
  send_widget_message(app, "targetsboard:command",
                      list(id = "board-graph-flow", command = "select", nodes = c("fit_a", "x_1")))
  app$wait_for_js(sprintf("(%s) === 'Run 2,Invalidate 2,Fold'", toolbar))
  app$click(selector = ".tb-group-toolbar [data-action='fold_families']")
  app$wait_for_js(sprintf("%s === null && %s === null", node_js("fit_b"), node_js("x_2")), timeout = 20000)
  expect_equal(app$get_js("document.querySelectorAll('.tb-family-folded').length"), 2)

  # Tidy now lays out what is shown: the folded nodes no longer keep their
  # families' room.
  tidy()
  shown <- c("data", "fit_a", "x_1", "all")
  folded_span <- span(shown)

  # And back: the menu unfolds both, and a Tidy spreads them again.
  send_widget_message(app, "targetsboard:command",
                      list(id = "board-graph-flow", command = "select", nodes = c("fit_a", "x_1")))
  mouse_event(app, "x_1", "contextmenu")
  app$wait_for_js("document.querySelector('.tb-node-menu [data-action=unfold_families]') !== null")
  expect_no_match(app$get_text(".tb-node-menu"), "Fold their families", fixed = TRUE)
  app$click(selector = ".tb-node-menu [data-action='unfold_families']")
  app$wait_for_js(sprintf("%s !== null && %s !== null", node_js("fit_b"), node_js("x_2")), timeout = 20000)
  app$wait_for_js("document.querySelectorAll('.tb-family-folded').length === 0")
  tidy()
  expect_gt(span(shown), folded_span)
})
