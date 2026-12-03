# Performance hints: each rule on a fixture tar_meta(), triggered and not (#475).

hint_meta <- function(...) {
  rows <- list(...)
  meta <- data.frame(
    name = vapply(rows, `[[`, "", "name"),
    type = vapply(rows, function(r) r$type %||% "stem", ""),
    format = vapply(rows, function(r) r$format %||% "rds", ""),
    bytes = vapply(rows, function(r) r$bytes %||% 100, numeric(1)),
    seconds = vapply(rows, function(r) r$seconds %||% 5, numeric(1))
  )
  meta$path <- I(lapply(rows, function(r) r$path %||% NA_character_))
  meta$children <- I(lapply(rows, function(r) r$children %||% NA_character_))
  meta
}
rules_of <- function(hints, name) hints$rule[hints$name == name]

test_that("a large rds value: qs or parquet; a huge one: a file; already qs: nothing", {
  meta <- hint_meta(
    list(name = "big", bytes = 412e6), list(name = "huge", bytes = 3e9),
    list(name = "small", bytes = 1e6), list(name = "done", bytes = 412e6, format = "qs")
  )
  hints <- performance_hints(meta)
  expect_equal(rules_of(hints, "big"), "format")
  expect_match(hints$why[hints$name == "big"], "^412 MB as rds")
  expect_match(hints$code[hints$name == "big"], 'format = "qs"', fixed = TRUE)
  expect_equal(rules_of(hints, "huge"), "file")
  expect_length(rules_of(hints, "small"), 0)
  expect_length(rules_of(hints, "done"), 0)
})

test_that("a pattern of many quick branches: batch them; few or slow ones: nothing", {
  kids <- function(prefix, n, seconds) lapply(seq_len(n), function(i) list(name = paste0(prefix, i), type = "branch", seconds = seconds))
  meta <- do.call(hint_meta, c(
    list(list(name = "quick", type = "pattern", children = paste0("q", 1:150))), kids("q", 150, 0.05),
    list(list(name = "few", type = "pattern", children = paste0("f", 1:20))), kids("f", 20, 0.05),
    list(list(name = "slow", type = "pattern", children = paste0("s", 1:150))), kids("s", 150, 30)
  ))
  hints <- performance_hints(meta)
  expect_equal(rules_of(hints, "quick"), "batch")
  expect_match(hints$why[hints$name == "quick"], "^150 branches")
  expect_length(rules_of(hints, "few"), 0)
  expect_length(rules_of(hints, "slow"), 0)
  expect_false(any(grepl("^[qfs][0-9]", hints$name))) # branches get none of their own
})

test_that("with crew: quick targets on main, large values stored by workers; without crew, neither", {
  meta <- hint_meta(
    list(name = "quick", seconds = 0.1), list(name = "slow", seconds = 60),
    list(name = "stored", bytes = 200e6, format = "qs"), list(name = "on_main", seconds = 0.1)
  )
  manifest <- data.frame(
    name = c("quick", "slow", "stored", "on_main"), memory = "auto",
    storage = c("worker", "worker", "main", "worker"), retrieval = "auto",
    deployment = c("worker", "worker", "worker", "main")
  )
  hints <- performance_hints(meta, manifest, crew = TRUE)
  expect_equal(rules_of(hints, "quick"), "main")
  expect_length(rules_of(hints, "slow"), 0)
  expect_equal(rules_of(hints, "stored"), "worker")
  expect_length(rules_of(hints, "on_main"), 0) # already applied
  expect_equal(nrow(performance_hints(meta, manifest, crew = FALSE)), 0)
})

test_that("a large value kept in persistent memory: transient; auto memory: nothing", {
  meta <- hint_meta(list(name = "kept", bytes = 500e6, format = "qs"), list(name = "auto", bytes = 500e6, format = "qs"))
  manifest <- data.frame(name = c("kept", "auto"), memory = c("persistent", "auto"),
                         storage = "worker", retrieval = "auto", deployment = "worker")
  hints <- performance_hints(meta, manifest)
  expect_equal(rules_of(hints, "kept"), "memory")
  expect_match(hints$code[hints$name == "kept"], 'garbage_collection = 10', fixed = TRUE)
  expect_length(rules_of(hints, "auto"), 0)
})

test_that("a file target with absolute paths: relative ones; its base name only, never the folder", {
  meta <- hint_meta(
    list(name = "abs", format = "file", path = "C:/Users/me/blog/source/post.rmd"),
    list(name = "unix", format = "file", path = c("/home/me/a.csv", "/home/me/b.csv")),
    list(name = "rel", format = "file", path = "data/post.rmd"),
    list(name = "files", type = "pattern", format = "file", children = c("b1", "b2")),
    list(name = "b1", type = "branch", format = "file", path = "D:\\x\\one.csv"),
    list(name = "b2", type = "branch", format = "file", path = "two.csv")
  )
  hints <- performance_hints(meta)
  expect_equal(rules_of(hints, "abs"), "relative")
  expect_match(hints$why[hints$name == "abs"], "e.g. to post.rmd", fixed = TRUE)
  expect_no_match(paste(hints$why, collapse = " "), "Users|home", fixed = FALSE)
  expect_match(hints$why[hints$name == "unix"], "2 absolute paths", fixed = TRUE)
  expect_length(rules_of(hints, "rel"), 0)
  expect_equal(rules_of(hints, "files"), "relative") # from its branches' paths
})

test_that("no metadata, no hints", {
  expect_equal(nrow(performance_hints(NULL)), 0)
  expect_equal(nrow(performance_hints(hint_meta(list(name = "a")))), 0)
})

test_that("hints show with their numbers, code and the manual; the pipeline's in one line", {
  hints <- performance_hints(hint_meta(
    list(name = "big", bytes = 412e6), list(name = "abs", format = "file", path = "C:/me/post.rmd")
  ))
  html <- as.character(hints_ui(hints[hints$name == "big", ]))
  expect_match(html, "<h6>Hints</h6>", fixed = TRUE)
  expect_match(html, "412 MB as rds", fixed = TRUE)
  expect_match(html, 'href="https://books.ropensci.org/targets/performance.html#basic-efficiency"', fixed = TRUE)
  expect_match(html, "tb-code-hint", fixed = TRUE) # copyable
  named <- as.character(hints_ui(hints, names = TRUE))
  expect_match(named, '<code class="me-1">abs</code>', fixed = TRUE)
  expect_null(hints_ui(hints[0, ]))
  expect_equal(hints_summary(hints), "2 hints: 1 target could use qs or parquet, 1 target with absolute paths.")
  expect_null(hints_summary(hints[0, ]))
})

test_that("the run summary lists the hints after a run, not during one", {
  hints <- performance_hints(hint_meta(list(name = "big", bytes = 412e6)))
  running <- shiny::reactiveVal(FALSE)
  shiny::testServer(run_summary_server, args = list(
    board = shiny::reactive(NULL), running = running, progress = shiny::reactive(NULL),
    hints = shiny::reactive(hints)
  ), {
    expect_match(as.character(output$hints$html), "1 hint: 1 target could use qs or parquet.", fixed = TRUE)
    running(TRUE)
    session$flushReact()
    expect_false(any(grepl("hint", as.character(output$hints$html)))) # hidden during a run
  })
})
