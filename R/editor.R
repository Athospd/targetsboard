#' Where a target, a function or a global is defined (#189, #414)
#'
#' Reads the script, then the files it sources (sourced_paths(): `R/` and
#' any other folder or file it `source()`s or tangles), never running them.
#' A target is the `tar_*()` call that names it first (or with `name = `),
#' as `tar_target()` and tarchetypes' factories do; a function, its
#' `name <- function` or `name = function`; a global, a top-level
#' assignment. A copy that `tar_map()` makes, `model_1`, has no call of its
#' own: it gets its template's, the longest target name it starts with
#' followed by `_`. A name defined twice is found where it's read first, the
#' script before what it sources.
#'
#' @param name A target's, a function's or a global's name.
#' @param script The targets script.
#' @return `list(file, line)`, the file's full path; NULL when it can't tell.
#' @noRd
definition_location <- function(name, script, commands = NULL) {
  if (!file.exists(script)) return(NULL)
  # A Stan model-file target (#443): its .stan file, not the call that made it.
  model <- stan_model_path(unname(commands[name]))
  if (!is.null(model)) {
    if (!grepl("^([A-Za-z]:)?[/\\~]", model)) model <- file.path(dirname(script), model)
    if (file.exists(model)) return(list(file = normalizePath(model, winslash = "/"), line = 1L))
  }
  files <- script
  for (path in sourced_paths(script)) {
    # The documents it tangles (#136) are relative to the board's folder;
    # the rest, to the script's, where tar_make() sources them.
    if (!is_tangle_document(path) && !grepl("^([A-Za-z]:)?[/\\~]", path)) path <- file.path(dirname(script), path)
    files <- c(files, if (dir.exists(path)) {
      list.files(path, pattern = "[.][Rr]$", full.names = TRUE, recursive = TRUE)
    } else if (file.exists(path)) {
      path
    })
  }
  files <- files[!duplicated(normalizePath(files, winslash = "/", mustWork = FALSE))]
  found <- do.call(rbind, lapply(files, definitions_in))
  if (is.null(found) || !nrow(found)) return(NULL)
  hit <- found[found$name == name, , drop = FALSE]
  if (!nrow(hit)) {
    templates <- found[found$kind == "target" & startsWith(name, paste0(found$name, "_")), , drop = FALSE]
    hit <- templates[order(-nchar(templates$name)), , drop = FALSE]
  }
  if (!nrow(hit)) return(NULL)
  list(file = normalizePath(hit$file[1], winslash = "/"), line = hit$line[1])
}

#' Open a name's definition in the author's editor, and say so (#189, #415)
#'
#' What the node menu's and the Value pane's "Open in editor" do.
#' @param name A target's, a function's or a global's name.
#' @param script The loaded targets script.
#' @param editor board_editor().
#' @param commands target_commands(): a Stan model-file target opens its
#'   .stan file.
#' @return Whether it opened, invisibly.
#' @noRd
open_definition <- function(name, script, editor = board_editor(), commands = NULL) {
  where <- if (!is.null(editor)) definition_location(name, script, commands)
  if (is.null(where)) {
    # Not assigned by name in a file the board reads: from a package, or
    # made by a loop or list2env() (#414).
    shiny::showNotification(paste0(
      "Couldn't tell where ", name, " is defined: it isn't assigned by name in the script, ",
      "R/ or the files it sources."
    ), type = "warning")
    return(invisible(FALSE))
  }
  editor(where$file, where$line)
  shiny::showNotification(paste0("Opened ", basename(where$file), ", line ", where$line, ", in your editor."), type = "message")
  invisible(TRUE)
}

