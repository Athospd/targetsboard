# Stan targets recognised by their role (#443, phase 1a), from the
# manifest of inst/examples/pipelines/targets_stan.R (phase 0's fixture).

stan_manifest <- function() readRDS(test_path("fixtures", "stan", "manifest.rds"))

test_that("each stantargets target gets its role, with its storage format", {
  kinds <- target_kinds(stan_manifest())
  expect_equal(kinds[["good_file_x"]], "stan:model:file")
  expect_equal(kinds[["comp"]], "stan:model:file")
  expect_equal(kinds[["good_data"]], "stan:data:qs")
  expect_equal(kinds[["sim_data"]], "stan:data:qs")
  expect_equal(kinds[["sim_batch"]], "stan:batch:rds")
  expect_equal(kinds[["good_mcmc_x"]], "stan:fit_mcmc:qs")
  expect_equal(kinds[["vb_vb_x"]], "stan:fit_vb:qs")
  expect_equal(kinds[["good_draws_x"]], "stan:draws:fst_tbl")
  expect_equal(kinds[["good_summary_x"]], "stan:summary:fst_tbl")
  expect_equal(kinds[["custom_summary"]], "stan:summary:fst_tbl")
  expect_equal(kinds[["good_diagnostics_x"]], "stan:diagnostics:fst_tbl")
  expect_equal(kinds[["sim_x"]], "stan:reps:fst_tbl")
  expect_equal(kinds[["postpred_gen"]], "stan:reps:fst_tbl")
  expect_equal(kinds[["quant"]], "stan:results:fst_tbl")
  # Every target of the pipeline is a Stan one.
  expect_setequal(names(kinds), stan_manifest()$name)
})

test_that("a pipeline without stantargets keeps its kinds", {
  manifest <- data.frame(
    name = c("a", "b", "c"),
    command = c("\"x.stan\"", "list()", "vctrs::vec_c(a = a)"),
    format = c("file", "qs", "rds")
  )
  expect_equal(unname(target_kinds(manifest)), c("file", "format:qs"))
})

test_that("a Stan target's hint says what it is and names its fit's other targets", {
  commands <- target_commands(stan_manifest())
  hint <- kind_hint("stan:fit_mcmc:qs", "good_mcmc_x", commands)
  expect_match(hint, "A Stan MCMC fit (stantargets)", fixed = TRUE)
  expect_match(hint, "good_summary_x", fixed = TRUE)
  expect_match(hint, "good_diagnostics_x", fixed = TRUE)
  expect_match(hint, "good_draws_x", fixed = TRUE)
  expect_match(hint, "custom_summary", fixed = TRUE) # a tar_stan_summary() of it, too
  expect_match(kind_hint("stan:diagnostics:fst_tbl"), "divergent__", fixed = TRUE)
  expect_match(kind_hint("stan:model:file"), "Stan model", fixed = TRUE)
  for (role in c("data", "batch", "draws", "summary", "reps", "results", "fit_vb", "fit_mle", "fit_gq")) {
    expect_type(kind_hint(paste0("stan:", role, ":qs")), "character")
  }
})

# #443, phase 1b: a family box per tar_stan_*() call.

test_that("each tar_stan_*() call's targets form one family, labelled by the call", {
  m <- stan_manifest()
  families <- stan_families(m)
  members <- function(label) sort(families$name[families$call == label])
  expect_equal(members("tar_stan_mcmc(good)"),
               sort(c("good_file_x", "good_data", "good_mcmc_x", "good_draws_x", "good_summary_x", "good_diagnostics_x")))
  expect_equal(members("tar_stan_vb(vb)"), sort(c("vb_file_x", "vb_data", "vb_vb_x", "vb_draws_x", "vb_summary_x")))
  # Several models in one call: one family.
  expect_true(all(c("example_mcmc_x", "example_mcmc_y", "example_data", "example_summary_y") %in% members("tar_stan_mcmc(example)")))
  # A rep study, with its batches and its combined results.
  expect_equal(members("tar_stan_mcmc_rep_summary(sim)"), sort(c("sim_batch", "sim_data", "sim_file_x", "sim_x", "sim")))
  expect_equal(members("tar_stan_mcmc_rep_draws(sbc)"), sort(c("sbc_batch", "sbc_data", "sbc_file_x", "sbc_x")))
  expect_true("postpred_gen" %in% members("tar_stan_gq_rep_summary(postpred)"))
  expect_true("default_sum" %in% members("tar_stan_mcmc_rep_summary(default_sum)"))
  # A summary of another call's fit, and compiling alone, stand outside.
  expect_false(any(c("custom_summary", "comp") %in% families$name))
})

test_that("each target of a call has its model; what the models share has none", {
  families <- stan_families(stan_manifest())
  model <- function(name) families$model[families$name == name]
  expect_equal(model("example_mcmc_x"), "x")
  expect_equal(model("example_summary_y"), "y")
  expect_equal(model("example_file_y"), "y")
  expect_equal(model("good_draws_x"), "x")
  expect_equal(model("quant_y"), "y")
  expect_equal(model("postpred_gen"), "gen")
  for (shared in c("example_data", "sim_batch", "sim_data", "quant")) expect_true(is.na(model(shared)), info = shared)
})

test_that("a pipeline without stantargets has no call families", {
  manifest <- data.frame(name = c("a_data", "a"), command = c("list()", "f(data = a_data)"))
  expect_equal(nrow(stan_families(manifest)), 0)
})

