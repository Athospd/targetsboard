# The last run as a report (#634): the exported page's header, values =
# FALSE, and tar_board_summary(). Headless: no board, no browser.

local_run_pipeline <- function(.env = parent.frame()) {
  dir <- local_pipeline(.env = .env)
  writeLines(c(
    "library(targets)",
    "tar_option_set(error = 'continue')",
    "list(",
    "  tar_target(data, paste0('secret', '-value-', 42)),",
    "  tar_target(careful, {warning('mind the gap'); nchar(data)}),",
    "  tar_target(boom, stop('kaboom\\nsecond line')),",
    "  tar_target(sq, seq_len(3), pattern = map(careful)),",
    "  tar_target(after, data),",
    "  tar_target(report, {writeLines(paste0('file', '-sentinel-', 7), 'out.txt'); 'out.txt'}, format = 'file')",
    ")"
  ), file.path(dir, "_targets.R"))
  withr::with_dir(dir, try(targets::tar_make(reporter = "silent"), silent = TRUE))
  dir
}

test_that("the exported page opens with the run: outcome, counts, problems as links, timeline", {
  dir <- local_run_pipeline()
  withr::local_dir(dir)
  suppressMessages(tar_board_export("board.html", callr_function = NULL))
  html <- paste(readLines("board.html", warn = FALSE), collapse = "\n")
  expect_match(html, "The last run: errored", fixed = TRUE)
  expect_match(html, "tb-run-summary-errored", fixed = TRUE)
  expect_match(html, "<b>1</b>[[:space:]]*errored")
  expect_match(html, "Started [0-9]{4}-[0-9]{2}-[0-9]{2} ")
  # Each problem a link to its target, with its message (targets keeps it
  # on one line).
  expect_match(html, 'class="btn btn-link btn-sm p-0 tb-export-problem" data-tb-input="tb_export_focus" data-tb-value="&quot;boom&quot;"', fixed = TRUE)
  expect_match(html, "errored: kaboom second line", fixed = TRUE)
  expect_match(html, "warned: mind the gap", fixed = TRUE)
  # The Log tab's timeline, a branch's bar showing its pattern.
  expect_match(html, "tb-timeline-lane", fixed = TRUE)
  expect_match(html, 'data-tb-value="&quot;sq&quot;"', fixed = TRUE)
  expect_match(html, "<!DOCTYPE html>", fixed = TRUE)
  expect_match(html, "secret-value-42", fixed = TRUE)
  expect_match(html, "file-sentinel-7", fixed = TRUE)
  # As a CI script calls it: written in its own R process.
  suppressMessages(utils::capture.output(tar_board_export("default.html")))
  expect_match(paste(readLines("default.html", warn = FALSE), collapse = "
"), '<details class="tb-fold tb-export-run', fixed = TRUE)
})

test_that("values = FALSE writes no value, and keeps facts, commands, errors and the run", {
  dir <- local_run_pipeline()
  withr::local_dir(dir)
  expect_message(tar_board_export("safe.html", values = FALSE, callr_function = NULL), "holds no values")
  html <- paste(readLines("safe.html", warn = FALSE), collapse = "\n")
  expect_no_match(html, "secret-value-42", fixed = TRUE)
  expect_no_match(html, "file-sentinel-7", fixed = TRUE)
  expect_match(html, "Values aren&#39;t included|Values aren't included")
  expect_match(html, "It errored: kaboom", fixed = TRUE)
  expect_match(html, 'paste0[(](&quot;|")secret')
  expect_match(html, "The last run: errored", fixed = TRUE)
})

test_that("tar_board_summary() writes the run as Markdown, appending to a file", {
  dir <- local_run_pipeline()
  withr::local_dir(dir)
  file <- tempfile(fileext = ".md")
  writeLines("before", file)
  md <- tar_board_summary(file)
  expect_identical(readLines(file), c("before", md))
  expect_identical(md[1], "### targets run errored")
  expect_match(md[3], "^Ended [0-9-]+ [0-9:]+ .*, after ")
  expect_match(md[4], "^[0-9]+ built, [0-9]+ skipped, 1 errored")
  expect_true("- `boom` errored: kaboom second line" %in% md)
  expect_true("- `careful` warned: mind the gap" %in% md)
  expect_true("**Slowest**" %in% md)
  expect_false(any(grepl("secret-value", md)))
  # "" prints it.
  expect_output(tar_board_summary(), "### targets run errored", fixed = TRUE)
})

test_that("with no run in the store, no header and no summary, without an error", {
  dir <- local_run_pipeline()
  withr::local_dir(dir)
  targets::tar_destroy(ask = FALSE)
  suppressMessages(tar_board_export("fresh.html", callr_function = NULL))
  expect_no_match(paste(readLines("fresh.html", warn = FALSE), collapse = "\n"), '<details class="tb-fold tb-export-run', fixed = TRUE)
  expect_message(expect_null(tar_board_summary()), "No run")
})


test_that("the run's start and end read in one time zone, the reader's", {
  # targets records the start in UTC, the progress file's time is local.
  withr::local_timezone("Etc/GMT+3")
  expect_identical(run_time_text(as.POSIXct("2026-12-07 19:37:08", tz = "UTC")), "2026-12-07 16:37:08 -03")
})
