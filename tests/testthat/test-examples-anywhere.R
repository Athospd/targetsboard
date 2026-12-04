# The showcases read from the installed package, from any folder (#530):
# each script finds its own files next to itself, not in a clone's inst/.
# The judicial example has a full run of its own in test-judicial-example.R.

test_that("each showcase reads from outside the repository", {
  skip_on_cran()
  showcases <- c("stan_demo", "airquality", "preview_gallery", "database", "and_tidymodels", "randomly_breaking")
  withr::local_dir(withr::local_tempdir())
  withr::local_envvar(TAR_CONFIG = NA, TAR_PROJECT = NA)
  for (name in showcases) {
    script <- system.file("examples", "pipelines", paste0("targets_", name, ".R"), package = "targetsboard")
    manifest <- tryCatch(targets::tar_manifest(script = script, callr_function = NULL), error = identity)
    # A package an example needs and this machine lacks isn't what's tested.
    if (inherits(manifest, "error") && grepl("there is no package", conditionMessage(manifest))) next
    expect_false(inherits(manifest, "error"), label = paste(name, if (inherits(manifest, "error")) conditionMessage(manifest)))
  }
  expect_false(dir.exists("_targets"))
})
