#' What kind of target each one is, beyond tar_visnetwork()'s type
#'
#' The graph knows a target's type (stem, pattern, function, object). Its
#' icon also tells other kinds apart, which only its definition says:
#' `tar_manifest()`'s `format`, `iteration` and `command`. The first that
#' applies wins:
#' - a report: its command runs tarchetypes' renderer (`"quarto"`,
#'   `"rmarkdown"`);
#' - batched replications: `tar_rep()`, `tar_rep2()`, `tar_map_rep()`
#'   (`"rep"`, #157);
#' - a file: `format = "file"` (`"file"`);
#' - a URL: `format = "url"` (`"url"`);
#' - grouped data: `iteration = "group"`, as `tar_group_by()` gives
#'   (`"group"`);
#' - a storage format other than rds: `"format:<format>"`, e.g. `"format:qs"`.
#'
#' A stantargets target comes before all of these (#443): `"stan:<role>:<format>"`,
#' e.g. `"stan:fit_mcmc:qs"`, its role from stan_roles().
#'
#' @param manifest `targets::tar_manifest()` with `name`, `format`,
#'   `iteration` and `command`, as the poller writes it, or NULL.
#' @return A named character vector, by target, for the targets of those
#'   kinds only.
#' @noRd
target_kinds <- function(manifest) {
  none <- stats::setNames(character(), character())
  if (is.null(manifest) || !nrow(manifest) || !"name" %in% names(manifest)) return(none)
  column <- function(name) if (name %in% names(manifest)) as.character(manifest[[name]]) else rep("", nrow(manifest))
  command <- column("command")
  format <- column("format")
  iteration <- column("iteration")
  kind <- rep(NA_character_, nrow(manifest))
  set <- function(which, value) kind[is.na(kind) & which] <<- value
  roles <- stan_roles(manifest$name, command)
  stored_as <- ifelse(is.na(format) | !nzchar(format), "rds", sub("^format_custom.*", "custom", format))
  set(!is.na(roles), paste("stan", roles, stored_as, sep = ":"))
  set(grepl("tar_quarto(_rep)?_run", command), "quarto")
  set(grepl("tar_render(_rep)?_run", command), "rmarkdown")
  set(grepl("tar_rep2?_run[(]", command), "rep")
  set(format %in% c("file", "file_fast"), "file")
  set(format %in% "url", "url")
  set(iteration %in% "group", "group")
  stored <- !is.na(format) & nzchar(format) & !format %in% c("rds", "file", "file_fast", "url")
  # tar_format()'s carries its code, encoded: named only as custom.
  format[startsWith(format, "format_custom")] <- "custom"
  kind[is.na(kind) & stored] <- paste0("format:", format[is.na(kind) & stored])
  keep <- !is.na(kind)
  stats::setNames(kind[keep], manifest$name[keep])
}

#' Each stantargets target's role (#443), from its command and the commands
#' that use it, as phase 0's run showed them
#'
#' - `fit_mcmc`, `fit_vb`, `fit_mle`, `fit_gq`: `tar_stan_<method>_run()`;
#' - `reps`: a rep study's batches, `tar_stan_<method>_rep_run()`;
#' - `results`: `vctrs::vec_c()` of `reps` targets, the rep study's value;
#' - `draws`, `diagnostics`: a fit's `$draws()`, `$sampler_diagnostics()`;
#' - `summary`: `tar_stan_summary_join_data()`;
#' - `model`: `tar_stan_compile_run()`, or a fit's `stan_file =` target;
#' - `data`: `tar_stan_rep_data_batch()`, or a fit's `data =` target;
#' - `batch`: the batch numbers `tar_stan_rep_data_batch()` maps over.
#' @param names,command The manifest's names and commands.
#' @return A character vector, NA for the others.
#' @noRd
stan_roles <- function(names, command) {
  role <- rep(NA_character_, length(names))
  if (!any(grepl("stantargets::", command, fixed = TRUE))) return(role)
  set <- function(which, value) role[is.na(role) & which] <<- value
  fit <- regmatches(command, regexpr("tar_stan_(mcmc|vb|mle|gq)_run[(]", command))
  set(grepl("tar_stan_(mcmc|vb|mle|gq)_run[(]", command),
      paste0("fit_", sub("tar_stan_(mcmc|vb|mle|gq)_run[(]", "\\1", fit)))
  set(grepl("tar_stan_[a-z]+_rep_run[(]", command), "reps")
  set(grepl("$sampler_diagnostics(", command, fixed = TRUE), "diagnostics")
  set(grepl("tar_stan_summary_join_data(", command, fixed = TRUE), "summary")
  set(grepl("$draws(", command, fixed = TRUE), "draws")
  set(grepl("tar_stan_compile_run(", command, fixed = TRUE), "model")
  set(grepl("tar_stan_rep_data_batch(", command, fixed = TRUE), "data")
  # Targets named in the Stan targets' commands: a symbol argument's.
  used_as <- function(arg, calls) {
    users <- command[grepl(calls, command)]
    unique(unlist(lapply(users, function(code) {
      call <- tryCatch(str2lang(code), error = function(e) NULL)
      if (!is.call(call)) return(character())
      value <- if (is.numeric(arg)) (if (length(call) > arg) call[[arg + 1]]) else call[[arg]]
      if (is.name(value)) as.character(value)
    })))
  }
  set(names %in% used_as("stan_file", "tar_stan_[a-z_]+_run[(]"), "model")
  set(names %in% used_as("data", "tar_stan_(mcmc|vb|mle|gq)_run[(]"), "data")
  set(names %in% used_as(2, "tar_stan_rep_data_batch[(]"), "batch")
  # A rep study's value: vctrs::vec_c() of its batches' targets.
  combined <- vapply(command, function(code) {
    if (!startsWith(code, "vctrs::vec_c(")) return(FALSE)
    call <- tryCatch(str2lang(code), error = function(e) NULL)
    args <- if (is.call(call)) as.list(call)[-1]
    length(args) > 0 && all(vapply(args, function(a) is.name(a) && as.character(a) %in% names[role %in% "reps"], logical(1)))
  }, logical(1), USE.NAMES = FALSE)
  set(combined, "results")
  role
}

