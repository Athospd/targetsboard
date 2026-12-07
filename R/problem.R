#' A target's problem: what went wrong in its last build
#'
#' Read from the store: its error or warnings (`tar_meta()`), its seed, its
#' traceback when it left a workspace, and, for a pattern, the problems of
#' its branches, in their order from the pattern's `children`. Nothing here
#' runs the pipeline's script: the command is the one the poller already read
#' (`tar_manifest()`, target_commands()), so a problem opens in milliseconds.
#'
#' @param name A target.
#' @param command Its command, from target_commands(), or NULL.
#' @return A list, or NULL when the target has no metadata.
#' @noRd
target_problem <- function(name, command = NULL) {
  meta <- read_meta(c("type", "parent", "error", "warnings", "seed", "children"))
  if (is.null(meta)) return(NULL)
  if (!name %in% meta$name) {
    # A pattern whose run stopped at a branch's error (targets' default) has
    # no row of its own, only its branches': stand one in for it.
    if (!name %in% meta$parent) return(NULL)
    stand_in <- data.frame(
      name = name, type = "pattern", parent = NA_character_,
      error = NA_character_, warnings = NA_character_, seed = NA_integer_
    )
    if ("children" %in% names(meta)) stand_in$children <- list(NULL)
    meta <- rbind(meta, stand_in[names(meta)])
  }
  row <- meta[meta$name == name, ]
  # A target without a problem needs nothing more.
  rolled <- meta_problems(meta)
  if (!any((!is.na(rolled$error) | !is.na(rolled$warnings)) & rolled$target == name)) {
    return(list(name = name, type = row$type, error = NULL, warnings = NULL, branches = list()))
  }
  workspaces <- workspaces_now()$current
  functions <- meta$name[meta$type %in% "function"]

  branches <- list()
  if (identical(row$type, "pattern")) {
    rows <- meta[meta$parent %in% name & (!is.na(meta$error) | !is.na(meta$warnings)), ]
    rows <- rows[order(is.na(rows$error)), ] # errored first
    positions <- branch_positions(if ("children" %in% names(row)) row$children[[1]])
    branches <- lapply(seq_len(nrow(rows)), function(i) {
      branch <- rows$name[i]
      list(
        name = branch,
        error = na_null(rows$error[i]),
        warnings = na_null(rows$warnings[i]),
        seed = na_null(rows$seed[i]),
        workspace = branch %in% workspaces,
        traceback = if (branch %in% workspaces) target_traceback(branch),
        position = positions[[branch]] %||% NA_integer_,
        of = length(positions)
      )
    })
  }

  list(
    name = name,
    type = row$type,
    error = na_null(row$error),
    warnings = na_null(row$warnings),
    seed = na_null(row$seed),
    workspace = name %in% workspaces,
    traceback = if (name %in% workspaces) target_traceback(name),
    command = if (length(command) == 1 && !is.na(command)) unname(command),
    functions = functions,
    branches = branches
  )
}

#' Whether a problem has anything to show
#' @noRd
has_problem <- function(problem) {
  !is.null(problem) &&
    (!is.null(problem$error) || !is.null(problem$warnings) || length(problem$branches) > 0)
}

na_null <- function(x) if (length(x) == 0 || is.na(x)) NULL else x

target_traceback <- function(name) {
  tryCatch(rlang::inject(targets::tar_traceback(!!as.symbol(name))), error = function(e) NULL)
}

# Where each branch of a pattern sits among its branches, by branch name:
# from the pattern's `children` in tar_meta(), in order. A pattern stopped at
# a branch's error has no row, so none (tar_branches() can't tell either).
branch_positions <- function(children) {
  children <- unlist(children)
  if (!length(children)) return(list())
  as.list(stats::setNames(seq_along(children), children))
}

