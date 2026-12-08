# Values dead once stored, and lazy tables shown offline (#299, items 1 and 5).

# duckdb, kept out of the home folder where its version lets us (~/.duckdb).
duck <- function() {
  if ("shared_home" %in% names(formals(duckdb::duckdb))) duckdb::duckdb(shared_home = FALSE) else duckdb::duckdb()
}

stored <- function(x) {
  path <- withr::local_tempfile(.local_envir = parent.frame())
  saveRDS(x, path)
  readRDS(path)
}

test_that("dead_value_kind() knows a stored connection, pool and arrow object by class", {
  skip_if_not_installed("duckdb")
  con <- DBI::dbConnect(duck())
  withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  expect_equal(dead_value_kind(stored(con)), "a database connection")
  pool <- structure(new.env(), class = c("Pool", "R6")) # pool's class, without pool
  expect_equal(dead_value_kind(pool), "a connection pool")
  expect_true(is.na(dead_value_kind(mtcars)))
  expect_true(is.na(dead_value_kind(1:3)))
  other <- setClass("tbPoint", representation(x = "numeric"), where = environment())
  expect_true(is.na(dead_value_kind(other(x = 1)))) # another S4 class: fine
})

test_that("an arrow object read from the store is dead", {
  # arrow's classes, without arrow: an R6 object around a pointer.
  dataset <- structure(new.env(), class = c("FileSystemDataset", "Dataset", "ArrowObject", "R6"))
  expect_equal(dead_value_kind(stored(dataset)), "an arrow object")
})

test_that("the warning offers the skill's fixes", {
  message <- dead_value_message("con", "a database connection")
  expect_match(message, "con is a database connection: it won't survive being stored", fixed = TRUE)
  for (fix in c("db_connect()", "on.exit()", "tarchetypes::tar_hook_before()", "withr::with_db_connection()")) {
    expect_match(message, fix, fixed = TRUE)
  }
  expect_match(dead_value_message("ds", "an arrow object"), "arrow::open_dataset()", fixed = TRUE)
})

test_that("Problems has a row for each target whose stored value is dead, branches as their pattern", {
  dead <- dead_targets(data.frame(
    name = c("con", "fine", "per_1", "per_2"), parent = c(NA, NA, "per", "per"),
    data = c("h1", "h2", "h3", "h4"), kind = c("a database connection", NA, "a connection pool", "a connection pool")
  ))
  expect_equal(dead$name, c("con", "per"))
  meta <- data.frame(name = "b", type = "stem", parent = NA_character_, error = "boom", warnings = NA_character_)
  table <- problems_table(meta, dead = dead)
  expect_equal(table$name, c("b", "con", "per")) # errors first
  expect_equal(table$problem, c("Error", "Stored value", "Stored value"))
  expect_match(table$message[2], "con is a database connection", fixed = TRUE)
  # Only the script's targets.
  expect_equal(problems_table(meta[0, ], targets = "per", dead = dead)$name, "per")
  expect_null(dead_targets(NULL))
})

test_that("the poller finds a stored connection, reads small values only, and each once", {
  # win-builder once failed to find the stored value right after writing it.
  skip_on_cran()
  skip_if_not_installed("duckdb")
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(con, DBI::dbConnect(do.call(duckdb::duckdb, if ('shared_home' %in% names(formals(duckdb::duckdb))) list(shared_home = FALSE)))),",
    "  tar_target(big, runif(2e4)),", # about 160 KB: not read
    "  tar_target(small, 1)",
    ")"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  found <- poller_why("_targets.R", dead_kind = dead_value_kind)
  expect_setequal(found$dead$name, c("con", "small"))
  expect_equal(found$dead$kind[found$dead$name == "con"], "a database connection")
  # Known hashes aren't read again: a value claimed "dead" stays so.
  known <- found$dead
  known$kind[known$name == "small"] <- "a connection pool"
  again <- poller_why("_targets.R", known = known, dead_kind = dead_value_kind)
  expect_equal(again$dead$kind[again$dead$name == "small"], "a connection pool")
  # Without dead_kind, nothing is read.
  expect_null(poller_why("_targets.R")$dead)
})

test_that("a stored connection's Value pane warns instead of printing", {
  skip_if_not_installed("duckdb")
  con <- DBI::dbConnect(duck())
  withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  built <- build_preview(stored(con), list(name = "con"))
  expect_null(built$views$Printed)
  expect_match(built$note, "con is a database connection", fixed = TRUE)
  html <- as.character(preview_frame(list(name = "con"), built))
  expect_match(html, "con is a database connection", fixed = TRUE) # above the tabs
})