#' The .stan file a model-file target tracks (#443, phase 1c)
#'
#' stantargets writes it as the file target's whole command, a quoted path:
#' `"x.stan"`, relative to the pipeline's folder.
#' @param command A target's command, from the manifest.
#' @return The path, or NULL for any other command.
#' @noRd
stan_model_path <- function(command) {
  if (length(command) != 1 || is.na(command)) return(NULL)
  value <- tryCatch(str2lang(command), error = function(e) NULL)
  if (is.character(value) && length(value) == 1 && grepl("[.]stan$", value, ignore.case = TRUE)) value
}

#' The Stan fits whose last build includes compiling their model (#443, phase 1c)
#'
#' A guess, as targets can't time compiling apart from sampling: cmdstanr
#' writes the model's executable next to its `.stan` file (`x.exe`, or `x`
#' off Windows), so an executable written during the fit's build means the
#' build compiled it.
#' @param names The targets to look at; those that aren't fits are left out.
#' @param commands Every target's command (target_commands()).
#' @param meta `tar_meta()`, with `name`, `time` (when the build ended) and
#'   `seconds`.
#' @param dir The pipeline's folder, which the model's path is relative to.
#' @return The names of those fits.
#' @noRd
stan_compiled <- function(names, commands, meta, dir = board_dir()) {
  if (is.null(meta) || !all(c("name", "time", "seconds") %in% names(meta))) return(character())
  fits <- names[names %in% meta$name & names %in% names(commands)]
  fits <- fits[grepl("tar_stan_(mcmc|vb|mle|gq)_run[(]", commands[fits])]
  compiled <- vapply(fits, function(name) {
    call <- tryCatch(str2lang(commands[[name]]), error = function(e) NULL)
    file <- if (is.call(call)) call[["stan_file"]]
    model <- if (is.name(file)) stan_model_path(unname(commands[as.character(file)]))
    if (is.null(model)) return(FALSE)
    exe <- file.path(dir, sub("[.]stan$", "", model, ignore.case = TRUE))
    written <- file.mtime(c(exe, paste0(exe, ".exe")))
    row <- meta[match(name, meta$name), ]
    ended <- as.POSIXct(row$time)
    started <- ended - row$seconds
    # A second's slack: file times and targets' clock round differently.
    any(written >= started - 1 & written <= ended + 1, na.rm = TRUE)
  }, logical(1))
  fits[compiled]
}

