# The last run's timeline (#478).

at <- function(s) as.POSIXct("2026-01-01 10:00:00", tz = "UTC") + s
timeline_meta <- function(name, end, seconds, type = "stem", parent = NA_character_, warnings = NA_character_) {
  meta <- data.frame(name = name, type = type, parent = parent, seconds = seconds, warnings = warnings)
  meta$time <- at(end)
  meta$children <- I(rep(list(NA_character_), length(name)))
  meta
}
done <- function(name, progress = "completed") data.frame(name = name, progress = progress)

test_that("targets one after another share a lane; the time between bars is targets' own", {
  meta <- timeline_meta(c("a", "b", "c"), end = c(2, 4, 7), seconds = c(1, 1.5, 2))
  tl <- run_timeline(meta, done(c("a", "b", "c")), created = "2026-01-01 10:00:00")
  expect_equal(tl$lanes, 1)
  expect_equal(tl$bars$start, c(1, 2.5, 5))
  expect_equal(tl$bars$end, c(2, 4, 7))
  expect_equal(tl$wall, 7)
  expect_equal(tl$outside, 7 - 4.5)
})

test_that("overlapping targets go on different lanes, packed greedily", {
  # Four sleeps on three workers: three at once, the fourth after the first.
  meta <- timeline_meta(c("w1", "w2", "w3", "w4"), end = c(3, 4, 5, 6), seconds = c(2, 3, 4, 2.5))
  tl <- run_timeline(meta, done(meta$name), created = "2026-01-01 10:00:00")
  expect_equal(tl$lanes, 3)
  expect_equal(tl$bars$lane[match(c("w1", "w2", "w3", "w4"), tl$bars$name)], c(1, 2, 3, 1))
  expect_equal(tl$outside, 1) # 0 to 1 s: nothing ran
  expect_equal(covered_seconds(c(0, 1, 5), c(2, 3, 6)), 4)
  expect_equal(pack_lanes(c(0, 0, 0), c(1, 1, 1)), 1:3)
  # The clocks' noise: 30 ms of overlap is one after the other (#492).
  expect_equal(pack_lanes(c(0, 0.97), c(1, 2)), c(1L, 1L))
  expect_equal(pack_lanes(c(0, 0.9), c(1, 2)), 1:2)
})

test_that("only the last run's built targets; status by errors and warnings; no process file: from the first bar", {
  meta <- timeline_meta(c("a", "b", "c", "skipped"), end = c(2, 3, 4, 1), seconds = c(1, 1, 1, 1),
                        warnings = c(NA, "careful", NA, NA))
  progress <- rbind(done(c("a", "b")), done("c", "errored"), done("skipped", "skipped"))
  tl <- run_timeline(meta, progress) # tar_process() rewrites with each run; none here
  expect_equal(tl$bars$name, c("a", "b", "c"))
  expect_equal(tl$bars$status, c("built", "warned", "errored"))
  expect_equal(tl$bars$start[[1]], 0) # from the first bar instead
  expect_null(run_timeline(meta, done("skipped", "skipped")))
  expect_null(run_timeline(NULL, progress))
})

test_that("branches are bars of their own, named as the canvas names them", {
  meta <- timeline_meta(c("p", "p_a", "p_b"), end = c(NA, 1, 2), seconds = c(2, 1, 1),
                        type = c("pattern", "branch", "branch"), parent = c(NA, "p", "p"))
  meta$children[[1]] <- c("p_a", "p_b")
  tl <- run_timeline(meta, done(c("p", "p_a", "p_b")))
  expect_equal(tl$bars$name, c("p_a", "p_b")) # the pattern has no time of its own
  expect_equal(tl$bars$label, c("p [1]", "p [2]"))
  labelled <- run_timeline(meta, done(c("p_a", "p_b")), labels = function(name) c("404.rmd", NA))
  expect_equal(labelled$bars$label, c(paste("p", intToUtf8(183L), "404.rmd"), "p [2]"))
})

test_that("the tab draws a lane per row and a bar per target, each showing its target on a click", {
  meta <- timeline_meta(c("w1", "w2"), end = c(3, 4), seconds = c(2, 3))
  tl <- run_timeline(meta, done(meta$name), created = "2026-01-01 10:00:00")
  html <- as.character(timeline_tags(tl, input_id = "tl-bar"))
  expect_equal(lengths(regmatches(html, gregexpr('class="tb-timeline-lane"', html, fixed = TRUE))), 2)
  expect_match(html, 'class="tb-timeline-bar tb-timeline-built" style="left: 25.000%; width: 50.000%;"', fixed = TRUE)
  expect_match(html, 'data-tb-input="tl-bar" data-tb-value="&quot;w1&quot;"', fixed = TRUE)
  expect_match(html, "1.0 s of 4.0 s outside targets", fixed = TRUE)
  expect_no_match(html, "still going", fixed = TRUE)
  expect_match(as.character(timeline_tags(tl, running = TRUE)), "still going", fixed = TRUE)
  expect_match(as.character(timeline_tags(NULL)), "No run to show yet", fixed = TRUE)
})

test_that("without crew, every bar is on one lane, whatever the clocks say (#563)", {
  # 200 ms of overlap: beyond the slack, but a plain tar_make() runs one
  # target at a time.
  meta <- timeline_meta(c("a", "b"), end = c(1, 2), seconds = c(1, 1.2))
  expect_equal(run_timeline(meta, done(meta$name), created = "2026-01-01 10:00:00")$lanes, 2)
  tl <- run_timeline(meta, done(meta$name), created = "2026-01-01 10:00:00", crew = FALSE)
  expect_equal(tl$lanes, 1)
  expect_equal(tl$bars$lane, c(1L, 1L))
})

test_that("a real run: its targets in order, its start from tar_process()", {
  skip_on_cran()
  local_pipeline()
  writeLines(c(
    "library(targets)",
    "list(tar_target(a, Sys.sleep(0.3)), tar_target(b, {Sys.sleep(0.2); a}), tar_target(x, 1:2), tar_target(y, x, pattern = map(x)))"
  ), "_targets.R")
  targets::tar_make(reporter = "silent")
  tl <- run_timeline(targets::tar_meta(targets_only = TRUE), targets::tar_progress(),
                     targets::tar_process(names = "created")$value[[1]], crew = FALSE)
  expect_setequal(tl$bars$name[!grepl("^y_", tl$bars$name)], c("a", "b", "x"))
  expect_equal(sum(grepl("^y_", tl$bars$name)), 2)
  expect_equal(tl$lanes, 1) # no crew: one after another
  expect_true(tl$bars$start[tl$bars$name == "a"] > 0) # the process started before a
  expect_true(tl$outside > 0)
  expect_true(tl$bars$end[tl$bars$name == "a"] <= tl$bars$start[tl$bars$name == "b"] + 0.05)
  # The same rows for agents.
  bars <- last_run_timeline(crew = FALSE)
  expect_equal(bars$name, tl$bars$name)
  expect_equal(attr(bars, "outside"), tl$outside)
})

test_that("a branch whose pattern hasn't finished keeps its own name, not [NA] (#657)", {
  meta <- timeline_meta(c("p_a", "p_b"), end = c(2, 3), seconds = c(1, 1), type = "branch", parent = "p")
  rows <- data.frame(name = c("p_a", "p_b"), parent = "p")
  expect_equal(timeline_labels(rows, meta), c("p_a", "p_b"))
  meta <- rbind(meta, timeline_meta("p", end = 3, seconds = 0, type = "pattern"))
  meta$children[[3]] <- c("p_a", "p_b")
  expect_equal(timeline_labels(rows, meta), c("p [1]", "p [2]"))
})