#' The traceback, split into the calls of the pipeline's own functions and
#' runs of calls in packages
#'
#' The first call is the target's command. targets' own error handling, and
#' the board's stop at warnings, are left out.
#'
#' @param calls `tar_traceback()`.
#' @param functions The pipeline's functions, from `tar_meta()`.
#' @return A list of `list(own = TRUE/FALSE, calls = character())`.
#' @noRd
fold_traceback <- function(calls, functions = character()) {
  noise <- paste(
    c(
      "^\\.handleSimpleError\\(", "^h\\(simple(Error|Warning|Condition)\\(",
      "^\\.signalSimpleWarning\\(", "^withRestarts\\(", "^withOneRestart\\(",
      "^doWithOneRestart\\(", "^stop\\(simpleError\\(paste\\(\"Stopped at its warning",
      "^warning\\(\"", "^withCallingHandlers\\("
    ),
    collapse = "|"
  )
  # The board's stop at warnings wraps the command: the call of `warning()`
  # itself stays, as the line that warned.
  warned <- grep("^warning\\(", calls)
  keep <- !grepl(noise, calls) | seq_along(calls) %in% utils::tail(warned, 1)
  calls <- calls[keep]
  if (length(calls) == 0) return(list())
  head <- sub("^([[:alnum:]._]+:::?)?([[:alnum:]._]+)\\(.*$", "\\2", calls)
  own <- seq_along(calls) == 1 | head %in% functions | grepl("^warning\\(", calls)
  runs <- cumsum(c(TRUE, diff(own) != 0))
  unname(lapply(split(seq_along(calls), runs), function(i) list(own = own[i[1]], calls = calls[i])))
}

#' The store's workspaces, apart from those a later good build left behind
#'
#' targets keeps a target's workspace after the target is fixed and builds
#' again (#512): that one holds the failed build's inputs, globals and seed,
#' not today's. Stale: the target's last build had no error, and the file
#' is older than that build's start, with a second of slack. A workspace
#' kept on every build (`tar_option_set(workspaces = )`) is written as the
#' build ends, so it's current.
#' @param store The store.
#' @return A list: `current` and `stale`, target or branch names.
#' @noRd
workspaces_now <- function(store = config_get("store")) {
  all <- tryCatch(targets::tar_workspaces(store = store), error = function(e) character())
  meta <- if (length(all)) read_meta(c("time", "seconds", "error"), store = store)
  if (is.null(meta)) return(list(current = all, stale = character()))
  row <- match(all, meta$name)
  started <- meta$time[row] - ifelse(is.na(meta$seconds[row]), 0, meta$seconds[row])
  written <- file.mtime(file.path(store, "workspaces", all))
  stale <- !is.na(row) & is.na(meta$error[row]) & !is.na(started) & !is.na(written) & written < started - 1
  list(current = all[!stale], stale = all[stale])
}

#' R code that reproduces a target's problem in the author's session
#'
#' With a workspace, loading it is enough: its inputs, the globals and its
#' seed. Without one (a target that only warned), the code loads the same.
#' The code names the board's script and store when they aren't targets'
#' defaults, and the folder it runs from, so it runs as pasted.
#'
#' @param script,store The board's script and store.
#' @param dir The board's folder, which those paths are relative to.
#' @param slices A branch without a workspace: its mapped inputs, each as
#'   the code that cuts its slice (branch_slices()); its other inputs load
#'   whole (#332).
#' @param stale Whether its workspace is stale (workspaces_now()): the code
#'   says it skips it, and how to clear such workspaces (#512).
#' @noRd
reproduce_code <- function(name, command, workspace, inputs = character(), seed = NULL,
                           script = NULL, store = NULL, dir = NULL, slices = NULL, stale = FALSE) {
  command <- command %||% "# (the target's command)"
  if (workspace) {
    return(paste0(
      folder_comment(dir),
      "targets::tar_workspace(", paste(c(name, script_arg(script), store_arg(store)), collapse = ", "),
      ") # its inputs, the globals and its seed\n",
      command
    ))
  }
  paste0(
    folder_comment(dir),
    if (stale) {
      paste0(
        "# Its workspace is from an earlier failed build, so it's skipped: today's\n",
        "# inputs instead. targets::tar_destroy(destroy = \"workspaces\") clears old ones.\n"
      )
    },
    "targets::tar_load_globals(", script_arg(script), ")\n",
    if (length(whole <- setdiff(inputs, names(slices)))) {
      whole <- paste0("c(", paste(whole, collapse = ", "), ")")
      paste0("targets::tar_load(", paste(c(whole, store_arg(store)), collapse = ", "), ") # its inputs\n")
    },
    if (length(slices)) paste0(names(slices), " <- ", slices, " # its slice\n", collapse = ""),
    if (!is.null(seed)) paste0("set.seed(", seed, ") # its seed\n"),
    command
  )
}

