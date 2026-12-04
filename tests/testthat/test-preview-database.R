# A local database file's tables in the Value pane (#299, item 8).

# A duckdb file with two tables: cars (32 rows) and an empty one, in a
# schema of its own.
local_duckdb_file <- function(path = "cars.duckdb") {
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = path)
  DBI::dbWriteTable(con, "cars", datasets::mtcars[, c("mpg", "cyl", "wt")])
  DBI::dbExecute(con, "CREATE SCHEMA staging")
  DBI::dbExecute(con, "CREATE TABLE staging.empty (id INTEGER, label VARCHAR)")
  DBI::dbDisconnect(con, shutdown = TRUE)
  path
}

database_view_of <- function(path) tar_board_preview(board_file(path), list(name = "db", format = "file"))

# Another process that holds `path` open for writing, as a run does, until
# it is killed.
hold_database <- function(path, .env = parent.frame()) {
  flag <- tempfile()
  holder <- callr::r_bg(function(path, flag) {
    con <- DBI::dbConnect(duckdb::duckdb(), dbdir = path)
    writeLines("open", flag)
    Sys.sleep(120)
  }, args = list(path = normalizePath(path), flag = flag))
  withr::defer(holder$kill(), envir = .env)
  for (i in 1:300) if (file.exists(flag) || !holder$is_alive()) break else Sys.sleep(0.1)
  expect_true(file.exists(flag))
  holder
}

test_that("a database file's kind is read from its first bytes, not its name", {
  withr::local_dir(withr::local_tempdir())
  writeBin(c(charToRaw("SQLite format 3"), as.raw(0)), "a.db")
  expect_equal(database_kind("a.db"), "sqlite")
  writeBin(c(as.raw(rep(0, 8)), charToRaw("DUCK"), as.raw(rep(0, 4))), "b.db")
  expect_equal(database_kind("b.db"), "duckdb")
  writeLines("not a database", "c.db")
  expect_null(database_kind("c.db"))
  expect_null(database_view_of("c.db")) # so the board shows nothing of its own
})


test_that("a duckdb file shows its tables, columns, counts and first rows, read-only", {
  skip_on_cran()
  skip_if_not_installed("duckdb")
  withr::local_dir(withr::local_tempdir())
  local_duckdb_file()
  before <- tools::md5sum("cars.duckdb")
  html <- as.character(database_view_of("cars.duckdb"))
  expect_match(html, "A DuckDB database, read-only: 2 tables.", fixed = TRUE)
  expect_match(html, "<code>cars</code>[[:space:]]+3 columns, 32 rows")
  expect_match(html, "<code>staging.empty</code>[[:space:]]+2 columns, 0 rows")
  expect_match(html, "mpg double, cyl double, wt double", fixed = TRUE)
  expect_match(html, "id integer, label varchar", fixed = TRUE)
  expect_match(html, "The first 10 rows.", fixed = TRUE)
  expect_match(html, "21.4", fixed = TRUE) # a value from cars' first rows
  expect_match(html, "No rows.", fixed = TRUE)
  expect_match(html, '<details class="tb-fold tb-database-table" open>', fixed = TRUE) # the first, open
  expect_equal(tools::md5sum("cars.duckdb"), before) # never written

  # Many tables: the first 20.
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = "many.duckdb")
  for (i in 1:22) DBI::dbWriteTable(con, sprintf("t%02d", i), data.frame(x = i))
  DBI::dbDisconnect(con, shutdown = TRUE)
  expect_match(as.character(database_view_of("many.duckdb")), "22 tables, the first 20 shown", fixed = TRUE)
})

test_that("a SQLite file shows its tables", {
  skip_on_cran()
  skip_if_not_installed("RSQLite")
  withr::local_dir(withr::local_tempdir())
  con <- DBI::dbConnect(RSQLite::SQLite(), "cars.sqlite")
  DBI::dbWriteTable(con, "cars", datasets::mtcars[1:12, c("mpg", "cyl")])
  DBI::dbDisconnect(con)
  html <- as.character(database_view_of("cars.sqlite"))
  expect_match(html, "A SQLite database, read-only: 1 table.", fixed = TRUE)
  expect_match(html, "<code>cars</code>[[:space:]]+2 columns, 12 rows")
  expect_match(html, "mpg real, cyl real", fixed = TRUE)
})

test_that("a file a run holds says so, and a slow one says it took too long", {
  path <- withr::local_tempfile(fileext = ".duckdb")
  writeBin(c(as.raw(rep(0, 8)), charToRaw("DUCK"), as.raw(rep(0, 4))), path)
  locked <- function(path, kind) {
    stop("IO Error: Cannot open file \"x.duckdb\": The process cannot access the file because it is being used by another process.")
  }
  view <- database_file_view(path, read = locked)
  expect_true(attr(view, "tb_retry"))
  expect_match(as.character(view), "The running pipeline holds this file: its tables show after the run.", fixed = TRUE)

  slow <- function(path, kind) stop(structure(class = c("callr_timeout_error", "error", "condition"), list(message = "timeout")))
  view <- database_file_view(path, read = slow)
  expect_null(attr(view, "tb_retry"))
  expect_match(as.character(view), "Reading its tables took over 10 s.", fixed = TRUE)

  broken <- function(path, kind) stop("Catalog Error: something else")
  expect_match(as.character(database_file_view(path, read = broken)), "Its tables couldn't be read: Catalog Error", fixed = TRUE)
})

test_that("the Value pane shows a database file's tables after the run that held it", {
  skip_on_cran()
  skip_if_not_installed("duckdb")
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(db, {",
    "  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = 'cars.duckdb')",
    "  DBI::dbWriteTable(con, 'cars', datasets::mtcars, overwrite = TRUE)",
    "  DBI::dbDisconnect(con, shutdown = TRUE)",
    "  'cars.duckdb'",
    "}, format = 'file'))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  args <- preview_args()
  holder <- hold_database("cars.duckdb")
  args$running(TRUE)
  shiny::testServer(preview_server, args = args, {
    args$focused("db")
    args$open_request(1)
    session$flushReact()
    expect_match(output$file_1$html, "The running pipeline holds this file", fixed = TRUE)

    holder$kill()
    holder$wait()
    args$running(FALSE)
    session$flushReact()
    expect_match(output$file_1$html, "<code>cars</code>[[:space:]]+11 columns, 32 rows")
  })
})
