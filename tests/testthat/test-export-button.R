# The Export button (#309): its estimate, its R code, and a build in the
# background that the browser then saves.

meta_fixture <- function() {
  data.frame(
    name = c("data", "model", "sq", "sq_a", "sq_b", "remote", "big"),
    type = c("stem", "stem", "pattern", "branch", "branch", "stem", "stem"),
    parent = c(NA, NA, NA, "sq", "sq", NA, NA),
    bytes = c(1000, 2000, 0, 300, 400, 50, 5e7),
    repository = c("local", "local", "local", "local", "local", "aws", "local"),
    stringsAsFactors = FALSE
  )
}

test_that("the estimate sums the values that go in, branches by their pattern, and counts the left out", {
  est <- export_estimate(meta_fixture(), c("data", "sq", "remote", "big"), max_bytes = 1e7)
  expect_equal(est, list(n = 4L, bytes = 1700, cloud = 1L, custom = 0L, over = 1L))
  expect_equal(export_estimate(NULL, "data", 1e7)$bytes, 0)
  expect_equal(export_estimate(meta_fixture(), character(), 1e7)$n, 0L)
  expect_equal(export_estimate(meta_fixture(), "model", 100)$over, 1L)
})

test_that("the size cap's left-out list: biggest first, branches and tar_map copies grouped, the cloud apart (#376)", {
  meta <- rbind(meta_fixture(), data.frame(
    name = c("fit_a", "fit_b", "fit_c", "mid"), type = "stem", parent = NA,
    bytes = c(3e7, 1.5e7, 1e3, 9e6), repository = "local", stringsAsFactors = FALSE
  ))
  meta$bytes[meta$name == "sq_a"] <- 2e7
  names <- c("data", "sq", "remote", "big", "fit_a", "fit_b", "fit_c", "mid")
  family <- c(fit_a = "fit", fit_b = "fit", fit_c = "fit", data = NA)
  left <- export_left_out(meta, names, max_bytes = 1e7, family = family)
  # big 50 MB; fit: two copies over (30 + 15 MB), the biggest 30 MB; sq: 2 branches, 20.0004 MB.
  expect_equal(left$rows$name, c("big", "fit", "sq"))
  expect_equal(left$rows$bytes, c(5e7, 4.5e7, 2e7 + 400))
  expect_equal(left$rows$need, c(5e7, 3e7, 2e7 + 400))
  expect_equal(left$rows$n, c(0, 2, 2))
  expect_equal(left$rows$copies, c(FALSE, TRUE, FALSE))
  expect_equal(left$targets, 4L) # big, fit_a, fit_b and sq: the label counts these
  expect_equal(left$next_kept, list(name = "mid", bytes = 9e6))
  expect_equal(left$cloud, 1L)
  expect_equal(export_limit_mb(c(142.3e6, 142e6, 50)), c(143, 142, 1))

  # Past max_rows: the biggest, and the rest counted.
  short <- export_left_out(meta, names, 1e7, family, max_rows = 2)
  expect_equal(short$rows$name, c("big", "fit"))
  expect_equal(short$more, 1L)
  expect_equal(short$more_below, 3e7)
  # Nothing over the cap: no rows.
  expect_equal(nrow(export_left_out(meta, names, 1e9)$rows), 0L)
  expect_equal(nrow(export_left_out(NULL, names, 1e7)$rows), 0L)
})

# The fixture with values the page leaves out for running custom code (#677):
# a large one in a CAS, and a pattern with one branch in a tar_format().
custom_fixture <- function() {
  meta <- meta_fixture()
  meta$format <- "rds"
  meta$format[meta$name == "sq_b"] <- "format_custom&read=x"
  rbind(meta, data.frame(name = "cas", type = "stem", parent = NA, bytes = 9e7,
                         repository = "repository_cas&upload=x", format = "rds"))
}

test_that("values left out for running custom code are counted apart, neither going in nor over the cap (#677)", {
  names <- c("data", "sq", "remote", "big", "cas")
  est <- export_estimate(custom_fixture(), names, max_bytes = 1e7)
  expect_equal(est, list(n = 5L, bytes = 1000, cloud = 1L, custom = 2L, over = 1L))
  # Raising the cap brings none back: not in the list of what it leaves out.
  left <- export_left_out(custom_fixture(), names, max_bytes = 1e7)
  expect_equal(left$rows$name, "big")
  expect_equal(left$targets, 1L)
  expect_equal(left$next_kept$name, "data")
  expect_equal(left$custom, 2L)
  html <- as.character(export_left_out_list(left, 1e7, "raise"))
  expect_match(html, "2 read by custom code, never included", fixed = TRUE)
  expect_match(html, "1 in the cloud, never included", fixed = TRUE)
  # In the cloud and with a tar_format(): once, as the page says.
  both <- transform(meta_fixture(), format = "format_custom&read=x")
  est <- export_estimate(both, "remote", 1e7)
  expect_equal(c(est$cloud, est$custom), c(0L, 1L))
})

