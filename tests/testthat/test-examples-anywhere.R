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

test_that("the Stan examples copy their models next to the store, not into the package (#541)", {
  # Without stantargets (not on CRAN, so not in CI): the scripts' own stan()
  # and stan_dir, evaluated alone, with tar_path_script() naming the script.
  withr::local_dir(withr::local_tempdir())
  withr::local_envvar(TAR_CONFIG = NA, TAR_PROJECT = NA)
  models <- c(targets_stan.R = "x.stan", targets_stan_demo.R = "schools_centered.stan")
  for (name in names(models)) {
    model <- models[[name]]
    script <- system.file("examples", "pipelines", name, package = "targetsboard")
    env <- new.env(parent = asNamespace("targets"))
    env$tar_path_script <- function() script
    for (expr in as.list(parse(script))) {
      if (is.call(expr) && identical(expr[[1]], as.name("<-")) && as.character(expr[[2]]) %in% c("stan_dir", "stan")) eval(expr, env)
    }
    expect_true(is.function(env$stan), info = name)
    copy <- env$stan(model)
    expect_equal(normalizePath(copy), normalizePath(file.path("stan_files", model)), info = name)
    expect_true(file.exists(copy), info = name)
    # An edit to the copy sticks; the source, older, doesn't overwrite it.
    write("// edited", copy, append = TRUE)
    env$stan(model)
    expect_match(paste(readLines(copy), collapse = "
"), "// edited", fixed = TRUE, info = name)
    unlink("stan_files", recursive = TRUE)
  }
})
