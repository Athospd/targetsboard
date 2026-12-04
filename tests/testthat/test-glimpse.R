# A lazy table glimpsed in its database (#299, item 2).

# A pipeline whose target is a lazy table on a duckdb file, and a
# _targetsboard.R that connects to it read-only.
local_lazy_pipeline <- function(connect = TRUE, .env = parent.frame()) {
  local_pipeline(.env = .env)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = "cars.duckdb")
  DBI::dbWriteTable(con, "cars", datasets::mtcars)
  DBI::dbDisconnect(con, shutdown = TRUE)
  writeLines(c(
    "library(targets)",
    "list(tar_target(small_cars, {",
    "  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = 'cars.duckdb', read_only = TRUE)",
    "  dplyr::filter(dplyr::tbl(con, 'cars'), cyl == 4)",
    "}))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  if (connect) {
    writeLines(c(
      "tar_board_connect <- function(target, backend) {",
      "  if (target == 'nope') return(NULL)",
      "  DBI::dbConnect(duckdb::duckdb(), dbdir = 'cars.duckdb', read_only = TRUE)",
      "}"
    ), "_targetsboard.R")
  }
}

test_that("a lazy table's glimpse is known offline: its backend and each action's SQL", {
  skip_on_cran()
  skip_if_not_installed("duckdb")
  skip_if_not_installed("dbplyr")
  local_lazy_pipeline()
  g <- lazy_glimpse(targets::tar_read(small_cars))
  expect_equal(g$class, "duckdb_connection")
  expect_equal(g$source, "DuckDB")
  expect_match(g$rows_sql, "LIMIT 100", fixed = TRUE)
  expect_match(g$rows_sql, "cyl = 4.0", fixed = TRUE)
  expect_match(g$count_sql, "COUNT(*)", fixed = TRUE)
})

test_that("the connect snippet fits the backend, and the request says when there's no connection", {
  expect_match(connect_snippet("duckdb_connection"), "duckdb::duckdb(), \"path/to.duckdb\", read_only = TRUE", fixed = TRUE)
  expect_match(connect_snippet("SQLiteConnection"), "SQLITE_RO", fixed = TRUE)
  expect_match(connect_snippet("Microsoft SQL Server"), "DBI::dbConnect(...)", fixed = TRUE)
  expect_match(connect_snippet("duckdb_connection"), "tar_board_connect <- function(target, backend)", fixed = TRUE)

  g <- list(class = "duckdb_connection", source = "DuckDB", rows_sql = "SELECT 1 LIMIT 100", count_sql = "SELECT COUNT(*)")
  target <- list(name = "small_cars", time = "t", bytes = 1)
  no_connect <- glimpse_request(target, g, "_targets", connect = NULL)
  expect_s3_class(no_connect$ready, "shiny.tag")
  expect_match(as.character(no_connect$ready), "add tar_board_connect() to _targetsboard.R", fixed = TRUE)
  expect_false(no_connect$billed)
  expect_true(glimpse_request(target, g, "_targets", connect = function(...) NULL)$ready)
  expect_true(glimpse_request(target, utils::modifyList(g, list(source = "BigQuery")), "_targets", connect = identity)$billed)
})

test_that("the glimpse runs the stored query on the project's connection, capped, and counts", {
  skip_on_cran()
  skip_if_not_installed("duckdb")
  skip_if_not_installed("dbplyr")
  local_lazy_pipeline()
  rows <- glimpse_run("_targetsboard.R", "small_cars", "_targets", "duckdb_connection", "rows", n = 5)
  expect_equal(nrow(rows), 5)
  expect_true(all(rows$cyl == 4))
  expect_equal(glimpse_run("_targetsboard.R", "small_cars", "_targets", "duckdb_connection", "count"), 11)

  writeLines("tar_board_connect <- function(target, backend) NULL", "_targetsboard.R")
  expect_error(glimpse_run("_targetsboard.R", "small_cars", "_targets", "duckdb_connection", "rows"), "returned NULL")
  writeLines("x <- 1", "_targetsboard.R")
  expect_error(glimpse_run("_targetsboard.R", "small_cars", "_targets", "duckdb_connection", "rows"), "no tar_board_connect")
})

