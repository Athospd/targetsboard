# The judicial example's functions (targets_judicial.R): search, download,
# read, chunk, embed, load into a database and search it. Offline and free by
# default; see the script's header for the live and PostgreSQL switches.

# ---- Search and download --------------------------------------------------

# The processes found for some search terms: CNJ number, court, date, theme
# and the URL of the decision's PDF. Offline, from processes.csv: eight
# fictitious decisions and one process whose download times out.
search_processes <- function(terms, dir) {
  if (identical(Sys.getenv("JUDICIAL_LIVE"), "true")) return(search_processes_live(terms))
  found <- utils::read.csv(file.path(dir, "processes.csv"), encoding = "UTF-8", colClasses = "character")
  found <- found[found$theme %in% terms, , drop = FALSE]
  found$url <- sprintf("https://tribunal.example/processos/%s.pdf", found$cnj)
  rownames(found) <- NULL
  found
}

# The live search: your court's public case-law search, or DataJud's API for
# the metadata. Slow, and subject to the site's terms: written by you, for
# your source. It returns the same columns as search_processes().
search_processes_live <- function(terms) {
  stop("JUDICIAL_LIVE=true: write search_processes_live() in functions.R for your court's search, ",
       "returning cnj, court, date, theme and url.", call. = FALSE)
}

# Downloads one decision's PDF into dir, named by its CNJ number. Offline, a
# copy of the bundled PDF after a short wait; a process without one times out.
fetch_pdf <- function(cnj, processes, from, dir) {
  process <- processes[processes$cnj == cnj, , drop = FALSE]
  Sys.sleep(0.5)
  if (!nzchar(process$file)) {
    stop(sprintf("Timeout: %s didn't answer in 30 s.", process$url), call. = FALSE)
  }
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(dir, paste0(cnj, ".pdf"))
  file.copy(file.path(from, process$file), path, overwrite = TRUE)
  path
}

# ---- Text and chunks ---------------------------------------------------------

# A PDF's text, one row. A scanned PDF has no text layer: its text is empty,
# so its chunks are none, and its note says why. A note, not a warning:
# nothing went wrong, the document is a scan (#569).
read_decision <- function(cnj, pdf) {
  text <- paste(pdftools::pdf_text(pdf), collapse = "\n")
  text <- gsub("\u2212", "-", text, fixed = TRUE) # R's PDF device writes "-" as a minus sign
  note <- if (!nzchar(trimws(text))) "A scan with no text layer: needs OCR (e.g. tesseract::ocr())." else NA_character_
  data.frame(cnj = cnj, pages = pdftools::pdf_info(pdf)$pages, chars = nchar(text), note = note, text = text)
}

# Splits a decision's text into chunks of size characters, each starting
# overlap characters before the last one ended.
chunk_decision <- function(decision, size, overlap) {
  if (!NROW(decision)) return(NULL) # its download failed
  # The decision itself, from its title (SENTENCA) on: the header above it is the same in every PDF.
  text <- sub("(?s)^.*?(SENTEN\u00c7A)", "\\1", decision$text, perl = TRUE)
  text <- gsub("[[:space:]]+", " ", text)
  starts <- integer()
  start <- 1L
  while (start <= nchar(text)) {
    starts <- c(starts, start)
    start <- start + size - overlap
  }
  body <- vapply(starts, function(s) trimws(substr(text, s, s + size - 1L)), character(1))
  body <- body[nzchar(body)]
  data.frame(cnj = rep(decision$cnj, length(body)), chunk = seq_along(body), body = body)
}

# ---- Embeddings --------------------------------------------------------------

# The words of a text, lower case, of three letters or more.
words <- function(text) {
  lapply(strsplit(tolower(text), "[^[:alpha:]]+"), function(w) w[nchar(w) >= 3])
}

# A vector per chunk, local and deterministic: TF-IDF over the chunks' words,
# reduced to dims dimensions by a truncated SVD, each row of length 1. The
# model embeds a query the same way (embed_query()). To use a real model, an
# Ollama one through ollamar or an API, swap this function and embed_query().
embed_chunks <- function(chunks, dims) {
  tokens <- words(chunks$body)
  terms <- sort(unique(unlist(tokens)))
  counts <- t(vapply(tokens, function(w) tabulate(match(w, terms), length(terms)), numeric(length(terms))))
  idf <- log(nrow(counts) / colSums(counts > 0))
  svd <- svd(sweep(counts, 2, idf, `*`), nu = 0, nv = dims)
  model <- list(terms = terms, idf = idf, rotation = svd$v)
  list(
    vectors = data.frame(cnj = chunks$cnj, chunk = chunks$chunk, embedding = I(lapply(seq_len(nrow(chunks)), function(i) {
      unit(as.numeric(counts[i, , drop = FALSE] %*% diag(idf) %*% svd$v))
    }))),
    model = model
  )
}

# A query's vector, in the chunks' space.
embed_query <- function(query, model) {
  counts <- tabulate(match(words(query)[[1]], model$terms), length(model$terms))
  unit(as.numeric((counts * model$idf) %*% model$rotation))
}

unit <- function(x) if (sum(x^2) > 0) x / sqrt(sum(x^2)) else x

# ---- The database ------------------------------------------------------------

