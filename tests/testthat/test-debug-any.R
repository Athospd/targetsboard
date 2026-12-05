# Reproduce and debug any target from its Value pane, not only failing ones (#150).

test_that("debug_ui() gives Reproduce and Debug run, closed at first", {
  html <- as.character(debug_ui("b", command = "f(a)", inputs = "a", seed = 123L))
  expect_match(html, "<details class=\"tb-fold tb-command tb-fold-muted tb-debug\">", fixed = TRUE)
  expect_match(html, "<summary>Debug</summary>", fixed = TRUE)
  expect_match(html, "targets::tar_load(c(a)) # its inputs", fixed = TRUE)
  expect_match(html, "set.seed(123) # its seed", fixed = TRUE)
  expect_match(html, "names = &quot;b&quot;", fixed = TRUE) # the debug run
  # Its workspace, when it has one.
  expect_match(as.character(debug_ui("b", command = "f(a)", workspace = TRUE)), "targets::tar_workspace(b)", fixed = TRUE)
})

test_that("debug_ui() starts open when asked, and tells the server when it's toggled (#387)", {
  expect_no_match(as.character(debug_ui("b")), "open", fixed = TRUE)
  html <- as.character(debug_ui("b", open = TRUE, toggle_input = "x-debug_toggle"))
  expect_match(html, "<details class=\"tb-fold tb-command tb-fold-muted tb-debug\" open", fixed = TRUE)
  expect_match(html, 'data-tb-toggle="x-debug_toggle" data-tb-value="&quot;b&quot;"', fixed = TRUE)
  expect_no_match(html, "ontoggle|setInputValue")
})

test_that("debug_ui() gives a branch without a workspace its debug run alone, on its pattern", {
  html <- as.character(debug_ui("y_1a2b", run = "y", command = "f(x)", inputs = "x", branch = TRUE))
  expect_no_match(html, "Reproduce")
  expect_match(html, "names = &quot;y&quot;", fixed = TRUE)
  expect_match(html, "debug_run_script(&quot;y_1a2b&quot;)", fixed = TRUE)
  expect_match(as.character(debug_ui("y_1a2b", run = "y", branch = TRUE, workspace = TRUE)), "Reproduce")
  expect_match(as.character(debug_ui("b", running = TRUE)), "not while a run is going")
})

test_that("the Value pane of any target can reproduce and debug it; one with a problem gets it open (#387)", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "tar_option_set(error = 'continue')", # b is built whatever runs first
    "list(tar_target(a, 1), tar_target(b, a + 1), tar_target(bad, stop('boom')),",
    "  tar_target(warned, {warning('careful'); a}))"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, try(targets::tar_make(reporter = "silent"), silent = TRUE))
  app <- local_board_app(dir, "debug-any")
  open_value <- function(id) {
    app$wait_for_js(sprintf("document.querySelector(\".react-flow__node[data-id='%s']\") !== null", id), timeout = 30000)
    app$click(selector = sprintf(".react-flow__node[data-id='%s']", id))
    app$wait_for_js(".tb-node-toolbar [data-action='value']" |> sprintf(fmt = "document.querySelector(\"%s\") !== null"))
    app$click(selector = ".tb-node-toolbar [data-action='value']")
  }
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='b']\") !== null", timeout = 30000)
  wait_script_read(app) # the command comes with the poller's manifest (#554)
  open_value("b")
  # The command comes with the poller's manifest.
  app$wait_for_js("(document.querySelector('.tb-debug .tb-code-reproduce .tb-copy') || {dataset: {}}).dataset.copy?.endsWith('a + 1')",
                  timeout = 20000)
  expect_false(app$get_js("document.querySelector('.tb-debug').open"))
  code <- app$get_js("document.querySelector('.tb-debug .tb-code-reproduce .tb-copy').dataset.copy")
  expect_match(code, "targets::tar_load(c(a)) # its inputs", fixed = TRUE)
  expect_true(endsWith(code, "a + 1"))
  # Debug run is its own output: it can come after Reproduce (Windows CI).
  app$wait_for_js("document.querySelector('.tb-debug .tb-code-debug_run .tb-copy') !== null", timeout = 20000)
  expect_match(app$get_js("document.querySelector('.tb-debug .tb-code-debug_run .tb-copy').dataset.copy"),
               "names = \"b\"", fixed = TRUE)

  # A warned target: its warnings, and Debug open, the code there alone.
  open_value("warned")
  app$wait_for_js("document.querySelector('.tb-problem-warnings') !== null", timeout = 20000)
  app$wait_for_js("document.querySelector('.tb-debug')?.dataset.tbValue === '\"warned\"'", timeout = 20000)
  expect_true(app$get_js("document.querySelector('.tb-debug').open"))
  expect_null(app$get_js("document.querySelector('.tb-problem .tb-code')"))

  # An errored one: the same, its Reproduce loading its workspace; no Profile.
  open_value("bad")
  app$wait_for_js("document.querySelector('.tb-problem-error') !== null", timeout = 20000)
  app$wait_for_js("document.querySelector('.tb-debug')?.dataset.tbValue === '\"bad\"'", timeout = 20000)
  expect_true(app$get_js("document.querySelector('.tb-debug').open"))
  expect_null(app$get_js("document.querySelector('.tb-problem .tb-code')"))
  expect_match(app$get_js("document.querySelector('.tb-debug .tb-code-reproduce .tb-copy').dataset.copy"),
               "targets::tar_workspace(bad)", fixed = TRUE)
  expect_null(app$get_js("document.querySelector('.tb-debug .tb-profile')"))

  # Collapsed, it stays so when the section is built again: here, by
  # focusing another target and coming back.
  app$run_js("document.querySelector('.tb-debug').open = false;")
  Sys.sleep(1) # the toggle reaches the server
  open_value("b")
  app$wait_for_js("document.querySelector('.tb-debug')?.dataset.tbValue === '\"b\"'", timeout = 20000)
  open_value("bad")
  app$wait_for_js("document.querySelector('.tb-debug')?.dataset.tbValue === '\"bad\"'", timeout = 20000)
  expect_false(app$get_js("document.querySelector('.tb-debug').open"))
})

