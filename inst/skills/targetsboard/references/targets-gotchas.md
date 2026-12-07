# targets behaviours that trip up work next to the board

From bugs met while building targetsboard (issue numbers in brackets),
checked against targets 1.12.

## The store's lock (`<store>/meta/process`) (#279, #281)

- `tar_make()` records its process id and start time there. A later run is
  refused ("Process ID ... is already running a {targets} pipeline") while
  that process lives and its start time matches.
- targets lets through the current process and the run's parent, so a lock
  held by the process launching the next run isn't enforced.
- `tar_make(callr_function = NULL)` in an IDE console records the IDE's R
  session. It lives on, so every later run on that store is refused until it
  closes. `targetsboard::mark_run_ended()` in that session removes the lock
  when it's that session's; `targets::tar_unblock_process()` removes any
  lock, so only with the user's OK.
- Leaving `browser()` with `Q` ends a run without targets recording its end.
  The board's debug-run code wraps the run in
  `on.exit(targetsboard::mark_run_ended())` for that.

## Metadata timing (#128, #183)

- During a run, `tar_meta()` lags: targets buffers its writes. A crash can
  lose what was buffered.
- At a run's start, `tar_process()` and the progress file still describe the
  previous run for a moment.

## Reading the script

- Reading `_targets.R` several times in one R process carries
  `tar_option_set()` values over: `targets::tar_option_reset()` first.
- `tar_quarto()` reads its `.qmd` when the script is read, not when it runs.
  A script that writes its own sources must write them at load time, and
  only when they change, or every read invalidates the report.
- Keep each Quarto project in its own folder: a `.qmd` inside a website
  project renders as part of the site.

## Projects (`_targets.yaml`)

- Its `script` and `store` paths are relative to the working directory,
  not to the file: run R from the folder that holds it.
- With no `main` project and no `TAR_PROJECT`, or a misspelt
  `TAR_PROJECT`, targets uses `_targets.R` and `_targets` without an error.
  targetsboard's `project =` refuses an unknown name.
- `TAR_PROJECT` in the folder's `.Renviron` sets the default project for
  every R session started there, the board's included: say so when you
  set it.
- Don't move or rename a store while a board or a run uses it: close the
  board first, move it (with the user's OK), then open the board on the
  project again.
- Git: a new store `_targets_<name>/` needs its own `.gitignore` line if
  `_targets/` has one.

## Messages

targets' messages, and the errors recorded in `tar_meta()`, can carry ANSI
colour codes: `cli::ansi_strip()` before showing them outside a terminal.
`tar_board_state()` strips them already.

## Values

- Stores with custom code (`tar_format()`, `tar_repository_cas()`; in
  `tar_meta()`, `format` starting `format_custom` or `repository` starting
  `repository_cas`) run R code on `tar_read()`, and targets asks the user to
  trust the store, in an interactive session with `utils::menu()`. Scope any
  exemption to one approved read:
  `withr::with_envvar(c(TAR_ASK = "false"), targets::tar_read(x))`, or
  without withr (targets doesn't install it):
  `local({ Sys.setenv(TAR_ASK = "false"); on.exit(Sys.unsetenv("TAR_ASK")); targets::tar_read(x) })`.
- A DBI connection can't be a target's value: saved and read back, it's
  dead. The same goes for a `pool::Pool` (a pool doesn't help) and an arrow
  `Dataset`. Write a `db_connect()` function in `R/` that each query target
  calls, and close it with `on.exit()`. For many targets,
  `tarchetypes::tar_hook_before()` adds both to each command, branched
  targets included (checked with tarchetypes 0.14.2):
  `tar_hook_before(targets, hook = { con <- db_connect(); on.exit(DBI::dbDisconnect(con)) }, names = starts_with("db_"))`.
  Or, inside one command, `withr::with_db_connection(list(con = db_connect()), { ... })`,
  which closes it too.
- Don't open a connection at the top level of `_targets.R` or a sourced
  file (`con <- DBI::dbConnect(...)`). It opens on every read of the
  script: each `tar_make()`, `tar_outdated()`, `tar_manifest()` and board
  refresh. Parallel workers get it dead. And while a run holds a duckdb or
  SQLite file, another process can't open it, so the board's read of the
  script fails during the run.
- targets can't see a table change inside a database. A target that reads
  one, whether it collects the rows or returns a dbplyr lazy table (which
  stores only its query), still looks up to date after the table changes.
  Rerun it on a cheap change check:
  `tarchetypes::tar_change(x, command, change = <max(updated_at), a row
  count>)`, or `tarchetypes::tar_age()`. For a local database file, track
  it with `format = "file"` and make the readers depend on it.
- duckdb allows one writer per file: parallel workers (crew) writing to
  the same `.duckdb` file collide. Have each worker write parquet (or its
  own duckdb file, tracked with `format = "file"`), and load them into the
  shared database in one target at the end.
- A target that writes to a database (`dbWriteTable()`, `INSERT`, ...) and
  returns `TRUE` makes targets track `TRUE`, not the table: return the
  table name with a row count or hash. If the pipeline both reads and
  writes a local database file tracked with `format = "file"`, each write
  changes the file, so its readers rerun once on the next `tar_make()`
  (checked: it settles on the run after). Write outputs to a separate file.
- Time-dependent targets ("yesterday's rows") look up to date forever: make
  them depend on a date target with `cue = tar_cue("always")`, or use
  `tarchetypes::tar_age()`.
- Secrets go in the keyring or `.Renviron` (git-ignored), never in
  `_targets.R`, `R/`, the store or the chat.

## stantargets (#443)

- A stored fit has its CmdStan CSVs removed: read the draws, summary and diagnostics targets, not the fit's `$output_files()`.
- Stan's warnings don't reach targets: check the board's Problems pane or `tar_board_state()$stan` for fit health.
- Add `rhat = posterior::rhat` to a rep study's `summaries` to get convergence per rep.
- List every package a target uses (dplyr, SBC) in `tar_option_set(packages = )`: workers don't load them otherwise.
- A `.stan` file in a temp dir reruns forever.
- The compiled `.exe` sits next to the model, untracked by targets.

## Windows and consoles

- `R.exe` and `Rterm.exe` don't take `--interactive`: use `Rterm --ess` for an
  interactive R from a script (or `browser()` errors "non-interactive").
- A file held open by a lingering R process blocks deleting its folder.

## Reporters

`tar_make(reporter = "summary")` is deprecated: use `"balanced"`,
`"verbose"` or `"timestamp"`.
