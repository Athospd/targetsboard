#' A Stan fit's health (#443, phase 2)
#'
#' Stan's own checks, from what stantargets stored, never by running Stan:
#' - from the diagnostics target (`$sampler_diagnostics()`, sampling
#'   iterations only): divergences, `sum(divergent__)`; hits of the maximum
#'   tree depth, `treedepth__ >= max_treedepth`; E-BFMI below 0.3 in a chain,
#'   from `energy__`;
#' - from the summary target: R-hat above 1.01, and an effective sample size,
#'   `min(ess_bulk, ess_tail)`, below 100 per chain (the chains counted in the
#'   diagnostics, so a vb or mle fit's ESS isn't checked).
#'
#' The thresholds are Stan's recommendations, fixed (decided on #443). A check
#' its targets don't allow isn't made, and isn't counted as passed: the
#' `checked` attribute lists those made.
#' @param diagnostics,summary The stored targets' values, or NULL.
#' @param max_treedepth The fit's, stan_health_targets()'s.
#' @return A data frame of problems: `check`, `problem`, `advice`, with the
#'   attribute `checked`.
#' @noRd
stan_health <- function(diagnostics = NULL, summary = NULL, max_treedepth = 10) {
  rows <- list()
  checked <- character()
  add <- function(check, problem, advice) {
    rows[[length(rows) + 1]] <<- data.frame(check = check, problem = problem, advice = advice)
  }
  has <- function(x, columns) is.data.frame(x) && all(columns %in% names(x))
  chains <- if (has(diagnostics, ".chain")) length(unique(diagnostics$.chain))
  reparameterise <- "reparameterise the model (a non-centred parameterisation, for a hierarchical one)"

  if (has(diagnostics, "divergent__")) {
    checked <- c(checked, "divergences")
    n <- sum(diagnostics$divergent__ %in% 1)
    if (n) {
      add("divergences",
          sprintf("%s after warmup, of %s.", count_label(n, "divergent transition"), format(nrow(diagnostics), big.mark = ",")),
          paste0("Raise adapt_delta (say 0.95 or 0.99), or ", reparameterise, "."))
    }
  }
  if (has(diagnostics, "treedepth__")) {
    checked <- c(checked, "treedepth")
    n <- sum(diagnostics$treedepth__ >= max_treedepth, na.rm = TRUE)
    if (n) {
      add("treedepth",
          sprintf("%s hit the maximum tree depth, %d.", count_label(n, "transition"), as.integer(max_treedepth)),
          paste0("An efficiency concern, not validity: raise max_treedepth, or ", reparameterise, "."))
    }
  }
  if (has(diagnostics, c("energy__", ".chain"))) {
    checked <- c(checked, "ebfmi")
    ebfmi <- vapply(split(diagnostics$energy__, diagnostics$.chain), function(e) {
      if (length(e) < 3 || stats::var(e) == 0) return(NA_real_)
      sum(diff(e)^2) / length(e) / stats::var(e)
    }, numeric(1))
    low <- sum(ebfmi < 0.3, na.rm = TRUE)
    if (low) {
      add("ebfmi",
          sprintf("E-BFMI below 0.3 in %d of %d chains (as low as %.2f): the sampler may not explore the posterior well.",
                  low, length(ebfmi), min(ebfmi, na.rm = TRUE)),
          paste0(toupper(substring(reparameterise, 1, 1)), substring(reparameterise, 2), ", or run more warmup iterations."))
    }
  }
  if (has(summary, "rhat") && any(!is.na(summary$rhat))) {
    checked <- c(checked, "rhat")
    rhat <- summary$rhat[!is.na(summary$rhat)]
    high <- sum(rhat > 1.01)
    if (high) {
      add("rhat",
          sprintf("R-hat up to %.2f, above 1.01, for %d of %d variables: the chains don't agree.", max(rhat), high, length(rhat)),
          paste0("Run more iterations, or ", reparameterise, "."))
    }
  }
  if (!is.null(chains) && has(summary, c("ess_bulk", "ess_tail"))) {
    ess <- pmin(summary$ess_bulk, summary$ess_tail)
    if (any(!is.na(ess))) {
      checked <- c(checked, "ess")
      need <- 100 * chains
      low <- sum(ess < need, na.rm = TRUE)
      if (low) {
        add("ess",
            sprintf("Effective sample size as low as %.0f, below %d (100 per chain, %d chains), for %d of %d variables.",
                    min(ess, na.rm = TRUE), need, chains, low, sum(!is.na(ess))),
            "Run more iterations, or thin less; a low ESS with a high R-hat points to the model.")
      }
    }
  }
  health <- if (length(rows)) do.call(rbind, rows) else data.frame(check = character(), problem = character(), advice = character())
  attr(health, "checked") <- checked
  health
}

