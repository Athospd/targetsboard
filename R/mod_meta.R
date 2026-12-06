#' The Metadata tab: tar_meta()'s table
#'
#' `tar_meta()` as a table. A click on a row asks to show its target on the
#' board. When the graph draws functions and globals, their records too
#' (#305). Every column has a filter (#607).
#'
#' @param id The module's id.
#' @noRd
meta_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::uiOutput(ns("leftovers")),
    reactable::reactableOutput(ns("table"))
  )
}

#' @rdname meta_ui
#' @param tar_meta `tar_meta(targets_only = TRUE)`: a reactive.
#' @param script_targets Reactive: the script's targets, for the stored ones
#'   it no longer has (leftover_targets()); `NULL` until known.
#' @param board Reactive: the graph the board draws; its functions and
#'   globals, if any, bring their records into the table.
#' @param branch_labels Reactive: branch_labeller(); a branch's row reads as
#'   its input, its hash name in the tooltip (#479).
#' @return The name of the target whose row was clicked, a reactive that
#'   fires on every click, even on the same row twice.
#' @noRd
meta_server <- function(id, tar_meta, script_targets = shiny::reactive(NULL), store_others = shiny::reactive(character()),
                        board = shiny::reactive(NULL), branch_labels = shiny::reactive(NULL)) {
  stopifnot(shiny::is.reactive(tar_meta), shiny::is.reactive(script_targets), shiny::is.reactive(store_others),
            shiny::is.reactive(board), shiny::is.reactive(branch_labels))
  shiny::moduleServer(id, function(input, output, session) {
    # Stored targets the script no longer has (#112).
    # Once per change of the leftovers, not on every metadata write (#243).
    leftovers <- shiny::reactiveVal(NULL)
    shiny::observe(leftovers(leftover_targets(tar_meta(), script_targets())), priority = 1)
    output$leftovers <- shiny::renderUI(leftovers_ui(leftovers(), store_others()))

    # Whether the graph draws functions and globals: set only when it
    # changes, so each poll of the graph doesn't read the metadata again.
    not_targets <- shiny::reactiveVal(FALSE)
    shiny::observe(not_targets(any(board()$x$nodes$type %in% c("function", "object"))))
    shown <- shiny::reactive({
      shiny::req(tar_meta())
      if (!not_targets()) return(tar_meta())
      read_meta() %||% tar_meta()
    })

    table_data <- shiny::reactive({
      meta <- shown()
      meta_table_data(meta, branch_display_names(meta$name, meta, branch_labels()))
    })
    # Drawn again only when its columns change: new metadata during a run
    # goes in place (updateReactable()), so a typed filter, the sort and the
    # page stay (#607), as the graph keeps its filters (#148).
    columns_of <- shiny::reactiveVal(NULL)
    shiny::observe({
      key <- names(table_data())
      if (!identical(key, shiny::isolate(columns_of()))) columns_of(key)
    })
    output$table <- reactable::renderReactable({
      shiny::req(columns_of())
      data <- shiny::isolate(table_data())
      board_table(
        data,
        # Readable times and sizes, sorted as numbers: slowest first.
        columns = meta_columns(data),
        filterable = TRUE,
        defaultSorted = if ("seconds" %in% names(data)) list(seconds = "desc"),
        on_row_click = session$ns("row_clicked")
      )
    })
    # New data sends reactable back to page 1: keep the page it was on.
    shiny::observeEvent(table_data(), {
      page <- reactable::getReactableState("table", "page")
      reactable::updateReactable("table", data = table_data(), page = page)
    }, ignoreInit = TRUE)

    shiny::reactive(input_name(input$row_clicked))
  })
}

# The tar_meta() table's rows, with what its cells show as hidden columns
# (meta_columns()): seconds and bytes as "42 s" and "1.2 MB", and a branch
# by its input (#479), `shown`: branch_display_names() along the rows.
# Shown in the browser, so new rows can go in place of the old (#607).
meta_table_data <- function(meta, shown = NULL) {
  shown <- if (length(shown) == nrow(meta)) shown else rep(NA_character_, nrow(meta))
  if (any(!is.na(shown))) meta$.label <- shown
  if ("seconds" %in% names(meta)) {
    meta$.seconds <- vapply(meta$seconds, function(s) if (is.na(s)) "" else format_seconds(s), "")
  }
  if ("bytes" %in% names(meta)) meta$.bytes <- vapply(meta$bytes, function(b) format_bytes(b) %||% "", "")
  meta
}

