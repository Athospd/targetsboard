#' SQL files and sqltargets queries, offline (#299, item 3)
#'
#' sqltargets' `.sql` files say how they connect in their first line
#' (`-- !preview conn=DBI::dbConnect(...)`) and which targets they read in
#' comments (`-- targets::tar_load(table1)`). The board shows both above the
#' SQL: the connection with anything that looks like a credential masked,
#' and the comments' targets as the query's inputs. A `tar_sql()` target's
#' Command tab adds its query: the file, its params and the SQL. Nothing
#' connects.
#' @noRd
NULL

# The header lines read for a connection and inputs.
sql_header_lines <- 200

#' A `.sql` file's connection code and inputs, from its comments
#' @return A list: `connection` (the code, masked, or NULL) and `inputs`
#'   (target names).
#' @noRd
sql_header <- function(path) {
  lines <- tryCatch(readLines(path, n = sql_header_lines, warn = FALSE), error = function(e) character())
  comments <- sub("^\\s*--\\s*", "", lines[grepl("^\\s*--", lines)])
  conn <- grep("^!preview\\s+conn\\s*=", comments, value = TRUE)
  connection <- if (length(conn)) mask_credentials(trimws(sub("^!preview\\s+conn\\s*=\\s*", "", conn[[1]])))
  loads <- grep("tar_(load|read)\\s*\\(", comments, value = TRUE)
  inputs <- unique(unlist(lapply(loads, function(line) {
    call <- tryCatch(str2lang(line), error = function(e) NULL)
    if (is.null(call)) return(character())
    # tar_load(a), tar_load(c(a, b)), tar_read("a"): its arguments' names;
    # not the function's, which targets::tar_load would give all.vars().
    args <- as.list(call)[-1]
    c(unlist(lapply(args, all.vars)), unlist(Filter(is.character, args)))
  })))
  list(connection = connection, inputs = inputs)
}

#' Code with its credentials masked: a string given to an argument named
#' like a password, token, secret or key, and a password in a URL
#' (`user:secret@host`). Where it reads them from (`Sys.getenv("PW")`) stays:
#' that's no secret, and says where to look.
#' @noRd
mask_credentials <- function(code) {
  names <- "password|passwd|pwd|pass|token|secret|api_?key|key|auth|credentials?"
  code <- gsub(sprintf("(\\b(%s)\\s*=\\s*)(\"[^\"]*\"|'[^']*')", names), "\\1\"***\"", code, ignore.case = TRUE, perl = TRUE)
  gsub("(://[^:/@\\s\"']+:)[^@\\s\"']+@", "\\1***@", code, perl = TRUE)
}

#' A `.sql` file: its connection and inputs, when it names them, then the SQL
#' @noRd
sql_file_view <- function(path) {
  header <- sql_header(path)
  fact <- function(label, value) {
    if (length(value)) shiny::tags$span(shiny::tags$strong(paste0(label, ": ")), shiny::tags$code(paste(value, collapse = ", ")))
  }
  shiny::tagList(
    if (!is.null(header$connection) || length(header$inputs)) {
      shiny::tags$p(class = "tb-preview-facts tb-sql-facts", fact("Connection", header$connection), fact("Inputs", header$inputs))
    },
    # Masked here too: the header line is in the SQL.
    text_file_view(path, "sql", transform = mask_credentials)
  )
}

#' A `tar_sql()` target's query, from its command:
#' `sqltargets::tar_sql_exec(args = list(path = "q.sql", params = ...), ...)`
#' @return A list: `path` and `params` (code, or NULL), or NULL when the
#'   command isn't one.
#' @noRd
tar_sql_query <- function(command) {
  call <- tryCatch(str2lang(command), error = function(e) NULL)
  # As text: quote(sqltargets::...) would read to R CMD check as a use of
  # sqltargets, which the board doesn't need.
  if (!is.call(call) || !identical(deparse(call[[1]]), "sqltargets::tar_sql_exec")) return(NULL)
  args <- call$args
  if (!is.call(args) || !is.character(args$path) || length(args$path) != 1) return(NULL)
  params <- args$params
  empty <- is.null(params) || identical(params, quote(list())) || (is.list(params) && !length(params))
  list(path = args$path, params = if (!empty) paste(deparse(params, width.cutoff = 80), collapse = "\n"))
}

#' A target's Command tab: its command and, for a `tar_sql()` target, its
#' query
#' @noRd
command_and_query_ui <- function(command) {
  query <- if (length(command) == 1 && !is.na(command)) tar_sql_query(command)
  shiny::tagList(
    command_ui(command),
    if (!is.null(query)) {
      shiny::tags$div(
        class = "tb-sql-query",
        shiny::tags$p(class = "text-muted tb-code-title", "Its query, from ", shiny::tags$code(query$path), copy_path_button(query$path)),
        if (!is.null(query$params)) code_block("Its params, filled in when it runs", "params", query$params),
        if (file.exists(query$path)) {
          sql_file_view(query$path)
        } else {
          shiny::tags$p(class = "tb-preview-note", sprintf("The file isn't at %s.", query$path))
        }
      )
    }
  )
}