# A request whose read is a fake process: `results` are what it returns,
# in turn; `alive` says whether it's still going.
fake_request <- function(source = "DuckDB", billed = FALSE, ready = TRUE) {
  state <- new.env()
  state$started <- 0
  state$alive <- FALSE
  state$killed <- 0
  state$result <- data.frame(x = 1:3)
  process <- list(
    is_alive = function() state$alive,
    get_result = function() if (inherits(state$result, "error")) stop(state$result) else state$result,
    kill = function() state$killed <- state$killed + 1
  )
  request <- list(
    key = "t", source = source, billed = billed, ready = ready,
    actions = list(rows = list(label = "Glimpse", what = "its first 100 rows", code = "SELECT * LIMIT 100"),
                   count = list(label = "Count rows", what = "a count of its rows", code = "SELECT COUNT(*)")),
    start = function(action) {
      state$started <- state$started + 1
      process
    },
    show = function(action, result) shiny::tags$p(paste("shown", action, nrow(result)))
  )
  list(state = state, request = request)
}

test_that("a read asks first, runs in the background, and is kept for the session under a live banner", {
  fake <- fake_request()
  clock <- as.POSIXct("2026-12-03 14:03:00")
  shiny::testServer(remote_read_server, args = list(request = shiny::reactive(fake$request), actions = c("rows", "count"),
                                                     now = function() clock), {
    expect_match(output$body$html, "Glimpse", fixed = TRUE)
    session$setInputs(ask_rows = 1)
    expect_equal(fake$state$started, 0) # asked, not run
    session$setInputs(run_rows = 1)
    expect_equal(fake$state$started, 1)
    session$flushReact()
    expect_match(output$body$html, "Live from DuckDB, 14:03, its first 100 rows: not the stored value.", fixed = TRUE)
    expect_match(output$body$html, "shown rows 3", fixed = TRUE)

    # A free source asks once a session: the next read runs at once.
    session$setInputs(ask_count = 1)
    expect_equal(fake$state$started, 2)
  })
})

test_that("a billed warehouse asks every time and warns of the cost", {
  fake <- fake_request(source = "BigQuery", billed = TRUE)
  shiny::testServer(remote_read_server, args = list(request = shiny::reactive(fake$request), actions = c("rows", "count")), {
    session$setInputs(ask_rows = 1, run_rows = 1)
    session$flushReact()
    session$setInputs(ask_rows = 2)
    expect_equal(fake$state$started, 1) # asked again, not run
  })
})

test_that("a read that fails, takes too long or is cancelled says so, and can run again", {
  fake <- fake_request()
  clock <- as.POSIXct("2026-12-03 14:03:00")
  shiny::testServer(remote_read_server, args = list(request = shiny::reactive(fake$request), actions = c("rows", "count"),
                                                     now = function() clock), {
    fake$state$result <- simpleError("Catalog Error: Table cars does not exist")
    session$setInputs(ask_rows = 1, run_rows = 1)
    session$flushReact()
    expect_match(output$body$html, "Reading from DuckDB failed: Catalog Error", fixed = TRUE)

    # Too long: stopped at the timeout.
    withr::local_options(targetsboard.glimpse_timeout = 30)
    fake$state$alive <- TRUE
    session$setInputs(ask_rows = 2)
    expect_match(output$body$html, "Cancel", fixed = TRUE)
    clock <<- clock + 31
    session$elapse(600)
    expect_equal(fake$state$killed, 1)
    expect_match(output$body$html, "took over 30 s, so it was stopped.", fixed = TRUE)

    # Cancelled.
    session$setInputs(ask_rows = 3)
    session$setInputs(cancel = 1)
    expect_equal(fake$state$killed, 2)
    expect_no_match(output$body$html, "Reading from DuckDB...", fixed = TRUE)
  })
})

test_that("without a connection, the buttons are disabled and the snippet shows", {
  fake <- fake_request(ready = shiny::tags$p("add tar_board_connect()"))
  shiny::testServer(remote_read_server, args = list(request = shiny::reactive(fake$request), actions = c("rows", "count")), {
    expect_match(output$body$html, "disabled", fixed = TRUE)
    expect_match(output$body$html, "add tar_board_connect()", fixed = TRUE)
    session$setInputs(ask_rows = 1)
    expect_equal(fake$state$started, 0)
  })
})

