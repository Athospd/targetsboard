#' Start values for the board's switches, as options (#636)
#'
#' One rule for every switch: `options(targetsboard.<switch> = )` sets its
#' value when the board starts. The switch still works during the session,
#' and a change isn't written back to the option. `tar_board(targets_only = )`
#' wins over its option; otherwise an option wins over what the browser or
#' the store remembers. Read and checked in your session, so a bad value
#' errors before the board starts, as `board_theme_option()` does.
#'
#' @return A list of `keep_going`, `stop_at_warnings`, `targets_only`,
#'   `mode`, `costs`, `legend` and `sidebar`, each NULL when its option isn't
#'   set.
#' @noRd
board_switches <- function() {
  flag <- function(x) rlang::is_bool(x)
  one_of <- function(...) function(x) rlang::is_string(x) && x %in% c(...)
  check <- function(name, ok, what) {
    value <- getOption(paste0("targetsboard.", name))
    if (is.null(value) || ok(value)) return(value)
    rlang::abort(sprintf("`targetsboard.%s` must be %s.", name, what), call = NULL)
  }
  list(
    keep_going = check("keep_going", flag, "TRUE or FALSE"),
    stop_at_warnings = check("stop_at_warnings", flag, "TRUE or FALSE"),
    targets_only = check("targets_only", flag, "TRUE or FALSE"),
    mode = check("mode", one_of("light", "dark"), '"light" or "dark"'),
    costs = check("costs", function(x) is.character(x) && !anyNA(x) && all(x %in% c("time", "size")),
                  '`character()`, "time", "size" or both'),
    legend = check("legend", flag, "TRUE or FALSE"),
    sidebar = check("sidebar", one_of("open", "collapsed"), '"open" or "collapsed"')
  )
}

# The switches set, as options for the board's own process (tar_board()).
switch_options <- function(switches = board_switches()) {
  set <- Filter(Negate(is.null), switches)
  # None set: list(), not one name for nothing (paste0() of NULL).
  if (!length(set)) return(list())
  stats::setNames(set, paste0("targetsboard.", names(set)))
}

# The start values the page applies itself, before what the browser
# remembers (srcjs: StatusLegend.js, actions.js), or NULL when none is set.
# The mode goes through the theme module (theme_ui(), theme_server()).
switch_start_script <- function(switches = board_switches()) {
  start <- Filter(Negate(is.null), list(
    costs = if (!is.null(switches$costs)) list(times = "time" %in% switches$costs, sizes = "size" %in% switches$costs),
    legend = switches$legend,
    sidebar = switches$sidebar
  ))
  if (!length(start)) return(NULL)
  shiny::tags$script(shiny::HTML(paste0("window.tbStart = ", jsonlite::toJSON(start, auto_unbox = TRUE), ";")))
}

# The run modes an option turned on, for tar_board()'s note.
switch_run_modes <- function(switches = board_switches()) {
  c(
    if (isTRUE(switches$keep_going)) "keep going after errors",
    if (isTRUE(switches$stop_at_warnings)) "stop at warnings"
  )
}