#' R code for a debug run of one target, in the author's console
#'
#' The run builds only `run` (the target, or a branch's pattern) and what it
#' needs: a cue of "never" alone would still run other targets that errored.
#' @noRd
debug_run_code <- function(name, script = NULL, run = name, store = NULL, dir = NULL) {
  paste0(
    folder_comment(dir),
    "# Restart R first: a debug run uses this session, and objects left in it\n",
    "# can change what the pipeline builds.\n",
    "# Left with Q in the debugger, it still tells the board the run ended.\n",
    "local({\n",
    "  on.exit(targetsboard::mark_run_ended(", store_arg(store), "))\n",
    "  targets::tar_make(\n",
    "    names = \"", run, "\",\n",
    "    script = targetsboard::debug_run_script(",
    paste(c(deparse(name), script_arg(script)), collapse = ", "), "),\n",
    if (!is.null(store_arg(store))) paste0("    ", store_arg(store), ",\n"),
    "    ", in_session_args, "\n",
    "  )\n",
    "})"
  )
}

# tar_make() in the author's session, for a debug run or a profile: no
# callr process, no crew workers, no RStudio job.
in_session_args <- "callr_function = NULL, use_crew = FALSE, as_job = FALSE"

#' R code that profiles a whole run, in the author's console (#476)
#'
#' The manual's profiling example: `tar_make()` in this session under
#' profvis, its flame graph printed with `aggregate = TRUE`, or under
#' proffer without profvis. Like a debug run, it holds targets' lock if
#' stopped, so it tells the board when it ends.
#' @param profiler `"profvis"` or `"proffer"`.
#' @noRd
profile_run_code <- function(profiler = c("profvis", "proffer"), script = NULL, store = NULL, dir = NULL) {
  profiler <- match.arg(profiler)
  make <- paste0(
    "    targets::tar_make(", paste(c(script_arg(script), store_arg(store), in_session_args), collapse = ", "), ")\n"
  )
  paste0(
    folder_comment(dir),
    "# Profiles a run in this session: it rebuilds the outdated targets only.\n",
    "# For a full rebuild, invalidate first, or profile a copy of the project.\n",
    "# Restart R first: objects left in the session can change what it builds.\n",
    "local({\n",
    "  on.exit(targetsboard::mark_run_ended(", store_arg(store), "))\n",
    if (profiler == "profvis") {
      paste0("  results <- profvis::profvis(\n", make, "  )\n", "  print(results, aggregate = TRUE)\n")
    } else {
      paste0("  proffer::pprof(\n", make, "  )\n")
    },
    "})"
  )
}

#' The pane of a target's problem
#'
#' @param problem `target_problem()`.
#' Its messages, traceback and inputs, and a pattern's failed branches with
#' theirs; no code to copy: that is the Debug section's (debug_ui(), #565).
#' Each failed branch has a "Debug this branch" link, which sends its
#' position as `debug_branch`.
#' @param inputs The ids of the targets it depends on directly.
#' @param labels branch_labels() for a pattern: a branch by its input
#'   (#479), or NULL.
#' @param ns The preview module's namespace: its inputs' links send
#'   `target_link` in it.
#' @noRd
problem_ui <- function(problem, inputs = character(), ns = identity, labels = NULL) {
  shiny::tags$div(
    class = "tb-problem",
    `data-target` = problem$name,
    if (!is.null(problem$error) || !is.null(problem$warnings)) {
      shiny::tags$h5(class = "tb-problem-title", if (!is.null(problem$error)) "Error" else "Warnings")
    },
    problem_details(problem, problem$functions),
    if (length(inputs)) {
      shiny::tags$div(
        class = "tb-problem-inputs",
        shiny::tags$span("Inputs: "),
        lapply(inputs, function(id) {
          shiny::tags$button(
            type = "button", class = "tb-input-link btn btn-link btn-sm p-0 me-2", `data-target` = id, id
          ) |>
            send_on_click(ns("target_link"), id)
        })
      )
    },
    if (length(problem$branches)) {
      shiny::tags$div(
        class = "tb-problem-branches",
        shiny::tags$h6(sprintf("Branches with problems: %d", length(problem$branches))),
        lapply(problem$branches, function(branch) {
          fold(
            class = "tb-problem-branch", `data-branch` = branch$name,
            open = identical(branch, problem$branches[[1]]),
            shiny::tagList(
              if (isTRUE(!is.na(labels[branch$position]))) shiny::tags$span(class = "tb-branch-input me-2", labels[[branch$position]]),
              shiny::tags$code(branch$name),
              if (!is.na(branch$position)) {
                shiny::tags$span(class = "text-muted ms-2", sprintf("branch %d of %d", branch$position, branch$of))
              }
            ),
            problem_details(branch, problem$functions),
            branch_inputs_section(branch$name, ns = ns), # the slices it failed on (#227)
            if (!is.na(branch$position)) {
              shiny::tags$button(
                type = "button", class = "tb-debug-branch btn btn-link btn-sm p-0", "Debug this branch"
              ) |>
                send_on_click(ns("debug_branch"), branch$position)
            }
          )
        })
      )
    }
  )
}

