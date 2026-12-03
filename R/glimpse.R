#' A lazy table's rows, glimpsed in its database (#299, item 2)
#'
#' A stored dbplyr lazy table keeps its query but not its connection. The
#' Value pane offers "Glimpse in the database" and "Count rows": each asks
#' first (remote_read_server()), then, in a background process, connects
#' with the project's own `tar_board_connect(target, backend)` from
#' `_targetsboard.R` and runs the stored query with a row cap. The board
#' never runs pipeline code and never stores what it reads.
#' @noRd
NULL

glimpse_rows <- 100
# Warehouses that bill by use, by backend_name(): asked every time.
billed_sources <- c("BigQuery", "Snowflake", "Redshift", "Databricks", "Spark")

#' What a glimpse of a lazy table needs, read offline when it's previewed:
#' its connection's class and name, and the SQL each action runs
#' @return A list, or NULL without dbplyr.
#' @noRd
lazy_glimpse <- function(x, n = glimpse_rows) {
  if (!rlang::is_installed(c("dbplyr", "dplyr"))) return(NULL)
  con <- x$src$con
  sql <- function(q) tryCatch(as.character(dbplyr::remote_query(q)), error = function(e) NA_character_)
  list(
    class = class(con)[[1]],
    source = backend_name(con) %||% class(con)[[1]],
    rows_sql = sql(utils::head(x, n)),
    count_sql = sql(dplyr::count(x))
  )
}

#' The project's `tar_board_connect()`, from `_targetsboard.R`, or NULL
#' @noRd
project_connect <- function() if (exists("connect", envir = project_hooks, inherits = FALSE)) get("connect", envir = project_hooks)

#' The connect function's snippet for a backend: a read-only connection,
#' credentials read the way the pipeline reads them
#' @noRd
connect_snippet <- function(class) {
  open <- switch(class,
    duckdb_connection = "DBI::dbConnect(duckdb::duckdb(), \"path/to.duckdb\", read_only = TRUE)",
    SQLiteConnection = "DBI::dbConnect(RSQLite::SQLite(), \"path/to.sqlite\", flags = RSQLite::SQLITE_RO)",
    PqConnection = "DBI::dbConnect(RPostgres::Postgres(), host = Sys.getenv(\"PGHOST\"), dbname = Sys.getenv(\"PGDATABASE\"))",
    BigQueryConnection = "DBI::dbConnect(bigrquery::bigquery(), project = \"my-project\", dataset = \"my_dataset\")",
    "DBI::dbConnect(...) # as the pipeline connects; read-only if you can"
  )
  paste0(
    "# In _targetsboard.R, beside _targets.R: the board's connection for a glimpse.\n",
    "# `target` is the target's name; `backend` its stored connection's class,\n",
    "# here \"", class, "\". Return NULL for a target it shouldn't read.\n",
    "tar_board_connect <- function(target, backend) {\n  ", open, "\n}"
  )
}

#' The glimpse's request for remote_read_server(): `target` as the preview
#' has it, `glimpse` from lazy_glimpse()
#' @noRd
glimpse_request <- function(target, glimpse, store, connect = project_connect(), board_file = "_targetsboard.R") {
  ready <- if (!is.null(connect)) {
    TRUE
  } else {
    shiny::tags$div(
      class = "tb-glimpse-setup small",
      shiny::tags$p(class = "text-body-secondary mb-1",
                    "To glimpse it, give the board a connection: add tar_board_connect() to _targetsboard.R, then Refresh."),
      code_block("For example", "connect", connect_snippet(glimpse$class))
    )
  }
  actions <- list(
    rows = list(label = "Glimpse in the database", what = sprintf("its first %d rows", glimpse_rows), code = glimpse$rows_sql),
    count = list(label = "Count rows", what = "a count of its rows", code = glimpse$count_sql)
  )
  list(
    key = paste(target$name, target$time %||% "", target$bytes %||% ""),
    source = glimpse$source,
    billed = glimpse$source %in% billed_sources,
    ready = ready,
    actions = actions,
    start = function(action) {
      # Found by name in the new process: the installed package's.
      callr::r_bg(function(...) utils::getFromNamespace("glimpse_run", "targetsboard")(...), args = list(
        board_file = normalizePath(board_file, mustWork = FALSE), name = target$name,
        store = normalizePath(store, mustWork = FALSE), backend = glimpse$class, action = action, n = glimpse_rows
      ), supervise = TRUE)
    },
    show = glimpse_show
  )
}

#' In the background process: connect with the project's function, read
#' the stored lazy table, and run its query, capped
#' @noRd
glimpse_run <- function(board_file, name, store, backend, action, n = glimpse_rows) {
  env <- source_board_file(board_file)
  connect <- if (exists("tar_board_connect", envir = env, inherits = FALSE)) get("tar_board_connect", envir = env)
  if (!is.function(connect)) stop("_targetsboard.R has no tar_board_connect() any more.", call. = FALSE)
  con <- connect(name, backend)
  if (is.null(con)) stop("tar_board_connect() returned NULL for this target.", call. = FALSE)
  on.exit(try(DBI::dbDisconnect(con), silent = TRUE), add = TRUE)
  stored <- targets::tar_read_raw(name, store = store)
  # The stored query, on a live connection: dbplyr writes each database's
  # LIMIT and count.
  query <- dplyr::tbl(con, dbplyr::sql(as.character(dbplyr::remote_query(stored))))
  if (identical(action, "count")) return(as.numeric(dplyr::collect(dplyr::count(query))$n[[1]]))
  as.data.frame(dplyr::collect(utils::head(query, n)))
}

glimpse_show <- function(action, result) {
  if (identical(action, "count")) return(shiny::tags$p(class = "tb-glimpse-count", count_label(result, "row")))
  if (!nrow(result)) return(shiny::tags$p(class = "tb-preview-note", "No rows."))
  preview_table(result, defaultPageSize = 10)
}
