# What a target writes to a database (#299, item 9).

test_that("db_writes() finds DBI's and dbplyr's writes, with their tables and database", {
  w <- db_writes("{\n  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = 'work.duckdb')\n  DBI::dbWriteTable(con, 'big_cyl', x)\n  TRUE\n}")
  expect_equal(w$table, "big_cyl")
  expect_equal(w$db, "work.duckdb")
  expect_equal(db_writes("dbAppendTable(con, name = 'log', value = rows)")$table, "log")
  expect_equal(db_writes("DBI::dbCreateTable(con, DBI::Id(schema = 's', table = 'cars'), df)")$table, "cars")
  expect_equal(db_writes("dplyr::copy_to(con, cars4)")$table, "cars4")
  expect_equal(db_writes("copy_to(con, df, name = 'cars')")$table, "cars")
  expect_equal(db_writes("DBI::dbConnect(RSQLite::SQLite(), 'a.sqlite') |> dbWriteTable('t', x)")$db, "a.sqlite")
  expect_true(is.na(db_writes("dbWriteTable(con, name, x)")$table)) # not a literal
  expect_equal(nrow(db_writes("dbReadTable(con, 'cars')")), 0)
  expect_equal(nrow(db_writes(NA_character_)), 0)
  expect_equal(nrow(db_writes("not R (")), 0)
})

test_that("db_writes() reads SQL statements: only the ones that write", {
  expect_equal(db_writes("DBI::dbExecute(con, 'CREATE OR REPLACE TABLE big AS SELECT 1')")$table, "big")
  expect_equal(db_writes("dbExecute(con, \"INSERT INTO \\\"log\\\" VALUES (1)\")")$table, "log")
  expect_equal(db_writes("dbExecute(con, glue::glue_sql('DELETE FROM old WHERE x = {x}', .con = con))")$table, "old")
  expect_equal(db_writes("dbExecute(con, 'drop table if exists tmp;')")$table, "tmp")
  expect_equal(db_writes("dbSendStatement(con, 'UPDATE cars SET x = 1')")$table, "cars")
  expect_equal(db_writes("dbExecute(con, 'MERGE INTO t USING s ON 1=1')")$table, "t")
  copy <- db_writes("dbExecute(con, \"COPY cars TO 'cars.parquet' (FORMAT parquet)\")")
  expect_true(is.na(copy$table))
  expect_equal(copy$file, "cars.parquet")
  expect_equal(nrow(db_writes("dbExecute(con, 'SET threads = 4')")), 0)
  expect_equal(nrow(db_writes("dbExecute(con, 'INSTALL httpfs')")), 0)
  expect_true(is.na(db_writes("dbExecute(con, statement)")$table)) # unknown: still a write
})

test_that("a target writes what its command does, and the functions it calls, at any depth", {
  manifest <- data.frame(name = c("a", "b", "c"), command = c("export(x)", "summary(x)", "dbWriteTable(con, 't', x)"))
  functions <- data.frame(
    name = c("export", "save_table"),
    code = c("export <- function(x) save_table(x)",
             "save_table <- function(x) {\n  con <- DBI::dbConnect(duckdb::duckdb(), 'w.duckdb')\n  DBI::dbWriteTable(con, 'out', x)\n}")
  )
  writes <- target_db_writes(manifest, functions)
  expect_equal(names(writes), c("a", "c"))
  expect_equal(writes$a$table, "out")
  expect_equal(writes$a$db, "w.duckdb")
  expect_equal(writes$c$table, "t")
  expect_equal(target_db_writes(NULL, functions), list())
})

