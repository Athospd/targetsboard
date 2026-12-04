test_that("count_label() puts a count and its noun together (#259)", {
  expect_equal(count_label(1, "target"), "1 target")
  expect_equal(count_label(0, "target"), "0 targets")
  expect_equal(count_label(1234, "target"), "1,234 targets")
  expect_equal(count_label(2, "branch", "branches"), "2 branches")
  expect_equal(count_label(1e6, "element"), "1,000,000 elements") # never 1e+06
})

test_that("fold() is the board's one <details>: its title, body, class and open state (#400, item 8)", {
  html <- as.character(fold("Debug", shiny::tags$p("body"), class = "tb-command tb-fold-muted", `data-x` = "1"))
  expect_match(html, '^<details class="tb-fold tb-command tb-fold-muted" data-x="1">')
  expect_match(html, "<summary>Debug</summary>", fixed = TRUE)
  expect_match(html, "<p>body</p>", fixed = TRUE)
  expect_no_match(html, "open", fixed = TRUE)
  expect_match(as.character(fold("T", open = TRUE)), '<details class="tb-fold" open>', fixed = TRUE)
  expect_match(as.character(fold(shiny::tagList(shiny::tags$code("f"), " where"))), "<summary>\\s*<code>f</code>")
})

test_that("every fold of the board is built by fold(), none by hand", {
  skip_on_covr() # covr runs instrumented code, not these sources
  src <- test_path("..", "..", "R")
  skip_if_not(dir.exists(src), "the package's sources aren't here (an installed package)")
  code <- unlist(lapply(list.files(src, full.names = TRUE, pattern = "[.]R$"), readLines))
  code <- code[!grepl("^\\s*#", code)]
  expect_equal(sum(grepl("tags$details(", code, fixed = TRUE)), 1) # fold()'s own
})
