-- The judicial example's tables, in PostgreSQL with pgvector: the processes,
-- and their decisions' chunks, each with its embedding and a tsvector for
-- full-text search, behind a GIN index. {dims} is the embeddings' length.
-- On duckdb, the example leaves out the statements marked "postgres only"
-- and stores vector({dims}) as a list of floats, FLOAT[].
CREATE EXTENSION IF NOT EXISTS vector; -- postgres only
DROP TABLE IF EXISTS trechos;
DROP TABLE IF EXISTS processos;
CREATE TABLE processos (
  cnj TEXT PRIMARY KEY,
  court TEXT,
  decided DATE,
  theme TEXT,
  url TEXT
);
CREATE TABLE trechos (
  cnj TEXT REFERENCES processos (cnj),
  chunk INTEGER,
  body TEXT,
  embedding vector({dims}),
  PRIMARY KEY (cnj, chunk)
);
ALTER TABLE trechos ADD COLUMN body_tsv tsvector
  GENERATED ALWAYS AS (to_tsvector('portuguese', body)) STORED; -- postgres only
CREATE INDEX trechos_body_tsv ON trechos USING GIN (body_tsv); -- postgres only
