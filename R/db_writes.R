#' What some code writes to a database (#299, item 9)
#'
#' Read from the parsed code, nothing runs: DBI's `dbWriteTable()`,
#' `dbAppendTable()` and `dbCreateTable()`, dbplyr's `copy_to()`, and
#' `dbExecute()` or `dbSendStatement()` with a statement that writes
#' (`CREATE`, `INSERT`, `UPDATE`, `DELETE`, `DROP`, `MERGE`, `TRUNCATE`,
#' `ALTER`, or duckdb's `COPY ... TO` a file). A table or a database is
#' named when the code has it as a literal; NA otherwise.
#' shortcut: the database is the one `dbConnect()` literal in the same code,
#'   not followed through a connection made elsewhere (a global, another
#'   target); follow it if writers' databases turn out mostly unnamed.
#' @param code Code, as text: one string.
#' @return A data frame: `table`, `db`, `file` (what `COPY ... TO` writes).
#' @noRd
db_writes <- function(code) {
  none <- data.frame(table = character(), db = character(), file = character())
  if (length(code) != 1 || is.na(code)) return(none)
  exprs <- tryCatch(parse(text = code, keep.source = FALSE), error = function(e) NULL)
  rows <- list()
  dbs <- character()
  add <- function(table = NA_character_, file = NA_character_) {
    rows[[length(rows) + 1]] <<- data.frame(table = table, db = NA_character_, file = file)
  }
  walk_calls(exprs, function(call, name) {
    switch(name,
      dbWriteTable = , dbAppendTable = , dbCreateTable = {
        args <- matched_args(call, function(conn, name, value, ...) NULL)
        add(table_literal(args$name))
      },
      copy_to = {
        args <- matched_args(call, function(dest, df, name, ...) NULL)
        add(if (is.null(args$name) && is.name(args$df)) as.character(args$df) else table_literal(args$name))
      },
      dbExecute = , dbSendStatement = {
        sql <- literal_strings(matched_args(call, function(conn, statement, ...) NULL)$statement)
        if (!length(sql)) return(add())
        write <- sql_write(sql[[1]])
        if (!is.null(write)) add(write[["table"]], write[["file"]])
      },
      dbConnect = {
        args <- matched_args(call, function(drv, ...) NULL)
        path <- args$dbdir %||% args$dbname %||% Filter(Negate(is.null), args[names(args) == ""])[1][[1]]
        if (is.character(path) && length(path) == 1) dbs <<- c(dbs, path)
      }
    )
  })
  if (!length(rows)) return(none)
  out <- do.call(rbind, rows)
  if (length(unique(dbs)) == 1) out$db <- dbs[[1]]
  out
}

# A call's arguments, matched to `definition`'s; the empty ones dropped.
matched_args <- function(call, definition) {
  matched <- tryCatch(as.list(match.call(definition, call, expand.dots = TRUE))[-1], error = function(e) list())
  keep <- vapply(matched, function(a) !(is.name(a) && !nzchar(as.character(a))), logical(1))
  matched[keep]
}

# The string literals in some code, in order.
literal_strings <- function(x) {
  if (is.character(x)) return(x)
  if (!is.call(x)) return(character())
  out <- character()
  for (a in as.list(x)[-1]) if (!missing(a)) out <- c(out, literal_strings(a))
  out
}

# A table's name: a literal, or the `table` of DBI::Id(), else NA.
table_literal <- function(x) {
  if (is.call(x) && call_name(x) == "Id") {
    args <- matched_args(x, function(...) NULL)
    if (is.character(args$table)) return(args$table)
  }
  strings <- literal_strings(x)
  if (length(strings)) strings[[length(strings)]] else NA_character_
}

# A statement's table, or file for COPY ... TO; NULL if it doesn't write.
sql_write <- function(sql) {
  sql <- trimws(sql)
  copy <- regmatches(sql, regexec("(?i)^COPY\\s.*?\\sTO\\s+'([^']+)'", sql, perl = TRUE))[[1]]
  if (length(copy)) return(c(table = NA_character_, file = copy[[2]]))
  if (!grepl("(?i)^(CREATE|INSERT|UPDATE|DELETE|DROP|MERGE|TRUNCATE|ALTER)\\b", sql, perl = TRUE)) return(NULL)
  pattern <- paste0(
    "(?i)^(?:CREATE(?:\\s+OR\\s+REPLACE)?(?:\\s+TEMP(?:ORARY)?)?\\s+(?:TABLE|VIEW)(?:\\s+IF\\s+NOT\\s+EXISTS)?",
    "|INSERT(?:\\s+OR\\s+\\w+)?\\s+INTO|UPDATE|DELETE\\s+FROM|DROP\\s+(?:TABLE|VIEW)(?:\\s+IF\\s+EXISTS)?",
    "|MERGE\\s+INTO|TRUNCATE(?:\\s+TABLE)?|ALTER\\s+TABLE)\\s+([^\\s(;,]+)"
  )
  table <- regmatches(sql, regexec(pattern, sql, perl = TRUE))[[1]]
  c(table = if (length(table)) gsub("[\"`]|\\[|\\]", "", table[[2]]) else NA_character_, file = NA_character_)
}

