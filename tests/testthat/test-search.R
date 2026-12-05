# Search by everything the board knows (#381).

index_fixture <- function() {
  nodes <- data.frame(
    id = c("raw", "clean", "model"), type = "stem", status = c("uptodate", "outdated", "errored"),
    description = c("Customer rows from the CRM", NA, NA)
  )
  network <- list(
    vertices = data.frame(name = c("raw", "clean", "model", "tidy_rows"), type = c("stem", "stem", "stem", "function")),
    edges = data.frame(from = c("raw", "clean", "tidy_rows"), to = c("clean", "model", "clean"))
  )
  commands <- c(raw = "read_csv(\"data.csv\")", clean = "tidy_rows(raw)", model = "lm(y ~ customer_id, clean)")
  functions <- data.frame(name = "tidy_rows", code = "tidy_rows <- function(x) dplyr::filter(x, !is.na(customer_id))")
  meta <- data.frame(
    name = c("raw", "clean", "model"), format = c("rds", "parquet", "rds"), repository = c("local", "aws", "local"),
    error = c(NA, NA, "object 'y' not found"), warnings = NA_character_
  )
  search_index(nodes, network, commands, functions, kinds = c(raw = "file"), meta = meta)
}

test_that("the index holds every cheap field, and a function's code under the targets that use it", {
  index <- index_fixture()
  expect_true(all(c("name", "description", "status", "command", "inputs", "outputs", "format", "repository", "error") %in% index$field))
  expect_equal(index$name[index$field == "function tidy_rows"], "clean")
  expect_equal(index$text[index$name == "clean" & index$field == "inputs"], "raw, tidy_rows")
  expect_false("warnings" %in% index$field) # NA: no row
})

test_that("a plain query searches every field and says where it matched", {
  hits <- search_hits(index_fixture(), "customer_id")
  expect_setequal(paste(hits$name, hits$field), c("clean function tidy_rows", "model command"))
  expect_match(hits$snippet[hits$name == "model"], "customer_id", fixed = TRUE)
  # Case doesn't matter; a name match comes first.
  hits <- search_hits(index_fixture(), "CLEAN")
  expect_equal(hits$field[1], "name")
  expect_equal(hits$name[1], "clean")
  expect_equal(nrow(search_hits(index_fixture(), "  ")), 0)
})

test_that("a prefix searches its fields only", {
  index <- index_fixture()
  expect_equal(search_hits(index, "format: parquet")$name, "clean")
  expect_equal(search_hits(index, "error: not found")$name, "model")
  expect_equal(search_hits(index, "repo:aws")$name, "clean")
  expect_equal(nrow(search_hits(index, "code: CRM")), 0) # a description, not code
  expect_equal(search_hits(index, "code: read_csv")$field, "command")
  # An unknown prefix is plain text.
  expect_equal(nrow(search_hits(index, "nope: x")), 0)
})

test_that("a snippet is one line, with an ellipsis where it's cut", {
  index <- data.frame(name = "a", field = "command", group = "code",
                      text = paste0(strrep("x", 100), "\nneedle\n", strrep("y", 100)))
  snippet <- search_hits(index, "needle", width = 20)$snippet
  expect_match(snippet, "^\\.\\.\\..*needle.*\\.\\.\\.$")
  expect_false(grepl("\n", snippet))
})

test_that("a target is one hit: its best match, and where else it matched (#576)", {
  # "clean" is clean's name, model's inputs and command, and raw's outputs.
  hits <- search_hits(index_fixture(), "clean")
  expect_equal(anyDuplicated(hits$name), 0)
  expect_equal(hits$name, c("clean", "model", "raw")) # a tie: the index order
  expect_equal(hits$field[hits$name == "clean"], "name")
  expect_equal(hits$also[hits$name == "clean"], "")
  expect_equal(hits$field[hits$name == "model"], "inputs")
  expect_equal(hits$also[hits$name == "model"], "command")
  expect_equal(hits$also[hits$name == "raw"], "")
  # Inputs rank above the command, and the command above a function's code.
  index <- index_fixture()
  index <- rbind(index, data.frame(name = "clean", field = "error", group = "error", text = "tidy_rows failed"))
  hits <- search_hits(index, "tidy_rows")
  expect_equal(hits$field[hits$name == "clean"], "inputs")
  expect_equal(hits$also[hits$name == "clean"], "command, function tidy_rows, error")
})
