# The pipeline-wide settings, read in the script's process (#477).

pipeline_settings <- function() {
  found <- callr::r(poller_why, args = list(script = "_targets.R"))
  expect_equal(found$errors, character())
  found$settings
}

test_that("a pipeline's own settings show, marked as changed; targets' defaults don't", {
  skip_on_cran()
  local_pipeline()
  defaults <- pipeline_settings()
  expect_setequal(defaults$name, c(
    "memory", "garbage_collection", "trust_timestamps", "format", "storage", "retrieval", "deployment",
    "controller", "seconds_meta_append", "seconds_meta_upload", "seconds_reporter"
  ))
  expect_false(any(defaults$changed))
  expect_equal(defaults$value[defaults$name == "trust_timestamps"], "not set")

  writeLines(c(
    "library(targets)",
    "tar_option_set(memory = 'transient', garbage_collection = 10, trust_timestamps = FALSE)",
    "list(tar_target(a, 1), tar_target(b, a + 1))"
  ), "_targets.R")
  targets::tar_config_set(seconds_meta_append = 5)
  settings <- pipeline_settings()
  changed <- settings[settings$changed, ]
  expect_setequal(changed$name, c("memory", "garbage_collection", "trust_timestamps", "seconds_meta_append"))
  expect_equal(changed$value[match(c("memory", "garbage_collection", "trust_timestamps", "seconds_meta_append"), changed$name)],
               c("transient", "10", "FALSE", "5"))
  expect_equal(changed$where[changed$name == "seconds_meta_append"], "_targets.yaml")
  expect_equal(changed$where[changed$name == "memory"], "tar_option_set()")
})

test_that("the Script tab's table links each setting to its help and marks the changed ones", {
  settings <- data.frame(
    name = c("memory", "seconds_meta_append"), value = c("transient", "0"),
    changed = c(TRUE, FALSE), where = c("tar_option_set()", "_targets.yaml")
  )
  html <- as.character(settings_table(settings))
  expect_match(html, "Pipeline settings", fixed = TRUE)
  expect_match(html, 'href="https://docs.ropensci.org/targets/reference/tar_option_set.html"', fixed = TRUE)
  expect_match(html, 'href="https://docs.ropensci.org/targets/reference/tar_make.html"', fixed = TRUE)
  expect_match(html, "why the board can lag during a run", fixed = TRUE)
  expect_equal(lengths(regmatches(html, gregexpr("tb-setting-changed", html, fixed = TRUE))), 1)
})
