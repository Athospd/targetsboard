#' Performance hints: the targets manual's advice, applied to your targets
#' (#475)
#'
#' Rules, not guesses: each reads only `tar_meta()` (time, size, format,
#' paths), `tar_manifest()`'s settings and whether the pipeline uses crew.
#' A hint never shows once it's applied, and says why in numbers. The
#' thresholds are here, in one place.
#' @noRd
NULL

hint_thresholds <- list(
  large_bytes = 50e6, # an rds value this large: qs or parquet
  huge_bytes = 1e9, # too large to keep in memory: a file
  persistent_bytes = 100e6, # kept in memory through the run
  worker_bytes = 50e6, # stored and retrieved by the main process
  tiny_seconds = 1, # a target this quick: overhead dominates
  many_branches = 100L # a pattern with this many quick branches: batch them
)

performance_url <- "https://books.ropensci.org/targets/performance.html"
performance_section <- function(id) paste0(performance_url, "#", id)

#' The hints for a pipeline's targets
#' @param meta `tar_meta(targets_only = TRUE)`: `name`, `type`, `format`,
#'   `bytes`, `seconds`, `path`, `children`.
#' @param manifest `tar_manifest()`: `name`, `memory`, `storage`,
#'   `retrieval`, `deployment`.
#' @param crew Whether the pipeline uses crew (its controllers).
#' @return A data frame: `name`, `rule`, `why` (in numbers), `code` and
#'   `url`; one row per hint, none when nothing applies.
#' @noRd
performance_hints <- function(meta, manifest = NULL, crew = FALSE) {
  none <- data.frame(name = character(), rule = character(), why = character(), code = character(), url = character())
  if (is.null(meta) || !nrow(meta) || !all(c("name", "type") %in% names(meta))) return(none)
  col <- function(df, f, default = NA) if (!is.null(df) && f %in% names(df)) df[[f]] else rep(default, NROW(df))
  built <- meta[meta$type %in% c("stem", "pattern"), , drop = FALSE]
  if (!nrow(built)) return(none)
  at <- match(built$name, col(manifest, "name", NA_character_))
  setting <- function(f) if (is.null(manifest) || !f %in% names(manifest)) rep(NA_character_, nrow(built)) else manifest[[f]][at]
  format <- col(built, "format", NA_character_)
  bytes <- col(built, "bytes", NA_real_)
  # A pattern's branches: how many, how long each took, their paths.
  branches <- lapply(seq_len(nrow(built)), function(i) {
    if (built$type[[i]] != "pattern" || !"children" %in% names(built)) return(NULL)
    meta[match(built$children[[i]], meta$name), , drop = FALSE]
  })
  seconds <- vapply(seq_len(nrow(built)), function(i) {
    kids <- branches[[i]]
    if (!is.null(kids)) stats::median(col(kids, "seconds", NA_real_), na.rm = TRUE) else col(built, "seconds", NA_real_)[[i]]
  }, numeric(1))
  n_branches <- vapply(branches, NROW, integer(1))
  paths <- lapply(seq_len(nrow(built)), function(i) {
    p <- if (!is.null(branches[[i]])) col(branches[[i]], "path", NULL) else col(built, "path", NULL)[i]
    unlist(p)
  })
  t <- hint_thresholds
  rows <- list()
  add <- function(i, rule, why, code, url) {
    rows[[length(rows) + 1L]] <<- data.frame(name = built$name[[i]], rule = rule, why = why, code = code, url = url)
  }
  for (i in seq_len(nrow(built))) {
    size <- format_bytes(bytes[[i]])
    if (isTRUE(format[[i]] == "rds" & bytes[[i]] >= t$huge_bytes)) {
      add(i, "file", sprintf("%s kept as one value: a file lets the targets that need it read only their part.", size),
          'format = "file" # return the path of a file you write, e.g. with arrow::write_parquet()',
          url = performance_section("basic-efficiency"))
    } else if (isTRUE(format[[i]] == "rds" & bytes[[i]] >= t$large_bytes)) {
      add(i, "format", sprintf("%s as rds: qs is usually several times faster to read and smaller; a data frame, as parquet.", size),
          'format = "qs" # or, for a data frame, format = "parquet"', url = performance_section("basic-efficiency"))
    }
    if (isTRUE(n_branches[[i]] >= t$many_branches & seconds[[i]] < t$tiny_seconds)) {
      add(i, "batch", sprintf(
        "%s branches, %s each (median): targets' own overhead per branch outweighs the work. Batches of 25 to 100 cut it.",
        format(n_branches[[i]], big.mark = ","), format_seconds(seconds[[i]])
      ), "# One target per batch, e.g. tarchetypes::tar_rep(..., batches = 40, reps = 25)",
      url = performance_section("overhead"))
    }
    if (isTRUE(crew & setting("deployment")[[i]] == "worker" & seconds[[i]] < t$tiny_seconds & n_branches[[i]] < t$many_branches)) {
      add(i, "main", sprintf("Built in %s: sending it to a crew worker costs more than building it.", format_seconds(seconds[[i]])),
          'deployment = "main"', url = performance_section("local-targets"))
    }
    if (isTRUE(crew & (setting("storage")[[i]] == "main" | setting("retrieval")[[i]] == "main") & bytes[[i]] >= t$worker_bytes)) {
      add(i, "worker", sprintf("%s stored or read by the main process: the workers can do it, in parallel.", size),
          'storage = "worker", retrieval = "worker"', url = performance_section("worker-storage"))
    }
    if (isTRUE(setting("memory")[[i]] == "persistent" & bytes[[i]] >= t$persistent_bytes)) {
      add(i, "memory", sprintf("%s kept in memory to the end of the run (memory = \"persistent\").", size),
          'memory = "transient" # or for all targets: tar_option_set(memory = "transient", garbage_collection = 10)',
          url = performance_section("memory"))
    }
    absolute <- grepl("^([A-Za-z]:[\\\\/]|/|~)", paths[[i]])
    if (isTRUE(format[[i]] == "file" & any(absolute))) {
      add(i, "relative", sprintf(
        "%s, e.g. to %s: the pipeline breaks in another folder or on another machine.",
        if (sum(absolute) == 1) "It stores an absolute path" else sprintf("It stores %d absolute paths", sum(absolute)),
        basename(paths[[i]][absolute][[1]])
      ), "# Return paths relative to the project's folder, e.g. fs::path_rel(paths)",
      url = "https://books.ropensci.org/targets/data.html#external-files")
    }
  }
  if (!length(rows)) return(none)
  out <- do.call(rbind, rows)
  rownames(out) <- NULL
  out
}

