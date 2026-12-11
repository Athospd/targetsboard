#' The last run's timeline: one bar per target it built (#478)
#'
#' targets records when each target's build ended (`tar_meta()`'s `time`)
#' and how long its command took (`seconds`), so a bar runs from `time -
#' seconds` to `time`. The run's targets are those in the progress file
#' that completed or errored; the run starts when its main process did
#' (`tar_process()`'s `created`). Bars that overlap go on different lanes,
#' packed greedily: lanes, not workers. The time outside every bar is
#' targets' own (setup, storing values, metadata).
#' @param meta `tar_meta(targets_only = TRUE)`: `name`, `type`, `parent`,
#'   `children`, `time`, `seconds`, `warnings`.
#' @param progress `tar_progress()`: `name`, `progress`.
#' @param created The run's main process start, as `tar_process()` gives
#'   it (UTC text), or NULL.
#' @param labels A function of a pattern's name: its branches' labels
#'   (branch_labeller()), or NULL.
#' @param crew Whether the pipeline runs on crew workers. Without, a run
#'   builds one target at a time: every bar goes on one lane, whatever the
#'   two clocks say (#563).
#' @return NULL when the run built nothing; else a list: `bars`, a data
#'   frame of `name`, `label`, `start` and `end` (seconds from the run's
#'   start), `lane` and `status` ("built", "warned" or "errored");
#'   `wall`, the run's length in seconds; `outside`, the seconds no bar
#'   covers; and `lanes`.
#' @noRd
run_timeline <- function(meta, progress, created = NULL, labels = NULL, crew = TRUE) {
  needed <- c("name", "time", "seconds")
  if (is.null(meta) || is.null(progress) || !all(needed %in% names(meta)) || !NROW(progress)) return(NULL)
  ran <- progress$name[progress$progress %in% c("completed", "errored")]
  rows <- meta[meta$name %in% ran & !is.na(meta$time) & !is.na(meta$seconds), , drop = FALSE]
  if ("type" %in% names(rows)) rows <- rows[rows$type %in% c("stem", "branch"), , drop = FALSE]
  if (!nrow(rows)) return(NULL)
  end <- as.numeric(rows$time)
  start <- end - rows$seconds
  began <- suppressWarnings(as.numeric(as.POSIXct(created %||% NA_character_, tz = "UTC")))
  # tar_make() rewrites the process file, as the progress file: it's this
  # run's. Without one, the run starts with its first bar.
  if (length(began) != 1 || is.na(began) || began > min(start)) began <- min(start)
  order <- order(start, end)
  rows <- rows[order, , drop = FALSE]
  start <- start[order] - began
  end <- end[order] - began
  lane <- if (isTRUE(crew)) pack_lanes(start, end) else rep(1L, length(start))
  errored <- rows$name %in% progress$name[progress$progress %in% "errored"]
  warned <- if ("warnings" %in% names(rows)) !is.na(rows$warnings) else rep(FALSE, nrow(rows))
  list(
    bars = data.frame(
      name = rows$name,
      label = timeline_labels(rows, meta, labels),
      start = start, end = end, lane = lane,
      status = ifelse(errored, "errored", ifelse(warned, "warned", "built"))
    ),
    wall = max(end),
    outside = max(end) - covered_seconds(start, end),
    lanes = max(lane)
  )
}

#' Each bar on the first lane free when it starts
#'
#' A bar's ends come from two clocks (`time`, `seconds`): one target after
#' another can overlap by a few milliseconds on a busy machine. Up to
#' `slack` seconds of overlap is that noise, not targets running at once
#' (#492).
#' @noRd
pack_lanes <- function(start, end, slack = 0.05) {
  ends <- numeric()
  vapply(seq_along(start), function(i) {
    free <- which(ends <= start[[i]] + slack)
    lane <- if (length(free)) free[[1]] else length(ends) + 1L
    ends[lane] <<- end[[i]]
    as.integer(lane)
  }, integer(1))
}

#' How long at least one bar runs: the union of the intervals
#' @noRd
covered_seconds <- function(start, end) {
  if (!length(start)) return(0)
  o <- order(start)
  start <- start[o]
  end <- end[o]
  total <- 0
  from <- start[[1]]
  to <- end[[1]]
  for (i in seq_along(start)[-1]) {
    if (start[[i]] > to) {
      total <- total + (to - from)
      from <- start[[i]]
    }
    to <- max(to, end[[i]])
  }
  total + (to - from)
}

#' A bar's name as the canvas shows it: a branch by its input when it's
#' short (#479), else its pattern and number
#' @noRd
timeline_labels <- function(rows, meta, labels = NULL) {
  parent <- if ("parent" %in% names(rows)) rows$parent else rep(NA_character_, nrow(rows))
  shown <- branch_display_names(rows$name, meta, labels)
  vapply(seq_len(nrow(rows)), function(i) {
    pattern <- parent[[i]]
    if (!is.na(shown[[i]])) return(shown[[i]])
    if (is.na(pattern)) return(rows$name[[i]])
    at <- match(pattern, meta$name)
    kids <- if (!is.na(at) && "children" %in% names(meta)) meta$children[[at]]
    number <- match(rows$name[[i]], kids)
    # targets writes a pattern's children when it finishes: until then, the branch's own name (#657)
    if (is.na(number)) return(rows$name[[i]])
    sprintf("%s [%s]", pattern, number)
  }, character(1))
}

#' The last run's timeline from the store, for tar_board_state()
#' @param crew run_timeline()'s.
#' @return run_timeline()'s bars, with `wall` and `outside` as attributes,
#'   or NULL.
#' @noRd
last_run_timeline <- function(store = config_get("store"), crew = TRUE) {
  created <- tryCatch(targets::tar_process(names = "created", store = store)$value[[1]], error = function(e) NULL)
  progress <- tryCatch(targets::tar_progress(store = store), error = function(e) NULL)
  timeline <- run_timeline(read_meta(targets_only = TRUE, store = store), progress, created, crew = crew)
  if (is.null(timeline)) return(NULL)
  structure(timeline$bars, wall = timeline$wall, outside = timeline$outside)
}
