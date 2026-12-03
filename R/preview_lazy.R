#' A dbplyr lazy table, offline (#299, item 1)
#'
#' A lazy table stores its query, not its rows, and a connection that is dead
#' once stored. Its Query tab shows what the stored object knows without the
#' database: the SQL (`dbplyr::remote_query()`), the backend, from the
#' connection's class, the tables it reads, and its columns. No connection is
#' ever opened.
#' @noRd
lazy_table_view <- function(x) {
  sql <- tryCatch(as.character(dbplyr::remote_query(x)), error = function(e) NULL)
  columns <- tryCatch(colnames(x), error = function(e) NULL)
  tables <- lazy_tables(x$lazy_query)
  fact <- function(label, value) {
    if (length(value)) shiny::tags$span(shiny::tags$strong(paste0(label, ": ")), paste(value, collapse = ", "))
  }
  shiny::tagList(
    shiny::tags$p(class = "tb-preview-note", "A lazy table: its rows live in the database. The board shows its query, and connects only when you ask it to glimpse them."),
    shiny::tags$p(
      class = "tb-preview-facts tb-lazy-facts",
      fact("Backend", backend_name(x$src$con)),
      fact(if (length(tables) == 1) "Table" else "Tables", tables),
      fact("Columns", columns)
    ),
    if (!is.null(sql)) {
      # Text alone in <pre>: a nested tag would indent the first line.
      shiny::tags$pre(class = "tb-preview-text language-sql", sql)
    } else {
      shiny::tags$p(class = "tb-preview-note", "Its SQL couldn't be built offline.")
    }
  )
}

#' @rdname tar_board_preview
#' @export
tar_board_preview.tbl_lazy <- function(x, target, ...) {
  if (!requireNamespace("dbplyr", quietly = TRUE)) return(NULL)
  list(Query = lazy_table_view(x))
}

# A connection's database, by its class: "DuckDB" for a duckdb_connection.
backend_name <- function(con) {
  names <- c(
    duckdb_connection = "DuckDB", PqConnection = "PostgreSQL", RedshiftConnection = "Redshift",
    MariaDBConnection = "MariaDB", MySQLConnection = "MySQL", SQLiteConnection = "SQLite",
    BigQueryConnection = "BigQuery", spark_connection = "Spark", Oracle = "Oracle"
  )
  class <- class(con)
  if (!length(class)) return(NULL)
  known <- names[class[class %in% names(names)]]
  # odbc names its classes by the database: "Microsoft SQL Server", "Snowflake".
  unname(if (length(known)) known[1] else class[1])
}

# The tables a lazy query reads, from its table paths: none for raw SQL.
lazy_tables <- function(query, depth = 0) {
  if (depth > 50) return(character())
  if (inherits(query, c("dbplyr_table_path", "dbplyr_table_ident"))) {
    return(tryCatch(as.character(query), error = function(e) character()))
  }
  if (!is.list(query)) return(character())
  unique(unlist(lapply(unclass(query), lazy_tables, depth = depth + 1)))
}
