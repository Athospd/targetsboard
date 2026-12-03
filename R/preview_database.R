#' A local database file's tables (#299, item 8)
#'
#' A file target that is a duckdb or SQLite database is local and free to
#' read, so the board opens it itself, read-only, with no connection code
#' and no credentials: its tables, each with its columns and types, its row
#' count and its first rows. Read in another process with a timeout, so a
#' slow or broken file never holds the board, and nothing stays open.
#' @noRd
NULL

# The file extensions that may be a database; the file's first bytes say
# which kind, if any.
database_extensions <- c("duckdb", "ddb", "db", "sqlite", "sqlite3")
database_rows <- 10
database_tables_max <- 20
database_timeout <- 10

#' A database file's kind, from its header: "sqlite", "duckdb", NULL (not a
#' database), or NA when the file can't be opened at all: on Windows, a
#' duckdb file a run holds
#' @noRd
database_kind <- function(path) {
  header <- tryCatch(suppressWarnings(readBin(path, "raw", 16)), error = function(e) NULL)
  if (is.null(header)) return(if (file.exists(path)) NA_character_)
  # As bytes: a duckdb file starts with NULs, which rawToChar() refuses.
  if (length(header) >= 15 && identical(header[1:15], charToRaw("SQLite format 3"))) return("sqlite")
  if (length(header) >= 12 && identical(header[9:12], charToRaw("DUCK"))) return("duckdb")
  NULL
}

database_packages <- list(duckdb = c("DBI", "duckdb"), sqlite = c("DBI", "RSQLite"))

#' Read a database file's tables, read-only, in another process
#'
#' @return A list of tables: `name`, `columns` (a data frame: `name`,
#'   `type`), `rows` (a count, or NA) and `head` (a data frame). Errors as
#'   an R error; a timeout as callr's.
#' @noRd
read_database_tables <- function(path, kind, rows = database_rows, max_tables = database_tables_max,
                                 timeout = database_timeout) {
  callr::r(function(path, kind, rows, max_tables) {
    con <- if (kind == "duckdb") {
      # Nothing downloaded, nothing written to ~/.duckdb, where duckdb has the choice.
      options <- c("shared_home", "allow_extensions")
      options <- options[options %in% names(formals(duckdb::duckdb))]
      driver <- do.call(duckdb::duckdb, c(list(dbdir = path, read_only = TRUE), stats::setNames(as.list(rep(FALSE, length(options))), options)))
      DBI::dbConnect(driver)
    } else {
      DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO)
    }
    on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
    if (kind == "duckdb") {
      found <- DBI::dbGetQuery(con, paste(
        "SELECT schema_name, table_name, estimated_size FROM duckdb_tables()",
        "WHERE NOT internal ORDER BY schema_name, table_name"
      ))
      ids <- lapply(seq_len(nrow(found)), function(i) {
        if (found$schema_name[[i]] == "main") DBI::Id(table = found$table_name[[i]])
        else DBI::Id(schema = found$schema_name[[i]], table = found$table_name[[i]])
      })
      names <- ifelse(found$schema_name == "main", found$table_name, paste0(found$schema_name, ".", found$table_name))
      # From the database's own statistics: a count(*) can scan millions.
      counts <- as.numeric(found$estimated_size)
    } else {
      names <- sort(DBI::dbListTables(con))
      names <- names[!startsWith(names, "sqlite_")]
      ids <- lapply(names, function(n) DBI::Id(table = n))
      counts <- NULL
    }
    total <- length(names)
    keep <- seq_len(min(total, max_tables))
    tables <- lapply(keep, function(i) {
      quoted <- DBI::dbQuoteIdentifier(con, ids[[i]])
      head <- DBI::dbGetQuery(con, sprintf("SELECT * FROM %s LIMIT %d", quoted, rows))
      types <- DBI::dbGetQuery(con, sprintf("SELECT * FROM %s LIMIT 0", quoted))
      columns <- if (kind == "duckdb") {
        info <- DBI::dbGetQuery(con, sprintf(
          "SELECT column_name, data_type FROM duckdb_columns() WHERE table_name = %s AND schema_name = %s ORDER BY column_index",
          DBI::dbQuoteString(con, ids[[i]]@name[["table"]]),
          DBI::dbQuoteString(con, if ("schema" %in% names(ids[[i]]@name)) ids[[i]]@name[["schema"]] else "main")
        ))
        data.frame(name = info$column_name, type = info$data_type)
      } else {
        info <- DBI::dbGetQuery(con, sprintf("PRAGMA table_info(%s)", quoted))
        data.frame(name = info$name, type = info$type)
      }
      count <- if (!is.null(counts)) counts[[i]] else DBI::dbGetQuery(con, sprintf("SELECT count(*) AS n FROM %s", quoted))$n[[1]]
      list(name = names[[i]], columns = columns, rows = as.numeric(count), head = head)
    })
    list(tables = tables, total = total)
  }, args = list(path = normalizePath(path, mustWork = TRUE), kind = kind, rows = rows, max_tables = max_tables),
  timeout = timeout)
}