#' The targets a Stan fit's health is read from, by any of the three
#'
#' A fit (`tar_stan_<method>_run()`), its summary (`<fit>$summary(`) and its
#' diagnostics (`<fit>$sampler_diagnostics(`), from the manifest's commands,
#' with the fit's `max_treedepth` (its command's, or Stan's 10).
#' @param name The focused target.
#' @param commands target_commands().
#' @return `list(fit, diagnostics, summary, max_treedepth)`, NULL for a
#'   target of none, or a fit with neither.
#' @noRd
stan_health_targets <- function(name, commands) {
  if (length(name) != 1 || !name %in% names(commands)) return(NULL)
  of <- function(method) {
    hit <- regmatches(commands, regexpr(paste0("[A-Za-z0-9_.]+(?=\\$", method, "\\()"), commands, perl = TRUE))
    stats::setNames(hit, names(commands)[grepl(paste0("[A-Za-z0-9_.]+\\$", method, "\\("), commands, perl = TRUE)])
  }
  summaries <- of("summary")
  diagnostics <- of("sampler_diagnostics")
  command <- commands[[name]]
  fit <- if (grepl("tar_stan_(mcmc|vb|mle)_run[(]", command)) {
    name
  } else if (name %in% names(summaries)) {
    summaries[[name]]
  } else if (name %in% names(diagnostics)) {
    diagnostics[[name]]
  }
  if (is.null(fit) || !fit %in% names(commands)) return(NULL)
  # A fit's own summary first (stantargets names it <call>_summary_<model>),
  # or the one in focus: a tar_stan_summary() of it is another.
  found <- function(x) {
    hit <- names(x)[x == fit]
    hit <- hit[order(hit != name, !grepl("_summary_", hit, fixed = TRUE))]
    if (length(hit)) hit[[1]]
  }
  depth <- regmatches(commands[[fit]], regexpr("max_treedepth = [0-9]+", commands[[fit]]))
  targets <- list(
    fit = fit, diagnostics = found(diagnostics), summary = found(summaries),
    max_treedepth = if (length(depth)) as.numeric(sub("max_treedepth = ", "", depth)) else 10
  )
  if (is.null(targets$diagnostics) && is.null(targets$summary)) return(NULL)
  targets
}

# stan_fit_health()'s results, by the targets read and their data hashes:
# each build of them is read once, by every pane and tar_board_state().
stan_health_cache <- new.env(parent = emptyenv())

#' A Stan fit's health, from its stored targets, once per build of them
#'
#' The one reading of it: the Value pane, the Problems pane and
#' tar_board_state() all come here (#443, phase 2).
#' @param name The fit, its summary or its diagnostics.
#' @param commands target_commands().
#' @param meta `tar_meta()`, with `name` and `data`: both targets must be
#'   built.
#' @param read A function that reads a target's value by name.
#' @return stan_health(), or NULL when it isn't a fit's or isn't built.
#' @noRd
stan_fit_health <- function(name, commands, meta, read = stan_read()) {
  targets <- stan_health_targets(name, commands)
  if (is.null(targets) || is.null(meta) || !"data" %in% names(meta)) return(NULL)
  names <- unlist(targets[c("diagnostics", "summary")])
  hashes <- meta$data[match(names, meta$name)]
  if (anyNA(hashes)) return(NULL)
  key <- paste(c(names, hashes, targets$max_treedepth), collapse = " ")
  if (is.null(stan_health_cache[[key]])) {
    value <- function(name) if (!is.null(name)) tryCatch(read(name), error = function(e) NULL)
    stan_health_cache[[key]] <- stan_health(value(targets$diagnostics), value(targets$summary), targets$max_treedepth)
  }
  stan_health_cache[[key]]
}

# Reads a target's value from the store.
stan_read <- function(store = targets::tar_config_get("store")) {
  function(name) targets::tar_read_raw(name, store = store)
}

#' Every built Stan fit's health: a row per check made
#'
#' For the Problems pane and tar_board_state(): a fit that passed is listed
#' too, so a reader knows what was checked, and none is called healthy by
#' default.
#' @inheritParams stan_fit_health
#' @return A data frame: `fit`, `check`, `ok`, `problem` and `advice` (NA
#'   when it passed).
#' @noRd
stan_fits_health <- function(commands, meta, read = stan_read()) {
  fits <- names(commands)[grepl("tar_stan_(mcmc|vb|mle)_run[(]", commands)]
  rows <- lapply(fits, function(fit) {
    health <- stan_fit_health(fit, commands, meta, read)
    checked <- attr(health, "checked")
    if (!length(checked)) return(NULL)
    at <- match(checked, health$check)
    data.frame(fit = fit, check = checked, ok = is.na(at), problem = health$problem[at], advice = health$advice[at])
  })
  empty <- data.frame(fit = character(), check = character(), ok = logical(), problem = character(), advice = character())
  out <- do.call(rbind, c(list(empty), rows))
  rownames(out) <- NULL
  out
}

# The checks, as the card names them.
stan_check_labels <- c(divergences = "divergences", treedepth = "tree depth", ebfmi = "E-BFMI", rhat = "R-hat", ess = "ESS")

#' The Value pane's card of a Stan fit's health: its problems with what to
#' try, or the checks made, none failed; nothing when none could be made
#' @param health stan_health().
#' @return A tag, or NULL.
#' @noRd
stan_health_ui <- function(health) {
  checked <- attr(health, "checked")
  if (!length(checked)) return(NULL)
  if (!nrow(health)) {
    return(pane_card(
      "Stan's checks", "stethoscope", class = "tb-stan-health", variant = "neutral",
      shiny::tags$p(class = "tb-description-text tb-stan-health-ok", paste0(
        "No problems in what was checked: ", and_list(unname(stan_check_labels[checked])), "."
      ))
    ))
  }
  pane_card(
    sprintf("Stan's checks: %s", count_label(nrow(health), "problem")), "stethoscope", class = "tb-stan-health",
    shiny::tags$ul(
      class = "list-group list-group-flush",
      lapply(seq_len(nrow(health)), function(i) {
        shiny::tags$li(
          class = "list-group-item tb-stan-problem", `data-check` = health$check[[i]],
          # One block: the item is a flex row (.tb-pane-card), the advice under the problem.
          shiny::tags$div(
            shiny::tags$div(health$problem[[i]]),
            shiny::tags$div(class = "small text-body-secondary", health$advice[[i]])
          )
        )
      })
    )
  )
}
