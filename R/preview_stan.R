# Previews in Stan's terms (#443, phase 3): what stantargets stores, read
# without Stan. A summary (`$summary()`, or posterior::summarise_draws())
# opens on its convergence; a stored fit shows how it was sampled, from
# `$metadata()` and `$time()`, which an R6 object carries with it, so
# cmdstanr isn't needed. Thresholds are stan_health()'s.

# The summary columns its convergence table shows, when present: the checks
# first, next to the variable, so a narrow pane shows them.
stan_summary_columns <- c("variable", "rhat", "ess_bulk", "ess_tail", "mean", "median", "sd", ".rep", ".name")

#' Is this a Stan summary: a variable per row, with R-hat or ESS?
#' @noRd
is_stan_summary <- function(x) {
  is.data.frame(x) && "variable" %in% names(x) &&
    any(vapply(intersect(c("rhat", "ess_bulk", "ess_tail"), names(x)), function(c) is.numeric(x[[c]]), logical(1)))
}

#' A Stan summary's Convergence view: worst R-hat first, cells past Stan's
#' thresholds marked
#'
#' A summary doesn't say how many chains ran: ESS is marked below 400, 100
#' per chain for stantargets' default of 4, and the caption says so. The fit's
#' Value pane's "Stan's checks" count them from the diagnostics (#588).
#' @noRd
stan_summary_view <- function(x) {
  shown <- as.data.frame(x)[, intersect(stan_summary_columns, names(x)), drop = FALSE]
  if ("rhat" %in% names(shown)) shown <- shown[order(-shown$rhat, na.last = TRUE), , drop = FALSE]
  flag <- function(past) function(value) if (!is.na(value) && past(value)) "tb-stan-flag"
  number <- function(name, digits, past = NULL) {
    reactable::colDef(name = name, format = reactable::colFormat(digits = digits, separators = TRUE),
                      class = if (!is.null(past)) flag(past), minWidth = 70)
  }
  columns <- list(
    variable = reactable::colDef(name = "Variable", minWidth = 100),
    mean = number("Mean", 3), median = number("Median", 3), sd = number("SD", 3),
    rhat = number("R-hat", 3, function(v) v > 1.01),
    ess_bulk = number("ESS bulk", 0, function(v) v < 400),
    ess_tail = number("ESS tail", 0, function(v) v < 400)
  )
  htmltools::tagList(
    htmltools::tags$p(class = "tb-table-caption", paste(
      "Worst R-hat first. Marked: R-hat above 1.01, and ESS below 400",
      "(100 per chain, assuming 4 chains, stantargets' default: a summary doesn't say).",
      "Stan's checks on the fit's own Value pane count its chains." # #588
    )),
    preview_table(shown, columns = columns[intersect(names(shown), names(columns))],
                  searchable = TRUE, sortable = TRUE, defaultPageSize = 25)
  )
}

#' A stored fit's card: its method, model, chains and iterations, sampler
#' settings, Stan version and time
#'
#' @return The card, or NULL when its metadata can't be read (the frame
#'   shows it printed).
#' @noRd
stan_fit_view <- function(x) {
  meta <- tryCatch(x$metadata(), error = function(e) NULL)
  if (!is.list(meta) || !length(meta)) return(NULL)
  time <- tryCatch(x$time(), error = function(e) NULL)
  method <- c(CmdStanMCMC = "MCMC (NUTS)", CmdStanVB = "Variational (ADVI)", CmdStanMLE = "Optimisation",
              CmdStanPathfinder = "Pathfinder", CmdStanLaplace = "Laplace", CmdStanGQ = "Generated quantities")
  method <- unname(method[intersect(class(x), names(method))[1]])
  version <- paste(unlist(meta[c("stan_version_major", "stan_version_minor", "stan_version_patch")]), collapse = ".")
  # metadata()$num_chains counts a CSV file's chains (1): the fit's are its
  # $num_chains(), or its ids.
  n <- tryCatch(x$num_chains(), error = function(e) NULL) %||%
    (if (length(meta$id)) length(meta$id)) %||% meta$num_chains
  chains <- if (!is.null(n)) {
    paste(c(
      count_label(as.integer(n), "chain"),
      if (!is.null(meta$iter_warmup)) sprintf("%s warmup", format(meta$iter_warmup, big.mark = ",")),
      if (!is.null(meta$iter_sampling)) sprintf("%s sampling", format(meta$iter_sampling, big.mark = ","))
    ), collapse = ", ")
  }
  facts <- list(
    Method = method,
    Model = meta$model_name,
    Chains = chains,
    adapt_delta = meta$adapt_delta,
    max_treedepth = meta$max_treedepth,
    Seed = if (!is.null(meta$seed)) format(meta$seed, scientific = FALSE),
    Stan = if (nzchar(version)) version,
    Time = if (is.numeric(time$total)) format_seconds(time$total),
    Variables = if (length(meta$stan_variables)) paste(meta$stan_variables, collapse = ", ")
  )
  facts <- Filter(function(v) length(v) == 1 && !is.na(v), facts)
  htmltools::tags$div(
    class = "tb-settings tb-stan-fit",
    htmltools::tags$table(class = "tb-settings-table", htmltools::tags$tbody(lapply(names(facts), function(f) {
      htmltools::tags$tr(htmltools::tags$th(f), htmltools::tags$td(htmltools::tags$code(as.character(facts[[f]]))))
    }))),
    htmltools::tags$p(class = "tb-table-caption",
                      "Its draws, summary and diagnostics are targets of their own: stantargets removes the CSV files a fit reads them from.")
  )
}

#' @rdname tar_board_preview
#' @export
tar_board_preview.CmdStanFit <- function(x, target, ...) stan_fit_view(x)
