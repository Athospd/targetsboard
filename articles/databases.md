# Pipelines that use a database

Many pipelines read from a database, write to one, or keep a lazy table
whose rows never leave it. targets stores what a target returns, so a
table in a database is outside what it tracks, and a stored connection
is dead once read back. The board reads what it can offline, says when
targets can’t see a change, and, only when you ask, glimpses a table in
its database.

![flights_lazy_summary's Value pane: its SQL, highlighted, the database
it reads, DuckDB, its tables and columns, and the buttons Glimpse in the
database and Count
rows](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/databases-lazy.png)

## Try it

The `database` example pipeline covers every case below with a duckdb
file next to the store: no server, no credentials. It needs DBI, duckdb,
dplyr, dbplyr and arrow.

``` r

script <- system.file("examples", "pipelines", "targets_database.R", package = "targetsboard")
targets::tar_make(script = script, store = "_db")
targetsboard::tar_board(script = script, store = "_db")
```

`live_con_tables` fails on purpose: it reads back a connection that was
stored (see [A stored connection](#a-stored-connection)).

## A query collected into a data frame

`cars_collected`, `top_cars`: a target that runs a query and returns its
rows with
[`DBI::dbGetQuery()`](https://dbi.r-dbi.org/reference/dbGetQuery.html)
or
[`dplyr::collect()`](https://dplyr.tidyverse.org/reference/compute.html)
is a data frame, and previews like one.

Its pane adds a quiet card: **targets can’t see a table change in the
database**, so the target still looks up to date after the table
changes. The card offers a change check to copy, whichever fits:

- `tarchetypes::tar_change(change = <a query of the table's last update>)`;
- `tarchetypes::tar_age(age = as.difftime(1, units = "days"))`;
- `cue = tar_cue(mode = "always")`;
- for a database file, a `format = "file"` target on the file.

The card goes away once the target has one.

## A lazy table

`cars_lazy`, `flights_lazy_summary`, `big_lazy`: a dbplyr lazy table
keeps its query, not its rows. Its pane shows, offline:

- the SQL, highlighted;
- the database it reads (DuckDB, PostgreSQL, BigQuery, …);
- the tables and columns it uses;
- a note that its rows live in the database.

The board never connects to show this.

### Glimpse in the database

To see rows, give the board a connection in `_targetsboard.R`, in the
folder the board runs in (beside the script, as usual; see [Set up
\_targetsboard.R](https://athospd.github.io/targetsboard/articles/board-file.md)):

``` r

# _targetsboard.R
tar_board_connect <- function(target, backend) {
  DBI::dbConnect(duckdb::duckdb(), "database_files/examples.duckdb", read_only = TRUE)
}
```

`target` is the target’s name and `backend` its stored connection’s
class, such as `"duckdb_connection"`. Return `NULL` for a target the
board shouldn’t read. Connect read-only if you can, and read credentials
the way the pipeline does, from environment variables or a keyring,
never written in the file. Without the function, the pane shows a
snippet for its backend to copy.

The pane then offers **Glimpse in the database** (the first 100 rows)
and **Count rows**. Each asks first, showing the SQL it runs. It runs in
a background process, for 30 seconds at most
(`options(targetsboard.glimpse_timeout = )`), with Cancel, and its rows
are kept for the session only, under a “Live from …” banner.

![The glimpse of flights_lazy_summary: a Live from DuckDB banner over
its rows, a count of flights per
carrier](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/databases-glimpse.png)

On a warehouse billed by use (BigQuery, Snowflake, Redshift, Databricks,
Spark), the dialog says so every time. On BigQuery it adds what the
query would process, from BigQuery’s dry run, which isn’t billed:
“BigQuery estimates it processes 1.5 GB”. A glimpse never runs for many
targets at once: a pattern’s branches (`lazy_per_table`) are glimpsed
one at a time.

The board reads `_targetsboard.R` again whenever it changes, with no
Refresh.

## SQL files

`top_cars_sql`: a `.sql` file target shows its SQL, coloured, with any
password, token or key masked. A sqltargets query adds the connection,
from its `-- !preview conn=` line, and the targets it reads, from its
`-- tar_load()` comments.

A sqltargets `tar_sql()` target’s Command tab shows its query: the file,
its params and the SQL. With `tar_board_connect()`, its pane offers
Glimpse and Count rows too, running its query again with its params.
Only a `SELECT` or `WITH` query runs.

## A database file

`db_file`: a file target that is a duckdb or SQLite database (`.duckdb`,
`.db`, `.sqlite`) shows its tables: each with its columns and types, its
row count and its first rows. The board opens the file itself,
read-only, in another process, with no connection code. While a run
holds the file, the pane says so and shows the tables once the run ends.

![db_file's Value pane: It writes to a database, tables cars, flights
and big; then the file's preview, a DuckDB database with 3 tables, big
open with its columns, 2,000,000 rows and its first
rows](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/databases-file.png)

## A target that writes to a database

A target whose command, or a function it calls, writes to a database
(`dbWriteTable()`, `dbAppendTable()`, `dbCreateTable()`, `copy_to()`, or
`dbExecute()` with a statement that writes) carries a small database
mark on the graph, and its pane says what it writes, in a card at its
top: `db_file` “Writes table `cars`”, `flights` and `big`. When the
stored value is only `TRUE`, `NULL` or a row count, a hint says that
targets tracks that value, not the table.

## A stored connection

`live_con`, `live_con_tables`: a connection, a connection pool or an
arrow Dataset can be stored, but it is dead once read back. `live_con`
builds fine; `live_con_tables` errors with “Invalid connection”. The
board finds them by class, reading each small stored value once (64 KB
at most), without connecting, and gives them a **Stored value** row in
Problems and a note in their pane, in place of Printed.

The fix is to open the connection inside the targets that use it:

``` r

tar_target(cars, {
  con <- DBI::dbConnect(duckdb::duckdb(), db_path, read_only = TRUE)
  on.exit(DBI::dbDisconnect(con))
  DBI::dbReadTable(con, "cars")
})
```

or with
[`withr::with_db_connection()`](https://withr.r-lib.org/reference/with_db_connection.html),
or once for many targets with
[`tarchetypes::tar_hook_before()`](https://docs.ropensci.org/tarchetypes/reference/tar_hook_before.html).

## A global connection

`memory_con`: a connection opened at the top of the script,
`con <- DBI::dbConnect(...)`, opens on every `tar_make()`,
`tar_outdated()` and board refresh, and parallel workers get it dead. It
gets a warning in Problems and in its pane. When the script fails to
load because a run holds its database file, the board says so instead of
showing the bare lock error.

## See also

- [Looking at
  values](https://athospd.github.io/targetsboard/articles/looking-at-values.md),
  for previews in general.
- The targets manual on [external
  files](https://books.ropensci.org/targets/files.html) and
  [cues](https://books.ropensci.org/targets/targets.html#cues).
- [sqltargets](https://github.com/daranzolin/sqltargets).
