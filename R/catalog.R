#' The catalog: every target's stored value, in one table (#380)
#'
#' One row per target the graph draws, built or not, never a function or a
#' global; a pattern's branches folded into its row: their sizes and build
#' times summed, the latest build, how many. What it reads from: the
#' targets upstream (made from) and downstream (used by), as the graph's
#' edges give them.
#' @param nodes The graph's nodes (`tar_visnetwork()$x$nodes`): `id`,
#'   `type`, `status`, and `description` where known.
#' @param edges The graph's edges: `from`, `to`.
#' @param meta The metadata (`tar_meta()`), or NULL before the first run.
#' @return A data frame: `name`, `description`, `format`, `repository`,
#'   `bytes`, `built` (POSIXct), `seconds`, `status`, `branches` (NA for a
#'   stem), `made_from`, `used_by` and `path`.
#' @noRd
catalog_table <- function(nodes, edges = NULL, meta = NULL) {
  nodes <- nodes[!nodes$type %in% c("function", "object"), , drop = FALSE]
  ids <- as.character(nodes$id)
  column <- function(df, col, na = NA) if (col %in% names(df)) df[[col]] else rep(na, NROW(df))
  meta <- if (NROW(meta)) as.data.frame(meta) else NULL
  # Each target's own record; none yet: a row of NAs each.
  own <- if (!is.null(meta)) meta[match(ids, meta$name), , drop = FALSE] else data.frame(row.names = seq_along(ids))
  branches <- if (!is.null(meta) && "parent" %in% names(meta)) meta[!is.na(meta$parent) & meta$parent %in% ids, , drop = FALSE]
  fold <- function(col, f) {
    vapply(ids, function(id) {
      values <- branches[[col]][branches$parent == id]
      if (length(values) && !all(is.na(values))) as.numeric(f(values, na.rm = TRUE)) else as.numeric(column(own, col)[ids == id])
    }, numeric(1), USE.NAMES = FALSE)
  }
  n_branches <- vapply(ids, function(id) sum(branches$parent == id), integer(1), USE.NAMES = FALSE)
  # The graph's edges between targets only, when it also draws functions.
  edges <- edges[edges$from %in% ids & edges$to %in% ids, , drop = FALSE]
  linked <- function(id, from, to) paste(sort(unique(edges[[from]][edges[[to]] == id])), collapse = ", ")
  paths <- column(own, "path", list(NULL))
  shows_path <- column(own, "format") %in% c("file", "url") | !column(own, "repository") %in% c(NA, "local")
  out <- data.frame(
    name = ids,
    description = as.character(column(nodes, "description")),
    format = as.character(column(own, "format")),
    repository = as.character(column(own, "repository")),
    bytes = if (is.null(meta)) NA_real_ else fold("bytes", sum),
    built = if (is.null(meta)) as.POSIXct(NA) else as.POSIXct(fold("time", max), origin = "1970-01-01"),
    seconds = if (is.null(meta)) NA_real_ else fold("seconds", sum),
    status = as.character(column(nodes, "status")),
    branches = ifelse(n_branches > 0, n_branches, NA_integer_),
    made_from = vapply(ids, linked, "", from = "from", to = "to", USE.NAMES = FALSE),
    used_by = vapply(ids, linked, "", from = "to", to = "from", USE.NAMES = FALSE),
    path = vapply(seq_along(ids), function(i) {
      if (isTRUE(shows_path[i])) paste(unlist(paths[[i]]), collapse = ", ") else ""
    }, ""),
    stringsAsFactors = FALSE
  )
  rownames(out) <- NULL
  out
}
