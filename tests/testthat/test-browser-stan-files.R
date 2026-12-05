# A Stan model file in the board (#443, phase 1c): its preview coloured as
# Stan, and Why outdated naming it once it changes. A plain file target
# stands in for stantargets' model-file target: the same command, the
# quoted path, and no CmdStan needed.

test_that("a .stan model previews as Stan code, and its change is named", {
  dir <- local_pipeline()
  writeLines(c("parameters {", "  real y;", "}", "model {", "  y ~ normal(0, 1);", "}"), file.path(dir, "x.stan"))
  writeLines(c("library(targets)", "list(tar_target(good_file_x, \"x.stan\", format = \"file\"))"), file.path(dir, "_targets.R"))
  withr::with_dir(dir, targets::tar_make(reporter = "silent"))
  app <- local_board_app(dir, "stan-files")
  app$wait_for_js("document.querySelector(\".react-flow__node[data-id='good_file_x']\") !== null", timeout = 30000)
  wait_script_read(app) # read before the edit below, so only Refresh can show it (#554)

  app$click(selector = ".react-flow__node[data-id='good_file_x']")
  app$wait_for_js("document.querySelector(\".tb-node-toolbar [data-action='value']\") !== null")
  app$click(selector = ".tb-node-toolbar [data-action='value']")
  app$wait_for_js("document.querySelector('pre.language-stan[data-highlighted] .hljs-title') !== null", timeout = preview_timeout)
  # Its blocks and types coloured, as R's keywords and built-ins are.
  colour <- function(selector) app$get_js(sprintf("getComputedStyle(document.querySelector('%s')).color", selector))
  blocks <- app$get_js("[...document.querySelectorAll('pre.language-stan .hljs-title')].map(k => k.textContent)")
  expect_true(all(c("parameters", "model") %in% unlist(blocks)))
  expect_equal(colour("pre.language-stan .hljs-type"), "rgb(130, 80, 223)")
  expect_false(identical(colour("pre.language-stan .hljs-title"), colour("pre.language-stan")))

  # Changed: the board says it's the Stan model. A file target's file isn't
  # watched (only the script and what it sources), so Refresh reads it again.
  cat("  y ~ normal(0, 2);\n", file = file.path(dir, "x.stan"), append = TRUE)
  app$click(selector = "#board-script-refresh")
  app$wait_for_js("document.body.innerText.includes('Its Stan model, x.stan, changed')", timeout = 60000)
  succeed()
})
