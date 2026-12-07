# The run summary module in the Control Panel (#140).

progress_of <- function(...) {
  rows <- list(...)
  data.frame(
    name = vapply(rows, `[[`, "", 1),
    type = vapply(rows, `[[`, "", 2),
    parent = vapply(rows, \(r) if (length(r) > 3) r[[4]] else r[[1]], ""),
    progress = vapply(rows, `[[`, "", 3)
  )
}

test_that("run_summary() counts targets, a pattern once, as the canvas (#638)", {
  progress <- progress_of(
    c("a", "stem", "completed"),
    c("b", "stem", "skipped"),
    c("p", "pattern", "dispatched"),
    c("p_1", "branch", "completed", "p"),
    c("p_2", "branch", "dispatched", "p"),
    c("e", "stem", "errored")
  )
  started <- as.POSIXct("2026-11-25 10:00:00")
  s <- run_summary(progress, c("a", "b", "p", "e", "later", "last"), started = started,
                   running = TRUE, now = started + 42)
  expect_equal(s[c("built", "skipped", "running_targets", "errored", "canceled", "to_go")],
               list(built = 1L, skipped = 1L, running_targets = 1L, errored = 1L, canceled = 0L, to_go = 2L))
  expect_equal(s$branches[c("total", "built", "running")], list(total = 2L, built = 1L, running = 1L))
  expect_equal(s$elapsed, 42)
  expect_true(s$running)
})

test_that("a finished run's time runs to its last progress, and an unknown start gives no time", {
  progress <- progress_of(c("a", "stem", "completed"))
  started <- as.POSIXct("2026-11-25 10:00:00")
  s <- run_summary(progress, "a", started = started, ended = started + 72, running = FALSE)
  expect_equal(s$elapsed, 72)
  expect_false(s$running)
  expect_true(is.na(run_summary(progress, "a", started = NA, ended = started)$elapsed))
  # A process that started after the last progress: not this run's.
  expect_true(is.na(run_summary(progress, "a", started = started + 5, ended = started)$elapsed))
})

test_that("no progress, no summary", {
  expect_null(run_summary(NULL))
  expect_null(run_summary(progress_of()[0, ]))
})

test_that("format_elapsed() reads as a clock", {
  expect_equal(format_elapsed(42), "0:42")
  expect_equal(format_elapsed(725), "12:05")
  expect_equal(format_elapsed(3729), "1:02:09")
  expect_true(is.na(format_elapsed(NA)))
})

test_that("run_summary_tags() says Running with the clock and what's to go, then Last run", {
  progress <- progress_of(c("a", "stem", "completed"), c("e", "stem", "errored"))
  now <- as.POSIXct("2026-11-25 10:00:42")
  going <- as.character(run_summary_tags(run_summary(progress, c("a", "e", "z"), started = now - 42, running = TRUE, now = now)))
  expect_match(going, "Running")
  expect_match(going, "0:42", fixed = TRUE)
  expect_match(going, "<b>1</b>[[:space:]]*to go")
  expect_match(going, "tb-run-count-errored", fixed = TRUE)

  done <- as.character(run_summary_tags(run_summary(progress, c("a", "e"), started = now - 42, ended = now)))
  expect_match(done, "Last run")
  expect_no_match(done, "to go")
  expect_no_match(done, "data-count=\"canceled\"", fixed = TRUE)
  expect_null(run_summary_tags(NULL))
})

test_that("run_summary_server() checks its arguments", {
  args <- list(board = shiny::reactive(NULL), running = shiny::reactive(FALSE), progress = shiny::reactive(NULL))
  for (name in names(args)) {
    expect_error(do.call(run_summary_server, c("s", utils::modifyList(args, stats::setNames(list(1), name)))), "is.reactive")
  }
})

