# A family box around each tar_stan_*() call's targets (#443, phase 1b),
# from their commands: the script holds stantargets' own targets, written
# out, so stantargets needn't be installed.

test_that("a tar_stan_mcmc() call's targets sit in one box labelled by the call", {
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(good_file_x, 'x.stan', format = 'file'),",
    "  tar_target(good_data, list(n = 10)),",
    "  tar_target(good_mcmc_x, stantargets::tar_stan_mcmc_run(stan_file = good_file_x, data = good_data)),",
    "  tar_target(good_draws_x, good_mcmc_x$draws()),",
    "  tar_target(apart, good_draws_x)",
    ")"
  ), file.path(dir, "_targets.R"))
  writeLines("parameters {}", file.path(dir, "x.stan"))
  app <- local_board_app(dir, "stan_family")
  label <- "Array.from(document.querySelectorAll('.tb-family-label')).map((x) => x.textContent)"
  app$wait_for_js(sprintf("%s.includes('tar_stan_mcmc(good)')", label), timeout = 60000)
  expect_equal(app$get_js(sprintf("%s.length", label)), 1)
  # Folded, the call is one node per model, beside the data its models share.
  app$click(selector = ".tb-family button")
  app$wait_for_js("document.querySelector('.tb-family-folded') !== null", timeout = 30000)
  expect_match(app$get_js("document.querySelector('.tb-family-folded .tb-family-label').textContent"), "tar_stan_mcmc(good)", fixed = TRUE)
  shown <- "Array.from(document.querySelectorAll('.react-flow__node')).filter((n) => n.style.visibility !== 'hidden' && n.offsetParent !== null).map((n) => n.textContent)"
  app$wait_for_js(sprintf("%s.some((t) => t.includes('x (3)'))", shown), timeout = 30000)
  expect_true(app$get_js(sprintf("%s.some((t) => t.includes('good_data'))", shown)))
})

test_that("the first layout knows the calls, which come after the graph", {
  # `good_extra` (no Stan role, so not the call's) feeds the fit like its targets, and sorts between them: without the call
  # known, it keeps the script's place, between them, inside their box.
  dir <- local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(",
    "  tar_target(good_file_x, 'x.stan', format = 'file'),",
    "  tar_target(good_extra, 1),",
    "  tar_target(good_data, list(n = 10)),",
    "  tar_target(good_mcmc_x, stantargets::tar_stan_mcmc_run(stan_file = good_file_x, data = good_data, seed = good_extra)),",
    "  tar_target(good_draws_x, good_mcmc_x$draws())",
    ")"
  ), file.path(dir, "_targets.R"))
  writeLines("parameters {}", file.path(dir, "x.stan"))
  app <- local_board_app(dir, "stan_first_layout")
  app$wait_for_js("document.querySelector('.tb-family') !== null", timeout = 60000)
  Sys.sleep(2)
  inside <- "(() => {
    const box = document.querySelector('.tb-family').getBoundingClientRect();
    const node = document.querySelector('.react-flow__node[data-id=\"good_extra\"]').getBoundingClientRect();
    return node.top < box.bottom && node.bottom > box.top && node.left < box.right && node.right > box.left;
  })()"
  expect_false(app$get_js(inside))
})