test_that("the Value pane glimpses a lazy table through _targetsboard.R's connection", {
  skip_on_cran()
  skip_if_not_installed("duckdb")
  skip_if_not_installed("dbplyr")
  local_lazy_pipeline()
  load_preview_methods()
  withr::defer(load_preview_methods("no_such_file.R"))
  args <- preview_args()
  shiny::testServer(preview_server, args = args, {
    args$focused("small_cars")
    args$open_request(1)
    session$flushReact()
    expect_match(output$content$html, "tb-glimpse", fixed = TRUE)
    session$setInputs(`glimpse-ask_rows` = 1, `glimpse-run_rows` = 1)
    for (i in 1:120) {
      Sys.sleep(0.25)
      session$elapse(500)
      html <- output$`glimpse-body`$html
      if (grepl("Live from DuckDB", html, fixed = TRUE) || grepl("failed", html, fixed = TRUE)) break
    }
    expect_match(html, "Live from DuckDB", fixed = TRUE)
    expect_match(html, "its first 100 rows", fixed = TRUE)
  })
})

# BigQuery's dry run (#299, item 2, part 3).

test_that("the dry run gets the exact capped query a glimpse runs, on the project's connection", {
  skip_on_cran()
  skip_if_not_installed("duckdb")
  skip_if_not_installed("dbplyr")
  local_lazy_pipeline()
  seen <- NULL
  fake <- function(sql, con) {
    seen <<- c(seen, sql)
    expect_true(DBI::dbIsValid(con))
    1.5e9
  }
  expect_equal(glimpse_dry_run("_targetsboard.R", "small_cars", "_targets", "duckdb_connection", "rows", dry_run = fake), 1.5e9)
  expect_equal(glimpse_dry_run("_targetsboard.R", "small_cars", "_targets", "duckdb_connection", "count", dry_run = fake), 1.5e9)
  expect_match(seen[[1]], "LIMIT 100", fixed = TRUE)
  expect_match(seen[[1]], "cyl = 4.0", fixed = TRUE)
  expect_match(seen[[2]], "COUNT(*)", fixed = TRUE)
})

test_that("only BigQuery's request estimates", {
  g <- list(class = "BigQueryConnection", source = "BigQuery", rows_sql = "SELECT 1", count_sql = "SELECT 1")
  target <- list(name = "t", time = "x", bytes = 1)
  expect_true(is.function(glimpse_request(target, g, "_targets", connect = identity)$estimate))
  expect_null(glimpse_request(target, utils::modifyList(g, list(source = "Snowflake")), "_targets", connect = identity)$estimate)
  expect_null(glimpse_request(target, utils::modifyList(g, list(source = "DuckDB")), "_targets", connect = identity)$estimate)
})

test_that("the dialog shows the dry run's estimate, or why there is none", {
  fake <- fake_request(source = "BigQuery", billed = TRUE)
  est <- new.env()
  est$alive <- TRUE
  est$result <- 1.5e9
  est$killed <- 0
  fake$request$estimate <- function(action) list(
    is_alive = function() est$alive,
    get_result = function() if (inherits(est$result, "error")) stop(est$result) else est$result,
    kill = function() est$killed <- est$killed + 1
  )
  clock <- as.POSIXct("2026-12-03 14:03:00")
  shiny::testServer(remote_read_server, args = list(request = shiny::reactive(fake$request), actions = c("rows", "count"),
                                                     now = function() clock), {
    session$setInputs(ask_rows = 1)
    expect_match(output$estimate$html, "Estimating with a dry run", fixed = TRUE)
    est$alive <- FALSE
    session$elapse(600)
    expect_match(output$estimate$html, "BigQuery estimates it processes 1.5 GB", fixed = TRUE)
    expect_equal(fake$state$started, 0) # an estimate isn't the read

    # A failed dry run says why; Read still runs, and stops nothing finished.
    est$alive <- TRUE
    est$result <- simpleError("Access Denied: Project p")
    session$setInputs(ask_rows = 2)
    est$alive <- FALSE
    session$elapse(600)
    expect_match(output$estimate$html, "The dry run failed: Access Denied", fixed = TRUE)
    session$setInputs(run_rows = 1)
    expect_equal(fake$state$started, 1)
    expect_equal(est$killed, 0)
  })
})