test_that("run_summary_server() shows the last run from the store and returns it", {
  skip_on_cran()
  local_pipeline(make = TRUE)
  args <- list(
    board = shiny::reactiveVal(list(x = targets::tar_visnetwork(targets_only = TRUE)$x)),
    running = shiny::reactiveVal(FALSE),
    progress = shiny::reactiveVal(list(mtime = NA, data = NULL))
  )
  shiny::testServer(run_summary_server, args = args, {
    # Before any run: nothing.
    expect_null(session$returned())
    expect_null(output$summary$html)

    args$progress(list(
      mtime = file.mtime(file.path("_targets", "meta", "progress")),
      data = targets::tar_progress(fields = c("type", "parent", "progress"))
    ))
    session$flushReact()
    summary <- session$returned()
    expect_false(summary$running)
    expect_equal(summary$built, 3L)
    expect_false(is.na(summary$elapsed))
    expect_match(output$summary$html, "Last run")
    expect_match(output$summary$html, "tb-run-elapsed")
  })
})

test_that("run_summary_tags() shows a bar of the run's parts, and errored mid-run only once there is one", {
  progress <- data.frame(
    name = c("a", "b", "c"), type = "stem", parent = c("a", "b", "c"),
    progress = c("completed", "skipped", "dispatched")
  )
  now <- as.POSIXct("2026-11-26 10:00:10")
  going <- as.character(run_summary_tags(run_summary(progress, c("a", "b", "c", "d"), started = now - 5, running = TRUE, now = now)))
  expect_match(going, "tb-run-bar-built\" style=\"width: 25.00%", fixed = TRUE)
  expect_match(going, "tb-run-bar-running", fixed = TRUE)
  expect_match(going, "tb-run-bar-errored\" style=\"width: 0.00%", fixed = TRUE) # there, empty
  expect_no_match(going, "data-count=\"errored\"", fixed = TRUE) # no count before an error
  done <- as.character(run_summary_tags(run_summary(progress[1:2, ], c("a", "b"), started = now - 5, ended = now)))
  expect_match(done, "<b>0</b>[[:space:]]*errored")
  expect_match(done, "tb-run-summary-done", fixed = TRUE)
  # The server's clock: an output in place of the time as text.
  clock <- as.character(run_summary_tags(run_summary(progress, "a", started = now - 5, ended = now),
                                         elapsed = shiny::span(id = "clock")))
  expect_match(clock, "id=\"clock\"", fixed = TRUE)
  expect_no_match(clock, "0:05", fixed = TRUE)
})

test_that("run_targets(): those asked for and all they depend on (#181)", {
  edges <- data.frame(from = c("a", "b", "b", "x"), to = c("b", "c", "d", "y"))
  targets <- c("a", "b", "c", "d", "x", "y")
  expect_equal(run_targets(targets, edges), targets)
  expect_equal(run_targets(targets, edges, "c"), c("a", "b", "c"))
  expect_equal(run_targets(targets, edges, c("d", "y")), c("a", "b", "d", "x", "y"))
  # A partial run's summary: nothing outside it to go.
  progress <- data.frame(name = c("a", "b"), type = "stem", parent = c("a", "b"), progress = c("skipped", "completed"))
  s <- run_summary(progress, run_targets(targets, edges, "c"), started = Sys.time(), running = TRUE)
  expect_equal(s$to_go, 1)
})

test_that("a run just started shows none of the last run's clock or counts (#183)", {
  t0 <- as.POSIXct("2026-11-26 10:00:00", tz = "UTC")
  last <- data.frame(name = c("a", "b"), type = "stem", parent = c("a", "b"), progress = "completed")
  # Not recorded yet: the process file is the last run's.
  expect_equal(current_run(last, t0, t0 - 30, recorded = FALSE), list(progress = NULL, started = NA))
  # Recorded, but the progress file is older than the run.
  expect_null(current_run(last, t0 - 20, t0, recorded = TRUE)$progress)
  expect_equal(current_run(last, t0 - 20, t0, recorded = TRUE)$started, t0)
  # This run's.
  expect_equal(current_run(last, t0 + 3, t0, recorded = TRUE)$progress, last)
  # Running with nothing yet: zero counts, all to go, no clock.
  s <- run_summary(NULL, c("a", "b", "c"), started = NA, running = TRUE)
  expect_true(s$running)
  expect_true(is.na(s$elapsed))
  expect_equal(c(s$built, s$skipped, s$to_go), c(0, 0, 3))
  expect_null(run_summary(NULL, c("a", "b"), running = FALSE))
})