test_that("Debug is offered for targets, not for the functions and objects shown with them (#243)", {
  nodes <- data.frame(id = c("t", "f", "cfg"), type = c("stem", "function", "object"))
  expect_true(debuggable(nodes, "t"))
  expect_false(debuggable(nodes, "f"))
  expect_false(debuggable(nodes, "cfg"))
  expect_true(debuggable(data.frame(id = "t"), "t")) # targets_only: no type column
})

test_that("a target with no record says why it has no Reproduce yet, or gets one (#277)", {
  expect_null(unbuilt_note(FALSE, character()))
  expect_match(unbuilt_note(FALSE, "a"), "a isn't built yet: Debug run builds them first", fixed = TRUE)
  expect_match(unbuilt_note(FALSE, c("a", "b")), "a, b aren't built yet", fixed = TRUE)
  expect_match(unbuilt_note(TRUE, character()), "branches don't exist until it runs", fixed = TRUE)
  html <- as.character(debug_ui("b", command = "f(a)", inputs = "a", note = unbuilt_note(FALSE, "a")))
  expect_no_match(html, "tb-code-reproduce", fixed = TRUE)
  expect_match(html, "isn't built yet", fixed = TRUE)
  expect_match(html, "names = &quot;b&quot;", fixed = TRUE) # its debug run still
  # Its seed from its name, once the globals set the pipeline's own.
  code <- reproduce_code("b", "f(a)", FALSE, "a", seed = 'targets::tar_seed_create("b")')
  expect_match(code, 'set.seed(targets::tar_seed_create("b")) # its seed', fixed = TRUE)
})

test_that("the Value pane debugs a target with no record: never built, or invalidated (#277)", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(a, 1:2), tar_target(b, a + 1), tar_target(p, a * 2, pattern = map(a)), tar_target(c, b + 1))"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(names = a, reporter = "silent"))
  app <- local_board_app(dir, "debug-unbuilt")
  open_value <- function(id) {
    app$wait_for_js(sprintf("document.querySelector(\".react-flow__node[data-id='%s']\") !== null", id), timeout = 30000)
    app$click(selector = sprintf(".react-flow__node[data-id='%s']", id))
    app$wait_for_js(".tb-node-toolbar [data-action='value']" |> sprintf(fmt = "document.querySelector(\"%s\") !== null"))
    app$click(selector = ".tb-node-toolbar [data-action='value']")
    app$wait_for_js(sprintf("document.querySelector('.tb-debug')?.dataset.tbValue === '\"%s\"'", id), timeout = 20000)
  }
  copy <- function(block) app$get_js(sprintf("document.querySelector('.tb-debug .tb-code-%s .tb-copy')?.dataset.copy ?? null", block))
  # Never built, its input built: Reproduce, its seed from its name.
  open_value("b")
  app$wait_for_js("(document.querySelector('.tb-debug .tb-code-reproduce .tb-copy') || {dataset: {}}).dataset.copy?.endsWith('a + 1')",
                  timeout = 20000)
  expect_match(copy("reproduce"), 'set.seed(targets::tar_seed_create("b")) # its seed', fixed = TRUE)
  expect_match(copy("debug_run"), 'names = "b"', fixed = TRUE)
  # Its input not built yet: why, and the debug run.
  open_value("c")
  expect_match(app$get_js("document.querySelector('.tb-debug').textContent"), "b isn't built yet", fixed = TRUE)
  expect_null(copy("reproduce"))
  expect_match(copy("debug_run"), 'names = "c"', fixed = TRUE)
  # A pattern with no branches yet: the debug run on the pattern.
  open_value("p")
  expect_match(app$get_js("document.querySelector('.tb-debug').textContent"), "branches don't exist until it runs", fixed = TRUE)
  expect_match(copy("debug_run"), 'names = "p"', fixed = TRUE)
  # Invalidated: its record gone, it's as never built.
  withr::with_dir(dir, targets::tar_invalidate(a))
  open_value("a")
  app$wait_for_js("document.querySelector('.tb-debug .tb-code-reproduce .tb-copy')?.dataset.copy.includes('tar_seed_create(\"a\")')",
                  timeout = 20000)
})