#' What each target writes: its command's writes, and those of the script's
#' functions it calls, at any depth
#' @param manifest `tar_manifest()`: `name`, `command`.
#' @param functions function_definitions().
#' @return A named list of db_writes() data frames, the writers only, each
#'   with a `tracked` column: the file target that tracks its database's
#'   file, or NA.
#' @noRd
target_db_writes <- function(manifest, functions) {
  if (is.null(manifest) || !NROW(manifest)) return(list())
  own <- stats::setNames(lapply(functions$code, db_writes), functions$name)
  calls <- stats::setNames(lapply(functions$code, functions_called, functions$name), functions$name)
  reached <- function(code) {
    found <- functions_called(code, functions$name)
    repeat {
      more <- setdiff(unlist(calls[found]), found)
      if (!length(more)) return(found)
      found <- c(found, more)
    }
  }
  writes <- lapply(as.character(manifest$command), function(code) {
    do.call(rbind, c(list(db_writes(code)), unname(own[reached(code)])))
  })
  names(writes) <- manifest$name
  writes <- Filter(NROW, writes)
  tracked <- tracked_files(manifest)
  lapply(writes, function(w) {
    w$tracked <- unname(tracked[match(file_key(w$db), file_key(names(tracked)))])
    w
  })
}

# The file targets whose command is a literal path: their names, by path.
tracked_files <- function(manifest) {
  if (!"format" %in% names(manifest)) return(character())
  files <- manifest[manifest$format %in% c("file", "file_fast"), , drop = FALSE]
  paths <- vapply(as.character(files$command), function(code) {
    value <- tryCatch(str2lang(code), error = function(e) NULL)
    if (is.character(value) && length(value) == 1) value else NA_character_
  }, character(1))
  stats::setNames(files$name, paths)[!is.na(paths)]
}

# A path as the same file compares: "./work.duckdb" is "work.duckdb". The
# "./" goes first: on Linux, normalizePath() keeps a file that doesn't exist
# as written.
file_key <- function(path) {
  path <- gsub("(^|/)(\\./)+", "\\1", gsub("\\", "/", path, fixed = TRUE))
  ifelse(is.na(path), NA_character_, normalizePath(path, winslash = "/", mustWork = FALSE))
}

#' A value that only marks a write: TRUE, NULL or one number (a row count)
#' @noRd
write_marker <- function(x) is.null(x) || isTRUE(x) || (is.numeric(x) && length(x) == 1 && is.null(dim(x)))

#' The Value pane's card: what the target writes, and the hint when its value
#' only marks the write
#' @param writes db_writes().
#' @param marker Whether its value is write_marker().
#' @noRd
db_writes_ui <- function(writes, marker = FALSE) {
  code <- function(x) paste0("`", x, "`")
  lines <- unique(ifelse(
    !is.na(writes$file), paste("Copies to", code(writes$file)),
    ifelse(is.na(writes$table), ifelse(is.na(writes$db), "Writes to a database", paste("Writes to", code(writes$db))),
           paste0("Writes table ", code(writes$table), ifelse(is.na(writes$db), "", paste(" to", code(writes$db)))))
  ))
  tracked <- if ("tracked" %in% names(writes)) unique(writes[!is.na(writes$tracked), c("db", "tracked")]) else data.frame()
  pane_card(
    "It writes to a database", "database", class = "tb-db-writes", variant = "neutral",
    shiny::div(
      class = "card-body",
      shiny::tags$ul(class = "list-unstyled mb-0", lapply(lines, function(line) shiny::tags$li(backticks_html(line)))),
      lapply(seq_len(nrow(tracked)), function(i) {
        shiny::p(class = "tb-db-writes-tracked small mt-2 mb-0", backticks_html(sprintf(
          "`%s` tracks `%s` with `format = \"file\"`: every write here changes it, so its readers rerun once more on the next run.",
          tracked$tracked[[i]], tracked$db[[i]]
        )))
      }),
      if (marker) {
        shiny::p(class = "tb-db-writes-hint text-muted small mt-2 mb-0", backticks_html(paste(
          "targets tracks the value, not the table: when the table changes, nothing here reruns.",
          "Return something that identifies what was written (the table name and a row count or a hash),",
          "or, for a local database, track its file with `format = \"file\"`."
        )))
      }
    )
  )
}