test_that("a run stopped by the user is stopped, its canceled targets grey, not errored (#204)", {
  now <- as.POSIXct("2026-11-26 10:00:10")
  progress <- data.frame(name = c("a", "b"), type = "stem", parent = c("a", "b"), progress = c("completed", "canceled"))
  stopped <- run_summary(progress, c("a", "b"), started = now - 5, ended = now)
  html <- as.character(run_summary_tags(stopped))
  expect_match(html, "tb-run-summary-stopped", fixed = TRUE)
  expect_match(html, "tb-run-bar-canceled\" style=\"width: 50.00%", fixed = TRUE)
  expect_match(html, "tb-run-bar-errored\" style=\"width: 0.00%", fixed = TRUE)
  expect_equal(run_summary_shape(stopped)$state, "stopped")
  # An error says more than the stop.
  progress$progress[2] <- "errored"
  progress <- rbind(progress, data.frame(name = "c", type = "stem", parent = "c", progress = "canceled"))
  expect_equal(run_summary_shape(run_summary(progress, c("a", "b", "c"), started = now - 5, ended = now))$state, "errored")
})

test_that("a run the board stopped reads as stopped, up to the stop, though targets wrote no canceled (#348)", {
  now <- as.POSIXct("2026-11-26 10:00:10")
  # Stop kills the process: its last line is b's dispatch, never canceled.
  progress <- data.frame(name = c("a", "b"), type = "stem", parent = c("a", "b"), progress = c("completed", "dispatched"))
  summary <- run_summary(progress, c("a", "b", "c"), started = now - 6, ended = now - 5, stopped = now)
  expect_equal(summary$canceled, 1L)
  expect_equal(summary$running_targets, 0L)
  expect_equal(summary$elapsed, 6)
  expect_equal(run_summary_shape(summary)$state, "stopped")
  # Not stopped: as before, the progress file's last write ends it.
  done <- run_summary(progress, c("a", "b", "c"), started = now - 6, ended = now - 5)
  expect_equal(done$canceled, 0L)
  expect_equal(done$elapsed, 1)
  # A stop older than the progress: another run since, which it doesn't touch.
  later <- run_summary(progress, c("a", "b", "c"), started = now - 6, ended = now - 5, stopped = now - 60)
  expect_equal(later$canceled, 0L)
  # A run going isn't stopped yet.
  going <- run_summary(progress, c("a", "b", "c"), started = now - 6, running = TRUE, now = now, stopped = now)
  expect_equal(going$running_targets, 1L)
})

test_that("run_summary_server() reads the stop from the run module (#348)", {
  now <- Sys.time()
  args <- list(
    board = shiny::reactiveVal(list(x = list(nodes = data.frame(id = c("a", "b"), type = "stem", status = "uptodate"),
                                             edges = data.frame(from = character(), to = character())))),
    running = shiny::reactiveVal(FALSE),
    progress = shiny::reactiveVal(list(
      mtime = now - 5,
      data = data.frame(name = c("a", "b"), type = "stem", parent = c("a", "b"), progress = c("completed", "dispatched"))
    )),
    stopped = shiny::reactiveVal(now)
  )
  shiny::testServer(run_summary_server, args = args, {
    session$flushReact()
    expect_equal(session$returned()$canceled, 1L)
    expect_match(output$summary$html, "tb-run-summary-stopped", fixed = TRUE)
  })
})

test_that("the code that profiles a whole run: profvis aggregated, or proffer, and the lock let go (#476)", {
  code <- profile_run_code("profvis")
  expect_match(code, "results <- profvis::profvis(", fixed = TRUE)
  expect_match(code, "targets::tar_make(callr_function = NULL, use_crew = FALSE, as_job = FALSE)", fixed = TRUE)
  expect_match(code, "print(results, aggregate = TRUE)", fixed = TRUE)
  expect_match(code, "on.exit(targetsboard::mark_run_ended())", fixed = TRUE)
  expect_match(code, "rebuilds the outdated targets only", fixed = TRUE)
  expect_no_match(code, "names =", fixed = TRUE) # the whole pipeline

  code <- profile_run_code("proffer", script = "pipelines/a.R", store = "stores/a", dir = "/work")
  expect_match(code, "proffer::pprof(", fixed = TRUE)
  expect_no_match(code, "profvis", fixed = TRUE)
  expect_match(code, 'targets::tar_make(script = "pipelines/a.R", store = "stores/a", callr_function = NULL', fixed = TRUE)
  expect_match(code, 'mark_run_ended(store = "stores/a")', fixed = TRUE)
  expect_match(code, "^# Run from /work")
  # The debug run shares the same arguments.
  expect_match(debug_run_code("a"), "callr_function = NULL, use_crew = FALSE, as_job = FALSE", fixed = TRUE)
})

