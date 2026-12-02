# A target that reads a database has no change detection (#299, item 6).

manifest_of <- function(name, command, format = "rds", cue_mode = "thorough") {
  data.frame(name = name, command = command, format = format, cue_mode = cue_mode)
}
no_edges <- data.frame(from = character(), to = character())
no_functions <- data.frame(name = character(), file = character(), line = integer(), code = character())

test_that("db_reads() knows the calls that read a database", {
  expect_true(db_reads("DBI::dbGetQuery(con, \"SELECT 1\")"))
  expect_true(db_reads("dbReadTable(con, \"cars\")"))
  expect_true(db_reads("tbl(con, \"cars\") |> filter(cyl == 4) |> collect()"))
  expect_true(db_reads("dplyr::tbl(con, \"cars\")"))
  expect_true(db_reads("{\n  con <- DBI::dbConnect(duckdb::duckdb())\n  1\n}"))
  expect_true(db_reads("sqltargets::tar_sql(query, \"q.sql\")"))
  expect_false(db_reads("mtcars |> dplyr::filter(cyl == 4)"))
  expect_false(db_reads("tbl_df(x)"))
  expect_false(db_reads(NA_character_))
})

test_that("a target that reads a database with no change check is listed", {
  manifest <- rbind(
    manifest_of("cars", "DBI::dbReadTable(con, \"cars\")"),
    manifest_of("plain", "head(mtcars)")
  )
  expect_equal(db_unchecked(manifest, no_edges, NULL, no_functions), "cars")
})

test_that("the functions a command calls count, and theirs", {
  functions <- data.frame(
    name = c("with_db", "read_cars", "helper"), file = "R/db.R", line = 1:3,
    code = c(
      "with_db <- function(code) { con <- DBI::dbConnect(duckdb::duckdb()); code(con) }",
      "read_cars <- function() with_db(function(con) 1)",
      "helper <- function(x) x + 1"
    )
  )
  manifest <- rbind(
    manifest_of("a", "read_cars()"),
    manifest_of("b", "helper(1)"),
    manifest_of("c", "with_db(function(con) 1)")
  )
  expect_equal(db_unchecked(manifest, no_edges, NULL, functions), c("a", "c"))
})

test_that("a change check, a rerun rule or a tracked file upstream hides it", {
  manifest <- rbind(
    manifest_of("always", "dbReadTable(con, \"x\")", cue_mode = "always"),
    manifest_of("aged", "dbReadTable(con, \"x\")"),
    manifest_of("changed", "dbReadTable(con, \"x\")"),
    manifest_of("db_file", "\"x.duckdb\"", format = "file"),
    manifest_of("tracked", "dbReadTable(db_connect(db_file), \"x\")"),
    manifest_of("skipped", "dbReadTable(con, \"x\")")
  )
  rules <- data.frame(
    name = c("aged", "changed", "changed_change", "skipped"), rule = c("age", "change", "helper", "skip"),
    arg = c("as.difftime(1, units = \"days\")", "max_updated()", "max_updated()", "TRUE"),
    `for` = c(NA, NA, "changed", NA), check.names = FALSE
  )
  edges <- data.frame(from = "db_file", to = "tracked")
  # A skip rule is no change check: it still can't see the table change.
  expect_equal(db_unchecked(manifest, edges, rules, no_functions), "skipped")
  expect_equal(db_unchecked(NULL, edges, rules, no_functions), character())
})

test_that("the hint says why and gives the snippets", {
  html <- as.character(db_change_ui("cars", built = as.POSIXct("2026-12-01 10:00:00", tz = "UTC")))
  expect_match(html, "targets can(&#39;|')t see this table change in the database")
  expect_match(html, "2026-12-01", fixed = TRUE)
  for (snippet in c("tarchetypes::tar_change(\n  cars,", "tarchetypes::tar_age(\n  cars,",
                    "tar_cue(mode = &quot;always&quot;)", "format = &quot;file&quot;")) {
    expect_match(html, snippet, fixed = TRUE)
  }
  expect_no_match(as.character(db_change_ui("cars")), "since it was built", fixed = TRUE)
})