problem_details <- function(problem, functions) {
  shiny::tagList(
    input_error_ui(problem$error),
    if (!is.null(problem$error)) shiny::tags$pre(class = "tb-problem-error", problem$error),
    # Whole: targets joins warnings with ". ", which a warning can contain too.
    if (!is.null(problem$warnings)) shiny::tags$p(class = "tb-problem-warnings", problem$warnings),
    if (length(problem$traceback)) traceback_ui(fold_traceback(problem$traceback, functions)),
    if (!is.null(problem$seed)) shiny::tags$div(class = "tb-problem-seed text-muted", paste("Seed:", problem$seed))
  )
}

#' Why a target errored when its input did: targets' message says it
#' couldn't load the input, and why in R's words (#353)
#' @noRd
input_error_ui <- function(error) {
  error <- error %||% ""
  input <- regmatches(error, regexec("^could not load dependency (\\S+) of target", error))[[1]]
  if (length(input) < 2) return(NULL)
  shiny::tags$p(class = "tb-problem-cause", "Its input ", shiny::tags$code(input[2]), " errored, so it couldn't load it.")
}

traceback_ui <- function(segments) {
  shiny::tags$div(
    class = "tb-traceback",
    shiny::tags$div(class = "text-muted", "Traceback"),
    lapply(segments, function(segment) {
      lines <- shiny::tags$pre(class = "language-r", paste(segment$calls, collapse = "\n"))
      if (segment$own) {
        shiny::tags$div(class = "tb-traceback-own", lines)
      } else {
        fold(paste(count_label(length(segment$calls), "call"), "in packages"), lines, class = "tb-fold-muted small")
      }
    })
  )
}

debug_run_block <- function(name, running, script, run = name, store = NULL, dir = NULL) {
  if (running) {
    return(shiny::tags$p(class = "tb-debug-run text-muted", "Debug run: not while a run is going."))
  }
  code_block("Debug run", "debug_run", debug_run_code(name, script, run, store = store, dir = dir))
}

#' A button that shows the code it copies, with a copy icon
#'
#' As GitHub's for a branch's name: once copied, a check takes the icon's
#' place for a moment; if it couldn't be, its title says so
#' (srcjs/actions.js copies any button with `data-copy`).
#' @param code The code.
#' @noRd
copy_code_button <- function(code) {
  shiny::tags$button(
    class = "tb-copy-code", type = "button", `data-copy` = code, title = code,
    `aria-label` = paste("Copy", code),
    shiny::tags$code(code),
    shiny::icon("copy", class = "tb-copy-icon"),
    shiny::icon("check", class = "tb-copied-icon")
  )
}

# R code to copy into the console, shown in full: its title above, a copy
# icon in its corner, as Quarto's code chunks (#358). `open`, list(input,
# name), puts an Open in editor icon beside it, for code written in a file
# (#415).
code_block <- function(title, kind, code, open = NULL) {
  shiny::tags$div(
    class = paste0("tb-code tb-code-", kind),
    shiny::tags$span(class = "text-muted tb-code-title", title),
    shiny::tags$div(
      class = "position-relative tb-code-body",
      # Text alone in <pre>: a nested tag would indent the first line.
      shiny::tags$pre(class = "language-r", code),
      if (!is.null(open)) open_editor_button(open$input, open$name, "position-absolute top-0 m-1"),
      copy_icon_button(code, class = "position-absolute top-0 end-0 m-1")
    )
  )
}

#' A quiet icon that asks the server to open `name`'s definition (#415)
#'
#' Beside a code block's copy icon, or a target's tar_read() chip. It sends
#' the name, never a path: the server finds the file (open_definition()).
#' @param input_id The input it sends `name` to.
#' @param name A target's, a function's or a global's name.
#' @param class More classes, e.g. to place it.
#' @noRd
open_editor_button <- function(input_id, name, class = NULL) {
  send_on_click(shiny::tags$button(
    type = "button", class = paste("btn btn-sm btn-link text-body-secondary tb-open", class),
    `aria-label` = "Open in editor", title = "Open in editor",
    shiny::icon("up-right-from-square")
  ), input_id, name)
}