test_that("the summary offers the whole run's profile after a run, not during one (#476)", {
  done <- run_summary(data.frame(name = "a", progress = "completed"), targets = "a", started = 1, ended = 2)
  html <- as.character(run_summary_tags(done, profile_id = "rs-profile"))
  expect_match(html, 'id="rs-profile"', fixed = TRUE)
  expect_match(html, "Profile the whole run", fixed = TRUE)
  going <- run_summary(data.frame(name = "a", progress = "dispatched"), targets = "a", started = 1, running = TRUE)
  expect_no_match(as.character(run_summary_tags(going, profile_id = "rs-profile")), "rs-profile", fixed = TRUE)
  expect_no_match(as.character(run_summary_tags(done)), "Profile the whole run", fixed = TRUE) # no id, no link
})

test_that("a run stopped at an error counts what it never ran, and its bar ends short (#637)", {
  progress <- progress_of(c("a", "stem", "completed"), c("boom", "stem", "errored"))
  now <- as.POSIXct("2026-12-07 10:00:00")
  s <- run_summary(progress, c("a", "boom", "b", "c", "d", "e"), started = now - 5, ended = now)
  values <- run_summary_values(s)
  expect_equal(values$total, 6)
  expect_equal(values$bar$built, 16.67)
  expect_equal(values$counts$not_run, 4L)
  expect_true("not_run" %in% run_summary_shape(s)$counts)
  expect_match(as.character(run_summary_tags(s)), "<b>4</b>[[:space:]]*not run")
  # A run that completed: nothing not run, the bar full.
  done <- run_summary(progress_of(c("a", "stem", "completed")), "a", started = now - 5, ended = now)
  expect_false("not_run" %in% run_summary_shape(done)$counts)
  expect_equal(run_summary_values(done)$total, 1)
})

test_that("the counts are per target, branches go in a sub-line, and an errored branch explains outdated targets (#638)", {
  progress <- progress_of(
    c("x", "stem", "completed"),
    c("p_1", "branch", "completed", "p"),
    c("p", "pattern", "errored"),
    c("p_2", "branch", "errored", "p"),
    c("p_3", "branch", "completed", "p"),
    c("q", "pattern", "completed"),
    c("q_1", "branch", "completed", "q"),
    c("q_2", "branch", "skipped", "q"),
    c("after", "stem", "completed")
  )
  edges <- data.frame(from = c("x", "p", "x"), to = c("p", "after", "q"))
  now <- as.POSIXct("2026-12-07 10:00:00")
  s <- run_summary(progress, c("x", "p", "q", "after"), started = now - 5, ended = now, edges = edges)
  expect_equal(s[c("built", "skipped", "errored", "to_go")], list(built = 3L, skipped = 0L, errored = 1L, to_go = 0L))
  html <- as.character(run_summary_tags(s))
  # Briefly, with the details in tooltips.
  expect_match(html, ">[[:space:]]*4/5 branches")
  expect_match(html, "3 of 5 branches built, 1 skipped, 1 errored", fixed = TRUE)
  expect_match(html, "tb-run-why", fixed = TRUE)
  expect_match(html, "5 completed, 1 skipped, as tar_make() reports", fixed = TRUE)
  expect_match(html, "p: 1 of 3 branches errored; the targets after it built but stay outdated until it builds.", fixed = TRUE)
  expect_equal(run_summary_values(s)$total, 4)
  # The run stopped at the branch: nothing after it built, so no such line.
  stopped <- progress[!progress$name %in% "after", ]
  expect_no_match(as.character(run_summary_tags(run_summary(stopped, c("x", "p", "q", "after"), ended = now, edges = edges))),
                  "stay outdated")
  # No branching: no sub-line.
  plain <- run_summary(progress_of(c("a", "stem", "completed")), "a", ended = now)
  expect_no_match(as.character(run_summary_tags(plain)), "branches")
})