# PostgreSQL (with pgvector) when PGHOST is set and it answers, through
# RPostgres and the PG* variables; otherwise a duckdb file next to the store.
db_connect <- function(db_dir, read_only = FALSE) {
  if (nzchar(Sys.getenv("PGHOST")) && requireNamespace("RPostgres", quietly = TRUE)) {
    con <- tryCatch(DBI::dbConnect(RPostgres::Postgres()), error = identity)
    if (!inherits(con, "error")) return(con)
    # Not silently: a typo in PG* shouldn't pass for a working PostgreSQL (#530).
    message("PostgreSQL at ", Sys.getenv("PGHOST"), " didn't answer (", conditionMessage(con), "): using duckdb.")
  }
  dir.create(db_dir, recursive = TRUE, showWarnings = FALSE)
  # duckdb 2 shares a folder in your home and says so; this example needs none.
  drv <- if ("shared_home" %in% names(formals(duckdb::duckdb))) duckdb::duckdb(shared_home = FALSE) else duckdb::duckdb()
  DBI::dbConnect(drv, file.path(db_dir, "judicial.duckdb"), read_only = read_only)
}

db_disconnect <- function(con) {
  if (inherits(con, "duckdb_connection")) DBI::dbDisconnect(con, shutdown = TRUE) else DBI::dbDisconnect(con)
}

is_postgres <- function(con) inherits(con, "PqConnection")

# The schema file's statements, for this database: on duckdb, the ones marked
# "postgres only" are left out, and vector(n) is a list of floats, FLOAT[].
schema_statements <- function(file, dims, postgres) {
  lines <- readLines(file, encoding = "UTF-8")
  lines <- lines[nzchar(trimws(lines)) & !grepl("^[[:space:]]*--", lines)]
  ends <- grepl(";", lines, fixed = TRUE)
  statements <- unname(tapply(lines, cumsum(c(0, utils::head(ends, -1))), paste, collapse = "\n"))
  statements <- statements[postgres | !grepl("postgres only", statements, fixed = TRUE)]
  statements <- sub(";[^;]*$", "", statements) # the semicolon, and a comment after it
  if (!postgres) statements <- gsub("vector({dims})", "FLOAT[]", statements, fixed = TRUE)
  gsub("{dims}", dims, statements, fixed = TRUE)
}

# Creates the tables and loads the processes and their chunks, in batches.
# Returns the rows written, per table.
load_database <- function(schema, processes, chunks, embeddings, dims, db_dir) {
  con <- db_connect(db_dir)
  on.exit(db_disconnect(con))
  for (statement in schema_statements(schema, dims, is_postgres(con))) DBI::dbExecute(con, statement)
  processos <- data.frame(cnj = processes$cnj, court = processes$court, decided = as.Date(processes$date),
                          theme = processes$theme, url = processes$url)
  DBI::dbAppendTable(con, "processos", processos)
  trechos <- merge(chunks, embeddings$vectors, by = c("cnj", "chunk"), sort = FALSE)
  trechos$embedding <- if (is_postgres(con)) {
    vapply(trechos$embedding, function(v) paste0("[", paste(signif(v, 6), collapse = ","), "]"), character(1))
  } else {
    I(trechos$embedding)
  }
  for (rows in split(seq_len(nrow(trechos)), ceiling(seq_len(nrow(trechos)) / 100))) {
    DBI::dbAppendTable(con, "trechos", trechos[rows, c("cnj", "chunk", "body", "embedding")])
  }
  c(processos = nrow(processos), trechos = nrow(trechos))
}

# A lazy table over a table of the database: its query, in the store.
lazy_table <- function(name, db_dir) {
  con <- db_connect(db_dir, read_only = TRUE)
  on.exit(db_disconnect(con))
  dplyr::tbl(con, name)
}

# The five nearest chunks to a query, by meaning (the embeddings' cosine
# distance) and by words (PostgreSQL's full-text search; on duckdb, the
# query's words found in the chunk), side by side.
search_database <- function(query, model, db_dir, n = 5) {
  con <- db_connect(db_dir, read_only = TRUE)
  on.exit(db_disconnect(con))
  vector <- embed_query(query, model)
  literal <- paste0("[", paste(signif(vector, 6), collapse = ","), "]")
  semantic <- if (is_postgres(con)) {
    glue::glue_sql("SELECT cnj, chunk, body, embedding <=> {literal}::vector AS distance
                    FROM trechos ORDER BY distance LIMIT {n}", .con = con)
  } else {
    glue::glue_sql("SELECT cnj, chunk, body, 1 - list_cosine_similarity(embedding, {DBI::SQL(literal)}::FLOAT[]) AS distance
                    FROM trechos ORDER BY distance LIMIT {n}", .con = con)
  }
  query_words <- unique(words(query)[[1]])
  text <- if (is_postgres(con)) {
    glue::glue_sql("SELECT cnj, chunk, body, ts_rank(body_tsv, plainto_tsquery('portuguese', {query})) AS score
                    FROM trechos WHERE body_tsv @@ plainto_tsquery('portuguese', {query})
                    ORDER BY score DESC LIMIT {n}", .con = con)
  } else {
    found <- glue::glue_sql("(lower(body) LIKE {paste0('%', query_words, '%')})::INTEGER", .con = con)
    glue::glue_sql("SELECT cnj, chunk, body, {DBI::SQL(paste(found, collapse = ' + '))} AS score
                    FROM trechos ORDER BY score DESC, cnj, chunk LIMIT {n}", .con = con)
  }
  semantic <- DBI::dbGetQuery(con, semantic)
  text <- DBI::dbGetQuery(con, text)
  rbind(
    data.frame(search = "meaning", rank = seq_len(nrow(semantic)), semantic[c("cnj", "chunk")],
               score = round(1 - semantic$distance, 3), body = substr(semantic$body, 1, 160)),
    data.frame(search = "words", rank = seq_len(nrow(text)), text[c("cnj", "chunk")],
               score = round(as.numeric(text$score), 3), body = substr(text$body, 1, 160))
  )
}
