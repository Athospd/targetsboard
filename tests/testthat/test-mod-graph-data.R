# graph_data_server(): the session's polls, tested alone with a fake backend.

local_fake_backend <- function(path, busy = FALSE) {
  list(rds_path = shiny::reactiveVal(path), busy = function() busy)
}

test_that("graph_data_server() re-reads the poller's graph when its file changes", {
  withr::local_dir(withr::local_tempdir()) # no store here
  path <- withr::local_tempfile(fileext = ".rds")
  saveRDS(list(x = "first"), path)
  shiny::testServer(graph_data_server, args = list(backend = local_fake_backend(path)), {
    data <- session$returned
    expect_equal(data$poller_board()$x, "first")
    expect_null(data$script_error())
    expect_false(data$running())
    expect_equal(NROW(data$tar_meta()), 0) # no store: no metadata
    expect_equal(data$warned_targets(), character())

    saveRDS(list(x = "second"), path)
    touch_later(path)
    session$elapse(600)
    expect_equal(data$poller_board()$x, "second")

    writeLines("object 'y' not found", poller_error_path(path))
    session$elapse(600)
    expect_equal(data$script_error(), "object 'y' not found")
  })
})

test_that("graph_data_server() reports a run going", {
  withr::local_dir(withr::local_tempdir())
  path <- withr::local_tempfile(fileext = ".rds")
  shiny::testServer(graph_data_server, args = list(backend = local_fake_backend(path, busy = TRUE)), {
    expect_null(session$returned$poller_board()) # no graph written yet
    expect_true(session$returned$running())
  })
})

test_that("graph_data_server() remembers what changed for targets a partial run leaves outdated (#457)", {
  withr::local_dir(withr::local_tempdir())
  path <- withr::local_tempfile(fileext = ".rds")
  reasons <- function(f_status) list(
    sitrep = data.frame(name = "c", meta = FALSE, depend = TRUE),
    vertices = data.frame(name = c("f", "c"), type = c("function", "stem"), status = c(f_status, "outdated")),
    edges = data.frame(from = "f", to = "c"), parents = NULL
  )
  saveRDS(reasons("outdated"), poller_reasons_path(path))
  script <- shiny::reactiveVal("_targets.R")
  backend <- c(local_fake_backend(path), list(loaded_script = script))
  shiny::testServer(graph_data_server, args = list(backend = backend), {
    outdated <- session$returned$outdated
    expect_equal(outdated()$c, c(depend = "`f` changed."))
    expect_null(attr(outdated(), "changed")) # the memory stays inside
    # A run built f's other targets: f is up to date, c still outdated.
    saveRDS(reasons("up to date"), poller_reasons_path(path))
    touch_later(poller_reasons_path(path))
    session$elapse(600)
    expect_equal(outdated()$c, c(depend = "`f` changed."))
    # Another script: nothing remembered from the last one.
    script("other.R")
    session$flushReact()
    expect_equal(outdated()$c, c(depend = "Something it depends on changed."))
  })
})

test_that("graph_data_server() takes the backend as it is, not as a reactive", {
  expect_error(graph_data_server("graph_data", shiny::reactive(list())), "is.reactive")
})
