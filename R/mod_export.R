# Export from the board (#309): a button under the run controls opens a
# dialog: which targets, the size cap, an estimate and the R code. Export
# builds tar_board_export()'s page in a background process, with Cancel;
# then the browser saves it.

# Each target's values by size, from the store's metadata: a stem's own
# record, or the sum of a pattern's branches.
# @return `list(bytes, branches, cloud, custom)`: bytes and branch count by
#   target, and the targets the page never includes, as export_value() has
#   it: those read by the store's custom code, and the others in a cloud
#   bucket.
export_sizes <- function(meta, names) {
  if (is.null(meta) || !nrow(meta) || !length(names)) {
    return(list(bytes = numeric(), branches = integer(), cloud = character(), custom = character()))
  }
  parent <- if ("parent" %in% names(meta)) meta$parent else NA
  rows <- meta[(meta$name %in% names & meta$type %in% "stem") | parent %in% names, , drop = FALSE]
  owner <- ifelse(rows$type %in% "branch", parent[match(rows$name, meta$name)], rows$name)
  # One branch, or the pattern's own record, leaves the whole pattern out (#677).
  runs_code <- custom_code_rows(meta)
  custom <- intersect(owner, c(meta$name[runs_code], if (length(parent) == nrow(meta)) parent[runs_code]))
  list(
    bytes = c(tapply(as.numeric(rows$bytes %||% 0), owner, sum, na.rm = TRUE)),
    branches = c(tapply(rows$type %in% "branch", owner, sum)),
    cloud = setdiff(owner[rows$repository %in% c("aws", "gcp")], custom),
    custom = custom
  )
}

#' What an export would hold, from the store's metadata
#' @param meta `tar_meta(targets_only = TRUE)`, or NULL.
#' @param names The targets whose values to include.
#' @param max_bytes The export's cap on one value.
#' @return `list(n, bytes, cloud, custom, over)`: the targets, the size of
#'   the values that go in, and how many are left out for being in the cloud,
#'   read by custom code or over the cap.
#' @noRd
export_estimate <- function(meta, names, max_bytes) {
  sizes <- export_sizes(meta, names)
  bytes <- sizes$bytes
  never <- c(sizes$cloud, sizes$custom)
  over <- setdiff(names(bytes)[bytes > max_bytes], never)
  kept <- setdiff(names(bytes), c(never, over))
  list(n = length(names), bytes = sum(bytes[kept]), cloud = length(sizes$cloud), custom = length(sizes$custom), over = length(over))
}

#' What the size cap leaves out, biggest first (#376)
#'
#' A pattern is one row, its branches summed. The copies of a `tar_map()`
#' template are one row too: their total, and the biggest copy as what the
#' cap must reach to bring them all back.
#' @inheritParams export_estimate
#' @param family Each target's `tar_map()` family by name, or NA
#'   (map_families()).
#' @param max_rows The rows to list; the rest are counted.
#' @return `list(targets, rows, more, more_below, next_kept, cloud, custom)`: how
#'   many targets are left out; `rows` a data frame of `name`, `bytes`, `need`
#'   (what the cap must reach), `n` (its branches or copies) and `copies`
#'   (whether a `tar_map()` family); how many more rows, all at most `more_below` bytes;
#'   `next_kept`, the biggest value kept as `list(name, bytes)`, or NULL; and
#'   how many targets are in the cloud, and how many read by custom code.
#' @noRd
export_left_out <- function(meta, names, max_bytes, family = NULL, max_rows = 50) {
  sizes <- export_sizes(meta, names)
  local <- sizes$bytes[!names(sizes$bytes) %in% c(sizes$cloud, sizes$custom)]
  over <- local[local > max_bytes]
  kept <- local[local <= max_bytes]
  fam <- unname(family[names(over)] %||% rep(NA_character_, length(over)))
  group <- ifelse(is.na(fam), names(over), fam)
  rows <- data.frame(
    name = unique(group),
    bytes = as.numeric(tapply(over, group, sum)[unique(group)]),
    need = as.numeric(tapply(over, group, max)[unique(group)]),
    stringsAsFactors = FALSE
  )
  rows$copies <- rows$name %in% fam
  rows$n <- ifelse(rows$copies, as.integer(table(group)[rows$name]),
                   unname(sizes$branches[rows$name] %||% 0L))
  rows <- rows[order(-rows$need, rows$name), , drop = FALSE]
  rownames(rows) <- NULL
  more <- max(0L, nrow(rows) - max_rows)
  list(
    targets = length(over),
    rows = utils::head(rows, max_rows),
    more = more,
    more_below = if (more) rows$need[[max_rows]],
    next_kept = if (length(kept)) list(name = names(kept)[which.max(kept)], bytes = max(kept)),
    cloud = length(sizes$cloud),
    custom = length(sizes$custom)
  )
}

