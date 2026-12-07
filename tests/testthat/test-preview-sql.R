# SQL files and sqltargets queries, offline (#299, item 3).

local_sql_file <- function(path = "query.sql", .env = parent.frame()) {
  withr::local_dir(withr::local_tempdir(.local_envir = .env), .local_envir = .env)
  writeLines(c(
    "-- !preview conn=DBI::dbConnect(RPostgres::Postgres(), host = 'db', password = \"hunter2\", user = Sys.getenv(\"PGUSER\"))",
    "-- targets::tar_load(table1)",
    "-- tar_read(\"table2\")",
    "-- tar_load(c(table3, table4))",
    "select * from table1 where x > 1"
  ), path)
  path
}

test_that("a .sql file's header gives its connection, masked, and its inputs", {
  path <- local_sql_file()
  header <- sql_header(path)
  expect_equal(header$connection, "DBI::dbConnect(RPostgres::Postgres(), host = 'db', password = \"***\", user = Sys.getenv(\"PGUSER\"))")
  expect_equal(header$inputs, c("table1", "table2", "table3", "table4"))

  # Without a header: nothing, and no facts line.
  writeLines("select 1", "plain.sql")
  expect_equal(sql_header("plain.sql"), list(connection = NULL, inputs = NULL))
  expect_no_match(as.character(sql_file_view("plain.sql")), "tb-sql-facts", fixed = TRUE)
})

test_that("credentials are masked: named arguments' strings and URL passwords; where they come from stays", {
  expect_equal(mask_credentials('connect(pwd = "x", token = \'y\', api_key="z", port = 5432)'),
               'connect(pwd = "***", token = "***", api_key="***", port = 5432)')
  expect_equal(mask_credentials('dbConnect(drv, "postgres://me:s3cret@host/db")'), 'dbConnect(drv, "postgres://me:***@host/db")')
  expect_equal(mask_credentials('connect(password = keyring::key_get("db"))'), 'connect(password = keyring::key_get("db"))')
})

test_that("a .sql file target shows its connection and inputs above the SQL, coloured", {
  path <- local_sql_file()
  html <- as.character(tar_board_preview(board_file(path), list(name = "query.sql", format = "file")))
  expect_match(html, "<strong>Connection: </strong>", fixed = TRUE)
  expect_match(html, "<code>table1, table2, table3, table4</code>", fixed = TRUE)
  expect_match(html, 'class="tb-preview-text language-sql"', fixed = TRUE)
  expect_match(html, "select * from table1", fixed = TRUE)
  expect_no_match(html, "hunter2", fixed = TRUE)
})

test_that("a tar_sql() target's Command tab adds its query: file, params and SQL", {
  path <- local_sql_file()
  command <- 'sqltargets::tar_sql_exec(args = list(path = "query.sql", params = list(min = cutoff)), deps = list(table1, query.sql))'
  expect_equal(tar_sql_query(command), list(path = "query.sql", params = "list(min = cutoff)"))
  expect_null(tar_sql_query('sqltargets::tar_sql_exec(args = list(path = "query.sql", params = list()), deps = list())')$params)
  expect_null(tar_sql_query("f(x)"))
  expect_null(tar_sql_query("not R ("))

  html <- as.character(command_and_query_ui(c(q = command)))
  expect_match(html, "Its query, from[[:space:]]*<code>query.sql</code>")
  expect_match(html, 'data-copy="query.sql" aria-label="Copy path"', fixed = TRUE) # #401
  expect_no_match(html, "hunter2", fixed = TRUE)
  expect_match(html, "list(min = cutoff)", fixed = TRUE)
  expect_match(html, "select * from table1", fixed = TRUE)
  expect_match(html, "sqltargets::tar_sql_exec", fixed = TRUE) # the command, still first

  # Another target: its command alone.
  expect_no_match(as.character(command_and_query_ui(c(a = "f(x)"))), "Its query", fixed = TRUE)
  # The file gone: says so.
  file.remove(path)
  expect_match(as.character(command_and_query_ui(c(q = command))), "The file isn't at query.sql.", fixed = TRUE)
})