test_that("stan_model_path() reads a model-file target's command: a .stan path, quoted (#443, phase 1c)", {
  expect_equal(stan_model_path("\"x.stan\""), "x.stan")
  expect_equal(stan_model_path("\"models/eight schools.stan\""), "models/eight schools.stan")
  expect_null(stan_model_path("\"data.csv\""))
  expect_null(stan_model_path("read(\"x.stan\")"))
  expect_null(stan_model_path(NA_character_))
  expect_null(stan_model_path(NULL))
})

test_that("a changed .stan model is said so, in Why outdated (#443, phase 1c)", {
  reasons <- list(
    sitrep = data.frame(name = c("good_file_x", "data_file"), file = TRUE),
    vertices = data.frame(name = c("good_file_x", "data_file"), type = "stem", status = "outdated"),
    edges = data.frame(from = character(), to = character()),
    parents = NULL,
    manifest = data.frame(name = c("good_file_x", "data_file"), format = "file", command = c("\"x.stan\"", "\"d.csv\""))
  )
  why <- outdated_reasons(reasons)
  expect_equal(why$good_file_x, c(file = "Its Stan model, `x.stan`, changed, or is missing."))
  expect_equal(why$data_file, c(file = "Its file changed, or is missing."))
})

test_that("Open in editor on a model-file target opens its .stan file (#443, phase 1c)", {
  dir <- withr::local_tempdir()
  script <- file.path(dir, "_targets.R")
  writeLines(c("library(stantargets)", "list(tar_stan_mcmc(good, \"x.stan\", data = list()))"), script)
  writeLines("parameters { real y; }", file.path(dir, "x.stan"))
  commands <- c(good_file_x = "\"x.stan\"", good_mcmc_x = "stantargets::tar_stan_mcmc_run(...)")
  expect_equal(
    definition_location("good_file_x", script, commands),
    list(file = normalizePath(file.path(dir, "x.stan"), winslash = "/"), line = 1L)
  )
  # The rest as before: a fit opens its tar_stan_mcmc() call.
  expect_equal(definition_location("good_mcmc_x", script, commands)$line, 2L)
  # A model gone from the disk: the call, as before.
  unlink(file.path(dir, "x.stan"))
  expect_equal(definition_location("good_file_x", script, commands)$line, 2L)
})

test_that("a .stan file previews as Stan code (#443, phase 1c)", {
  path <- withr::local_tempfile(fileext = ".stan")
  writeLines("parameters { real y; }", path)
  html <- as.character(tar_board_preview(board_file(path)))
  expect_match(html, "<pre class=\"tb-preview-text language-stan\">", fixed = TRUE)
  expect_match(html, "parameters { real y; }", fixed = TRUE)
})

# #443, phase 1c: the compile note.

compile_case <- function(exe_age) {
  dir <- withr::local_tempdir(.local_envir = parent.frame())
  writeLines("parameters { real y; }", file.path(dir, "x.stan"))
  ended <- Sys.time()
  meta <- data.frame(name = c("fit", "other"), seconds = c(20, 1))
  meta$time <- c(ended, ended)
  if (!is.na(exe_age)) {
    writeLines("", file.path(dir, "x.exe"))
    Sys.setFileTime(file.path(dir, "x.exe"), ended - exe_age)
  }
  list(
    dir = dir, meta = meta,
    commands = c(file = "\"x.stan\"", fit = "stantargets::tar_stan_mcmc_run(stan_file = file, data = d)", other = "f(fit)")
  )
}

test_that("a fit whose model's executable was written while it ran includes compiling (#443, phase 1c)", {
  case <- compile_case(exe_age = 5) # written 5 s before the 20 s build ended
  expect_equal(stan_compiled(c("fit", "other", "file"), case$commands, case$meta, case$dir), "fit")
})

test_that("a fit whose executable was already there, or is gone, didn't compile (#443, phase 1c)", {
  before <- compile_case(exe_age = 600)
  expect_equal(stan_compiled("fit", before$commands, before$meta, before$dir), character())
  gone <- compile_case(exe_age = NA)
  expect_equal(stan_compiled("fit", gone$commands, gone$meta, gone$dir), character())
  # A fit not built yet: no metadata.
  expect_equal(stan_compiled("fit", gone$commands, gone$meta[0, ], gone$dir), character())
})

test_that("the executable without .exe counts too, as on Linux and macOS (#443, phase 1c)", {
  case <- compile_case(exe_age = NA)
  writeLines("", file.path(case$dir, "x"))
  Sys.setFileTime(file.path(case$dir, "x"), case$meta$time[1] - 3)
  expect_equal(stan_compiled("fit", case$commands, case$meta, case$dir), "fit")
})

test_that("the run summary says a run's fits compiled their model (#443, phase 1c)", {
  progress <- data.frame(name = "fit", type = "stem", parent = "fit", progress = "completed")
  now <- Sys.time()
  one <- run_summary(progress, "fit", started = now - 30, ended = now, compiled = "fit")
  html <- as.character(run_summary_tags(one))
  expect_match(html, "Includes compiling the Stan model of fit", fixed = TRUE)
  expect_true("compiled" %in% names(run_summary_shape(one)))
  two <- run_summary(progress, "fit", started = now - 30, ended = now, compiled = c("a", "b"))
  expect_match(as.character(run_summary_tags(two)), "Includes compiling the Stan models of a and b", fixed = TRUE)
  none <- as.character(run_summary_tags(run_summary(progress, "fit", started = now - 30, ended = now)))
  expect_no_match(none, "compiling", fixed = TRUE)
})
