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
