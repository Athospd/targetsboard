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