# The targets, functions and globals one file defines: name, kind, line.
definitions_in <- function(file) {
  if (is_tangle_document(file)) {
    found <- tangle_definitions(file)
    return(if (!is.null(found)) cbind(found, file = file))
  }
  exprs <- tryCatch(parse(file, keep.source = TRUE), error = function(e) NULL)
  data <- if (!is.null(exprs)) utils::getParseData(exprs, includeText = TRUE)
  if (is.null(data) || !nrow(data)) return(NULL)
  data <- data[order(data$line1, data$col1), ]
  children <- function(id) data[data$parent == id, , drop = FALSE]
  parent_of <- function(id) data$parent[data$id == id]
  unquote <- function(text) gsub("^[\"'`]|[\"'`]$", "", text)
  rows <- list()

  # tar_*(name, ...) or tar_*(name = name, ...).
  for (id in data$id[data$token == "SYMBOL_FUNCTION_CALL" & grepl("^tar_", data$text)]) {
    call <- parent_of(parent_of(id))
    args <- children(call)
    args <- args[seq_len(nrow(args)) > match("'('", args$token), , drop = FALSE]
    named <- which(args$token == "SYMBOL_SUB" & args$text == "name")
    first <- if (length(named)) {
      args[named[1] + 2, , drop = FALSE]
    } else if (nrow(args) && args$token[1] == "expr") {
      args[1, , drop = FALSE]
    }
    if (is.null(first) || !nrow(first) || !nzchar(first$text)) next
    rows[[length(rows) + 1]] <- data.frame(name = unquote(first$text), kind = "target", line = data$line1[data$id == call])
  }

  # name <- value, name = value or value -> name: a function at any depth,
  # as before; anything else only at the top level, so a local `x <- 1` in
  # a function or a command isn't taken for a global named x (#414).
  top_level <- function(id) identical(parent_of(id), 0L)
  for (id in data$id[data$token %in% c("LEFT_ASSIGN", "EQ_ASSIGN", "RIGHT_ASSIGN")]) {
    sides <- children(parent_of(id))
    sides <- sides[sides$token == "expr", , drop = FALSE]
    if (nrow(sides) != 2) next
    if (data$token[data$id == id] == "RIGHT_ASSIGN") sides <- sides[2:1, , drop = FALSE]
    function_def <- "FUNCTION" %in% children(sides$id[2])$token
    if (function_def) {
      rows[[length(rows) + 1]] <- data.frame(name = unquote(sides$text[1]), kind = "function", line = sides$line1[1])
    } else if (top_level(parent_of(id)) && all(children(sides$id[1])$token %in% c("SYMBOL", "STR_CONST"))) {
      # A plain name only: not names(x) <- or x$a <-.
      rows[[length(rows) + 1]] <- data.frame(name = unquote(sides$text[1]), kind = "global", line = sides$line1[1])
    }
  }
  # assign("name", value), at the top level.
  for (id in data$id[data$token == "SYMBOL_FUNCTION_CALL" & data$text == "assign"]) {
    call <- parent_of(parent_of(id))
    if (!top_level(call)) next
    args <- children(call)
    args <- args[seq_len(nrow(args)) > match("'('", args$token) & args$token == "expr", , drop = FALSE]
    if (!nrow(args) || !identical(children(args$id[1])$token, "STR_CONST")) next
    rows[[length(rows) + 1]] <- data.frame(name = unquote(args$text[1]), kind = "global", line = data$line1[data$id == call])
  }
  if (!length(rows)) return(NULL)
  cbind(do.call(rbind, rows), file = file)
}

#' How to open a file at a line in the IDE this session runs in, or NULL
#'
#' RStudio and Positron through rstudioapi (Positron's console answers
#' `isAvailable()` too); VS Code through its `code` command. Only in an
#' interactive session: a script started from an IDE's terminal inherits
#' its variables, `POSITRON` or `TERM_PROGRAM`, but has no IDE (#263).
#' Without one (a plain browser and terminal), there is none.
#' @noRd
editor_opener <- function() {
  if (!rlang::is_interactive()) return(NULL)
  if (requireNamespace("rstudioapi", quietly = TRUE) && rstudioapi::isAvailable()) {
    return(function(file, line) rstudioapi::navigateToFile(file, line = line))
  }
  code <- Sys.which("code")
  if (identical(Sys.getenv("TERM_PROGRAM"), "vscode") && nzchar(code)) {
    return(function(file, line) system2(code, c("-g", shQuote(paste0(file, ":", line))), wait = FALSE))
  }
  NULL
}

#' The board's way to open a definition: through the bridge to the session
#' that started it (tar_board()), or the IDE of its own session; NULL hides
#' the menu's "Open in editor".
#' @noRd
board_editor <- function() {
  requests <- getOption("targetsboard.editor")
  if (!is.null(requests)) return(function(file, line) request_editor(requests, file, line))
  editor_opener()
}

#' The bridge from the board to the editor
#'
#' tar_board() runs the board in a background process, which can't reach
#' the IDE. The board leaves its request in a file; the session that started
#' it, which has the IDE, checks the file twice a second while idle (later)
#' and opens what it asks.
#'
#' @param requests The request file's path.
#' @param open `function(file, line)`, as editor_opener() gives.
#' @param alive Whether the board still runs: the bridge stops with it.
#' @return A function that stops the bridge.
#' @noRd
editor_bridge <- function(requests, open, alive) {
  active <- TRUE
  tick <- function() {
    # A board whose process can't be asked (#263) is no longer running.
    if (!active || !isTRUE(tryCatch(alive(), error = function(e) FALSE))) return(invisible())
    if (file.exists(requests)) {
      request <- tryCatch(readRDS(requests), error = function(e) NULL)
      unlink(requests)
      if (!is.null(request)) tryCatch(open(request$file, request$line), error = function(e) NULL)
    }
    later::later(tick, 0.5)
  }
  later::later(tick, 0.5)
  function() active <<- FALSE
}

# Written whole, then renamed: the bridge never reads half a request.
request_editor <- function(requests, file, line) {
  partial <- paste0(requests, ".partial")
  saveRDS(list(file = file, line = line), partial)
  file.rename(partial, requests)
  invisible()
}
