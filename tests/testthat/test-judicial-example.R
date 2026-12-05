# The judicial example's own functions (inst/examples/pipelines/judicial,
# #522): its chunks, its schema on each database, and its local embeddings.

judicial_functions <- function() {
  env <- new.env()
  sys.source(system.file("examples", "pipelines", "judicial", "functions.R", package = "targetsboard"), envir = env)
  env
}

test_that("a decision is chunked from its title on, with overlap, and a failed download has none", {
  f <- judicial_functions()
  decision <- data.frame(cnj = "x", text = paste("HEADER", "SENTEN\u00c7A", strrep("palavra ", 60)))
  chunks <- f$chunk_decision(decision, size = 100, overlap = 20)
  expect_true(startsWith(chunks$body[1], "SENTEN\u00c7A"))
  expect_false(any(grepl("HEADER", chunks$body)))
  expect_equal(chunks$chunk, seq_len(nrow(chunks)))
  expect_true(all(nchar(chunks$body) <= 100))
  expect_null(f$chunk_decision(NULL, 100, 20))
})

test_that("the schema leaves PostgreSQL's statements out on duckdb, and keeps them for PostgreSQL", {
  f <- judicial_functions()
  schema <- system.file("examples", "pipelines", "judicial", "schema.sql", package = "targetsboard")
  duck <- f$schema_statements(schema, dims = 16, postgres = FALSE)
  pg <- f$schema_statements(schema, dims = 16, postgres = TRUE)
  expect_length(duck, 4)
  expect_length(pg, 7)
  expect_false(any(grepl("vector|tsvector|GIN|;", duck)))
  expect_true(any(grepl("embedding FLOAT[]", duck, fixed = TRUE)))
  expect_true(any(grepl("embedding vector(16)", pg, fixed = TRUE)))
  expect_true(any(grepl("USING GIN (body_tsv)", pg, fixed = TRUE)))
})

test_that("the local embeddings find the chunk a query is about", {
  f <- judicial_functions()
  chunks <- data.frame(cnj = c("a", "b", "c"), chunk = 1L, body = c(
    "a operadora negou a cobertura da cirurgia do plano",
    "o voo foi cancelado e a companhia atrasou a viagem",
    "a loja nao entregou o refrigerador comprado"
  ))
  embedded <- f$embed_chunks(chunks, dims = 3) # as many as the texts: each keeps its own direction
  vectors <- do.call(rbind, embedded$vectors$embedding)
  expect_equal(unname(rowSums(vectors^2)), rep(1, 3), tolerance = 1e-8)
  query <- f$embed_query("cobertura negada pela operadora", embedded$model)
  expect_equal(which.max(vectors %*% query), 1)
})

test_that("the example runs from the installed package, anywhere, on the store it's given (#533)", {
  skip_on_cran()
  for (pkg in c("pdftools", "DBI", "duckdb", "dplyr", "dbplyr", "glue")) skip_if_not_installed(pkg)
  script <- system.file("examples", "pipelines", "targets_judicial.R", package = "targetsboard")
  withr::local_dir(withr::local_tempdir())
  withr::local_envvar(JUDICIAL_LIVE = NA, PGHOST = NA, TAR_CONFIG = NA, TAR_PROJECT = NA)
  expect_no_warning(suppressMessages(try(
    targets::tar_make(script = script, store = "_targets_judicial", reporter = "silent"),
    silent = TRUE # pdf_file's timeout branch errors, by design
  )))
  expect_gt(nrow(targets::tar_read(process_list, store = "_targets_judicial")), 0)
  meta <- targets::tar_meta(store = "_targets_judicial", fields = "error")
  # Only the branch that fails by design: nothing for want of a path or store.
  expect_true(all(grepl("^pdf_file_", meta$name[!is.na(meta$error)])))
  # The scan is a note in its value, not a warning (#569).
  expect_true(all(is.na(targets::tar_meta(store = "_targets_judicial", fields = "warnings")$warnings)))
  expect_false(dir.exists("_targets"))
})

test_that("a scanned decision gets a note, not a warning (#569)", {
  skip_if_not_installed("pdftools")
  f <- judicial_functions()
  pdfs <- system.file("examples", "pipelines", "judicial", "pdfs", package = "targetsboard")
  expect_no_warning(scan <- f$read_decision("6238410-32.2023.8.13.0702", file.path(pdfs, "6238410-32.2023.8.13.0702.pdf")))
  expect_equal(scan$chars, 0)
  expect_match(scan$note, "no text layer: needs OCR", fixed = TRUE)
  text <- f$read_decision("1023456-50.2023.8.26.0100", file.path(pdfs, "1023456-50.2023.8.26.0100.pdf"))
  expect_gt(text$chars, 0)
  expect_true(is.na(text$note))
})

test_that("a copy's red branch is fixed by editing processes.csv and running again (#589)", {
  skip_on_cran()
  for (pkg in c("pdftools", "DBI", "duckdb", "dplyr", "dbplyr", "glue")) skip_if_not_installed(pkg)
  withr::local_dir(withr::local_tempdir())
  withr::local_envvar(JUDICIAL_LIVE = NA, PGHOST = NA, TAR_CONFIG = NA, TAR_PROJECT = NA)
  suppressMessages(tar_board_example("judicial"))
  suppressMessages(try(targets::tar_make(reporter = "silent"), silent = TRUE)) # the timeout, by design
  errored <- function() {
    meta <- targets::tar_meta(fields = "error")
    meta$name[!is.na(meta$error)]
  }
  expect_length(errored(), 1)
  # Give the process that times out a PDF.
  csv <- file.path("judicial", "processes.csv")
  rows <- utils::read.csv(csv, encoding = "UTF-8", colClasses = "character")
  late <- !nzchar(rows$file)
  rows$file[late] <- paste0(rows$cnj[late], ".pdf")
  file.copy(file.path("judicial", "pdfs", rows$file[1]), file.path("judicial", "pdfs", rows$file[late]))
  utils::write.csv(rows, csv, row.names = FALSE, fileEncoding = "UTF-8")
  expect_true("process_list" %in% targets::tar_outdated())
  suppressMessages(targets::tar_make(reporter = "silent"))
  expect_length(errored(), 0)
  expect_length(targets::tar_outdated(), 0)
})