#' Whether an error says another process holds the file: a run writing it
#' @noRd
database_locked <- function(message) {
  grepl("being used by another process|could not set lock|conflicting lock|database is locked", message, ignore.case = TRUE)
}

#' A database file's view: its tables, each a fold with its columns and
#' first rows. Marked `tb_retry` when a run holds the file, so its section
#' is built again when the run ends.
#' @noRd
database_file_view <- function(path, read = read_database_tables) {
  kind <- database_kind(path)
  if (is.null(kind)) return(NULL)
  if (is.na(kind)) return(database_locked_note("database"))
  label <- c(duckdb = "DuckDB", sqlite = "SQLite")[[kind]]
  missing <- database_packages[[kind]][!vapply(database_packages[[kind]], rlang::is_installed, logical(1))]
  if (length(missing)) {
    return(shiny::tags$p(class = "tb-preview-note", sprintf(
      "A %s database. To see its tables, install %s: install.packages(%s)", label,
      paste(missing, collapse = " and "), deparse(missing)
    )))
  }
  found <- tryCatch(read(path, kind), error = function(e) e)
  if (inherits(found, "error")) {
    message <- conditionMessage(found)
    if (inherits(found, "callr_timeout_error")) {
      message <- sprintf("Reading its tables took over %d s.", database_timeout)
    } else if (database_locked(paste(message, conditionMessage(found$parent %||% found)))) {
      return(database_locked_note(paste(label, "database")))
    } else if (!is.null(found$parent)) {
      message <- conditionMessage(found$parent)
    }
    return(shiny::tags$p(class = "tb-preview-note", sprintf("A %s database. Its tables couldn't be read: %s", label, message)))
  }
  tables <- found$tables
  shiny::tagList(
    shiny::tags$p(class = "tb-table-caption", sprintf(
      "A %s database, read-only: %s%s.", label, count_label(found$total, "table"),
      if (found$total > length(tables)) sprintf(", the first %d shown", length(tables)) else ""
    )),
    shiny::tags$div(class = "tb-database-tables", lapply(seq_along(tables), function(i) {
      database_table_fold(tables[[i]], open = i == 1)
    }))
  )
}

# A file a run holds: marked to be built again when the run ends.
database_locked_note <- function(what) {
  note <- shiny::tags$p(class = "tb-preview-note tb-database-locked", sprintf(
    "A %s. The running pipeline holds this file: its tables show after the run.", what
  ))
  structure(note, tb_retry = TRUE)
}

# One table: its name, columns and row count, opening to its first rows.
database_table_fold <- function(table, open = FALSE) {
  rows <- if (is.na(table$rows)) "" else paste0(", ", count_label(table$rows, "row"))
  columns <- paste(sprintf("%s %s", table$columns$name, tolower(table$columns$type)), collapse = ", ")
  head <- table$head
  for (column in names(head)) {
    if (!is.atomic(head[[column]])) head[[column]] <- vapply(head[[column]], function(v) paste(format(v), collapse = ", "), "")
  }
  shiny::tags$details(
    class = "tb-database-table", open = if (open) NA,
    shiny::tags$summary(shiny::tags$code(table$name), sprintf(" %s%s", count_label(nrow(table$columns), "column"), rows)),
    shiny::tags$p(class = "tb-table-caption", columns),
    if (nrow(head)) {
      shiny::tagList(
        if (!is.na(table$rows) && table$rows > nrow(head)) {
          shiny::tags$p(class = "tb-table-caption", sprintf("The first %d rows.", nrow(head)))
        },
        preview_table(head, defaultPageSize = database_rows, showPageSizeOptions = FALSE)
      )
    } else {
      shiny::tags$p(class = "tb-preview-note", "No rows.")
    }
  )
}
