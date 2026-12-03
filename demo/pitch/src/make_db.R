# data/churn.duckdb: modeldata's mlc_churn as one table, customers.
make_db <- function(dir) {
  dir.create(file.path(dir, "data"), showWarnings = FALSE, recursive = TRUE)
  con <- DBI::dbConnect(duckdb::duckdb(), file.path(dir, "data", "churn.duckdb"))
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  d <- as.data.frame(modeldata::mlc_churn)
  d[] <- lapply(d, function(x) if (is.factor(x)) as.character(x) else x)
  DBI::dbWriteTable(con, "customers", d, overwrite = TRUE)
}
