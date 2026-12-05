#' Copy an example pipeline to edit
#'
#' The example pipelines that come with targetsboard can run from the
#' installed package, but their files can't be changed there. This copies
#' one into a folder, as `_targets.R` with the files it reads (its
#' functions, data, models, SQL), so you can change them and watch what
#' reruns. Copied to the working folder, the default, it runs with no
#' arguments: [tar_board()] first, to watch the run live, then
#' `targets::tar_make()`.
#'
#' It never overwrites a file: if one it would write is already there, it
#' copies nothing and says which. An example's `_targetsboard.R`, the
#' board's connection for a glimpse in its database, comes along.
#'
#' @param name The example, such as `"judicial"`, `"airquality"` or
#'   `"database"`. Leave it out to list them.
#' @param path The folder to copy it into, created if needed. In another
#'   folder than the working one, give the board and targets its script and
#'   a store: `tar_board(script = , store = )`, `tar_make(script = , store = )`.
#' @return The copied script's path, invisibly; with no `name`, the
#'   examples' names.
#' @examples
#' tar_board_example()
#' dir <- tempfile()
#' script <- tar_board_example("airquality", dir)
#' list.files(dir, recursive = TRUE)
#' unlink(dir, recursive = TRUE)
#' @export
tar_board_example <- function(name, path = ".") {
  dir <- system.file("examples", "pipelines", package = "targetsboard")
  choices <- sub("^targets_(.*)[.]R$", "\\1", list.files(dir, "^targets_.*[.]R$"))
  if (missing(name)) return(choices)
  name <- rlang::arg_match(name, choices)
  script <- file.path(dir, paste0("targets_", name, ".R"))
  # The folders it reads, as the scripts find them: next to themselves.
  lines <- readLines(script, warn = FALSE)
  folders <- unique(regmatches(lines, regexpr('(?<=dirname\\(tar_path_script\\(\\)\\), ")[^"]+', lines, perl = TRUE)))
  if (".." %in% folders) {
    cli::cli_abort("The {.val {name}} example reads files outside its folder: run it from {.code system.file()} instead.")
  }
  inside <- unlist(lapply(folders, function(f) file.path(f, list.files(file.path(dir, f), recursive = TRUE))))
  from <- c(script, file.path(dir, inside))
  to <- c("_targets.R", inside)
  board_file <- file.path(dir, folders, "_targetsboard.R")
  if (any(file.exists(board_file))) {
    from <- c(from, board_file[file.exists(board_file)][[1]])
    to <- c(to, "_targetsboard.R")
  }
  to <- file.path(path, to)
  there <- to[file.exists(to)]
  if (length(there)) {
    shown <- utils::head(there, 5)
    cli::cli_abort(c(
      "Copied nothing: {cli::qty(length(there))}{?this file is/these files are} already there.",
      stats::setNames(shown, rep("x", length(shown))),
      if (length(there) > 5) c(" " = "and {length(there) - 5} more."),
      "i" = "Copy it to another folder, with {.arg path}."
    ))
  }
  for (d in unique(dirname(to))) dir.create(d, recursive = TRUE, showWarnings = FALSE)
  file.copy(from, to, copy.date = TRUE)
  run <- if (normalizePath(path, mustWork = FALSE) == normalizePath(".", mustWork = FALSE)) {
    "Open the board, then run it: {.code targetsboard::tar_board()}, then {.code targets::tar_make()}."
  } else {
    "Open the board, then run it, both with {.code script = \"{to[[1]]}\", store = \"{file.path(path, '_targets')}\"}: {.code targetsboard::tar_board()}, then {.code targets::tar_make()}."
  }
  cli::cli_inform(c("v" = "Copied the {.val {name}} example to {.path {path}}: {length(to)} file{?s}.", "i" = run))
  invisible(to[[1]])
}
