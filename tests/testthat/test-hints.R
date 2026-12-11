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

test_that("hints fold, closed: their numbers, code and the manual inside; the pipeline's in one line", {
  hints <- performance_hints(hint_meta(
    list(name = "big", bytes = 412e6), list(name = "abs", format = "file", path = "C:/me/post.rmd")
  ))
  html <- as.character(hints_ui(hints[hints$name == "big", ]))
  # A target's: one closed "Hints (1)" holding closed hints (#489).
  expect_match(html, '<details class="tb-fold tb-hints">\\s*<summary>Hints \\(1\\)</summary>')
  expect_match(html, '<details class="tb-fold tb-hint">\\s*<summary>\\s*Could use qs or parquet')
  expect_no_match(html, "<details[^>]* open")
  expect_match(html, "412 MB as rds", fixed = TRUE)
  expect_match(html, 'href="https://books.ropensci.org/targets/performance.html#basic-efficiency"', fixed = TRUE)
  expect_match(html, 'title="The targets manual: Basic efficiency"', fixed = TRUE)
  expect_no_match(html, "Don't show", fixed = TRUE) # no input, no hiding
  expect_match(html, "tb-code-hint", fixed = TRUE) # copyable
  named <- as.character(hints_ui(hints, names = TRUE))
  expect_match(named, '<code class="me-1">abs</code>', fixed = TRUE)
  expect_null(hints_ui(hints[0, ]))
  expect_equal(hints_summary(hints), "2 hints: 1 target could use qs or parquet, 1 target with absolute paths.")
  expect_null(hints_summary(hints[0, ]))
})

test_that("a hint hidden is remembered in the store, counted, and can be shown again (#489)", {
  hints <- performance_hints(hint_meta(
    list(name = "big", bytes = 412e6), list(name = "abs", format = "file", path = "C:/me/post.rmd")
  ))
  path <- file.path(withr::local_tempdir(), "user", "targetsboard_settings.json")
  expect_equal(read_hidden_hints(path), character())
  write_hidden_hints("abs:relative", path)
  expect_equal(read_hidden_hints(path), "abs:relative")
  write_hidden_hints(c("abs:relative", "big:format", "abs:relative"), path)
  expect_equal(read_hidden_hints(path), c("abs:relative", "big:format"))
  marked <- mark_hidden(hints, "abs:relative")
  expect_equal(marked$hidden[match(c("big", "abs"), marked$name)], c(FALSE, TRUE))

  html <- as.character(hints_ui(marked, names = TRUE, input_id = "board-hint"))
  expect_no_match(html, ">abs<", fixed = TRUE)
  expect_match(html, 'data-tb-input="board-hint" data-tb-value="{&quot;hide&quot;:&quot;big:format&quot;}"', fixed = TRUE)
  expect_match(html, paste("1 hidden", intToUtf8(183L)), fixed = TRUE)
  expect_match(html, 'data-tb-value="{&quot;show&quot;:true}">Show</a>', fixed = TRUE)
  # A target whose only hint is hidden: its section counts it, to show again.
  one <- as.character(hints_ui(marked[marked$name == "abs", ], input_id = "board-hint"))
  expect_match(one, "Hints (0)", fixed = TRUE)
  expect_match(one, ">Show</a>", fixed = TRUE)
  expect_null(hints_ui(marked[marked$name == "abs", ])) # nothing to show, no way to show it
  withr::local_options(targetsboard.hints = FALSE)
  expect_false(hints_on())
})

test_that("the run summary lists the hints after a run, not during one", {
  found <- performance_hints(hint_meta(list(name = "big", bytes = 412e6)))
  running <- shiny::reactiveVal(FALSE)
  all_hidden <- shiny::reactiveVal(found)
  shiny::testServer(run_summary_server, args = list(
    board = shiny::reactive(NULL), running = running, progress = shiny::reactive(NULL),
    hints = all_hidden
  ), {
    html <- as.character(output$hints$html)
    expect_match(html, "btn-sm btn-outline-secondary tb-run-hints", fixed = TRUE) # a button (#489)
    expect_match(html, "fa-lightbulb", fixed = TRUE)
    expect_match(html, ">1 hint<", fixed = TRUE)
    expect_match(html, 'title="1 hint: 1 target could use qs or parquet."', fixed = TRUE)
    found$hidden <- TRUE
    all_hidden(found)
    session$flushReact()
    expect_match(as.character(output$hints$html), "1 hidden hint", fixed = TRUE)
    running(TRUE)
    session$flushReact()
    expect_false(any(grepl("hint", as.character(output$hints$html)))) # hidden during a run
  })
})

test_that("a whole kind of hint hides at once; several of one kind fold together (#663)", {
  hints <- performance_hints(hint_meta(
    list(name = "big", bytes = 412e6),
    list(name = "abs1", format = "file", path = "C:/me/a.rmd"),
    list(name = "abs2", format = "file", path = "C:/me/b.rmd")
  ))
  html <- as.character(hints_ui(mark_hidden(hints), names = TRUE, input_id = "board-hint"))
  # The two absolute-path hints under one header, each by its target; the lone one as before.
  expect_match(html, '<details class="tb-fold tb-hint-group">\\s*<summary>Stores absolute paths \\(2\\)</summary>')
  expect_match(html, '<summary>\\s*<code class="me-1">abs1</code>\\s*</summary>')
  expect_match(html, '<code class="me-1">big</code>\\s*Could use qs or parquet')
  expect_match(html, 'data-tb-value="{&quot;hide&quot;:&quot;*:relative&quot;}"', fixed = TRUE)

  marked <- mark_hidden(hints, "*:relative")
  expect_equal(marked$hidden[match(c("big", "abs1", "abs2"), marked$name)], c(FALSE, TRUE, TRUE))
  html <- as.character(hints_ui(marked, names = TRUE, input_id = "board-hint"))
  expect_no_match(html, "tb-hint-group", fixed = TRUE)
  expect_match(html, paste("2 hidden", intToUtf8(183L)), fixed = TRUE)
})
