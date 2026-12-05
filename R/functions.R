#' The pipeline's functions, or its other globals, as written: name, file,
#' line and code
#'
#' Parsed, not run, from the files the script sources (sourced_paths()) and
#' the script itself: each top-level `name <- function(...)`, or with `=`;
#' with `functions = FALSE`, each other top-level `name <- value` (#305).
#' A folder is read as tar_source() reads it: its `.R` files, recursively.
#' A later definition wins, as when sourced; the script comes last.
#' @param script Path to the targets script.
#' @param functions Functions, or the other globals.
#' @return A data frame: `name`, `file`, `line`, `code`.
#' @noRd
function_definitions <- function(script, functions = TRUE) {
  none <- data.frame(name = character(), file = character(), line = integer(), code = character())
  if (is.null(script) || !file.exists(script)) return(none)
  files <- definition_files(script)
  is_definition <- function(x) {
    call_name(x) %in% c("<-", "=", "<<-") &&
      is.name(x[[2]]) && identical(is.call(x[[3]]) && identical(x[[3]][[1]], as.name("function")), functions)
  }
  rows <- lapply(files, function(file) {
    exprs <- tryCatch(parse(file, keep.source = TRUE), error = function(e) NULL)
    keep <- vapply(exprs, is_definition, logical(1))
    if (!any(keep)) return(NULL)
    refs <- attr(exprs, "srcref")[keep]
    data.frame(
      name = vapply(exprs[keep], function(x) as.character(x[[2]]), character(1)),
      file = file,
      line = vapply(refs, function(ref) as.integer(ref[[1]]), integer(1)),
      code = vapply(refs, function(ref) paste(as.character(ref), collapse = "\n"), character(1))
    )
  })
  out <- do.call(rbind, c(list(none), rows))
  out <- out[!duplicated(out$name, fromLast = TRUE), , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' The files function_definitions() reads: the `.R` files of what the script
#' sources, as tar_source() reads a folder, then the script.
#' @param script Path to the targets script.
#' @noRd
definition_files <- function(script) {
  files <- unlist(lapply(sourced_paths(script), function(path) {
    if (dir.exists(path)) {
      sort(list.files(path, pattern = "\\.[Rr]$", recursive = TRUE, full.names = TRUE))
    } else if (file.exists(path)) {
      path
    }
  }))
  unique(c(files, script))
}

#' A function's code: as written (function_definitions()), else as the
#' poller found it when it ran the script (#551)
#'
#' The poller's code has a file and line when R kept the function's source
#' (a function made in `local({})` or an `if`). Without one (a function from
#' a package, or made by a call such as `purrr::partial()`), it is R's
#' deparse, and `file` says where it came from.
#' @param name The function.
#' @param defs function_definitions().
#' @param ran The poller's `functions` (poller_why()), or NULL.
#' @param others `function_definitions(script, functions = FALSE)`: the
#'   assignment that made it, as `f <- purrr::partial(g)`.
#' @return A row as function_definitions() gives, `line` NA for R's deparse;
#'   or NULL.
#' @noRd
function_found <- function(name, defs, ran = NULL, others = NULL) {
  row <- defs[defs$name == name, , drop = FALSE]
  if (nrow(row) == 1) return(row)
  fn <- ran[[name]]
  if (is.null(fn$code)) return(NULL)
  if (!is.null(fn$line)) return(data.frame(name = name, file = fn$file, line = as.integer(fn$line), code = fn$code))
  made <- if (!is.null(others)) others$code[others$name == name]
  call <- if (length(made) == 1) tryCatch(parse(text = made)[[1]][[3]], error = function(e) NULL)
  where <- if (nzchar(fn$package %||% "") && !identical(fn$package, "R_GlobalEnv")) {
    paste("from the", fn$package, "package")
  } else if (is.call(call)) {
    paste0("made by ", paste(deparse(call[[1]]), collapse = ""), "()")
  } else {
    "made when the script runs"
  }
  data.frame(name = name, file = where, line = NA_integer_, code = fn$code)
}

#' Why a function's or a global's code wasn't found (#551)
#'
#' A file the board reads that doesn't parse, and the sourcing calls whose
#' path it can't follow; else that it's in neither the script nor what it
#' sources.
#' @param script Path to the targets script.
#' @param what "This function's code" or "Its definition".
#' @noRd
code_missing_message <- function(script, what = "This function's code") {
  files <- if (!is.null(script) && file.exists(script)) definition_files(script) else character()
  errors <- vapply(files, function(file) {
    tryCatch({
      parse(file, keep.source = FALSE)
      ""
    }, error = function(e) conditionMessage(e))
  }, character(1))
  bad <- files[nzchar(errors)]
  unfollowed <- if (length(files)) sourced_paths(script, unfollowed = TRUE) else character()
  if (!length(bad) && !length(unfollowed)) {
    return(paste(what, "wasn't found in the script or the files it sources."))
  }
  paste0(
    what, " wasn't found. ",
    if (length(bad)) paste0(paste(sprintf("%s doesn't parse: %s.", bad, sub("\\s+$", "", errors[nzchar(errors)])), collapse = " "), " "),
    if (length(unfollowed)) paste0("The script sources files through a path the board can't follow: ", paste(unfollowed, collapse = "; "), ".")
  )
}

#' A global object, as the script writes it, in a section: where it is, the
#' targets that use it, and its hash as targets recorded it (#305)
#'
#' Its value isn't read: the board never runs the script in its own process.
#' The code that loads it in the R session comes with it.
#' @param def Its row of `function_definitions(script, functions = FALSE)`,
#'   or none.
#' @param name Its name.
#' @param users The targets that use it.
#' @param hash Its hash in the metadata, or NULL.
#' @param value Its value from the poller (poller_why()): `class`, `bytes`
#'   and `printed`, or `error`, and `dead`; NULL until the poller has read
#'   the script.
#' @param editor_input The input an Open in editor icon sends its name to
#'   (#415), or NULL for none.
#' @noRd
global_ui <- function(def, name, users = character(), hash = NULL, value = NULL, editor_input = NULL) {
  # A connection made when the script is read (#299, item 7).
  dead <- if (is.character(value$dead) && length(value$dead) == 1 && !is.na(value$dead)) {
    shiny::tags$p(class = "tb-preview-note", dead_global_message(name, value$dead))
  }
  value_part <- if (!is.null(value$error)) {
    shiny::tags$p(class = "text-muted", paste0("Its value couldn't be printed: ", value$error))
  } else if (!is.null(value$printed)) {
    fold(
      shiny::tagList(
        "Its value ",
        shiny::tags$span(class = "tb-function-where", paste0("(a ", value$class, ", ", format_bytes(value$bytes), ")"))
      ),
      shiny::tags$pre(class = "tb-preview-printed", value$printed),
      shiny::tags$p(class = "text-muted small", "As the script made it, when the board last read the script."),
      class = "tb-command tb-fold-muted tb-global-value", open = TRUE
    )
  }
  facts <- shiny::tagList(
    if (length(users)) shiny::tags$p(paste0("Used by ", describe_names(users), ".")),
    if (length(hash) && !is.na(hash)) shiny::tags$p(class = "text-muted", "Its hash, as targets recorded it: ", shiny::tags$code(hash)),
    shiny::tags$p(
      class = "text-muted",
      "A global of the pipeline: targets::tar_load_globals() loads it, with the others, in your R session.",
      copy_code_button("targets::tar_load_globals()")
    )
  )
  if (is.null(def) || nrow(def) != 1) {
    missing <- attr(def, "missing") %||% "Its definition wasn't found in the script or the files it sources."
    return(shiny::tagList(dead, value_part, shiny::p(missing), facts))
  }
  shiny::tagList(
    dead,
    fold(
      shiny::tagList(shiny::tags$code(name), " ", shiny::tags$span(class = "tb-function-where", sprintf("%s:%d", def$file, def$line))),
      code_block("As written", "global", def$code,
                 open = if (!is.null(editor_input)) list(input = editor_input, name = name)),
      class = "tb-command tb-fold-muted tb-function tb-global", `data-global` = name, open = TRUE
    ),
    value_part,
    facts
  )
}

#' A function's code and where it is, in a section, or nothing
#'
#' @param fn Its row of function_definitions().
#' @param open Whether the section starts open.
#' @param editor_input The input an Open in editor icon sends its name to
#'   (#415), or NULL for none.
#' @noRd
function_ui <- function(fn, open = FALSE, editor_input = NULL) {
  if (is.null(fn) || nrow(fn) != 1) return(NULL)
  # Without a line, R's deparse, and where it came from (function_found()).
  printed <- is.na(fn$line)
  where <- if (printed) fn$file else sprintf("%s:%d", fn$file, fn$line)
  fold(
    shiny::tagList(shiny::tags$code(fn$name), " ", shiny::tags$span(class = "tb-function-where", where)),
    code_block(if (printed) "As R prints it, not as written" else "As written", "function", fn$code,
               open = if (!is.null(editor_input) && !printed) list(input = editor_input, name = fn$name)),
    class = "tb-command tb-fold-muted tb-function", `data-function` = fn$name, open = open
  )
}

#' The functions a target's reasons name, as function_ui() sections
#'
#' @param reasons The target's sentences, from outdated_reasons(): names
#'   are in backticks.
#' @param functions function_definitions().
#' @noRd
reason_functions_ui <- function(reasons, functions) {
  if (!length(reasons) || is.null(functions) || !nrow(functions)) return(NULL)
  named <- gsub("`", "", unlist(regmatches(reasons, gregexpr("`[^`]+`", reasons))), fixed = TRUE)
  named <- intersect(named, functions$name)
  if (!length(named)) return(NULL)
  shiny::tags$div(
    class = "tb-why-functions",
    lapply(named, function(name) function_ui(functions[functions$name == name, , drop = FALSE]))
  )
}
