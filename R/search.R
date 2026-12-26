#' What the board searches: one row per target and field (#381)
#'
#' Everything cheap that the board already holds: the name, description,
#' status, type and kind; the command, and the code of the functions the
#' target uses; its inputs and outputs; and from the metadata its format,
#' repository, error and warnings. Never a value's contents.
#'
#' @param nodes The graph's nodes (`tar_visnetwork()$x$nodes`): `id`, and
#'   `label`, `type`, `status`, `description` where known.
#' @param network The full network, functions included: `vertices` (`name`,
#'   `type`) and `edges` (`from`, `to`), as the poller reads it, or NULL.
#' @param commands target_commands(): commands by name, or NULL.
#' @param functions function_definitions(): `name` and `code`, or NULL.
#' @param kinds target_kinds(): kinds by name, or NULL.
#' @param meta The metadata (`tar_meta()`), or NULL.
#' @param branch_labels branch_labeller(), or NULL: a pattern is found by
#'   its branches' labels too, e.g. `404.rmd` (#479).
#' @return A data frame: `name`, `field` (as shown: "command", "function
#'   clean_rows"), `group` (what a prefix picks: "name", "code", "error",
#'   "format", ...) and `text`.
#' @noRd
search_index <- function(nodes, network = NULL, commands = NULL, functions = NULL, kinds = NULL, meta = NULL,
                         branch_labels = NULL) {
  rows <- list()
  add <- function(name, field, group, text) {
    keep <- !is.na(text) & nzchar(text)
    if (any(keep)) rows[[length(rows) + 1]] <<- data.frame(name = name[keep], field = field, group = group, text = text[keep])
  }
  column <- function(df, col) if (col %in% names(df)) as.character(df[[col]]) else rep(NA_character_, NROW(df))
  ids <- as.character(nodes$id)
  add(ids, "name", "name", ids)
  add(ids, "description", "description", column(nodes, "description"))
  add(ids, "status", "status", column(nodes, "status"))
  add(ids, "type", "type", column(nodes, "type"))
  if (length(kinds)) add(names(kinds), "kind", "kind", unname(as.character(kinds)))
  if (length(commands)) add(names(commands), "command", "code", unname(as.character(commands)))

  edges <- network$edges
  if (NROW(edges)) {
    for (id in ids) {
      add(id, "inputs", "inputs", paste(edges$from[edges$to == id], collapse = ", "))
      add(id, "outputs", "outputs", paste(edges$to[edges$from == id], collapse = ", "))
    }
    # The code of each function a target uses directly.
    fns <- functions[functions$name %in% network$vertices$name[network$vertices$type %in% "function"], , drop = FALSE]
    used <- edges[edges$from %in% fns$name & edges$to %in% ids, , drop = FALSE]
    for (i in seq_len(nrow(used))) {
      add(used$to[i], paste("function", used$from[i]), "code", fns$code[fns$name == used$from[i]][1])
    }
  }

  if (NROW(meta)) {
    meta <- meta[meta$name %in% ids, , drop = FALSE]
    add(meta$name, "format", "format", column(meta, "format"))
    add(meta$name, "repository", "repository", repository_name(column(meta, "repository")))
    add(meta$name, "error", "error", column(meta, "error"))
    add(meta$name, "warnings", "error", column(meta, "warnings"))
    if (!is.null(branch_labels)) {
      for (pattern in meta$name[meta$type %in% "pattern"]) {
        found <- branch_labels(pattern)
        add(pattern, "branches", "branches", paste(found[!is.na(found)], collapse = ", "))
      }
    }
  }
  out <- do.call(rbind, c(list(data.frame(name = character(), field = character(), group = character(), text = character())), rows))
  rownames(out) <- NULL
  out
}

# What a prefix ("code:") searches; a field's own name works too.
search_prefixes <- c(
  code = "code", command = "code", error = "error", warning = "error", warnings = "error",
  format = "format", repository = "repository", repo = "repository", status = "status",
  type = "type", kind = "kind", name = "name", description = "description",
  input = "inputs", inputs = "inputs", output = "outputs", outputs = "outputs",
  branch = "branches", branches = "branches"
)

#' The hits of a query in the search index
#'
#' Plain text searches every field, ignoring case; a prefix such as `code:`,
#' `error:` or `format:` searches its fields only. A target is listed
#' once, by its best match: its name, then its inputs or outputs, command,
#' a function's code, an error, the rest.
#' @param index search_index().
#' @param query What was typed.
#' @param width Characters of context around a match in `snippet`.
#' @return A data frame: `name`, `field` and `snippet`, the text around the
#'   match on one line, and `also`, the other fields it matched ("" if none);
#'   no rows for an empty query.
#' @noRd
search_hits <- function(index, query, width = 60) {
  none <- data.frame(name = character(), field = character(), snippet = character())
  query <- trimws(query %||% "")
  prefix <- regmatches(query, regexec("^([A-Za-z]+):\\s*(.*)$", query))[[1]]
  groups <- NULL
  if (length(prefix) == 3 && tolower(prefix[2]) %in% names(search_prefixes)) {
    groups <- search_prefixes[[tolower(prefix[2])]]
    query <- prefix[3]
  }
  if (!nzchar(query) || !NROW(index)) return(none)
  if (!is.null(groups)) index <- index[index$group %in% groups, , drop = FALSE]
  at <- regexpr(tolower(query), tolower(index$text), fixed = TRUE)
  hits <- index[at > 0, , drop = FALSE]
  at <- at[at > 0]
  if (!nrow(hits)) return(none)
  snippet <- vapply(seq_len(nrow(hits)), function(i) {
    text <- hits$text[i]
    from <- max(1, at[i] - width %/% 2)
    to <- min(nchar(text), at[i] + nchar(query) + width %/% 2)
    piece <- gsub("\\s+", " ", substr(text, from, to))
    paste0(if (from > 1) "...", piece, if (to < nchar(text)) "...")
  }, character(1))
  out <- data.frame(name = hits$name, field = hits$field, snippet = snippet)
  out <- out[!duplicated(out[c("name", "field")]), , drop = FALSE]
  # One row per target (#576): its best match, then where else it matched.
  rank <- c(name = 1, inputs = 2, outputs = 2, command = 3, "function" = 4, error = 5)[sub(" .*", "", out$field)]
  rank[is.na(rank)] <- 6
  by <- order(match(out$name, unique(out$name)), rank)
  out <- out[by, , drop = FALSE]
  rank <- rank[by]
  also <- vapply(split(out$field, factor(out$name, unique(out$name))), function(f) paste(f[-1], collapse = ", "), character(1))
  first <- !duplicated(out$name)
  out <- data.frame(out[first, , drop = FALSE], also = unname(also), rank = rank[first])
  out <- out[order(out$rank, seq_len(nrow(out))), c("name", "field", "snippet", "also"), drop = FALSE]
  rownames(out) <- NULL
  out
}
