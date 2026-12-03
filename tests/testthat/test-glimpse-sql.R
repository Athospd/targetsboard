# A tar_sql() query glimpsed in its database (#299, item 2, part 2).

local_sql_pipeline <- function(query = "SELECT * FROM cars WHERE mpg > {min_mpg}", .env = parent.frame()) {
  local_pipeline(.env = .env)
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = "cars.duckdb")
  DBI::dbWriteTable(con, "cars", datasets::mtcars)
  DBI::dbDisconnect(con, shutdown = TRUE)
  writeLines(c("-- !preview conn=DBI::dbConnect(duckdb::duckdb(), dbdir = 'cars.duckdb', password = 'hunter2')",
               "-- the fast cars", query, ";"), "fast.sql")
  writeLines(c("tar_board_connect <- function(target, backend) {",
               "  DBI::dbConnect(duckdb::duckdb(), dbdir = 'cars.duckdb', read_only = TRUE)", "}"), "_targetsboard.R")
}
sql_command <- "sqltargets::tar_sql_exec(args = list(path = \"fast.sql\", params = list(min_mpg = 25)), deps = list())"

test_that("a tar_sql() query's glimpse is known offline: its backend from the header, and its SQL", {
  local_sql_pipeline()
  g <- sql_glimpse(tar_sql_query(sql_command))
  expect_equal(g$class, "duckdb_connection")
  expect_equal(g$source, "DuckDB")
  expect_match(g$rows_sql, "SELECT * FROM cars WHERE mpg > {min_mpg}", fixed = TRUE)
  expect_match(g$rows_sql, "LIMIT 100", fixed = TRUE)
  expect_match(g$rows_sql, "-- {params} filled from list(min_mpg = 25)", fixed = TRUE)
  expect_no_match(g$rows_sql, "hunter2", fixed = TRUE)
  expect_null(g$refused)
  expect_equal(g$sql$params, "list(min_mpg = 25)")
  expect_null(sql_glimpse(NULL))
})

test_that("only a SELECT or WITH query is glimpsed", {
  expect_true(select_only("-- note\nSELECT 1;"))
  expect_true(select_only("with a as (select 1) select * from a"))
  expect_false(select_only("WITH a AS (SELECT 1) INSERT INTO t SELECT * FROM a"))
  expect_false(select_only("DELETE FROM t"))
  expect_false(select_only("SELECT 1; DROP TABLE t"))
  local_sql_pipeline("DELETE FROM cars WHERE mpg > {min_mpg}")
  g <- sql_glimpse(tar_sql_query(sql_command))
  expect_match(g$refused, "only a SELECT or WITH query", fixed = TRUE)
  request <- glimpse_request(list(name = "fast"), g, "_targets", connect = identity)
  expect_s3_class(request$ready, "shiny.tag")
})

test_that("the params fill the template, quoted by the connection", {
  con <- DBI::ANSI()
  expect_equal(fill_sql_params("x > {a} AND y IN ({b*})", list(a = 2, b = c("p", "q")), con), "x > 2 AND y IN ('p', 'q')")
  expect_error(fill_sql_params("x > {a + 1}", list(a = 2), con), "can't fill {a + 1}", fixed = TRUE)
  expect_equal(sql_params("list(a = 1, d = structure(19000, class = \"Date\"))")$a, 1)
  expect_error(sql_params("list(a = system('echo'))"), "system")
})

test_that("the glimpse runs the query on the project's connection, capped, and counts", {
  skip_on_cran()
  skip_if_not_installed("duckdb")
  skip_if_not_installed("dbplyr")
  local_sql_pipeline()
  sql <- list(path = "fast.sql", params = "list(min_mpg = 25)")
  rows <- glimpse_run("_targetsboard.R", "fast", "_targets", "duckdb_connection", "rows", n = 3, sql = sql)
  expect_equal(nrow(rows), 3)
  expect_true(all(rows$mpg > 25))
  expect_equal(glimpse_run("_targetsboard.R", "fast", "_targets", "duckdb_connection", "count", sql = sql), 6)
})

test_that("the Value pane offers the glimpse under a tar_sql() target's value", {
  skip_on_cran()
  local_sql_pipeline()
  writeLines(c("library(targets)", "list(tar_target(fast, data.frame(x = 1)))"), "_targets.R")
  targets::tar_make(reporter = "silent")
  load_preview_methods()
  withr::defer(load_preview_methods("no_such_file.R"))
  args <- preview_args()
  args$commands <- shiny::reactive(c(fast = sql_command))
  shiny::testServer(preview_server, args = args, {
    args$focused("fast")
    args$open_request(1)
    session$flushReact()
    expect_match(output$content$html, "tb-glimpse", fixed = TRUE)
    expect_match(output$`glimpse-body`$html, "Glimpse in the database", fixed = TRUE)
  })
})
