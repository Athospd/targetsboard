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
  ready <- if (!is.null(glimpse$refused)) {
    shiny::tags$p(class = "tb-glimpse-setup small text-body-secondary", glimpse$refused)
  } else if (!is.null(connect)) {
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
  # A glimpse function of the installed package, found by name in a new
  # process, with the target's read.
  in_background <- function(fn, action) {
    callr::r_bg(function(fn, ...) utils::getFromNamespace(fn, "targetsboard")(...), args = list(
      fn = fn, board_file = normalizePath(board_file, mustWork = FALSE), name = target$name,
      store = normalizePath(store, mustWork = FALSE), backend = glimpse$class, action = action, n = glimpse_rows,
      sql = if (!is.null(glimpse$sql)) utils::modifyList(glimpse$sql, list(path = normalizePath(glimpse$sql$path, mustWork = FALSE)))
    ), supervise = TRUE)
  }
  list(
    key = paste(target$name, target$time %||% "", target$bytes %||% ""),
    source = glimpse$source,
    billed = glimpse$source %in% billed_sources,
    ready = ready,
    actions = actions,
    start = function(action) in_background("glimpse_run", action),
    # BigQuery's dry run says what a query would process, unbilled (part 3).
    estimate = if (identical(glimpse$source, "BigQuery")) function(action) in_background("glimpse_dry_run", action),
    show = glimpse_show
  )
}

#' In the background process: connect with the project's function, read
#' the stored lazy table, or a `tar_sql()` file (`sql`: its `path` and
#' `params`, sql_glimpse()), and run its query, capped
#' @noRd
glimpse_run <- function(board_file, name, store, backend, action, n = glimpse_rows, sql = NULL) {
  con <- glimpse_connect(board_file, name, backend)
  on.exit(try(DBI::dbDisconnect(con), silent = TRUE), add = TRUE)
  query <- glimpse_query(con, name, store, action, n, sql)
  if (identical(action, "count")) return(as.numeric(dplyr::collect(query)$n[[1]]))
  as.data.frame(dplyr::collect(query))
}

#' In the background process, on BigQuery (#299, item 2, part 3): what the
#' action's query would process, from the warehouse's dry run, which isn't
#' billed. Nothing runs.
#' @param dry_run `function(sql, con)`: the bytes a query would process.
#' @return A number of bytes.
#' @noRd
glimpse_dry_run <- function(board_file, name, store, backend, action, n = glimpse_rows, sql = NULL,
                            dry_run = bigquery_dry_run) {
  con <- glimpse_connect(board_file, name, backend)
  on.exit(try(DBI::dbDisconnect(con), silent = TRUE), add = TRUE)
  query <- glimpse_query(con, name, store, action, n, sql)
  as.numeric(dry_run(as.character(dbplyr::remote_query(query)), con))
}

bigquery_dry_run <- function(sql, con) bigrquery::bq_perform_query_dry_run(sql, billing = con@billing)

# The project's connection for a target, from _targetsboard.R.
glimpse_connect <- function(board_file, name, backend) {
  env <- source_board_file(board_file)
  connect <- if (exists("tar_board_connect", envir = env, inherits = FALSE)) get("tar_board_connect", envir = env)
  if (!is.function(connect)) stop("_targetsboard.R has no tar_board_connect() any more.", call. = FALSE)
  con <- connect(name, backend)
  if (is.null(con)) stop("tar_board_connect() returned NULL for this target.", call. = FALSE)
  con
}

# The action's lazy query on a live connection: the stored lazy table's, or
# a tar_sql() file's, capped. dbplyr writes each database's LIMIT and count.
glimpse_query <- function(con, name, store, action, n, sql) {
  text <- if (!is.null(sql)) {
    template <- sql_text(paste(readLines(sql$path, warn = FALSE), collapse = "\n"))
    if (!select_only(template)) stop("The board glimpses only a SELECT or WITH query.", call. = FALSE)
    fill_sql_params(template, sql_params(sql$params), con)
  } else {
    as.character(dbplyr::remote_query(targets::tar_read_raw(name, store = store)))
  }
  query <- dplyr::tbl(con, dbplyr::sql(text))
  if (identical(action, "count")) dplyr::count(query) else utils::head(query, n)
}

glimpse_show <- function(action, result) {
  if (identical(action, "count")) return(shiny::tags$p(class = "tb-glimpse-count", count_label(result, "row")))
  if (!nrow(result)) return(shiny::tags$p(class = "tb-preview-note", "No rows."))
  preview_table(result, defaultPageSize = 10)
}