test_that("a stored lazy table shows its SQL, backend, tables and columns, offline", {
  skip_if_not_installed("duckdb")
  skip_if_not_installed("dbplyr")
  con <- DBI::dbConnect(duck())
  DBI::dbWriteTable(con, "cars", mtcars)
  DBI::dbWriteTable(con, "kinds", data.frame(cyl = c(4, 6, 8), kind = c("small", "mid", "big")))
  lazy <- dplyr::tbl(con, "cars") |>
    dplyr::filter(cyl == 4) |>
    dplyr::left_join(dplyr::tbl(con, "kinds"), by = "cyl") |>
    dplyr::select(mpg, kind)
  value <- stored(lazy)
  DBI::dbDisconnect(con, shutdown = TRUE) # its connection is gone for good

  built <- build_preview(value, list(name = "cars_lazy"))
  expect_equal(names(built$views), "Query") # no Printed: printing would query
  html <- as.character(built$views$Query)
  expect_match(html, "its rows live in the database", fixed = TRUE)
  expect_match(html, "DuckDB", fixed = TRUE)
  expect_match(html, "cars, kinds", fixed = TRUE)
  expect_match(html, "mpg, kind", fixed = TRUE)
  expect_match(html, "language-sql", fixed = TRUE)
  expect_match(html, "WHERE", fixed = TRUE)

  # Raw SQL: no tables to name.
  con <- DBI::dbConnect(duck())
  withr::defer(DBI::dbDisconnect(con, shutdown = TRUE))
  raw <- stored(dplyr::tbl(con, dplyr::sql("SELECT 1 AS a")))
  expect_length(lazy_tables(raw$lazy_query), 0)
  expect_equal(backend_name(structure(list(), class = c("PqConnection", "DBIConnection"))), "PostgreSQL")
  expect_equal(backend_name(structure(list(), class = "Snowflake")), "Snowflake")
})

# A global that is a connection (#299, item 7).

test_that("the poller marks a global that is a database connection", {
  skip_if_not_installed("duckdb")
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "con <- DBI::dbConnect(do.call(duckdb::duckdb, if ('shared_home' %in% names(formals(duckdb::duckdb))) list(shared_home = FALSE)))",
    "n <- 2",
    "list(tar_target(tables, DBI::dbListTables(con)), tar_target(twice, n * 2))"
  ), "_targets.R")
  found <- poller_why("_targets.R", dead_kind = dead_value_kind)
  expect_equal(found$globals$con$dead, "a database connection")
  expect_true(is.na(found$globals$n$dead))
  # Without dead_kind, nothing is marked.
  expect_null(poller_why("_targets.R")$globals$con$dead)
})

test_that("dead_globals() lists the globals that are connections", {
  globals <- list(
    con = list(class = "duckdb_connection", dead = "a database connection"),
    n = list(class = "numeric", dead = NA_character_),
    broken = list(error = "boom")
  )
  expect_equal(dead_globals(globals), data.frame(name = "con", kind = "a database connection", global = TRUE))
  expect_null(dead_globals(list(n = globals$n)))
  expect_null(dead_globals(NULL))
})

test_that("Problems warns about a global connection, whatever the targets", {
  dead <- rbind(
    dead_targets(data.frame(name = "stored_con", parent = NA, data = "h", kind = "a database connection")),
    dead_globals(list(con = list(dead = "a database connection")))
  )
  meta <- data.frame(name = "b", type = "stem", parent = NA_character_, error = NA_character_, warnings = NA_character_)
  table <- problems_table(meta[0, ], targets = "stored_con", dead = dead)
  expect_equal(table$name, c("con", "stored_con"))
  expect_equal(table$problem, c("Global", "Stored value"))
  expect_match(table$message[1], "con is a database connection made when the script is read", fixed = TRUE)
  expect_match(table$message[2], "it won't survive being stored", fixed = TRUE)
})

test_that("a global connection's warning gives both fixes", {
  message <- dead_global_message("con", "a database connection")
  for (part in c("tar_outdated()", "board refresh", "parallel workers", "function()", "tarchetypes::tar_hook_before()")) {
    expect_match(message, part, fixed = TRUE)
  }
})

test_that("a global connection's Value pane warns above its value", {
  value <- list(class = "duckdb_connection", bytes = 1000, printed = "<duckdb_connection>", dead = "a database connection")
  html <- as.character(global_ui(NULL, "con", value = value))
  expect_match(html, "con is a database connection made when the script is read", fixed = TRUE)
  expect_no_match(as.character(global_ui(NULL, "n", value = list(class = "numeric", bytes = 56, printed = "2", dead = NA))),
                  "made when the script is read", fixed = TRUE)
})

test_that("a script that can't open a database a run holds says so", {
  for (error in c(
    "IO Error: Cannot open file \"x.duckdb\": The process cannot access the file because it is being used by another process.",
    "IO Error: Could not set lock on file \"x.duckdb\": Conflicting lock is held",
    "database is locked"
  )) {
    text <- script_error_text("_targets.R", error)
    expect_match(text, "opens a database file the running pipeline holds", fixed = TRUE)
  }
  expect_no_match(script_error_text("_targets.R", "object 'x' not found"), "running pipeline holds", fixed = TRUE)
})