# The cap, in MB, that just keeps a value of `bytes`: 142.3 MB gives 143.
export_limit_mb <- function(bytes) ceiling(bytes / 1e6)

# The folded list of what the cap leaves out; a row sets the cap above it.
export_left_out_list <- function(left, max_bytes, input_id) {
  row <- function(..., class = "") shiny::tags$div(class = paste("list-group-item d-flex justify-content-between gap-3 py-1 px-2", class), ...)
  size <- function(bytes) shiny::tags$span(class = "tb-export-size text-end", format_bytes(bytes))
  rows <- left$rows
  shiny::tags$div(
    class = "list-group list-group-flush tb-export-left-list",
    lapply(seq_len(nrow(rows)), function(i) {
      mb <- export_limit_mb(rows$need[[i]])
      shiny::tags$button(
        type = "button", class = "list-group-item list-group-item-action d-flex justify-content-between gap-3 py-1 px-2",
        title = sprintf("Set the limit to %d MB", mb), `data-mb` = mb,
        onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'})", input_id, mb),
        shiny::tags$span(rows$name[[i]], if (rows$n[[i]] > 1) {
          shiny::tags$span(class = "text-body-secondary ms-1", count_label(rows$n[[i]], if (rows$copies[[i]]) "copy" else "branch",
                                                                      if (rows$copies[[i]]) "copies" else "branches"))
        }),
        size(rows$bytes[[i]])
      )
    }),
    if (left$more) row(class = "text-body-secondary", sprintf("and %d more, under %s", left$more, format_bytes(left$more_below))),
    shiny::tags$div(class = "list-group-item text-center text-body-secondary py-1 px-2 tb-export-limit",
                    paste("limit", format_bytes(max_bytes))),
    if (!is.null(left$next_kept)) {
      row(class = "opacity-50", shiny::tags$span(left$next_kept$name, shiny::tags$span(class = "text-body-secondary ms-1", "(next kept)")),
          size(left$next_kept$bytes))
    },
    if (left$cloud) row(class = "opacity-50", sprintf("%d in the cloud, never included", left$cloud)),
    if (left$custom) row(class = "opacity-50", sprintf("%d read by custom code, never included", left$custom))
  )
}

#' The R code of an export
#' @noRd
export_code <- function(file, names, max_bytes, all = FALSE) {
  args <- c(
    deparse1(file),
    if (!all) paste0("names = c(", paste(vapply(names, name_code, character(1)), collapse = ", "), ")"),
    if (max_bytes != 10e6) paste0("max_bytes = ", format(max_bytes, scientific = TRUE))
  )
  paste0("targetsboard::tar_board_export(", paste(args, collapse = ", "), ")")
}

#' Builds the page in a background process
#' @return The callr process.
#' @noRd
export_start <- function(args) {
  callr::r_bg(
    function(args) do.call(targetsboard::tar_board_export, c(args, list(callr_function = NULL))),
    args = list(args = args), supervise = TRUE
  )
}

export_ui <- function(id) {
  shiny::actionButton(shiny::NS(id, "open"), "Export", icon = shiny::icon("download"), class = "tb-rail-view",
                      title = "Export: save the board as one HTML page, with its values")
}