#' A `tar_sql()` target's glimpse, read offline from its command's query
#' (tar_sql_query()): its backend from the file's `-- !preview conn=`
#' header, and the SQL each action runs, as lazy_glimpse() gives a lazy
#' table's. A query that isn't one SELECT or WITH is `refused`.
#' @return A list, or NULL.
#' @noRd
sql_glimpse <- function(query) {
  if (is.null(query) || !file.exists(query$path)) return(NULL)
  template <- sql_text(paste(readLines(query$path, warn = FALSE), collapse = "\n"))
  class <- sql_driver_class(sql_header(query$path)$connection)
  params <- if (!is.null(query$params)) paste0("-- {params} filled from ", gsub("
", " ", query$params), "
")
  shown <- function(outer) paste0(params, sprintf(outer, template))
  list(
    class = class,
    source = if (is.na(class)) "the database" else backend_name(structure(list(), class = class)),
    rows_sql = shown(paste0("SELECT * FROM (\n%s\n) LIMIT ", glimpse_rows)),
    count_sql = shown("SELECT COUNT(*) FROM (\n%s\n)"),
    refused = if (!select_only(template)) "To keep a glimpse read-only, the board runs only a SELECT or WITH query, and this one may write.",
    sql = list(path = query$path, params = query$params)
  )
}

# A connection's class, from its code's driver: dbConnect(duckdb::duckdb()).
sql_driver_class <- function(code) {
  call <- if (length(code) == 1) tryCatch(str2lang(code), error = function(e) NULL)
  if (!is.call(call) || call_name(call) != "dbConnect" || length(call) < 2) return(NA_character_)
  driver <- call_name(call[[2]])
  classes <- c(duckdb = "duckdb_connection", SQLite = "SQLiteConnection", Postgres = "PqConnection",
               Redshift = "RedshiftConnection", MariaDB = "MariaDBConnection", MySQL = "MySQLConnection",
               bigquery = "BigQueryConnection")
  if (driver %in% names(classes)) classes[[driver]] else if (nzchar(driver)) driver else NA_character_
}

# A query without its comments and final semicolon, to wrap in a subquery.
# shortcut: a "--" or "/*" inside a string literal is taken for a comment;
#   parse the strings if a query needs them.
sql_text <- function(sql) {
  sql <- gsub("/\\*.*?\\*/", " ", sql, perl = TRUE)
  sql <- gsub("--[^\n]*", "", sql)
  sub(";\\s*$", "", trimws(sql))
}

#' Whether a query only reads: one SELECT or WITH statement, and no word that
#' writes, so `WITH ... INSERT` is no read
#' @noRd
select_only <- function(sql) {
  sql <- sql_text(sql)
  grepl("^(SELECT|WITH)\\b", sql, ignore.case = TRUE) && !grepl(";", sql, fixed = TRUE) &&
    !grepl("\\b(INSERT|UPDATE|DELETE|MERGE|CREATE|DROP|ALTER|TRUNCATE|COPY|GRANT|ATTACH)\\b", sql, ignore.case = TRUE)
}

#' A tar_sql() command's params, from their code: literals only, so the board
#' runs none of the pipeline's code
#' @noRd
sql_params <- function(code) {
  if (is.null(code)) return(list())
  allowed <- list(list = list, c = c, structure = structure, `-` = `-`, `:` = `:`)
  eval(str2lang(code), list2env(allowed, parent = emptyenv()))
}

#' Fills a glue template's `{name}` and `{name*}` (a comma-separated list),
#' as sqltargets' default engine does, each value quoted by the connection
#' shortcut: glue's delimiters only, not sqltargets' jinjar or dbi engines
#'   nor its delimiter options; read them if a project sets them.
#' @noRd
fill_sql_params <- function(sql, params, con) {
  slots <- unique(regmatches(sql, gregexpr("\\{[^{}]*\\}", sql))[[1]])
  for (slot in slots) {
    inner <- trimws(substr(slot, 2, nchar(slot) - 1))
    name <- sub("\\*$", "", inner)
    if (!name %in% names(params)) stop(sprintf("The board can't fill %s: only a param's name.", slot), call. = FALSE)
    value <- params[[name]]
    if (!endsWith(inner, "*") && length(value) != 1) stop(sprintf("%s has %d values: write {%s*}.", name, length(value), name), call. = FALSE)
    quoted <- paste(as.character(DBI::dbQuoteLiteral(con, value)), collapse = ", ")
    sql <- gsub(slot, quoted, sql, fixed = TRUE)
  }
  sql
}