test_that("a write to a database file that a file target tracks is named with its tracker", {
  manifest <- data.frame(
    name = c("db_file", "export", "other"),
    command = c("\"./work.duckdb\"", "{
  con <- DBI::dbConnect(duckdb::duckdb(), 'work.duckdb')
  DBI::dbWriteTable(con, 't', x)
}",
                "DBI::dbWriteTable(DBI::dbConnect(RSQLite::SQLite(), 'b.sqlite'), 't', x)"),
    format = c("file", "rds", "rds")
  )
  writes <- target_db_writes(manifest, data.frame(name = character(), code = character()))
  expect_equal(writes$export$tracked, "db_file")
  # The same file however written, existing or not (#501's Linux CI).
  expect_equal(file_key(c("./a/./b.duckdb", "a/b.duckdb", NA)), c(file_key("a/b.duckdb"), file_key("a/b.duckdb"), NA))
  expect_true(is.na(writes$other$tracked))
  html <- as.character(db_writes_ui(writes$export))
  expect_match(html, "<code>db_file</code> tracks <code>work.duckdb</code>", fixed = TRUE)
  expect_match(html, "its readers rerun once more", fixed = TRUE)
  expect_no_match(as.character(db_writes_ui(writes$other)), "tracks", fixed = TRUE)
})

test_that("the status message lists the writers, as an array even when one", {
  session <- shiny::MockShinySession$new()
  sent <- NULL
  session$sendCustomMessage <- function(type, message) sent <<- message
  update_targetsboard_status(session, "flow", writes = "export")
  expect_s3_class(sent$writes, "AsIs")
  expect_equal(as.character(sent$writes), "export")
})

test_that("the card says what it writes, and the hint shows when the value only marks it", {
  writes <- data.frame(table = c("big_cyl", NA, NA), db = c("work.duckdb", NA, NA), file = c(NA, NA, "o.parquet"))
  html <- as.character(db_writes_ui(writes, marker = FALSE))
  expect_match(html, "Writes table <code>big_cyl</code> to <code>work.duckdb</code>", fixed = TRUE)
  expect_match(html, "Writes to a database", fixed = TRUE)
  expect_match(html, "Copies to <code>o.parquet</code>", fixed = TRUE)
  expect_match(as.character(db_writes_ui(data.frame(table = NA, db = "w.duckdb", file = NA))),
               "Writes to <code>w.duckdb</code>", fixed = TRUE)
  expect_no_match(html, "targets tracks", fixed = TRUE)
  html <- as.character(db_writes_ui(writes[1, ], marker = TRUE))
  expect_match(html, "targets tracks the value, not the table", fixed = TRUE)
  expect_match(html, "format = \"file\"", fixed = TRUE)
})

test_that("code that connects only to write doesn't read a database", {
  expect_false(db_reads("{
  con <- DBI::dbConnect(duckdb::duckdb(), 'w.duckdb')
  DBI::dbWriteTable(con, 't', x)
}"))
  expect_true(db_reads("{
  con <- DBI::dbConnect(duckdb::duckdb(), 'w.duckdb')
  DBI::dbWriteTable(con, 't', DBI::dbReadTable(con, 's'))
}"))
  expect_true(db_reads("{
  con <- DBI::dbConnect(duckdb::duckdb())
  1
}"))
})

test_that("a marker value is TRUE, NULL or a single number", {
  expect_true(write_marker(TRUE))
  expect_true(write_marker(NULL))
  expect_true(write_marker(32L))
  expect_false(write_marker(c(1, 2)))
  expect_false(write_marker("big_cyl"))
  expect_false(write_marker(data.frame(x = 1)))
})

test_that("the Value pane shows the writes of the focused target, and the hint for its TRUE", {
  skip_on_cran()
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(export_big_cyl, TRUE), tar_target(plain, 1:3))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  args <- preview_args()
  args$db_writes <- shiny::reactive(list(export_big_cyl = data.frame(table = "big_cyl", db = "work.sqlite", file = NA)))
  shiny::testServer(preview_server, args = args, {
    args$focused("export_big_cyl")
    args$open_request(1)
    session$flushReact()
    output$content
    session$flushReact()
    expect_match(output$db_writes$html, "Writes table <code>big_cyl</code>", fixed = TRUE)
    expect_match(output$db_writes$html, "targets tracks the value, not the table", fixed = TRUE)
    args$focused("plain")
    session$flushReact()
    expect_error(output$db_writes)
  })
})