#' @param board Reactive: the graph the board draws, for its targets.
#' @param selected Reactive: the selected targets, or NULL.
#' @param running Reactive: whether a run is going.
#' @param tar_meta Reactive: the store's metadata.
#' @param script Reactive: the script the board draws.
#' @param start Starts a build: `export_start()`, replaced in tests.
#' @noRd
export_server <- function(id, board, selected, running, tar_meta, script, start = export_start) {
  shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns
    job <- shiny::reactiveVal(NULL)
    built <- shiny::reactiveVal(NULL) # the page, once built
    file_name <- function() paste0(basename(getwd()), "-board-", format(Sys.Date()), ".html")

    chosen <- shiny::reactive({
      all <- board_targets(board()$x$nodes)
      if (identical(input$which, "selected")) intersect(selected(), all) else all
    })
    max_bytes <- shiny::reactive(max(0, input$max_mb %||% 10) * 1e6)

    shiny::observeEvent(input$open, {
      built(NULL)
      picked <- length(selected())
      shiny::showModal(shiny::modalDialog(
        title = shiny::tagList(shiny::icon("download"), "Export the board"),
        shiny::tags$p("One HTML page: the graph, and each target's value. It opens in any browser, without R."),
        shiny::radioButtons(ns("which"), "Values of", inline = TRUE, choices = c(
          "The targets on the board" = "board",
          stats::setNames("selected", sprintf("The %d selected", picked))
        )[c(TRUE, picked > 0)]),
        shiny::numericInput(ns("max_mb"), "Leave out a value larger than (MB)", value = 10, min = 0, step = 1, width = "18rem"),
        # Static, so it stays open while the list under it updates.
        shiny::conditionalPanel("output.left_n > 0", ns = ns, fold(
          shiny::textOutput(ns("left_label"), inline = TRUE),
          shiny::uiOutput(ns("left_out")),
          class = "tb-fold-muted tb-export-left-out small mb-3"
        )),
        shiny::uiOutput(ns("summary")),
        footer = shiny::uiOutput(ns("footer"), inline = TRUE),
        size = "l"
      ))
    })

    left_out <- shiny::reactive({
      ids <- chosen()
      family <- stats::setNames(map_families(ids, tar_map_templates(script())), ids)
      export_left_out(tar_meta(), ids, max_bytes(), family)
    })
    output$left_n <- shiny::renderText(left_out()$targets)
    shiny::outputOptions(output, "left_n", suspendWhenHidden = FALSE)
    output$left_label <- shiny::renderText(paste(count_label(left_out()$targets, "value"), "left out for size"))
    output$left_out <- shiny::renderUI(export_left_out_list(left_out(), max_bytes(), ns("raise")))
    shiny::observeEvent(input$raise, shiny::updateNumericInput(session, "max_mb", value = input$raise))

    output$summary <- shiny::renderUI({
      names <- chosen()
      est <- export_estimate(tar_meta(), names, max_bytes())
      left_out <- c(
        if (est$cloud) sprintf("%d in the cloud", est$cloud),
        if (est$custom) sprintf("%d read by custom code", est$custom),
        if (est$over) sprintf("%d over the cap", est$over)
      )
      shiny::tagList(
        shiny::tags$p(paste0(
          sprintf("%s, about %s of values", count_label(est$n, "target"), format_bytes(est$bytes)),
          if (length(left_out)) paste0("; not included: ", and_list(left_out)), "."
        )),
        if (isTRUE(running())) shiny::tags$p(class = "text-warning", "A run is going: the page shows the store as it is now."),
        shiny::tags$p(class = "text-muted", shiny::icon("lock"), "The page holds your data's values: share it as you would that data."),
        code_block("The same, in R", "export", export_code(file_name(), names, max_bytes(), all = !identical(input$which, "selected")))
      )
    })

    output$footer <- shiny::renderUI({
      if (!is.null(job())) {
        return(shiny::tagList(
          shiny::tags$span(class = "me-2", shiny::icon("spinner", class = "fa-spin"), "Building the page..."),
          shiny::actionButton(ns("cancel"), "Cancel")
        ))
      }
      shiny::tagList(
        shiny::modalButton("Close"),
        if (is.null(built())) {
          shiny::actionButton(ns("build"), "Export", class = "btn-primary", disabled = if (!length(chosen())) NA)
        } else {
          shiny::downloadButton(ns("save"), paste("Save", file_name()), class = "btn-primary")
        }
      )
    })

    shiny::observeEvent(input$build, {
      shiny::req(is.null(job()), length(chosen()))
      out <- tempfile("targetsboard_export_", fileext = ".html")
      args <- list(file = out, names = chosen(), script = script(), max_bytes = max_bytes())
      job(list(out = out, process = start(args)))
    })
    shiny::observeEvent(input$cancel, {
      j <- job()
      shiny::req(j)
      j$process$kill()
      job(NULL)
    })
    shiny::observe({
      j <- job()
      shiny::req(j)
      if (j$process$is_alive()) return(shiny::invalidateLater(500))
      error <- tryCatch({
        j$process$get_result()
        NULL
      }, error = function(e) cli::ansi_strip(conditionMessage(e$parent %||% e)))
      job(NULL)
      if (is.null(error) && file.exists(j$out)) {
        built(j$out)
      } else {
        shiny::showNotification(paste("The export failed:", error %||% "it wrote no page."), type = "error", duration = NULL)
      }
    })

    output$save <- shiny::downloadHandler(
      filename = function() file_name(),
      content = function(file) file.copy(built(), file, overwrite = TRUE),
      contentType = "text/html"
    )
  })
}
