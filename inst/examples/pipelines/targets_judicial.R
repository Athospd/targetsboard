# A showcase for court data (#522): search court decisions, download one PDF
# per process, read its text, chunk and embed it, load it all into a
# database, and search it by meaning and by words. 16 targets (15 without
# the report); a branch per process, labelled by its CNJ number.
#
# Offline, free and with no personal data by default:
# - the "search" reads judicial/processes.csv, and the "downloads" copy
#   judicial/pdfs/: eight FICTITIOUS decisions in Portuguese, written for the
#   demo, with made-up names and valid-format CNJ numbers;
# - the embeddings are local: TF-IDF and a truncated SVD, in base R;
# - the database is a duckdb file next to the store.
#
# Needs pdftools, DBI, duckdb, dplyr, dbplyr and glue; the report needs
# tarchetypes, quarto and the Quarto CLI (left out without them).
#
#   Sys.setenv(TAR_CONFIG = "inst/examples/pipelines/_targets.yaml", TAR_PROJECT = "judicial")
#   targets::tar_make()
#   targetsboard::tar_board()
#
# or from anywhere, with the installed package (#533):
#
#   script <- system.file("examples", "pipelines", "targets_judicial.R", package = "targetsboard")
#   targets::tar_make(script = script, store = "_targets_judicial")
#
# By design:
# - pdf_file's branch for 9162248-09.2024.8.19.0001 times out. With
#   error = "null", the other branches and everything after build; that one
#   is red in Problems, labelled by its CNJ number.
#   An errored branch stays outdated, so pdf_file and what follows it
#   show as outdated after each run, until that download answers.
#   To fix it, in a copy (tar_board_example("judicial")): give its row in
#   judicial/processes.csv a file in judicial/pdfs/, or delete the row, and
#   run again. processes_csv is a file target, so the search reruns, then
#   the downloads; only the new PDF is read and chunked again.
# - 6238410-32.2023.8.13.0702 is a scanned PDF: pdf_text's branch builds,
#   with 0 characters and a note, "no text layer: needs OCR", in its value.
#   Not a warning: the document is a scan, nothing went wrong.
#
# Try: change chunk_size. Only chunks and what follows rerun: not the search,
# not the downloads, not the text.
#
# Switches:
# - JUDICIAL_LIVE=true searches a live source instead: write
#   search_processes_live() in judicial/functions.R for your court's public
#   search, or DataJud's API. Slow, and subject to the site's terms.
# - PGHOST (and PGUSER, PGPASSWORD, PGDATABASE) set and answering: the tables
#   go to PostgreSQL with pgvector, through RPostgres, with a GIN index on a
#   tsvector for full-text search. A local one, with pgvector, on port 5433:
#   a PostgreSQL already installed here usually holds 5432 and would answer
#   instead (without pgvector).
#     docker run -d --name judicial-pg -e POSTGRES_PASSWORD=demo -p 5433:5432 pgvector/pgvector:pg17
#     Sys.setenv(PGHOST = "localhost", PGPORT = "5433", PGUSER = "postgres", PGPASSWORD = "demo", PGDATABASE = "postgres")
#   When it doesn't answer, the example says so and uses duckdb.
# - To glimpse the tables from the board, copy judicial/_targetsboard.R to
#   the folder the board runs in.
# - A real embedding model (Ollama through ollamar, or an API): swap
#   embed_chunks() and embed_query() in judicial/functions.R.
library(targets)

# The example's files, next to this script: wherever it's run from (#533).
judicial <- file.path(dirname(tar_path_script()), "judicial")
source(file.path(judicial, "functions.R"))
db_dir <- file.path(dirname(tar_config_get("store")), "judicial_files")

# The report's source, copied next to the store, where Quarto may write its
# output (only when it changes, so the report stays up to date). Left out
# without tarchetypes, quarto or the Quarto CLI.
judicial_report <- function() {
  if (!requireNamespace("tarchetypes", quietly = TRUE) || !requireNamespace("quarto", quietly = TRUE) ||
      is.null(quarto::quarto_path())) {
    return(NULL)
  }
  dir.create(db_dir, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(db_dir, "report.qmd")
  source <- readLines(file.path(judicial, "report.qmd"), encoding = "UTF-8")
  if (!file.exists(path) || !identical(readLines(path, warn = FALSE, encoding = "UTF-8"), source)) {
    writeLines(enc2utf8(source), path, useBytes = TRUE)
  }
  # The run's own store, at run time: tar_make(store = ) included (#533).
  tarchetypes::tar_quarto(report, path, execute_params = list(store = targets::tar_path_store()))
}

Filter(Negate(is.null), list(
  tar_target(search_terms, c("plano de sa\u00fade", "dano moral", "consumidor")),
  # A file target: edit processes.csv, and the search reruns (#589).
  tar_target(processes_csv, file.path(judicial, "processes.csv"), format = "file"),
  tar_target(process_list, search_processes(search_terms, processes_csv)),
  tar_target(cnj, process_list$cnj),
  tar_target(
    pdf_file, fetch_pdf(cnj, process_list, file.path(judicial, "pdfs"), file.path(db_dir, "pdfs")),
    pattern = map(cnj), format = "file", error = "null"
  ),
  tar_target(pdf_text, if (length(pdf_file)) read_decision(cnj, pdf_file), pattern = map(cnj, pdf_file)),
  tar_target(chunk_size, 400),
  tar_target(chunks, chunk_decision(pdf_text, chunk_size, overlap = 80), pattern = map(cnj, pdf_text)),
  tar_target(embedding_dims, 16),
  tar_target(embeddings, embed_chunks(chunks, embedding_dims)),
  tar_target(db_schema, file.path(judicial, "schema.sql"), format = "file"),
  tar_target(db_load, load_database(db_schema, process_list, chunks, embeddings, embedding_dims, db_dir)),
  tar_target(db_tables, {
    db_load
    lazy_table("trechos", db_dir)
  }),
  tar_target(search_query, "a operadora negou a cobertura do plano de sa\u00fade"),
  tar_target(search_demo, {
    db_load
    search_database(search_query, embeddings$model, db_dir)
  }),
  judicial_report()
))
