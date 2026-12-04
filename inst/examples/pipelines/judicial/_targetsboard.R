# The board's hook for the judicial example: with it, a lazy table's Value
# pane offers "Glimpse in the database" and "Count rows". The board reads
# _targetsboard.R from the folder it runs in, so copy this file there (the
# package folder, when you run the example from a clone), or add the
# function to your own _targetsboard.R. It opens the same database the
# pipeline writes: PostgreSQL when PGHOST is set, else the duckdb file.
tar_board_connect <- function(target, backend) {
  if (nzchar(Sys.getenv("PGHOST")) && requireNamespace("RPostgres", quietly = TRUE)) {
    return(DBI::dbConnect(RPostgres::Postgres()))
  }
  store <- targets::tar_config_get("store")
  path <- file.path(dirname(store), "judicial_files", "judicial.duckdb")
  DBI::dbConnect(duckdb::duckdb(), path, read_only = TRUE)
}
