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

#' Hints as folds: each closed, its header the target (with `names`) and
#' what it could do; open, the numbers, the code and the manual (#489)
#' @param hints performance_hints(), with a `hidden` column (mark_hidden())
#'   or without one.
#' @param names Whether to name each hint's target (the run summary's
#'   dialog lists the whole pipeline's); without, the hints fold under one
#'   "Hints (n)" for a target's Settings tab.
#' @param input_id The input a hint's "Don't show this hint" sends
#'   `list(hide = "<name>:<rule>")` to, "Don't show this kind"
#'   `list(hide = "*:<rule>")` (#663), and "Show" `list(show = TRUE)`; NULL
#'   for none. In the pipeline's list, a rule with several hints folds them
#'   under one header, each named by its target.
#' @noRd
hints_ui <- function(hints, names = FALSE, input_id = NULL) {
  if (is.null(hints) || !nrow(hints)) return(NULL)
  hidden <- if ("hidden" %in% names(hints)) hints$hidden else rep(FALSE, nrow(hints))
  shown <- hints[!hidden, , drop = FALSE]
  n_rule <- table(shown$rule)[shown$rule]
  grouped <- names & n_rule > 1
  folds <- lapply(seq_len(nrow(shown)), function(i) {
    fold(
      shiny::tagList(
        if (names) shiny::tags$code(class = "me-1", shown$name[[i]]),
        if (!grouped[[i]]) hint_titles[[shown$rule[[i]]]]
      ),
      class = "tb-hint",
      shiny::tags$p(shown$why[[i]]),
      code_block("Code", "hint", shown$code[[i]]),
      shiny::tags$div(
        class = "tb-hint-actions small",
        shiny::tags$a(
          href = shown$url[[i]], target = "_blank", rel = "noopener", class = "tb-hint-manual",
          title = paste("The targets manual:", manual_section(shown$url[[i]])),
          `aria-label` = paste("The targets manual:", manual_section(shown$url[[i]])),
          shiny::icon("book")
        ),
        if (!is.null(input_id)) {
          shiny::tagList(
            shiny::tags$a(href = "#", class = "tb-hint-hide", "Don't show this hint") |>
              send_on_click(input_id, list(hide = hint_key(shown[i, ]))),
            shiny::tags$a(href = "#", class = "tb-hint-hide tb-hint-hide-kind", "Don't show this kind") |>
              send_on_click(input_id, list(hide = paste0("*:", shown$rule[[i]])))
          )
        }
      )
    )
  })
  # One fold per rule with several hints, where its first hint was (#663).
  for (rule in unique(shown$rule[grouped])) {
    at <- which(shown$rule == rule)
    folds[[at[[1]]]] <- fold(
      sprintf("%s (%d)", hint_titles[[rule]], length(at)),
      folds[at], class = "tb-hint-group"
    )
    folds[at[-1]] <- list(NULL)
  }
  more <- if (sum(hidden) && !is.null(input_id)) {
    shiny::tags$p(
      class = "tb-hints-hidden small text-muted",
      sprintf("%d hidden %s ", sum(hidden), intToUtf8(183L)),
      shiny::tags$a(href = "#", "Show") |> send_on_click(input_id, list(show = TRUE))
    )
  }
  if (names) return(shiny::tags$div(class = "tb-hints", folds, more))
  if (!nrow(shown) && is.null(more)) return(NULL)
  fold(sprintf("Hints (%d)", nrow(shown)), folds, more, class = "tb-hints")
}

# A hint's header: what its target could do.
hint_titles <- c(
  format = "Could use qs or parquet", file = "Could be a file", batch = "Could be batched",
  main = "Could run on the main process", worker = "Could be stored by workers",
  memory = "Could be freed from memory", relative = "Stores absolute paths"
)

# The manual's section, from its anchor: "#worker-storage" is "Worker storage".
manual_section <- function(url) {
  anchor <- gsub("-", " ", sub("^[^#]*#?", "", url))
  if (!nzchar(anchor)) return("performance")
  paste0(toupper(substring(anchor, 1, 1)), substring(anchor, 2))
}

#' Hidden hints (#489): a target and rule, or `*:rule` for every target
#' (#663), remembered in the board's
#' settings beside its layout, `{"hidden_hints": ["big:format"]}`
#' @noRd
hint_key <- function(hints) paste(hints$name, hints$rule, sep = ":")

read_hidden_hints <- function(path = board_settings_path()) {
  as.character(unlist(read_board_settings(path)$hidden_hints))
}

write_hidden_hints <- function(keys, path = board_settings_path()) {
  settings <- read_board_settings(path)
  settings$hidden_hints <- I(unique(as.character(keys)))
  write_user_json(settings, path)
}

mark_hidden <- function(hints, hidden = character()) {
  if (is.null(hints)) return(NULL)
  hints$hidden <- hint_key(hints) %in% hidden | paste0("*:", hints$rule) %in% hidden
  hints
}

# options(targetsboard.hints = FALSE) turns the hints off in the board.
hints_on <- function() !isFALSE(getOption("targetsboard.hints"))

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