#' A quiet clipboard icon that copies `code`
#'
#' Copied, a check takes its place and a tooltip says "Copied!" for a moment
#' (srcjs/actions.js), as Quarto's code chunks do (#358).
#' @param code The text to copy.
#' @param label Its accessible name.
#' @param class More classes, e.g. to place it.
#' @noRd
copy_icon_button <- function(code, label = "Copy code", class = NULL) {
  shiny::tags$button(
    type = "button", class = paste("btn btn-sm btn-link text-body-secondary tb-copy", class),
    `data-copy` = code, `aria-label` = label, title = label,
    shiny::icon("clipboard", class = "tb-copy-icon"),
    shiny::icon("check", class = "tb-copied-icon")
  )
}

# Copy path (#401), beside a file path the board shows: it works on any
# machine, remote boards too.
copy_path_button <- function(path) {
  copy_icon_button(path, label = "Copy path", class = "tb-copy-path p-0 ms-1 align-baseline")
}

#' Write a script for a debug run of one target
#'
#' For a debug run in your own console: the run stops inside `name`, in the
#' debugger, and skips every other target unless it never ran. The script
#' loads yours and changes its targets for this run only; yours is not
#' changed. The board's Problem pane gives the code to use it.
#'
#' @param name The target, or branch, to stop in.
#' @param script Your targets script.
#' @return The path of the script, for `targets::tar_make(script = )`.
#' @examples
#' if (interactive()) {
#' # Restart R first, then:
#' targets::tar_make(
#'   names = "model",
#'   script = debug_run_script("model"),
#'   callr_function = NULL, use_crew = FALSE, as_job = FALSE
#' )
#' }
#' @export
debug_run_script <- function(name, script = targets::tar_config_get("script")) {
  if (!rlang::is_string(name)) rlang::abort("`name` must be one target name.")
  if (!run_modes_supported()) {
    rlang::abort(c(
      "This version of targets is not supported for debug runs.",
      i = sprintf('Add `tar_option_set(debug = "%s", cue = tar_cue(mode = "never"))` to the script instead.', name)
    ))
  }
  write_run_wrapper(script, debug = name)
}

#' The one reading of the store's problems (#400)
#'
#' Every place that says which targets errored or warned reads them through
#' this: the Problems pane (problems_table()), tar_board_state()
#' (store_problems()), the Value pane (target_problem()) and the graph's
#' warning marks (warned_targets_of()), so they can't disagree.
#'
#' @param meta `tar_meta()`, or NULL.
#' @param targets The pipeline's targets: metadata of removed ones is left
#'   out. `NULL` keeps all.
#' @return `meta` with `type`, `parent`, `error` and `warnings` (NA when
#'   missing) and `target`: a branch's pattern, else the row's own name.
#' @noRd
meta_problems <- function(meta, targets = NULL) {
  if (is.null(meta)) meta <- data.frame(name = character())
  meta <- as.data.frame(meta)
  for (field in c("type", "parent", "error", "warnings")) {
    if (!field %in% names(meta)) meta[[field]] <- rep(NA_character_, nrow(meta))
  }
  meta$target <- as.character(ifelse(meta$type %in% "branch" & !is.na(meta$parent), meta$parent, meta$name))
  if (!is.null(targets)) meta <- meta[meta$target %in% targets, , drop = FALSE]
  meta
}

