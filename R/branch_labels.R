#' Readable branch labels: a branch by its input (#479)
#'
#' A branch's name is its pattern's plus a hash. For a `map()` pattern,
#' branch i ran on slice i of the pattern's first variable, so that slice,
#' when it is short (a file's base name, a string, a number, a date), says
#' which branch it is. Read from the metadata and, for a small value in a
#' plain format, the value itself; the script never runs.
#' @noRd
NULL

# Values read for labels: up to this size, in a format with no custom code.
branch_label_bytes <- 1e6
branch_label_formats <- c("rds", "qs")

#' The first variable a pattern maps over
#' @param pattern The pattern's expression as text, e.g. `"map(files)"`, as
#'   tar_manifest() gives it.
#' @return The variable's name, or NULL: no pattern, not a `map()` (a
#'   `cross()` pairs slices otherwise), or not a plain name.
#' @noRd
pattern_input <- function(pattern) {
  if (is.null(pattern) || length(pattern) != 1 || is.na(pattern) || !nzchar(pattern)) return(NULL)
  call <- tryCatch(str2lang(pattern), error = function(e) NULL)
  if (!is.call(call) || !identical(call[[1]], as.symbol("map")) || length(call) < 2) return(NULL)
  first <- call[[2]]
  if (is.symbol(first)) as.character(first)
}

#' A short text for a value, or NA when it isn't short
#'
#' A length-one string, number, factor, logical or date; a path shows as its
#' base name.
#' @noRd
short_label <- function(value, width = 40L) {
  if (is.list(value) && !is.data.frame(value) && length(value) == 1) value <- value[[1]]
  ok <- is.atomic(value) && length(value) == 1 && !is.na(value) && is.null(dim(value)) &&
    (is.character(value) || is.numeric(value) || is.factor(value) || is.logical(value) || inherits(value, c("Date", "POSIXt")))
  if (!isTRUE(ok)) return(NA_character_)
  text <- if (is.character(value) && grepl("[/\\\\]", value)) basename(value) else format(value)
  if (nchar(text) > width) text <- paste0(substr(text, 1, width - 3L), "...")
  text
}

#' Each branch's label, in the pattern's branch order
#' @param name The pattern's name.
#' @param manifest tar_manifest(), with `name` and `pattern`.
#' @param meta tar_meta(): `name`, `type`, `format`, `path`, `children`,
#'   `bytes`, `repository`.
#' @param read A function of a target's name, its value: reads only when
#'   it's small and plain.
#' @return A character vector, one per branch (NA when not short), or NULL
#'   when no branch can have a label.
#' @noRd
branch_labels <- function(name, manifest, meta, read = function(name) targets::tar_read_raw(name)) {
  if (is.null(manifest) || is.null(meta) || !"pattern" %in% names(manifest)) return(NULL)
  input <- pattern_input(manifest$pattern[match(name, manifest$name)])
  at <- match(c(name, input %||% NA_character_), meta$name)
  if (is.null(input) || anyNA(at)) return(NULL)
  n <- length(meta$children[[at[[1]]]])
  row <- meta[at[[2]], , drop = FALSE]
  field <- function(f) if (f %in% names(row)) row[[f]][[1]]
  slices <- if (identical(field("type"), "pattern")) {
    kids <- meta[match(row$children[[1]], meta$name), , drop = FALSE]
    if (identical(field("format"), "file")) {
      vapply(kids$path, function(p) if (length(p)) p[[1]] else NA_character_, "")
    } else if (plain_and_small(row, sum(kids$bytes, na.rm = TRUE))) {
      as.list(tryCatch(read(row$name), error = function(e) NULL))
    }
  } else if (plain_and_small(row, field("bytes"))) {
    # A stem: targets maps over a file target only when it's a pattern.
    value <- tryCatch(read(row$name), error = function(e) NULL)
    if (is.atomic(value) || (is.list(value) && !is.data.frame(value))) as.list(value)
  }
  if (length(slices) != n) return(NULL) # the pipeline changed since, or rows of a data frame
  labels <- vapply(slices, short_label, "", USE.NAMES = FALSE)
  if (all(is.na(labels))) NULL else labels
}

plain_and_small <- function(row, bytes) {
  format <- if ("format" %in% names(row)) row$format[[1]] else "rds"
  repository <- if ("repository" %in% names(row)) row$repository[[1]] else "local"
  isTRUE(format %in% branch_label_formats) && isTRUE(repository %in% c("local", NA)) &&
    isTRUE(!is.na(bytes) && bytes <= branch_label_bytes)
}

#' The labels of a pattern's branches, worked out once per change to its
#' input or its branches
#' @return A function of a pattern's name: its branch_labels(), or NULL.
#' @noRd
branch_labeller <- function(manifest, meta, cache, read = function(name) targets::tar_read_raw(name)) {
  # Now, not on the first label: called in a reactive, `manifest()` and the
  # metadata are its dependencies only if read here.
  force(manifest)
  force(meta)
  # Pending before the board has read the script: its branches show by
  # number until then, and the canvas says so (#527).
  structure(pending = is.null(manifest), function(name) {
    if (is.null(meta) || is.null(manifest)) return(NULL)
    input <- pattern_input(manifest$pattern[match(name, manifest$name)])
    at <- match(name, meta$name)
    if (is.null(input) || is.na(at)) return(NULL)
    key <- paste(c(name, meta$data[match(input, meta$name)], meta$children[[at]]), collapse = "|")
    known <- cache[[name]]
    if (!identical(known$key, key)) {
      known <- list(key = key, labels = branch_labels(name, manifest, meta, read))
      cache[[name]] <- known
    }
    known$labels
  })
}

#' Branches named as the board shows them: the pattern and the branch's
#' label, joined by a middle dot (`post_fuse`, `404.rmd`), where it has one
#' (#479)
#' @param names Target names, branches or not.
#' @param meta `tar_meta()`: `name`, `parent`, `children`.
#' @param labels branch_labeller(), or NULL.
#' @return A character vector along `names`: NA for a target that isn't a
#'   labelled branch.
#' @noRd
branch_display_names <- function(names, meta, labels) {
  out <- rep(NA_character_, length(names))
  if (is.null(labels) || is.null(meta) || !all(c("parent", "children") %in% names(meta))) return(out)
  parent <- meta$parent[match(names, meta$name)]
  for (pattern in unique(parent[!is.na(parent)])) {
    found <- labels(pattern)
    if (!length(found)) next
    at <- which(parent %in% pattern)
    label <- found[match(names[at], meta$children[[match(pattern, meta$name)]])]
    out[at] <- ifelse(is.na(label), NA_character_, paste(pattern, intToUtf8(183L), label))
  }
  out
}
