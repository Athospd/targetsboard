#' A call's function name, as text
#'
#' `f()`, `pkg::f()` and `pkg:::f()` give `"f"`. A call of a call
#' (`f(a)(b)`, `(function(x) x)(1)`) and anything that isn't a call give
#' `""`. Base R only: the poller uses it through [walk_calls()].
#' @param x An expression.
#' @return A string.
#' @noRd
call_name <- function(x) {
  if (!is.call(x)) return("")
  head <- x[[1]]
  if (is.name(head)) return(as.character(head))
  if (is.call(head) && length(head) == 3 && is.name(head[[1]]) && as.character(head[[1]]) %in% c("::", ":::")) {
    return(as.character(head[[3]]))
  }
  ""
}
environment(call_name) <- baseenv()

#' Visit every call in some code, depth first
#'
#' The one walker of the script readers (#259): `f(call, name)` is called on
#' each call, before its arguments, with its [call_name()]. Empty arguments
#' (`x[, 1]`) are passed by (#253), and a call's head isn't visited.
#' @param exprs Parsed code: an expression vector, or a call.
#' @param f A function of the call and its name. Its value is ignored.
#' @param skip_functions Leave out the code of `function()`s, which isn't
#'   the script's own until called.
#' @return `NULL`, invisibly.
#' @noRd
walk_calls <- function(exprs, f, skip_functions = FALSE) {
  visit <- function(x) {
    if (!is.call(x)) return(invisible())
    name <- call_name(x)
    if (skip_functions && name == "function") return(invisible())
    f(x, name)
    for (arg in as.list(x)[-1]) if (!missing(arg)) visit(arg)
  }
  for (e in exprs) visit(e)
  invisible()
}
# Base R, and call_name(): sourced_paths() runs it in the poller.
environment(walk_calls) <- list2env(list(call_name = call_name), parent = baseenv())
