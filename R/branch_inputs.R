#' A pattern's branches and what each mapped: `targets::tar_branches()`
#'
#' Given the pattern (the manifest's, as text), targets reads only the store.
#' Without it, targets runs the script to find the pattern, in a process
#' where `tar_path_script()` isn't this script: one that finds its files from
#' there fails (#570).
#' @param name The pattern's name.
#' @param pattern Its pattern as text, as `tar_manifest()` gives it, or NA.
#' @return A data frame, or NULL if targets can't tell.
#' @noRd
pattern_grid <- function(name, pattern = NA, script = config_get("script"),
                         store = config_get("store")) {
  args <- list(name = as.symbol(name), store = store)
  if (length(pattern) == 1 && !is.na(pattern) && nzchar(pattern)) {
    args$pattern <- str2lang(pattern)
  } else {
    args$script <- script
  }
  tryCatch(as.data.frame(do.call(targets::tar_branches, args)), error = function(e) NULL)
}

#' Which slices of which upstream targets a branch ran on
#'
#' `tar_branches()` names, for each branch of a pattern, the branch or slice
#' of each target it maps: a hash for a slice of a stem, like the branch's
#' own. `tar_meta()` keeps every target's `children` in order, so a name's
#' place there is the slice's number.
#' @param branches `tar_branches(name)`: a data frame, the pattern's own
#'   column first, then one per upstream target.
#' @param branch The branch's name.
#' @param meta `tar_meta(fields = c("type", "children", "bytes"))`.
#' @return A list per upstream target: `input`, `type` (`"pattern"` or
#'   `"stem"`), `index` and `n`, the slice's number and how many there are,
#'   `bytes`, what reading it takes (the branch, or the whole stem), and its
#'   `format` and `repository`, where `meta` has them;
#'   `NULL` if the branch isn't in `branches`.
#' @noRd
branch_inputs <- function(branches, branch, meta) {
  if (is.null(branches) || ncol(branches) < 2 || !branch %in% branches[[1]]) return(NULL)
  row <- branches[branches[[1]] == branch, , drop = FALSE][1, ]
  lapply(names(branches)[-1], function(input) {
    at <- match(input, meta$name)
    children <- if (!is.na(at) && "children" %in% names(meta)) meta$children[[at]] else NULL
    type <- if (!is.na(at) && "type" %in% names(meta)) meta$type[[at]] else NA_character_
    read <- if (identical(type, "pattern")) match(row[[input]], meta$name) else at
    list(
      input = input,
      type = type,
      index = match(row[[input]], children),
      n = length(children[!is.na(children)]),
      bytes = if (!is.na(read) && "bytes" %in% names(meta)) meta$bytes[[read]] else NA_real_,
      format = if (!is.na(read) && "format" %in% names(meta)) meta$format[[read]] else NA_character_,
      repository = if (!is.na(read) && "repository" %in% names(meta)) meta$repository[[read]] else NA_character_
    )
  })
}

#' The R code that reads one slice of a target
#'
#' A pattern's branch reads as such; a stem's slice is cut as targets cuts
#' it for its `iteration`: an element, a data frame's or matrix's row, a
#' list's element, or a group (`tar_group`).
#' @param input An element of branch_inputs().
#' @param iteration The upstream target's iteration.
#' @param store The store, if not the default.
#' @noRd
slice_code <- function(input, iteration = "vector", store = NULL) {
  read <- read_code(input$input, store)
  i <- input$index
  if (identical(input$type, "pattern")) {
    return(read_code(input$input, store, paste("branches =", i)))
  }
  if (is.null(iteration) || is.na(iteration)) iteration <- "vector"
  switch(iteration,
    list = sprintf("%s[[%d]]", read, i),
    group = sprintf("subset(%s, tar_group == sort(unique(tar_group))[%d])", read, i),
    # As targets slices it: an element, or a data frame's or matrix's row.
    # vctrs comes with targets.
    sprintf("vctrs::vec_slice(%s, %d)", read, i)
  )
}

#' A branch's inputs as the code that cuts each one's slice
#'
#' What reproducing a branch without its workspace loads (#332).
#' @inheritParams branch_inputs
#' @param meta tar_meta() with `type`, `children`, `bytes` and `iteration`.
#' @param store The store, if not the default.
#' @return Named by input, slice_code() for each; `NULL` when a slice can't
#'   be known: the pipeline changed since it ran, or a slice is gone.
#' @noRd
branch_slices <- function(branches, branch, meta, store = NULL) {
  inputs <- branch_inputs(branches, branch, meta)
  if (is.null(inputs) || any(vapply(inputs, function(input) is.na(input$index), logical(1)))) return(NULL)
  iteration <- function(name) if ("iteration" %in% names(meta)) meta$iteration[match(name, meta$name)]
  stats::setNames(
    vapply(inputs, function(input) slice_code(input, iteration(input$input), store), character(1)),
    vapply(inputs, `[[`, character(1), "input")
  )
}

#' The Inputs section's content: each input's slice, with its code and a
#' few printed lines
#'
#' @param inputs branch_inputs(), or `NULL`.
#' @param iterations Named: each target's iteration (target_settings()).
#' @param read A function of R code, giving its value, or `NULL` not to
#'   read: only what fits the preview's size limit is read.
#' @noRd
branch_inputs_ui <- function(inputs, iterations = character(), store = NULL, read = NULL,
                             limit = preview_bytes_limit()) {
  if (is.null(inputs)) return(shiny::p(class = "tb-preview-note", "Its inputs aren't known: targets can't tell which slices it ran on, as when its pattern changed since it ran."))
  if (!length(inputs)) return(shiny::p(class = "tb-preview-note", "It maps no other target."))
  shiny::tagList(lapply(inputs, function(input) {
    what <- if (identical(input$type, "pattern")) "branch" else "slice"
    if (is.na(input$index)) {
      return(shiny::tags$p(shiny::tags$code(input$input, .noWS = "after"), sprintf(": its %s isn't stored any more.", what)))
    }
    code <- slice_code(input, unname(iterations[input$input]), store)
    # As the preview: never a file target's files over the project's, and no
    # download without being asked (#674). The code to read it shows either way.
    unread <- if (preview_writes_files(input)) {
      "Not read: reading it would write its files over the project's."
    } else if (preview_in_cloud(input)) {
      "Not read: it may download from its repository."
    }
    printed <- if (!is.null(read) && is.null(unread) && !is.na(input$bytes) && input$bytes <= limit) {
      tryCatch(printed_text(read(code), max_lines = 8), error = function(e) paste("Not read:", conditionMessage(e)))
    }
    shiny::tags$div(
      class = "tb-branch-input",
      shiny::tags$p(shiny::tags$code(input$input, .noWS = "after"), sprintf(", %s %d of %d", what, input$index, input$n)),
      code_block("Its value", "slice", code),
      if (!is.null(printed)) shiny::tags$pre(class = "tb-branch-input-value", printed),
      if (!is.null(unread)) shiny::tags$p(class = "tb-preview-note", unread)
    )
  }))
}

#' The Inputs section of a branch, closed: filled when opened (srcjs/actions.js)
#' @noRd
branch_inputs_section <- function(branch, ns = identity) {
  if (is.null(branch)) return(NULL)
  fold("Inputs", class = "tb-command tb-fold-muted tb-branch-inputs", `data-tb-output` = ns("inputs")) |>
    send_on_click(ns("inputs_open"), branch)
}
