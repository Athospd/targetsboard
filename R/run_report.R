# The last run, as a report (#634): headless, from the store's files only,
# for the exported page's header and tar_board_summary().

#' The store's last run: its summary, problems and timeline
#' @param targets The script's targets (stems and patterns).
#' @return NULL when the store has no run (no progress file), else a list of
#'   `summary` (run_summary()), `started` and `ended` (POSIXct, NA when
#'   unknown), `problems` (store_problems(), with each one's `node` on the
#'   graph: a branch's pattern) and `timeline` (run_timeline(), or NULL).
#' @noRd
last_run <- function(store, targets = character()) {
  progress <- tryCatch(targets::tar_progress(fields = c("type", "parent", "progress"), store = store), error = function(e) NULL)
  if (is.null(progress) || !nrow(progress)) return(NULL)
  meta <- read_meta(targets_only = TRUE, store = store)
  started <- run_started(store)
  # The progress file's last write: the run's last news, as the board reads it.
  ended <- file.mtime(file.path(store, "meta", "progress"))
  # A target's node on the graph: a branch's is its pattern.
  node_of <- function(names) {
    parent <- if (!is.null(meta) && "parent" %in% names(meta)) meta$parent[match(names, meta$name)] else NA
    ifelse(is.na(parent), names, parent)
  }
  problems <- store_problems(if (length(targets)) targets, store = store)
  problems$node <- node_of(problems$name)
  # shortcut: lanes packed as with crew (the board does so until it reads the
  # script); pass crew from the script's controllers if one-lane runs matter.
  timeline <- run_timeline(meta, progress, if (!is.na(started)) format(started, "%Y-%m-%d %H:%M:%OS3", tz = "UTC"))
  if (!is.null(timeline)) timeline$bars$node <- node_of(timeline$bars$name)
  list(
    summary = run_summary(progress, targets, started = started, ended = ended, meta = meta),
    started = started, ended = ended, problems = problems, timeline = timeline
  )
}

# How the run ended, in a word.
run_outcome <- function(summary) {
  c(done = "completed", errored = "errored", stopped = "stopped")[[run_state(summary)]]
}

run_time_text <- function(x) if (is.na(x)) "an unknown time" else format(x, "%Y-%m-%d %H:%M:%S %Z")

#' The run's header for the exported page: the Control Panel's run summary,
#' its times, its problems (each a link to its target) and the Log tab's
#' timeline. A click on a link or a bar sends its target to
#' `tb_export_focus`, which the page turns into a focus (export_page()).
#' @param run last_run(), or NULL.
#' @noRd
run_report_tags <- function(run) {
  if (is.null(run)) return(NULL)
  problems <- run$problems
  problem_item <- function(i) {
    errored <- !is.na(problems$error[[i]])
    text <- if (errored) problems$error[[i]] else problems$warnings[[i]]
    shiny::tags$li(
      shiny::tags$button(
        type = "button", class = "btn btn-link btn-sm p-0 tb-export-problem",
        problems$name[[i]]
      ) |> send_on_click("tb_export_focus", problems$node[[i]]),
      sprintf(" %s: %s", if (errored) "errored" else "warned", first_line(text))
    )
  }
  timeline <- run$timeline
  if (!is.null(timeline)) timeline$bars$name <- timeline$bars$node
  shiny::tags$details(
    class = "tb-export-run", open = NA,
    shiny::tags$summary(sprintf("The last run: %s", run_outcome(run$summary))),
    shiny::tags$div(
      class = "tb-export-run-body",
      run_summary_tags(run$summary),
      shiny::tags$p(class = "text-muted small", sprintf(
        "Started %s, ended %s.", run_time_text(run$started), run_time_text(run$ended)
      )),
      if (nrow(problems)) {
        shiny::tagList(
          shiny::tags$h6("Problems"),
          shiny::tags$ul(class = "tb-export-problems", lapply(seq_len(nrow(problems)), problem_item))
        )
      },
      if (!is.null(timeline)) timeline_tags(timeline, input_id = "tb_export_focus")
    )
  )
}

first_line <- function(text) {
  line <- strsplit(cli::ansi_strip(text %||% ""), "\n", fixed = TRUE)[[1]]
  if (length(line)) line[[1]] else ""
}

#' A Markdown summary of the last run
#'
#' A few lines of Markdown about the store's last run: how it ended, when
#' and how long it took, its counts, the targets that errored or warned with
#' the first line of their message, and the slowest targets. In GitHub
#' Actions, write it to `Sys.getenv("GITHUB_STEP_SUMMARY")` to show it on
#' the run's page. It reads only the store's metadata and progress files:
#' never a value.
#'
#' @inheritParams tar_board_export
#' @param file Where to write it: `""`, the default, prints it; a file
#'   path appends to that file, as GitHub's step summary expects.
#' @param slowest How many of the slowest targets to list.
#' @return The Markdown, invisibly, or `NULL` when the store has no run.
#' @examples
#' \donttest{
#' targets::tar_dir({
#'   targets::tar_script(
#'     list(targets::tar_target(x, 1:10), targets::tar_target(y, sum(x))),
#'     ask = FALSE
#'   )
#'   targets::tar_make(reporter = "silent")
#'   tar_board_summary()
#' })
#' }
#' @export
tar_board_summary <- function(file = "", script = targets::tar_config_get("script"),
                              store = targets::tar_config_get("store"), slowest = 5) {
  targets <- tryCatch(targets::tar_manifest(script = script, fields = "name")$name, error = function(e) character())
  run <- last_run(store, targets)
  if (is.null(run)) {
    message("No run in ", store, " yet: nothing to summarise.")
    return(invisible(NULL))
  }
  md <- run_markdown(run, slowest)
  cat(md, file = file, sep = "\n", append = nzchar(file))
  invisible(md)
}

run_markdown <- function(run, slowest = 5) {
  s <- run$summary
  counts <- c(built = s$built, skipped = s$skipped, errored = s$errored, canceled = s$canceled,
              `not reached` = s$to_go)
  counts <- counts[counts > 0 | names(counts) %in% c("built", "skipped")]
  problems <- run$problems
  bars <- run$timeline$bars
  if (!is.null(bars)) bars <- utils::head(bars[order(bars$start - bars$end), , drop = FALSE], slowest)
  c(
    sprintf("### targets run %s", run_outcome(s)),
    "",
    sprintf("Ended %s%s.", run_time_text(run$ended),
            if (!is.na(s$elapsed)) paste0(", after ", format_seconds(s$elapsed)) else ""),
    paste0(paste(counts, names(counts), collapse = ", "), "."),
    if (nrow(problems)) {
      c("", "**Problems**", "", vapply(seq_len(nrow(problems)), function(i) {
        errored <- !is.na(problems$error[[i]])
        sprintf("- `%s` %s: %s", problems$name[[i]], if (errored) "errored" else "warned",
                first_line(if (errored) problems$error[[i]] else problems$warnings[[i]]))
      }, character(1)))
    },
    if (NROW(bars)) {
      c("", "**Slowest**", "", "| Target | Time |", "|---|---|",
        sprintf("| `%s` | %s |", bars$label, vapply(bars$end - bars$start, format_seconds, character(1))))
    }
  )
}