test_that("the dialog's summary says how many values custom code leaves out (#677)", {
  board <- shiny::reactiveVal(list(x = list(nodes = data.frame(id = c("data", "cas"), type = "stem"))))
  shiny::testServer(export_server, args = list(
    board = board, selected = shiny::reactive(NULL), running = shiny::reactive(FALSE),
    tar_meta = shiny::reactive(custom_fixture()), script = shiny::reactive("_targets.R")
  ), {
    session$setInputs(open = 1, which = "board", max_mb = 10)
    expect_match(output$summary$html, "not included: 1 read by custom code.", fixed = TRUE)
    expect_equal(output$left_n, "0")
  })
})

test_that("the estimate leaves out what the page does, from targets' own records (#677)", {
  skip_on_cran()
  skip_if_not("tar_repository_cas_local" %in% getNamespaceExports("targets"), "targets has no tar_repository_cas_local()")
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "fmt <- tar_format(read = function(path) readRDS(path), write = function(object, path) saveRDS(object, path))",
    "list(tar_target(i, 1:2), tar_target(plain, 41), tar_target(cas, 42, repository = tar_repository_cas_local('cas')),",
    "  tar_target(custom, i, pattern = map(i), format = fmt))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  names <- c("i", "plain", "cas", "custom")
  meta <- read_meta(targets_only = TRUE)
  est <- export_estimate(meta, names, 1e7)
  expect_equal(est$custom, 2L)
  expect_equal(est$bytes, sum(meta$bytes[meta$name %in% c("i", "plain")]))
  suppressMessages(tar_board_export("board.html", callr_function = NULL))
  html <- paste(readLines("board.html", warn = FALSE), collapse = "\n")
  expect_match(html, "Its store runs custom code to read it: not included.", fixed = TRUE)
})

test_that("clicking a left-out row sets the cap just above it, and it leaves the list (#376)", {
  board <- shiny::reactiveVal(list(x = list(nodes = data.frame(id = c("data", "model", "big"), type = "stem"))))
  updated <- NULL
  local_mocked_bindings(updateNumericInput = function(session, inputId, value, ...) updated <<- list(id = inputId, value = value),
                        .package = "shiny")
  shiny::testServer(export_server, args = list(
    board = board, selected = shiny::reactive(NULL), running = shiny::reactive(FALSE),
    tar_meta = shiny::reactive(meta_fixture()), script = shiny::reactive("_targets.R")
  ), {
    session$setInputs(open = 1, which = "board", max_mb = 10)
    expect_equal(output$left_label, "1 value left out for size")
    html <- paste(output$left_out$html)
    expect_match(html, "big", fixed = TRUE)
    expect_match(html, "data-mb=\"50\"", fixed = TRUE)
    expect_match(html, "limit 10 MB", fixed = TRUE)
    session$setInputs(raise = 50)
    expect_equal(updated, list(id = "max_mb", value = 50))
    session$setInputs(max_mb = updated$value)
    expect_equal(output$left_n, "0")
    expect_no_match(paste(output$left_out$html), "data-mb", fixed = TRUE)
  })
})

test_that("the R code names the targets only when they aren't all, and the cap only when not the default", {
  expect_equal(export_code("x.html", c("a", "b"), 10e6, all = TRUE), 'targetsboard::tar_board_export("x.html")')
  expect_equal(
    export_code("x.html", c("a", "my target"), 2e6),
    'targetsboard::tar_board_export("x.html", names = c(a, `my target`), max_bytes = 2e+06)'
  )
})

test_that("Export builds in the background, offers the page to save, and Cancel stops it", {
  board <- shiny::reactiveVal(list(x = list(nodes = data.frame(id = c("data", "model"), type = "stem"))))
  started <- NULL
  alive <- TRUE
  fake <- list(
    is_alive = function() alive,
    get_result = function() NULL,
    kill = function() alive <<- FALSE
  )
  start <- function(args) {
    started <<- args
    writeLines("<html></html>", args$file)
    fake
  }
  shiny::testServer(export_server, args = list(
    board = board, selected = shiny::reactive("model"), running = shiny::reactive(FALSE),
    tar_meta = shiny::reactive(meta_fixture()), script = shiny::reactive("_targets.R"), start = start
  ), {
    session$setInputs(open = 1, which = "selected", max_mb = 5)
    expect_match(paste(output$summary$html), "1 target, about 2 kB of values")
    expect_match(paste(output$summary$html), "names = c(model), max_bytes = 5e+06", fixed = TRUE)
    session$setInputs(build = 1)
    expect_equal(started$names, "model")
    expect_equal(started$max_bytes, 5e6)
    expect_match(paste(output$footer$html), "Building the page")
    alive <<- FALSE
    session$elapse(600)
    expect_match(paste(output$footer$html), "-board-")
    expect_equal(readLines(output$save), "<html></html>")

    # Cancel: the process killed, back to the options.
    alive <<- TRUE
    built(NULL)
    session$setInputs(build = 2)
    session$setInputs(cancel = 1)
    expect_false(alive)
    expect_match(paste(output$footer$html), ">Export<")
  })
})
