#' Whether code reads a database
#'
#' DBI's reads and its connection (unless the code only connects to write,
#' db_writes()), dbplyr's `tbl(con, ...)` and sqltargets' `tar_sql()`, from
#' the code's text: static, nothing runs.
#' @param code Code, as text.
#' @return TRUE or FALSE, one per element.
#' @noRd
db_reads <- function(code) {
  code <- ifelse(is.na(code), "", code)
  calls <- "(^|[^A-Za-z0-9_.])(dbGetQuery|dbReadTable|dbSendQuery|dbListTables|tar_sql)\\s*\\("
  lazy <- "(^|[^A-Za-z0-9_.])tbl\\s*\\(\\s*[A-Za-z.][A-Za-z0-9_.]*\\s*,"
  connects <- grepl("(^|[^A-Za-z0-9_.])dbConnect\\s*\\(", code) &
    !vapply(code, function(x) NROW(db_writes(x)) > 0, logical(1), USE.NAMES = FALSE)
  grepl(calls, code) | grepl(lazy, code) | connects
}

#' The script's functions some code calls, by name: static, from its text
#' @noRd
functions_called <- function(code, names) {
  words <- regmatches(code, gregexpr("[A-Za-z.][A-Za-z0-9._]*(?=\\s*\\()", code, perl = TRUE))[[1]]
  intersect(words, names)
}

#' The targets that read a database and have no change check (#299, item 6)
#'
#' targets hashes a target's command, not the database's rows: when a table
#' changes, a target that reads it still looks up to date. A target reads a
#' database when its command does, or a function it calls, at any depth. It
#' has a change check with `cue = tar_cue(mode = "always")`, a tarchetypes
#' rule that reruns it (`tar_age()`, `tar_force()`, `tar_change()`,
#' cue_rules()) or a file target among its inputs.
#' shortcut: any file input counts as tracking the database, since a reader
#'   of a tracked database file reruns when it changes; tell them apart by the
#'   file's extension if a reader of a CSV input turns out to need the hint.
#' @param manifest `tar_manifest()`: `name`, `command`, `format`, `cue_mode`.
#' @param edges The graph's edges: `from`, `to`.
#' @param rules cue_rules(), or NULL.
#' @param functions function_definitions().
#' @return The targets' names.
#' @noRd
db_unchecked <- function(manifest, edges, rules, functions) {
  if (is.null(manifest) || !NROW(manifest)) return(character())
  called <- function(code) functions_called(code, functions$name)
  # A function reads a database if it does, or one it calls does.
  reading <- functions$name[db_reads(functions$code)]
  repeat {
    more <- functions$name[!functions$name %in% reading &
                             vapply(functions$code, function(code) any(called(code) %in% reading), logical(1))]
    if (!length(more)) break
    reading <- c(reading, more)
  }
  command <- as.character(manifest$command)
  reads <- db_reads(command) | vapply(command, function(code) any(called(code) %in% reading), logical(1))
  column <- function(name) if (name %in% names(manifest)) as.character(manifest[[name]]) else rep(NA_character_, nrow(manifest))
  rerun <- if (!is.null(rules) && NROW(rules)) rules$name[rules$rule %in% c("age", "force", "change")]
  files <- manifest$name[column("format") %in% c("file", "file_fast")]
  tracked <- edges$to[edges$from %in% files]
  checked <- column("cue_mode") %in% "always" | manifest$name %in% c(rerun, tracked)
  manifest$name[reads & !checked]
}

#' The hint for a target that reads a database: targets can't see its
#' tables change, and the change checks that can (#299, item 6)
#'
#' @param name The target.
#' @param built When it last built, or NA.
#' @param command Its command, put in the snippets when short; NULL for a
#'   placeholder.
#' @return A tag.
#' @noRd
db_change_ui <- function(name, built = NA, command = NULL) {
  command <- if (length(command) == 1 && !is.na(command) && nchar(command) <= 120 && !grepl("\n", command)) {
    command
  } else {
    "<its command>"
  }
  since <- if (length(built) == 1 && !is.na(built)) {
    sprintf(" since it was built (%s)", format(built, "%Y-%m-%d %H:%M"))
  } else {
    ""
  }
  # One argument a line: the pane is narrow.
  call <- function(fn, ...) paste0(fn, "(\n  ", paste(c(...), collapse = ",\n  "), "\n)")
  snippets <- list(
    "Rerun when a cheap query's value changes" = call(
      "tarchetypes::tar_change", name, command,
      "change = DBI::dbGetQuery(db_connect(), \"SELECT max(modified_at) FROM <table>\")"
    ),
    "Or rerun once a day" = call("tarchetypes::tar_age", name, command, "age = as.difftime(1, units = \"days\")"),
    "Or rerun every time, for a cheap query" = call("tar_target", name, command, "cue = tar_cue(mode = \"always\")"),
    "Or, for a local database file, track the file and read it from there" =
      call("tar_target", "db_file", "\"<path>.duckdb\"", "format = \"file\"")
  )
  pane_card(
    "It reads a database", "database", class = "tb-db-change", variant = "neutral",
    shiny::div(
      class = "card-body",
      shiny::p(sprintf(
        "targets can't see this table change in the database: its rows may have changed%s, and it still looks up to date. To rerun when they do, add a change check.",
        since
      )),
      shiny::p(
        class = "text-muted small",
        "A cheap check: max() of a modified-at column, a log table's last change, a row count with max() of a key, or a table hash where the database has one."
      ),
      shiny::tags$details(
        shiny::tags$summary("Add a change check"),
        unname(Map(function(title, code) code_block(title, "snippet", code), names(snippets), unname(snippets)))
      )
    )
  )
}