#' The pipeline's problems: one row per target that errored or warned
#'
#' A pattern stands for its branches: its row counts those with problems.
#' Errors come first.
#'
#' @param meta `tar_meta(targets_only = TRUE)`.
#' @param targets The pipeline's targets: metadata of removed ones is left
#'   out. `NULL` keeps all.
#' @param dead The targets whose stored value is dead (dead_targets()) and
#'   the globals that are connections (dead_globals()), or `NULL`: a
#'   "Stored value" or "Global" row each.
#' @param stan stan_fits_health(), or `NULL`: a "Stan" row for each fit
#'   that fails one of Stan's checks (#443, phase 2).
#' @return A data frame: `name`, `problem` ("Error", "Warnings", "Stored
#'   value", "Global" or "Stan"), `message` and `branches` (e.g. "1 of 3
#'   errored", or "").
#' @noRd
problems_table <- function(meta, targets = NULL, dead = NULL, stan = NULL) {
  empty <- data.frame(name = character(), problem = character(), message = character(), branches = character())
  # A stored value that is dead once read back (#299, item 5), or a global
  # that is a connection (item 7): a warning of its own. Globals aren't targets.
  if (!is.null(dead) && is.null(dead$global)) dead$global <- rep(FALSE, nrow(dead))
  if (!is.null(targets) && !is.null(dead)) dead <- dead[dead$name %in% targets | dead$global, ]
  stored <- if (NROW(dead)) data.frame(
    name = dead$name, problem = ifelse(dead$global, "Global", "Stored value"),
    message = vapply(seq_len(nrow(dead)), function(i) {
      (if (dead$global[i]) dead_global_message else dead_value_message)(dead$name[i], dead$kind[i])
    }, character(1)),
    branches = ""
  )
  stored <- rbind(stored, stan_problems(stan))
  meta <- meta_problems(meta, targets)
  if (nrow(meta) == 0) {
    out <- rbind(empty, stored)
    return(out[order(out$name), , drop = FALSE])
  }
  meta$name <- meta$target
  rows <- lapply(split(meta, factor(meta$name, unique(meta$name))), function(m) {
    branches <- m[m$type %in% "branch", ]
    errors <- m$error[!is.na(m$error)]
    warnings <- m$warnings[!is.na(m$warnings)]
    if (length(errors) == 0 && length(warnings) == 0) return(NULL)
    data.frame(
      name = m$name[1],
      problem = if (length(errors)) "Error" else "Warnings",
      message = if (length(errors)) errors[1] else warnings[1],
      branches = if (nrow(branches) == 0) "" else {
        n <- sum(!is.na(branches[[if (length(errors)) "error" else "warnings"]]))
        sprintf("%d of %d %s", n, nrow(branches), if (length(errors)) "errored" else "warned")
      }
    )
  })
  out <- do.call(rbind, c(list(empty), rows, list(stored)))
  rownames(out) <- NULL
  out[order(out$problem != "Error", out$name), ]
}

# A fit that fails Stan's checks, a row: its first problem in Stan's words,
# and the other checks it failed. What to try is in its Value pane.
stan_problems <- function(stan) {
  if (!NROW(stan)) return(NULL)
  failed <- stan[!stan$ok, , drop = FALSE]
  if (!NROW(failed)) return(NULL)
  rows <- lapply(split(failed, factor(failed$fit, unique(failed$fit))), function(f) {
    more <- unname(stan_check_labels[f$check[-1]])
    data.frame(
      name = f$fit[1], problem = "Stan",
      message = paste0(f$problem[1], if (length(more)) sprintf(" And %d more: %s.", length(more), and_list(more))),
      branches = ""
    )
  })
  do.call(rbind, rows)
}

#' The targets that errored in the latest run, from its progress
#'
#' A branch counts as its pattern.
#' @param progress `tar_progress(fields = c("type", "parent", "progress"))`.
#' @noRd
run_errored_targets <- function(progress) {
  if (is.null(progress) || nrow(progress) == 0) return(character())
  errored <- progress[progress$progress %in% "errored", ]
  if ("type" %in% names(errored) && "parent" %in% names(errored)) {
    errored$name <- ifelse(errored$type %in% "branch" & !is.na(errored$parent), errored$parent, errored$name)
  }
  as.character(unique(errored$name))
}

# "a", "a and b", "a, b and 3 more".
describe_names <- function(names, max = 3) {
  shown <- utils::head(names, max)
  rest <- length(names) - length(shown)
  if (rest > 0) return(paste0(paste(shown, collapse = ", "), " and ", rest, " more"))
  if (length(shown) <= 1) return(paste(shown))
  paste0(paste(utils::head(shown, -1), collapse = ", "), " and ", utils::tail(shown, 1))
}

#' The end of a run's log, for the Log tab
#' @noRd
read_run_log <- function(path, lines = 500) {
  if (is.null(path) || !file.exists(path)) return(NULL)
  log <- tryCatch(readLines(path, warn = FALSE), error = function(e) character())
  # Without the colours of the console.
  cli::ansi_strip(paste(utils::tail(log, lines), collapse = "\n"))
}
