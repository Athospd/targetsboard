#' Which targets function runs the pipeline (#162)
#'
#' `targets::tar_make()`, unless the script sets up future
#' (`future::plan()`) or clustermq (`options(clustermq.scheduler = )`): then
#' `tar_make_future()` or `tar_make_clustermq()`, which targets keeps for
#' projects set up for them (crew is its newer way). Read from the script's
#' calls, never by running it, and not inside the functions it defines.
#'
#' Their `workers`: `options(targetsboard.workers = )`, else a literal
#' `workers =` in the `plan()` call, else 1.
#' @param script Path to the targets script.
#' @return `list(fun, workers)`: the function's name, and its workers (NULL
#'   for `tar_make()`).
#' @noRd
run_maker <- function(script) {
  exprs <- tryCatch(parse(script, keep.source = FALSE), error = function(e) NULL, warning = function(w) NULL)
  found <- NULL
  workers <- NULL
  # A function's body isn't the script's.
  walk_calls(exprs, skip_functions = TRUE, function(x, name) {
    if (name == "plan" && is.null(found)) {
      found <<- "tar_make_future"
      w <- drop_empty(as.list(x)[-1])$workers
      if (is.numeric(w) && length(w) == 1 && !is.na(w)) workers <<- as.integer(w)
    }
    if (name == "options" && "clustermq.scheduler" %in% names(x) && is.null(found)) {
      found <<- "tar_make_clustermq"
    }
  })
  if (is.null(found)) return(list(fun = "tar_make", workers = NULL))
  option <- getOption("targetsboard.workers")
  if (!is.null(option)) workers <- as.integer(option)
  list(fun = found, workers = workers %||% 1L)
}

# "tar_make_future(), 2 workers", or NULL for tar_make().
run_maker_label <- function(maker) {
  if (is.null(maker) || identical(maker$fun, "tar_make")) return(NULL)
  paste0(maker$fun, "(), ", maker$workers, if (maker$workers == 1) " worker" else " workers")
}
