#' What a stored value is, when it is dead once stored (#299, item 5)
#'
#' A database connection, a connection pool or an arrow object holds an
#' external pointer, which saveRDS() stores as a null one: read back, the
#' value is dead, and a target that reads it from the store fails. Known from
#' the value's class alone: no connection is opened. Base R only, in
#' `baseenv()`: the poller runs it in its own process (poller_why()).
#' @param x A value read from the store, where every pointer is null.
#' @return "a database connection", "a connection pool", "an arrow object",
#'   or NA.
#' @noRd
dead_value_kind <- function(x) {
  # DBI's classes are S4: inherits() follows their superclasses once the
  # class's package is loaded (not run).
  package <- attr(class(x), "package")
  if (isS4(x) && is.character(package) && length(package) == 1) requireNamespace(package, quietly = TRUE)
  if (inherits(x, "DBIConnection")) return("a database connection")
  if (inherits(x, "Pool")) return("a connection pool")
  if (inherits(x, "ArrowObject")) return("an arrow object")
  NA_character_
}
environment(dead_value_kind) <- baseenv()

#' Why a dead value is a problem, and the fixes, for Problems and the Value pane
#'
#' The fixes are the skill's (targets-gotchas.md).
#' @param name The target.
#' @param kind dead_value_kind()'s.
#' @noRd
dead_value_message <- function(name, kind) {
  fix <- if (identical(kind, "an arrow object")) {
    "Open it inside each target that uses it (arrow::open_dataset()), and return data or a file path instead."
  } else {
    paste(
      "Open the connection inside each target that uses it: a function such as db_connect(), closed with on.exit().",
      "For many targets, tarchetypes::tar_hook_before() adds both to each command;",
      "in one command, withr::with_db_connection() opens and closes it.",
      "Return data or a file instead."
    )
  }
  sprintf(
    "%s is %s: it won't survive being stored, so targets that read it from the store will fail. %s",
    name, kind, fix
  )
}

#' The targets whose stored value is dead, for the Problems tab
#'
#' @param dead The poller's `dead` (poller_why()): `name`, `parent`, `data`
#'   and `kind`, NA when the value is fine.
#' @return `name` (a branch's pattern), `kind` and `global` (FALSE), one row per target, or
#'   NULL.
#' @noRd
dead_targets <- function(dead) {
  if (is.null(dead) || !NROW(dead)) return(NULL)
  dead <- dead[!is.na(dead$kind), ]
  if (!nrow(dead)) return(NULL)
  dead$name <- ifelse(!is.na(dead$parent), dead$parent, dead$name)
  dead <- dead[!duplicated(dead$name), c("name", "kind")]
  dead$global <- FALSE
  rownames(dead) <- NULL
  dead
}

#' The globals that are connections, for the Problems tab (#299, item 7)
#'
#' @param globals The poller's `globals` (poller_why()), each with `dead`.
#' @return `name`, `kind` and `global` (TRUE), one row per global, or NULL.
#' @noRd
dead_globals <- function(globals) {
  kind <- vapply(globals, function(g) if (is.character(g$dead) && length(g$dead) == 1) g$dead else NA_character_, character(1))
  kind <- kind[!is.na(kind)]
  if (!length(kind)) return(NULL)
  data.frame(name = names(kind), kind = unname(kind), global = TRUE)
}

#' Why a global that is a connection is a problem, and the fixes
#'
#' It works for the targets, but opens on every read of the script, and
#' parallel workers get it dead. The fixes are the skill's
#' (targets-gotchas.md).
#' @param name The global.
#' @param kind dead_value_kind()'s.
#' @noRd
dead_global_message <- function(name, kind) {
  sprintf(paste(
    "%s is %s made when the script is read: every tar_make(), tar_outdated() and board refresh opens a new one,",
    "and parallel workers get it dead.",
    "Make it inside the targets that use it, with a function: get_con <- function() DBI::dbConnect(...),",
    "closed with on.exit(). For many targets, tarchetypes::tar_hook_before() adds both to each command."
  ), name, kind)
}