#' Hints as the board shows them: why, in numbers, with the manual's
#' section and the code to copy
#' @param hints performance_hints(), some rows.
#' @param names Whether each hint names its target (the pipeline's list).
#' @noRd
hints_ui <- function(hints, names = FALSE) {
  if (is.null(hints) || !nrow(hints)) return(NULL)
  shiny::tags$div(
    class = "tb-hints",
    if (!names) shiny::tags$h6("Hints"),
    lapply(seq_len(nrow(hints)), function(i) {
      shiny::tags$div(
        class = "tb-hint",
        shiny::tags$p(
          if (names) shiny::tags$code(class = "me-1", hints$name[[i]]),
          hints$why[[i]], " ",
          shiny::tags$a(href = hints$url[[i]], target = "_blank", rel = "noopener", "The manual")
        ),
        code_block("Code", "hint", hints$code[[i]])
      )
    })
  )
}

#' The pipeline's hints in one line: how many, of which kinds
#' @noRd
hints_summary <- function(hints) {
  if (is.null(hints) || !nrow(hints)) return(NULL)
  kinds <- c(
    format = "could use qs or parquet", file = "could be a file", batch = "could be batched",
    main = "could run on the main process", worker = "could be stored by workers",
    memory = "could be freed from memory", relative = "with absolute paths"
  )
  n <- table(factor(hints$rule, names(kinds)))
  n <- n[n > 0]
  parts <- sprintf("%d %s %s", n, ifelse(n == 1, "target", "targets"), kinds[names(n)])
  sprintf("%d %s: %s.", nrow(hints), if (nrow(hints) == 1) "hint" else "hints", paste(parts, collapse = ", "))
}
