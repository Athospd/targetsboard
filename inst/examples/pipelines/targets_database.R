# Every case the board meets with databases (#299): DBI, dbplyr, duckdb and
# arrow. Local and free: a duckdb file next to the store, no server, no
# credentials. Needs DBI, duckdb, dplyr, dbplyr and arrow.
#
#   Sys.setenv(TAR_CONFIG = "inst/examples/pipelines/_targets.yaml", TAR_PROJECT = "database")
#   targets::tar_make()
#   targetsboard::tar_board()
#
# Try:
# - cars_collected, flights_by_carrier, top_cars, top_cars_params: queries
#   collected into data frames. They preview like any data frame (fine today).
# - cars_lazy, flights_lazy_summary, big_lazy: dbplyr lazy tables. Their
#   connection is dead once stored, so today they show Printed. #299 item 1:
#   their SQL, backend and tables, offline; item 2: "Glimpse in the database".
# - lazy_per_table: one lazy table per branch, for the rule that a glimpse
#   never runs for many targets at once.
# - big_lazy: 2 million rows, for the glimpse's row count, row cap and timeout.
# - top_cars_sql: a .sql file target, and top_cars its result (#299 item 3;
#   sqltargets' tar_sql() isn't used, so the pipeline needs no extra package).
# - cars_dataset, cars_parquet_lazy: an arrow Dataset and a duckdb view over
#   parquet (#299 item 4). The Dataset is dead once stored too.
# - live_con, live_con_tables: the anti-pattern (#299 item 5). live_con
#   returns a live connection and builds fine; live_con_tables reads it back
#   from the store and errors with "Invalid connection". It has
#   error = "continue", so the rest of the pipeline still builds.
# - memory_con, memory_tables: the other anti-pattern (#299 item 7): a global
#   connection, opened on every read of the script. In memory, so it locks
#   no file; Problems and its Value pane warn about it.

library(targets)
tar_option_set(packages = c("DBI", "duckdb", "dplyr", "dbplyr"))
# The SQL files, next to this script: from a clone or the installed package (#530).
sql_dir <- file.path(dirname(tar_path_script()), "sql")

db_path <- file.path(dirname(tar_config_get("store")), "database_files", "examples.duckdb")
parquet_path <- file.path(dirname(db_path), "cars_parquet")

# A duckdb file with three tables: cars, flights (synthetic) and big.
make_database <- function(path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  unlink(path)
  drv <- duckdb::duckdb(path)
  con <- DBI::dbConnect(drv)
  on.exit({
    DBI::dbDisconnect(con)
    duckdb::duckdb_shutdown(drv)
  })
  cars <- cbind(model = rownames(mtcars), mtcars, row.names = NULL)
  DBI::dbWriteTable(con, "cars", cars)
  set.seed(1)
  flights <- data.frame(
    carrier = sample(c("AA", "DL", "UA", "WN", "B6"), 5000, replace = TRUE),
    month = sample(1:12, 5000, replace = TRUE),
    dep_delay = round(rexp(5000, 1 / 15) - 5),
    distance = sample(200:2500, 5000, replace = TRUE)
  )
  DBI::dbWriteTable(con, "flights", flights)
  DBI::dbExecute(con, "CREATE TABLE big AS SELECT range AS id, random() AS x FROM range(2000000)")
  path
}

# Runs code(con) on a read-only connection to the file, then closes it. A
# lazy table made here keeps a pointer to the closed connection.
with_db <- function(path, code) {
  drv <- duckdb::duckdb(path, read_only = TRUE)
  con <- DBI::dbConnect(drv)
  on.exit({
    DBI::dbDisconnect(con)
    duckdb::duckdb_shutdown(drv)
  })
  code(con)
}

# A global connection: opened each time the script is read (#299 item 7).
memory_con <- DBI::dbConnect(duckdb::duckdb())

write_parquet_dir <- function(data, dir) {
  unlink(dir, recursive = TRUE)
  arrow::write_dataset(data, dir, partitioning = "cyl")
  dir
}

list(
  tar_target(db_file, make_database(db_path), format = "file"),

  # Collected: data frames in the store.
  tar_target(cars_collected, with_db(db_file, function(con) DBI::dbReadTable(con, "cars"))),
  tar_target(flights_by_carrier, with_db(db_file, function(con) {
    tbl(con, "flights") |>
      group_by(carrier) |>
      summarise(flights = n(), mean_delay = mean(dep_delay, na.rm = TRUE)) |>
      collect()
  })),

  # Lazy: a query and a dead connection in the store.
  tar_target(cars_lazy, with_db(db_file, function(con) {
    tbl(con, "cars") |> filter(cyl == 4) |> select(model, mpg, wt)
  })),
  tar_target(flights_lazy_summary, with_db(db_file, function(con) {
    tbl(con, "flights") |> filter(month <= 6) |> count(carrier, sort = TRUE)
  })),
  tar_target(big_lazy, with_db(db_file, function(con) tbl(con, "big") |> filter(x > 0.5))),
  tar_target(table_names, c("cars", "flights", "big")),
  tar_target(
    lazy_per_table, with_db(db_file, function(con) tbl(con, table_names)),
    pattern = map(table_names), iteration = "list"
  ),

  # SQL: a .sql file target, and a parameterised query.
  tar_target(top_cars_sql, file.path(sql_dir, "top_cars.sql"), format = "file"),
  tar_target(top_cars, with_db(db_file, function(con) {
    DBI::dbGetQuery(con, paste(readLines(top_cars_sql), collapse = "\n"))
  })),
  tar_target(min_mpg, 25),
  tar_target(top_cars_params, with_db(db_file, function(con) {
    DBI::dbGetQuery(con, "SELECT model, mpg FROM cars WHERE mpg >= ? ORDER BY mpg DESC", params = list(min_mpg))
  })),

  # Other remote-like data: parquet through arrow and through duckdb.
  tar_target(cars_parquet, write_parquet_dir(cars_collected, parquet_path), format = "file"),
  tar_target(cars_dataset, arrow::open_dataset(cars_parquet)),
  tar_target(cars_parquet_lazy, {
    drv <- duckdb::duckdb()
    con <- DBI::dbConnect(drv)
    on.exit({
      DBI::dbDisconnect(con)
      duckdb::duckdb_shutdown(drv)
    })
    query <- sprintf("SELECT * FROM read_parquet('%s/**/*.parquet', hive_partitioning = true)", cars_parquet)
    tbl(con, sql(query)) |> filter(mpg > 20)
  }),

  # The anti-pattern: a live connection as a target's value.
  tar_target(live_con, {
    con <- DBI::dbConnect(duckdb::duckdb())
    DBI::dbWriteTable(con, "cars", mtcars)
    con
  }),
  tar_target(live_con_tables, DBI::dbListTables(live_con), error = "continue"),
  tar_target(memory_tables, DBI::dbListTables(memory_con))
)
