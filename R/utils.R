#' If x is `NULL`, return y, otherwise return x
#'
#' @param x,y Two elements to test, one potentially `NULL`
#'
#' @noRd
#'
#' @keywords internal
#' @examples
#' NULL %||% 1
"%||%" <- function(x, y){
  if (is.null(x) || length(x) == 0) {
    y
  } else {
    x
  }
}

# targets::tar_random_port(), tar_board()'s port when 8765 and the next
# are taken (board_port()), needs parallelly,
# which targets only suggests: imported so it is installed with the board.
#' @importFrom parallelly freePort
NULL

# The page's inputs, as the board reads them (#283): a value of another
# shape, from a stale or tampered page, reads as none, rather than end the
# session in an observer's error (#253).
# One name, or NULL.
input_name <- function(x) if (rlang::is_string(x) && nzchar(x)) x
# A list (an action, a click's details), or NULL.
input_list <- function(x) if (is.list(x) && length(x)) x
# One whole number (a branch, a tab), or NULL.
input_index <- function(x) {
  i <- suppressWarnings(as.integer(x))
  if (length(i) == 1 && !is.na(i)) i
}

# A named list, a JSON object even when empty: `{}`, where an empty plain
# list would be `[]`.
json_object <- function(x = list()) {
  if (length(x)) x else structure(list(), names = character())
}

#' A value read again every `ms` milliseconds
#'
#' Read from disk, say: what reads the returned reactive updates only when
#' the value differs from the last, so nothing redraws while the files stay
#' the same. `read` may read reactives: a change in them reads it at once.
#' For the Script tab and the projects of `_targets.yaml`.
#' @noRd
watch_changes <- function(read, ms = 1000, session = shiny::getDefaultReactiveDomain()) {
  value <- shiny::reactiveVal(shiny::isolate(read())) # right from the start
  shiny::observe({
    shiny::invalidateLater(ms, session)
    new <- read()
    if (!identical(new, shiny::isolate(value()))) value(new)
  })
  shiny::reactive(value())
}

# A call's arguments without its empty ones (`f(a = )`, `x[, 1]`): an empty
# one, kept in a variable, errors when that is read (#253, #283).
drop_empty <- function(args) {
  args[vapply(seq_along(args), function(i) !identical(args[[i]], quote(expr = )), logical(1))]
}

# "1 target", "1,234 targets": a count and its noun, singular for 1 (#259).
count_label <- function(n, what, plural = paste0(what, "s")) {
  paste(format(n, big.mark = ",", scientific = FALSE), if (n == 1) what else plural)
}

# Sizes and times as people read them, in one place (#400).

# A size: "1.2 MB", NULL with none.
format_bytes <- function(bytes) {
  if (is.null(bytes) || is.na(bytes)) return(NULL)
  format(structure(bytes, class = "object_size"), units = "auto", standard = "SI")
}

# A clock, ticking while a run goes: "0:42", "12:05", "1:02:09".
format_elapsed <- function(seconds) {
  if (is.na(seconds)) return(NA_character_)
  s <- round(seconds)
  h <- s %/% 3600
  m <- (s %% 3600) %/% 60
  if (h > 0) sprintf("%d:%02d:%02d", h, m, s %% 60) else sprintf("%d:%02d", m, s %% 60)
}

# A duration, a build's time in a table: "0.3 s", "42 s", "3m 05s", "1h 02m".
format_seconds <- function(seconds) {
  if (is.na(seconds)) return(NA_character_)
  if (seconds < 0.05) return("<0.1 s")
  if (seconds < 10) return(sprintf("%.1f s", seconds))
  if (seconds < 60) return(sprintf("%d s", as.integer(round(seconds))))
  s <- round(seconds)
  if (s < 3600) return(sprintf("%dm %02ds", s %/% 60, s %% 60))
  sprintf("%dh %02dm", s %/% 3600, (s %% 3600) %/% 60)
}

# An age, in a sentence: seconds rounded to their largest unit ("3 days",
# "2 minutes"), or with `exact`, a difftime in its own units ("90 seconds",
# "1 day"), as a tar_age() rule was written. Singular for 1.
format_span <- function(x, exact = FALSE) {
  if (exact) {
    n <- as.numeric(x)
    unit <- c(secs = "second", mins = "minute", hours = "hour", days = "day", weeks = "week")[[units(x)]]
  } else {
    s <- abs(as.numeric(x, units = "secs"))
    at <- findInterval(s, c(0, 60, 3600, 86400))
    n <- round(s / c(1, 60, 3600, 86400)[[at]])
    unit <- c("second", "minute", "hour", "day")[[at]]
  }
  paste(format(n, trim = TRUE), if (n == 1) unit else paste0(unit, "s"))
}

# time_left() for the Control Panel: "About 3:05+ left", or NULL with nothing
# to say.
format_time_left <- function(left) {
  if (is.null(left) || (left$seconds <= 0 && left$unknown <= 0)) return(NULL)
  if (left$seconds <= 0) return("Time left unknown: no record of its last build")
  paste0("About ", format_elapsed(left$seconds), if (left$unknown > 0) "+", " left")
}

# A file another process replaces (the poller's): on Windows, opening it at
# the moment of the rename can fail. A few short tries, then NULL (#466).
read_rds_retry <- function(path, tries = 5) {
  for (i in seq_len(tries)) {
    value <- tryCatch(readRDS(path), error = function(e) e)
    if (!inherits(value, "error")) return(value)
    if (i < tries) Sys.sleep(0.05)
  }
  NULL
}

#' A fold: a `<details>` with its title in the `<summary>` (#400, item 8)
#'
#' The board's one way to build a fold, so they look alike: `.tb-fold`.
#' `class` adds the site's own (its container's layout) or a modifier
#' where a fold really differs: `tb-fold-muted` (a secondary title, as in
#' the Value pane's commands) or `tb-fold-heading` (a section's).
#' @param title The summary's content: text or tags.
#' @param ... The body, and the `<details>`'s attributes (named).
#' @param open Whether it starts open.
#' @param class More classes.
#' @noRd
fold <- function(title, ..., open = FALSE, class = NULL) {
  shiny::tags$details(
    class = paste(c("tb-fold", class), collapse = " "),
    open = if (isTRUE(open)) NA,
    shiny::tags$summary(title),
    ...
  )
}