#' What a target's kind means, in a line for the Value pane (#157)
#' @param kind A target_kinds() value, or NULL.
#' @param name,commands The target and every target's command
#'   (target_commands()): a Stan fit's hint names its draws, summaries and
#'   diagnostics.
#' @return Text, or NULL for a kind its icon says enough about.
#' @noRd
kind_hint <- function(kind, name = NULL, commands = NULL) {
  if (length(kind) != 1 || is.na(kind)) return(NULL)
  if (startsWith(kind, "stan:")) return(stan_hint(strsplit(kind, ":", fixed = TRUE)[[1]][[2]], name, commands))
  if (startsWith(kind, "format:")) {
    format <- sub("^format:", "", kind)
    if (format == "custom") {
      return("Stored in a custom format (tar_format()): reading it runs the pipeline's own code.")
    }
    if (format == "torch") return("A torch model or tensor (tar_torch()): reading it needs the torch package.")
    if (format == "keras") return("A keras model (tar_keras()): reading it needs the keras package.")
    return(paste0("Stored as ", format, " (format = \"", format, "\"), not rds: reading it needs that format's package."))
  }
  switch(kind,
    rep = "Batched replications: each branch is a batch of reps, and its value has a row per rep.",
    url = "A URL: targets reruns it when the URL's ETag or last-modified time changes.",
    group = "Grouped data (iteration = \"group\"): a pattern that maps over it gets one branch per group.",
    NULL
  )
}

#' Each target's command, as it runs
#'
#' From `tar_manifest()`, which the poller reads: the command after
#' metaprogramming (`tar_map()`, `tar_eval()`, `tar_combine()`, hooks), not
#' always what the author wrote.
#' @param manifest `targets::tar_manifest(fields = c("name", ..., "command"))`.
#' @return A named character vector: target name to command.
#' @noRd
target_commands <- function(manifest) {
  none <- stats::setNames(character(), character())
  if (is.null(manifest) || !nrow(manifest) || !all(c("name", "command") %in% names(manifest))) return(none)
  keep <- !is.na(manifest$command) & nzchar(manifest$command)
  stats::setNames(as.character(manifest$command[keep]), manifest$name[keep])
}

# targets' own defaults, as tar_option_get() gives them in a fresh session
# (targets 1.12.1); NA: none, the setting is shown only when set.
# test-target-settings.R checks them against the installed targets.
setting_defaults <- c(
  pattern = NA, iteration = "vector", memory = "auto", storage = "worker", retrieval = "auto",
  deployment = "worker", error = "stop", priority = "0", repository = "local", resources = NA
)

#' Each target's settings, as they run
#'
#' From `tar_manifest()`, which the poller reads, with `resources` as text
#' (the kinds set, and crew's controller).
#' @param manifest `targets::tar_manifest()`, with the fields of
#'   `setting_defaults`.
#' @return A data frame: `name`, then one text column per setting it has.
#' @noRd
target_settings <- function(manifest) {
  if (is.null(manifest) || !nrow(manifest) || !"name" %in% names(manifest)) return(NULL)
  fields <- intersect(names(setting_defaults), names(manifest))
  if (!length(fields)) return(NULL)
  out <- as.data.frame(manifest)[c("name", fields)]
  out[fields] <- lapply(out[fields], function(x) if (is.list(x)) NA_character_ else as.character(x))
  out
}

#' A Stan target's line for the Value pane (#443): what it holds, and for a
#' fit, the targets that read it
#' @noRd
stan_hint <- function(role, name = NULL, commands = NULL) {
  methods <- c(fit_mcmc = "MCMC", fit_vb = "variational", fit_mle = "optimisation (MLE)", fit_gq = "generated quantities")
  if (role %in% names(methods)) {
    users <- if (length(name) == 1 && length(commands)) {
      names(commands)[grepl(paste0(name, "$"), commands, fixed = TRUE)]
    }
    return(paste0(
      "A Stan ", methods[[role]], " fit (stantargets). A stored fit has no CmdStan output files: ",
      if (length(users)) paste0("read its targets instead: ", paste(users, collapse = ", "), ".") else "read its draws and summary targets instead."
    ))
  }
  switch(role,
    model = "The Stan model (stantargets): its fits rerun when the model changes. The compiled model sits beside it, untracked.",
    data = "The data a Stan model is given (stantargets).",
    batch = "The batch numbers a Stan rep study maps over (stantargets).",
    draws = "A Stan fit's posterior draws (stantargets): a row per draw, with .chain, .iteration and .draw.",
    summary = "A Stan fit's summary (stantargets): a row per variable, with its R-hat and effective sample sizes when asked for.",
    diagnostics = "A Stan fit's sampler diagnostics (stantargets): divergent__, treedepth__ and energy__ per draw, sampling iterations only.",
    reps = "A Stan rep study's batches (stantargets): each branch fits the model to simulated datasets, a row per variable and rep.",
    results = "A Stan rep study's results (stantargets): every batch's rows, with .rep, .dataset_id and .seed to find a rep.",
    NULL
  )
}