# The tar_meta() table's columns (#607): every one filters as text, but a
# branch's name by its label too, and seconds and bytes as "at least" (in
# s, and MB). The hidden columns of meta_table_data() hold what cells show.
meta_columns <- function(meta) {
  hidden <- reactable::colDef(show = FALSE)
  columns <- list(name = reactable::colDef(
    filterMethod = reactable::JS(paste(
      "function(rows, columnId, filterValue) {",
      "  var q = String(filterValue).toLowerCase();",
      "  return rows.filter(function(row) {",
      "    return [row.values.name, row.values['.label']].some(function(v) {",
      "      return v != null && String(v).toLowerCase().indexOf(q) !== -1;",
      "    });",
      "  });",
      "}"
    ))
  ))
  if (".label" %in% names(meta)) {
    # Wide enough for "pattern, middle dot, label", which the default width cuts off.
    columns$name$minWidth <- 220
    columns$name$cell <- reactable::JS(paste(
      "function(cell) {",
      "  var label = cell.row['.label'];",
      "  return label ? React.createElement('span', {title: cell.value}, label) : cell.value;",
      "}"
    ))
    columns$.label <- hidden
  }
  at_least <- function(id, unit, scale) {
    reactable::colDef(
      cell = reactable::JS(sprintf("function(cell) { return cell.row['.%s']; }", id)),
      align = "right", defaultSortOrder = "desc",
      filterMethod = reactable::JS(sprintf(paste(
        "function(rows, columnId, filterValue) {",
        "  var n = parseFloat(filterValue);",
        "  if (isNaN(n)) return rows;",
        "  return rows.filter(function(row) { var v = row.values[columnId]; return v != null && v >= n * %s; });",
        "}"
      ), scale)),
      filterInput = reactable::JS(sprintf(paste(
        "function(column) {",
        "  return React.createElement('input', {",
        "    type: 'text', inputMode: 'decimal', className: 'rt-filter', placeholder: '\u2265 %s',",
        "    'aria-label': 'Filter %s, at least', value: column.filterValue || '', style: {width: '100%%'},",
        "    onChange: function(event) { column.setFilter(event.target.value || undefined); }",
        "  });",
        "}"
      ), unit, id))
    )
  }
  if ("seconds" %in% names(meta)) {
    columns$seconds <- at_least("seconds", "s", "1")
    columns$.seconds <- hidden
  }
  if ("bytes" %in% names(meta)) {
    columns$bytes <- at_least("bytes", "MB", "1e6")
    columns$.bytes <- hidden
  }
  columns
}

#' Stored targets the script no longer has
#'
#' They stay in the store until `tar_prune()` or `tar_delete()`, unseen on
#' the board. A pattern's branches count with it.
#' @param meta `tar_meta(targets_only = TRUE)`.
#' @param targets The script's targets (`tar_manifest()`'s names), or
#'   `NULL` when unknown: then there are none to tell.
#' @return A data frame: `name` and `bytes`, its branches' included,
#'   biggest first.
#' @noRd
leftover_targets <- function(meta, targets) {
  none <- data.frame(name = character(), bytes = numeric())
  if (is.null(meta) || !nrow(meta) || is.null(targets) || !"name" %in% names(meta)) return(none)
  parent <- if ("parent" %in% names(meta)) meta$parent else rep(NA_character_, nrow(meta))
  top <- ifelse(is.na(parent), meta$name, parent)
  gone <- !top %in% targets
  if (!any(gone)) return(none)
  bytes <- if ("bytes" %in% names(meta)) meta$bytes else rep(NA_real_, nrow(meta))
  sums <- tapply(bytes[gone], top[gone], function(b) sum(b, na.rm = TRUE))
  out <- data.frame(name = names(sums), bytes = as.numeric(sums))
  out <- out[order(-out$bytes, out$name), , drop = FALSE] # the biggest named first
  rownames(out) <- NULL
  out
}

#' A notice of the stored targets the script no longer has, or nothing
#'
#' With the code that removes them, to copy: the board doesn't prune.
#' @param leftovers leftover_targets().
#' @param others The other scripts loaded on this store this session (#245).
#' @noRd
leftovers_ui <- function(leftovers, others = character()) {
  n <- nrow(leftovers)
  if (!n) return(NULL)
  shiny::tags$div(
    class = "alert alert-secondary tb-leftovers d-flex align-items-center gap-2",
    role = "status",
    shiny::tags$span(sprintf(
      "%d stored target%s %s no longer in the script, %s: %s. tar_prune() removes %s from the store.",
      n, if (n == 1) "" else "s", if (n == 1) "is" else "are",
      format_bytes(sum(leftovers$bytes)) %||% "size unknown",
      describe_names(leftovers$name), if (n == 1) "it" else "them"
    ), if (length(others)) {
      paste0(" They may be another pipeline's: this store also held ", and_list(others), "'s targets this session.")
    }),
    copy_code_button("targets::tar_prune()")
  )
}
