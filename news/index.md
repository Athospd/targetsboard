# Changelog

## targetsboard (development version)

- During a run, the Timeline labels a branch whose pattern hasn’t
  finished by its own name instead of `pattern [NA]`
  ([\#657](https://github.com/Athospd/targetsboard/issues/657)).

- A selection folds or unfolds its `tar_map()` families at once: “Fold”
  and “Unfold” in its toolbar, “Fold their families” and “Unfold their
  families” in its menu
  ([\#661](https://github.com/Athospd/targetsboard/issues/661)). Shift +
  drag selects a box of targets, Ctrl/Cmd + click adds one, and dragging
  one moves them all.

- Tidy lays out the graph as shown: a folded family takes one target’s
  room, not the gaps its targets left, and its hidden targets move with
  it ([\#662](https://github.com/Athospd/targetsboard/issues/662)).

- The board turns off Shiny 1.16’s busy indicators, now on by default:
  its pollers kept the busy bar pulsing, and output spinners resized the
  page after the graph was fitted.

- A `tar_repository_cas()` target gets the protections of a cloud value
  ([\#674](https://github.com/Athospd/targetsboard/issues/674)). The
  board never reads a file target of any repository but `"local"`, whose
  `tar_read()` writes the stored file over the one in the project: with
  a CAS, looking at one could replace your edits. That holds for a
  pattern’s branches, a branch’s Inputs and Profile too, where it could
  also happen with `"aws"` and `"gcp"`. A CAS value that may be remote
  asks before it downloads, in the trust question where there is one,
  and a read that fails says why instead of “No value stored”. Settings
  and the search call the repository “custom (CAS)”, or “CAS (local)”
  for `tar_repository_cas_local()`, not by its encoded code.

- A branch’s Inputs no longer download a small input from a bucket
  without asking: they show the code that reads it
  ([\#674](https://github.com/Athospd/targetsboard/issues/674)).

- Hints: “Don’t show this kind” hides a rule for every target at once,
  and in the pipeline’s hints several hints of one rule fold under it,
  each by its target
  ([\#663](https://github.com/Athospd/targetsboard/issues/663)).

### Sharing

- The Export dialog counts values read by custom code (`tar_format()`,
  `tar_repository_cas()`) apart, as the page leaves them out
  ([\#677](https://github.com/Athospd/targetsboard/issues/677)). Before,
  their size was in the estimate, and a large one was listed as over the
  limit, though raising the limit never brought it in.
- `tar_board_export(targets_only = FALSE)` draws the functions and
  globals the targets use, as the board’s “Functions and globals” switch
  does, and a click on one shows the board’s pane: a function’s code as
  written, with its file and line; a global’s definition and the targets
  that use it
  ([\#670](https://github.com/Athospd/targetsboard/issues/670)). Code
  isn’t data, so it goes in with `values = FALSE` too.
- Exporting a self-contained HTML report is fast again: its `data:`
  URIs, some a megabyte long, are left as they are instead of being
  decoded as paths. One Quarto report took minutes
  ([\#672](https://github.com/Athospd/targetsboard/issues/672)).
- An exported page
  ([`tar_board_export()`](https://athospd.github.io/targetsboard/reference/tar_board_export.md))
  shows an HTML report as the board does, with its own styles: the
  stylesheets, scripts and images that Quarto leaves beside the report,
  in its `*_files/` or `site_libs/` folder, are inlined into the page.
  Before, only the report’s HTML went in, so its relative links led
  nowhere and the report read unstyled.
- The Claude skill changes targets options (`tar_option_set()`) when
  asked, says what will rerun, and asks before stopping a run going so a
  change takes effect
  ([\#655](https://github.com/Athospd/targetsboard/issues/655)).

## targetsboard 0.5.1

### Running and watching

- Every switch of the board can start as an option says
  ([\#636](https://github.com/Athospd/targetsboard/issues/636)):
  `targetsboard.keep_going`, `targetsboard.stop_at_warnings`,
  `targetsboard.mode`, `targetsboard.costs`, `targetsboard.legend`,
  `targetsboard.sidebar` and `targetsboard.targets_only`, beside the
  theme, Profile and hints options. An option wins over what the browser
  or the store remembers, and `tar_board(targets_only = )` wins over its
  option. A bad value errors in your session before the board starts.
  The run modes still start off without their option. When an option
  turns one on,
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  says so, and it applies to the board’s runs only. The Options article
  lists every switch in one table.

- The “Last run” panel counts targets, as the canvas shows them, not
  branches
  ([\#638](https://github.com/Athospd/targetsboard/issues/638)): a
  pattern counts once, errored when any branch errored. A run with
  branches adds a short line of them (“26/27 branches”), with the
  details and the figure `tar_make()` reports in its tooltip. When a
  pattern’s branch errored and the run carried on (`error = "null"`), an
  icon on that line says, in its tooltip, why the targets after it built
  but stay outdated.

- A run that stopped at an error no longer reads as if it built
  everything
  ([\#637](https://github.com/Athospd/targetsboard/issues/637)): the
  panel counts the targets it never ran (“4 not run”), and its bar ends
  short of them.

### The graph

- Targets are a little wider, 184px for 150px, the same with the Times
  and Sizes badges on or off
  ([\#639](https://github.com/Athospd/targetsboard/issues/639)). A
  target’s format, time and size now fit on one line (“QS 12m 34s ·
  123.5 MB”), so nodes stay one size and fewer names break in two. A
  long format name such as PARQUET may still push the numbers to a
  second line.

### Sharing

- [`tar_board_export()`](https://athospd.github.io/targetsboard/reference/tar_board_export.md)
  reports the last run, for a pipeline run in CI
  ([\#634](https://github.com/Athospd/targetsboard/issues/634)): when
  the store has a run, the page opens with how it ended, its start, end
  and counts, its errored and warned targets, each a link to its target,
  and its timeline, as the Log tab draws it. `values = FALSE` leaves
  every value and file out, for a page safe to publish. The new
  [`tar_board_summary()`](https://athospd.github.io/targetsboard/reference/tar_board_summary.md)
  writes the run as Markdown, to `GITHUB_STEP_SUMMARY` for a GitHub
  Actions run’s page. The sharing article has an “In CI” section with
  the workflow.

### Documentation

- The FAQ says how the board works with renv
  ([\#642](https://github.com/Athospd/targetsboard/issues/642)): every
  process it starts gets the library paths of the session that called
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md),
  the project’s library in an renv project. Install targetsboard into
  the project library and start R in the project folder. A test runs a
  board,
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  and a run in a scratch renv project, a package pinned to another
  version than outside it.

## targetsboard 0.5.0

### Running and watching

- The Metadata table shows 50 rows, with a choice of 25 to 200, as the
  Problems and Workers tables now do too, and has a filter on every
  column ([\#607](https://github.com/Athospd/targetsboard/issues/607)).
  A branch is found by its label or its hash name; seconds and bytes
  keep rows of at least the number typed, in s and MB. A filter, the
  sort and the page stay while a run updates the table.

- A console run that builds into another store of the folder, such as
  `tar_make(script = )` on a project, which goes into `_targets/`, no
  longer leaves the board still without a word
  ([\#580](https://github.com/Athospd/targetsboard/issues/580)). The
  Control Panel names the store the run is going in, gives the line that
  runs the board’s project (`Sys.setenv(TAR_PROJECT = )`), and, when the
  run’s targets are the loaded script’s, offers Follow this run. Off
  `"main"`, the script bar shows that line too, until hidden. The
  scripts-and-projects article and the FAQ explain it.

- The board notices a file target’s file changing
  ([\#559](https://github.com/Athospd/targetsboard/issues/559)): edit a
  data file, a `.sql` file or a `.stan` model read with
  `format = "file"`, and its target and what follows go outdated within
  seconds, as `tar_outdated()` says, without **Refresh**. Not during a
  run, whose end redraws anyway, and not a file inside a folder target.

- The Log tab opens on a timeline of the last run: a bar per target it
  built, from its start to its end (`tar_meta()`‘s `time` less its
  `seconds`), on lanes that keep overlapping targets apart, so a crew
  run shows how parallel it was. It totals the time outside every
  target, targets’ own (setup, storing values, metadata): “2.4 s of 9.1
  s outside targets”. Branches are named as the canvas names them; a
  click shows the target on the board. The same rows are in
  `tar_board_state()$timeline`, for a script to plot. Lanes aren’t
  workers: crew’s own logs
  ([\#395](https://github.com/Athospd/targetsboard/issues/395)) will
  tell those
  ([\#478](https://github.com/Athospd/targetsboard/issues/478)).

- After a run, the run summary offers “Profile the whole run”: the
  manual’s profiling example, to copy into your console. It runs
  `tar_make()` in your session under profvis (its flame graph printed
  with `aggregate = TRUE`), or proffer without profvis, and tells the
  board when it ends, as a debug run does. It finds the time no single
  target shows: targets’ own overhead, loading the store
  ([\#476](https://github.com/Athospd/targetsboard/issues/476)).

- Performance hints: the targets manual’s performance advice, applied to
  your targets’ last builds, each with why in numbers, the code to copy
  and the manual’s section. A large value stored as rds (qs or parquet),
  a huge one (a file), a pattern of many quick branches (batches), a
  quick target sent to a crew worker (`deployment = "main"`), a large
  value the main process stores (`storage = "worker"`), a large one kept
  in persistent memory (`memory = "transient"`), a file target that
  stores absolute paths (relative ones). They show under a target’s
  Settings, as one line in the run summary after a run, and in
  `tar_board_state()$hints`. They read only the metadata and the
  manifest; a hint already applied never shows
  ([\#475](https://github.com/Athospd/targetsboard/issues/475)).

- The performance hints look tidier and can be put away
  ([\#489](https://github.com/Athospd/targetsboard/issues/489)). The run
  summary shows them as a small “3 hints” button whose tooltip says what
  they are; each hint is a fold, closed, that opens to its numbers, its
  code and an icon link to the manual’s section; a target’s hints fold
  under one closed “Hints (n)” in its Settings. “Don’t show this hint”
  hides one, remembered in the store (`_targets/user/`), and “1 hidden ·
  Show” brings them back; `options(targetsboard.hints = FALSE)` turns
  them all off. `tar_board_state()$hints` keeps every hint, with a
  `hidden` column.

- The Workers tab’s last-run time is “worker time”, in minutes and
  seconds, with a tooltip
  ([\#591](https://github.com/Athospd/targetsboard/issues/591)): it’s
  `tar_crew()`’s seconds, summed over a controller’s workers, so it
  reads apart from the run’s own length in the run summary.

- The Workers tab names an unnamed crew controller’s row by its
  settings, “local, 2 workers”, instead of crew’s random name, which
  changes each time the script loads
  ([\#390](https://github.com/Athospd/targetsboard/issues/390)).

- A run stopped from the board reads as stopped in the Control Panel,
  its time up to the stop, and the targets it left going count as
  canceled
  ([\#348](https://github.com/Athospd/targetsboard/issues/348)). Stop
  kills the run, so targets never wrote them canceled: the summary read
  a green “Last run” ending at the last target’s start.

- The Console tab lists one compact row per action, newest first: its
  date and time, its code and a copy icon, with a hairline between rows
  ([\#399](https://github.com/Athospd/targetsboard/issues/399)). “Copy
  all” stays oldest first, a script to run, each call under its date and
  time.

- Until it has read the script once, the board says “Reading the
  script…” in the sidebar: why targets are outdated, their kinds and
  crew’s workers come with that first read, seconds after the graph on a
  large script
  ([\#436](https://github.com/Athospd/targetsboard/issues/436)).

- The Log’s timeline draws a run without crew workers on one lane
  ([\#563](https://github.com/Athospd/targetsboard/issues/563)): a plain
  `tar_make()` builds one target at a time, so two bars whose clocks
  overlap by more than a few milliseconds no longer open a second lane.
  With crew, bars still pack into lanes.

### Databases ([\#299](https://github.com/Athospd/targetsboard/issues/299))

- A dbplyr lazy table’s Value pane shows its query, offline
  ([\#299](https://github.com/Athospd/targetsboard/issues/299)): the
  SQL, highlighted, the database it reads (DuckDB, PostgreSQL, …), its
  tables and columns, and a note that its rows live in the database. The
  board never connects, and no longer tries to print it.

- A lazy table can be glimpsed in its database
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 2).
  Define `tar_board_connect(target, backend)` in `_targetsboard.R`, and
  the Value pane offers “Glimpse in the database” (its first 100 rows)
  and “Count rows”. Each asks first, showing the SQL and, on a warehouse
  billed by use, the cost; it runs the stored query in a background
  process for up to 30 s (`options(targetsboard.glimpse_timeout)`), with
  Cancel, and keeps the result for the session only, under a “Live from
  …” banner. Without the function, the buttons are disabled beside a
  snippet to copy.

- A sqltargets `tar_sql()` target can be glimpsed in its database too
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 2):
  “Glimpse in the database” and “Count rows” run its `.sql` query again,
  with its params, on `_targetsboard.R`’s connection, capped at 100 rows
  and 30 s. Only a `SELECT` or `WITH` query runs.

- SQL files and sqltargets queries, offline
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 3).
  A `.sql` file target shows its connection, from sqltargets’
  `-- !preview conn=` line, and the targets it reads, from its
  `-- tar_load()` comments, above the SQL, now coloured. Anything that
  looks like a password, token or key is masked, in the SQL too. A
  `tar_sql()` target’s Command tab adds its query: the file, its params
  and the SQL. Nothing connects.

- A file target that is a duckdb or SQLite database (`.duckdb`, `.db`,
  `.sqlite`) shows its tables in the Value pane: each with its columns
  and types, its row count and its first rows
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 8).
  The board opens the file itself, read-only, in another process, with
  no connection code or credentials. While a run holds the file, the
  pane says so and shows the tables once the run ends.

- The Value pane says what a target writes to a database: “Writes table
  `big_cyl` to `work.duckdb`”
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 9).
  It reads the command and the functions it calls, without running them:
  `dbWriteTable()`, `dbAppendTable()`, `dbCreateTable()`, `copy_to()`,
  and `dbExecute()` with a statement that writes. When the stored value
  is only `TRUE`, `NULL` or a row count, a hint says that targets tracks
  the value, not the table.

- A target that writes to a database carries a small database mark on
  the graph, and when a file target tracks the database it writes to,
  its Value pane says that every write reruns that file’s readers once
  more ([\#299](https://github.com/Athospd/targetsboard/issues/299),
  item 9).
  [`update_targetsboard_status()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  gains `writes`.

- A target that reads a database (DBI, dbplyr’s `tbl(con, ...)`,
  sqltargets’ `tar_sql()`, in its command or a function it calls) gets a
  quiet card in its Value pane: targets can’t see a table change in the
  database, so it still looks up to date. The card offers change checks
  to copy (`tar_change()`, `tar_age()`,
  `cue = tar_cue(mode = "always")`, tracking a local database file), and
  stays away when one is there
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 6).

- A global that is a database connection (`con <- DBI::dbConnect(...)`
  at the top of the script) gets a warning in Problems and in its Value
  pane: it opens on every `tar_make()`, `tar_outdated()` and board
  refresh, and parallel workers get it dead. When the script fails to
  load because a run holds its database file, the board says so instead
  of showing the bare lock error
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 7).

- A target whose stored value is dead once read back, a database
  connection, a connection pool or an arrow object, gets a “Stored
  value” row in Problems and a note in its Value pane, in place of
  Printed ([\#299](https://github.com/Athospd/targetsboard/issues/299)).
  It says how to open the connection inside the targets that use it
  (`db_connect()` with
  [`on.exit()`](https://rdrr.io/r/base/on.exit.html),
  [`tarchetypes::tar_hook_before()`](https://docs.ropensci.org/tarchetypes/reference/tar_hook_before.html),
  [`withr::with_db_connection()`](https://withr.r-lib.org/reference/with_db_connection.html)).
  The board finds them by reading each small stored value (64 KB at
  most) once, by class: it never connects.

- On BigQuery, a glimpse’s dialog shows what its query would process,
  from BigQuery’s dry run, which isn’t billed: “BigQuery estimates it
  processes 1.5 GB”
  ([\#299](https://github.com/Athospd/targetsboard/issues/299), item 2).
  A failed or slow dry run says so, and the read can still run.
  bigrquery joins Suggests.

### Stan ([\#443](https://github.com/Athospd/targetsboard/issues/443))

- The board recognises stantargets pipelines
  ([\#443](https://github.com/Athospd/targetsboard/issues/443), phase
  1): each `tar_stan_*()` target gets an icon and a line in the Value
  pane for its role (the Stan model, its data, a fit, its draws, summary
  or sampler diagnostics, a rep study’s batches and results). A fit’s
  line names the targets to read instead of its CmdStan output files,
  which a stored fit doesn’t keep.

- Each stantargets call gets a family box, like a `tar_map()` family,
  labelled by the call: `tar_stan_mcmc(good)` around its model file,
  data, fit, draws, summary and diagnostics
  ([\#443](https://github.com/Athospd/targetsboard/issues/443), phase
  1). The box comes from the targets’ commands, so a call in Target
  Markdown counts too. Folded, a call is one node per Stan model, beside
  the data its models share.

- A Stan model’s `.stan` file (stantargets,
  [\#443](https://github.com/Athospd/targetsboard/issues/443)): its
  preview is coloured as Stan code, Open in editor on its file target
  opens it, and Why outdated says “Its Stan model, `x.stan`, changed”.
  Stan’s blocks and types, and SQL’s types, now have colours of their
  own in code.

- A Stan fit’s health (stantargets,
  [\#443](https://github.com/Athospd/targetsboard/issues/443)): the
  Value pane of a fit, its summary and its diagnostics shows Stan’s
  checks, from the stored targets, never by running Stan: divergences,
  hits of the maximum tree depth, E-BFMI below 0.3, R-hat above 1.01 and
  an effective sample size below 100 per chain, each with what to try.
  Only the checks its targets allow are made, and the card names them.

- Stan’s checks reach the Problems pane and
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  ([\#443](https://github.com/Athospd/targetsboard/issues/443), phase
  2): a fit that fails one gets a “Stan” row with its first problem and
  the other checks it failed, and a click opens its card with what to
  try. `tar_board_state()$stan` has a row per check made on each built
  fit, passed or not, and its print lists the failures. The fit’s
  targets are read once per build of them, for every pane.

- Stan previews
  ([\#443](https://github.com/Athospd/targetsboard/issues/443), phase
  3): a summary with R-hat or ESS opens on a Convergence tab, worst
  R-hat first, with cells past Stan’s thresholds marked (R-hat above
  1.01, ESS below 100 per chain); a stored fit shows a card of how it
  was sampled (method, model, chains and iterations, adapt_delta,
  max_treedepth, seed, Stan version, time), read from the fit itself,
  with no cmdstanr needed.

- A Stan fit whose last build compiled its model says so (stantargets,
  [\#443](https://github.com/Athospd/targetsboard/issues/443)):
  “Includes compiling the Stan model of good_mcmc_x” in the run summary,
  and a line in the fit’s Value pane. It’s a guess, from the model’s
  executable written while the fit ran: targets doesn’t time compiling
  apart from sampling.

- The Stan example pipelines copy their models to `stan_files/` next to
  the store and compile them there
  ([\#541](https://github.com/Athospd/targetsboard/issues/541)). Run
  from the installed package, they compiled into it: a read-only library
  failed, and updating targetsboard deleted the executables, which made
  their targets outdated.

- A stantargets example pipeline, the `stan` project of the examples’
  `_targets.yaml`: healthy and unhealthy fits, simulation studies, SBC
  ranks, several models in one call, a fit read by another call, and a
  model that doesn’t compile. It’s the ground for Stan support on the
  board ([\#443](https://github.com/Athospd/targetsboard/issues/443)).

- A short stantargets showcase, the `stan_demo` project of the examples’
  `_targets.yaml`: the eight schools model, centred and non-centred,
  fitted in one `tar_stan_mcmc()` call, with a plot of tau from both
  fits. Its GIF shows a typo in a model found, fixed and rebuilt, the
  other fit left alone
  ([\#452](https://github.com/Athospd/targetsboard/issues/452)).

- A Stan summary’s Convergence tab says it assumes 4 chains, since a
  summary doesn’t say, and that the fit’s own Value pane counts its
  chains ([\#588](https://github.com/Athospd/targetsboard/issues/588)).
  It pointed to “Stan’s checks above”, which aren’t on that pane.

### The Value pane

- Copy path
  ([\#401](https://github.com/Athospd/targetsboard/issues/401)): a copy
  button beside a file target’s path in the Value pane, an SQL target’s
  query file, and the script the board waits for when there is none yet.
  The Script tab’s paths copy on a click already. It works on a board on
  another machine too.

- A target that errored or warned gets the Value pane’s Debug section,
  open ([\#387](https://github.com/Athospd/targetsboard/issues/387)),
  below its problem. The problem keeps the messages, the traceback and
  its inputs, and leaves Reproduce and Debug run to the section, which
  loads the workspace and seed as before. Closed, the section stays
  closed when it’s built again. An errored target has no Profile: it
  would stop at the error.

- The Value pane’s Debug section is there for a target with no record
  too: one never built, or invalidated. Its debug run builds it; its
  Reproduce takes its seed from its name, or says which inputs must be
  built first; a pattern with no branches yet gets its debug run
  ([\#277](https://github.com/Athospd/targetsboard/issues/277)).

- A pattern’s branch without a workspace reproduces from its slices:
  `tar_board_code(branch)` and the Value pane’s Debug section cut each
  input it maps as targets did (`x <- vctrs::vec_slice(tar_read(x), 2)`,
  a list’s element, a group, a pattern’s branch), load its other inputs
  whole, set its seed and run its command
  ([\#332](https://github.com/Athospd/targetsboard/issues/332)). Only
  when its slices can’t be known, as when its pattern didn’t finish,
  does it still need a workspace.

- The Value pane opens code in your editor
  ([\#415](https://github.com/Athospd/targetsboard/issues/415)): an icon
  beside a target’s `tar_read()` chip, and beside the copy icon of a
  function’s code and a global’s, opens its definition at its line, as
  the node menu’s “Open in editor” does. It shows only with an editor
  (RStudio, Positron or VS Code) and when the definition is found, and
  never in the exported page.

- “Open in editor” finds globals and what a
  [`source()`](https://rdrr.io/r/base/source.html)d file outside `R/`
  defines ([\#414](https://github.com/Athospd/targetsboard/issues/414)).
  A global is any top-level assignment (`x <- 5`, `x = list()`,
  `5 -> x`, `assign("x", 5)`); assignments inside a function or a
  command aren’t taken for one. When a name still can’t be found, as for
  a function from a package, the warning says where it looked.

- A target’s description is a card in the Value pane, the shape of “Why
  it is outdated” in a neutral colour, with names in backticks as code
  ([\#386](https://github.com/Athospd/targetsboard/issues/386)).

- A gt table previews as the table gt draws, with its formatting, in the
  Value pane and full-screen
  ([\#472](https://github.com/Athospd/targetsboard/issues/472)). Its CSS
  is inline, so none of it reaches the board’s page; a wide or long one
  scrolls in its box. gt joins Suggests.

- The board reads `_targetsboard.R` again whenever it changes, as it
  follows `_targets.R`
  ([\#473](https://github.com/Athospd/targetsboard/issues/473)): a
  preview method written or edited while the board is open shows within
  a second, with no Refresh. A file that doesn’t load says so once per
  change and keeps the methods read before; a deleted one drops them.

- A function’s Value pane shows its code in more cases
  ([\#551](https://github.com/Athospd/targetsboard/issues/551)). The
  board follows a file sourced through a path built from literals
  ([`file.path()`](https://rdrr.io/r/base/file.path.html),
  [`paste0()`](https://rdrr.io/r/base/paste.html),
  [`here::here()`](https://here.r-lib.org/reference/here.html)), from a
  variable set to one, or from `dirname(tar_path_script())`, as the
  judicial example does. A function that isn’t a plain
  `name <- function()` (made in `local({})`, or by a call such as
  [`purrr::partial()`](https://purrr.tidyverse.org/reference/partial.html))
  shows its code as R kept it, or as R prints it, labelled. When the
  code still isn’t found, the pane says why: a file that doesn’t parse,
  or a path the board can’t follow.

- The Script tab opens its files in your editor (RStudio, Positron or VS
  Code), with an icon next to each file there is: the script, the
  metadata, the progress and `_targets.yaml`
  ([\#401](https://github.com/Athospd/targetsboard/issues/401)). The
  browser sends the row, and the board opens only a file the tab lists.

- The Script tab shows the pipeline-wide settings under “Where things
  are”: `memory`, `garbage_collection`, `trust_timestamps`, the default
  `format`, `storage`, `retrieval`, `deployment` and `controller`, and
  `tar_make()`‘s `seconds_meta_append`, `seconds_meta_upload` and
  `seconds_reporter` from `_targets.yaml`. Each links to its help, and a
  value that isn’t targets’ default is marked. They’re read in the
  script’s process, and are in
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  too ([\#477](https://github.com/Athospd/targetsboard/issues/477)).

### The graph

- Nudge ([\#550](https://github.com/Athospd/targetsboard/issues/550)):
  under the Tidy buttons, **Nudge x**, **Nudge y** and **Nudge** move
  targets a little at random, as
  [`ggplot2::geom_jitter()`](https://ggplot2.tidyverse.org/reference/geom_jitter.html)
  does, to pull apart edges a tidy layout lines up. The selected targets
  move, or every target with none selected; at most 15% of a target’s
  spacing, and never onto another target. The layout is saved as after a
  drag, and Tidy brings back the strict one.
  [`targetsboard_nudge()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  does it from the server.

- A folded family’s node acts on all its targets
  ([\#606](https://github.com/Athospd/targetsboard/issues/606)): its
  toolbar and menu are theirs (“Run 3”, “Copy 3 names”), and in a
  selection it counts as all of them, so two folded families of 3 and 2
  run 5. Its Value pane is its first target’s and says so, with links to
  the others. Showing a target folded out of sight unfolds its family;
  folding one moves the focus from a target it hides to its node.

- Nodes are redrawn
  ([\#384](https://github.com/Athospd/targetsboard/issues/384)): each
  shows its kind as an icon on a tinted tile at its left (every node has
  one now, a plain target, a function and a global included), its name
  over a subtitle that names how it is stored (RDS, QS, FILE, URL…) or
  FUNCTION or GLOBAL, an outline a shade deeper than its fill, and a
  halo on hover, selection and focus. With the legend’s Times and Sizes
  on, a target’s time and size follow the format in its subtitle instead
  of a tiny line in its corner.

- A search box beside the script’s path finds targets by anything the
  board knows: name, description, status, command, the code of the
  functions a target uses, inputs and outputs, format, repository,
  errors and warnings. Matches light up on the graph as you type and the
  rest dims; each hit says where it matched. Enter shows a match with
  its pane, and again steps to the next; clearing the box brings the
  graph back. `code:`, `error:`, `format:` and other prefixes narrow it;
  `/` or Ctrl+F jumps to it
  ([\#381](https://github.com/Athospd/targetsboard/issues/381)).

- The search box’s list looks like the board’s other menus, from the
  theme’s colours
  ([\#576](https://github.com/Athospd/targetsboard/issues/576)):
  rounded, with room around each hit, a badge for where it matched and
  the theme’s highlight. A target shows once, by its best match, with
  “+N” for where else it matched.

- A pattern’s branches read as what they ran on: unfolded on the canvas,
  `map(post_files)`’s branches show as `404.rmd`, `about.rmd`, not as
  numbers, and the Value pane names a branch by its input next to its
  hash name. A label is the slice of the pattern’s first `map()`
  variable when it’s short: a file’s base name, a string, a number, a
  date. It comes from the metadata, or from the value when it’s small
  and stored as rds or qs. Otherwise, as for a data frame’s rows or a
  `cross()`, branches keep their numbers. The hash name stays in
  tooltips and in every piece of code
  ([\#479](https://github.com/Athospd/targetsboard/issues/479)).

- Branches read as their inputs in more places
  ([\#479](https://github.com/Athospd/targetsboard/issues/479)): the
  Value pane’s title (“post_fuse · 404.rmd”, its hash name in the branch
  picker), the Metadata table’s name column (the hash name in the
  tooltip), and search, where “404.rmd” or “branch: 404” finds the
  pattern that ran on it.

- An unfolded pattern’s branches fade while another target is focused,
  and come back whole on hover; Escape and a click on the empty canvas
  fold them, as they clear the focus. Moving the focus alone still
  leaves them open, to step through them
  ([\#525](https://github.com/Athospd/targetsboard/issues/525)).

- Family boxes no longer overlap
  ([\#507](https://github.com/Athospd/targetsboard/issues/507)):
  families whose boxes would meet get bands of their own across the
  columns they span, with the targets in no family between them.
  Families in columns apart, and the columns no box spans, lay out as
  before.

- The board fits its view again when the canvas changes size after its
  own fit, until you pan or zoom: a window resized, or a tab row that
  loses a line once the Workers tab hides. The graph used to sit off
  centre by half that line
  ([\#490](https://github.com/Athospd/targetsboard/issues/490)).

- Large pipelines pan smoothly
  ([\#352](https://github.com/Athospd/targetsboard/issues/352)). Every
  target kept a hidden toolbar that followed the view, so each frame of
  a pan re-rendered all of them: at 2,003 targets, frames took up to
  0.4 s. Only the focused target has its toolbar now, and a pan’s
  slowest frames are about 0.06-0.09 s. A focus click and each move of a
  shift-drag got faster with it.

- The Control Panel collapses to an icon rail instead of disappearing
  ([\#403](https://github.com/Athospd/targetsboard/issues/403)). Run
  all, Stop and Invalidate all, the run modes, “Functions and globals”
  and Export stay one click away as icons, with their titles; a switch
  shows pressed while on. The run’s status dot sits at the foot and
  opens the panel. The browser remembers it open or collapsed; a phone
  keeps the overlay.

- Every fold of the board (the Value pane’s code and Debug, Problems,
  Timeline, hints, file and database sections, list trees) is built one
  way and looks alike: a pointer on its title, and the same muted title
  wherever one is secondary
  ([\#400](https://github.com/Athospd/targetsboard/issues/400)).

- Code blocks copy as Quarto’s code chunks do: a quiet clipboard icon in
  the block’s corner, a check and a “Copied!” tooltip once copied
  ([\#358](https://github.com/Athospd/targetsboard/issues/358)). The
  Console’s Copy all is the same icon, and the inline chips (e.g.
  `tar_read()`) give the same tooltip.

- Load’s right corners are rounded, as Refresh’s left ones are: the
  address bar is one pill again
  ([\#429](https://github.com/Athospd/targetsboard/issues/429)).

### Scripts, projects and stores

- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md),
  [`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md),
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  and
  [`tar_board_code()`](https://athospd.github.io/targetsboard/reference/tar_board_code.md)
  take `store`, as targets’ own functions do
  ([\#531](https://github.com/Athospd/targetsboard/issues/531)). Before,
  `store =` fell into `...` and reached only the graph’s drawing, while
  the rest of the board watched the project’s store: a run started from
  the console with `tar_make(store = )` never showed on the board. Every
  part of the board, and every run it starts, now reads that store. An
  argument `...` doesn’t take (it goes to
  [`targets::tar_visnetwork()`](https://docs.ropensci.org/targets/reference/tar_visnetwork.html))
  is an error, rather than dropped without a word.

- A `_targets.yaml` that stops parsing while the board is open (a
  duplicate key, a tab) no longer closes the board
  ([\#579](https://github.com/Athospd/targetsboard/issues/579)). The
  board keeps what it last read, greyed, says why, and holds back Run,
  Invalidate and the project switch until the file parses again; then it
  carries on.
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  started on such a file stops at once and says why.

- Files a script sources in a loop over a folder, as
  `lapply(fs::dir_ls("pipelines/", glob = "*.R"), tar_source)` or
  `for (f in list.files("x", full.names = TRUE)) source(f)`, are found:
  Open in editor goes to the targets they define, the Script tab lists
  them, and editing one redraws the board.
  [`lapply()`](https://rdrr.io/r/base/lapply.html),
  [`sapply()`](https://rdrr.io/r/base/lapply.html),
  [`vapply()`](https://rdrr.io/r/base/lapply.html),
  [`Map()`](https://rdrr.io/r/base/funprog.html),
  [`purrr::walk()`](https://purrr.tidyverse.org/reference/map.html),
  [`purrr::map()`](https://purrr.tidyverse.org/reference/map.html) and
  `for`, over [`list.files()`](https://rdrr.io/r/base/list.files.html),
  [`dir()`](https://rdrr.io/r/base/list.files.html),
  [`fs::dir_ls()`](https://fs.r-lib.org/reference/dir_ls.html) or
  [`Sys.glob()`](https://rdrr.io/r/base/Sys.glob.html) of a literal
  folder ([\#423](https://github.com/Athospd/targetsboard/issues/423)).

- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  serves the board on port 8765 by default, not a random one, so the
  browser keeps its settings (theme, mode, sidebar, legend) from one
  start to the next, and its url can be bookmarked. When 8765 is in use,
  often by a board already running, it takes the next free port and says
  so. `port =` and `options(shiny.port = )` still choose
  ([\#465](https://github.com/Athospd/targetsboard/issues/465)).

- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  returns once the board serves its page, not when its port first takes
  a connection, and waits even with `browse = FALSE`, so the url it
  prints always answers
  ([\#391](https://github.com/Athospd/targetsboard/issues/391)).

### Example pipelines

- [`tar_board_example()`](https://athospd.github.io/targetsboard/reference/tar_board_example.md)
  copies an example pipeline to edit
  ([\#552](https://github.com/Athospd/targetsboard/issues/552)): its
  script as `_targets.R`, with the files it reads, into the working
  folder (or `path`), so a plain
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md),
  then
  [`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html),
  run it, the board following the run live, and its functions can be
  changed. It never overwrites a file. Run from the installed package,
  an example couldn’t be changed. With no name, it lists the examples. A
  new article, Example pipelines, says what each shows and needs.

- The example pipelines run from the installed package, from any folder:
  `targets::tar_make(script = system.file("examples", "pipelines", "targets_<name>.R", package = "targetsboard"), store = )`,
  and the board with the same `script` and `store`
  ([\#530](https://github.com/Athospd/targetsboard/issues/530)). The
  stan, database and randomly_breaking scripts find their files next to
  themselves, not in a clone’s `inst/`. The judicial example says when
  PostgreSQL doesn’t answer and it falls back to duckdb, and its note
  maps the container to port 5433.

- The judicial example runs from the installed package, from any folder,
  with `tar_make(script = , store = )`
  ([\#533](https://github.com/Athospd/targetsboard/issues/533)). It
  finds its files next to the script, and its report reads the run’s own
  store; before, it needed the package’s source folder, and the report
  read `_targets`.

- A court-data showcase, the `judicial` project of the examples’
  `_targets.yaml`: search decisions, download one PDF per process
  (branches named by CNJ number), read, chunk and embed their text, load
  it into a database and search it by meaning and by words, with a small
  Quarto report. Offline and free by default: eight fictitious
  decisions, local TF-IDF embeddings and a duckdb file; PostgreSQL with
  pgvector when `PGHOST` is set. One download times out and one PDF is a
  scan, by design. Its GIF shows the run, the red branch, a PDF, the
  chunks, a glimpse of the database and the searches
  ([\#522](https://github.com/Athospd/targetsboard/issues/522)).

- An airquality example pipeline, a small study of ozone in New York,
  for the website’s articles: copy it with
  `system.file("examples", "pipelines", "targets_airquality.R", package = "targetsboard")`.
  The site gets its first article, “Get started”
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)).

- The README and the articles get an example with
  `tar_board_example("airquality")`, a copy you can change, and say what
  to try: change `fit_ozone()`, and only the model and what follows
  rerun ([\#587](https://github.com/Athospd/targetsboard/issues/587)).
  Running an example from the package follows, for a look without
  copying.

- The judicial example tracks `judicial/processes.csv` as a file target
  ([\#589](https://github.com/Athospd/targetsboard/issues/589)): in a
  copy, editing it fixes the red branch on purpose. Give the process a
  PDF, or delete its row, and run again.

### Themes

- A theme of your own
  ([\#614](https://github.com/Athospd/targetsboard/issues/614)):
  `options(targetsboard.theme = )` takes a Bootstrap 5
  [`bslib::bs_theme()`](https://rstudio.github.io/bslib/reference/bs_theme.html),
  your project’s `_brand.yml` included
  (`bs_theme(brand = "_brand.yml")`, with the `brand.yml` package). It
  comes first in the picker as “Your theme”, and the canvas, statuses,
  edges and controls take their colours from it, as for a Bootswatch
  theme. The board warns when its page text reads under 4.5:1 on its
  background, in either mode, and stops on a Bootstrap 4 theme.

- The colours of R and Stan code (the Script tab, the Value pane) are
  tokens now, `--tb-code-keyword`, `-builtin`, `-string`, `-number`,
  `-comment` and `-variable`, as the statuses’ are: a theme reaches them
  by setting `--tb-theme-code-*`
  ([\#400](https://github.com/Athospd/targetsboard/issues/400)). They
  look as before, light and dark.

- A 2077 theme, dark only, in the picker’s editor themes: the
  neon-on-navy colours of VS Code’s 2077 theme, with cyan for the
  focused target and the theme’s pink-red for errors
  ([\#440](https://github.com/Athospd/targetsboard/issues/440)).

- A GitHub theme, light and dark, in the picker’s editor themes: the
  colours of VS Code’s GitHub Light Default and GitHub Dark Default,
  with GitHub’s code font. Outdated targets are Primer’s purple, since
  its blue marks the focused one
  ([\#439](https://github.com/Athospd/targetsboard/issues/439)).

- The theme picker drops five Bootswatch themes: Cerulean, Quartz,
  Solar, United and Zephyr
  ([\#437](https://github.com/Athospd/targetsboard/issues/437)). A board
  that remembers one in the browser opens in the default theme;
  `options(targetsboard.theme = )` naming one is an unknown theme now,
  as for themes taken out before.

### Export

- The Export dialog lists the values its size limit leaves out, biggest
  first, under the size field
  ([\#376](https://github.com/Athospd/targetsboard/issues/376)). A
  pattern’s branches and a `tar_map()` template’s copies are one row;
  the value kept next shows under the limit; and clicking a row sets the
  limit just above it.

### Agents and the Claude skill

- The Claude skill (`inst/skills/targetsboard`) knows 0.5.0
  ([\#546](https://github.com/Athospd/targetsboard/issues/546)): give
  the helpers the same `script` and `store` as `tar_make()`; read
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)’s
  timeline, hints, settings and Stan checks; treat a disagreement
  between the board and targets as the board’s bug; the database cases
  (dead stored or global connections, table changes targets can’t see,
  lazy tables and `_targetsboard.R`, asking before querying); and the
  example pipelines.

- The Claude skill can put the pipeline the user is working on aside, as
  a `_targets.yaml` project under their own name for it, and start a
  blank one as `main`, which a plain `tar_make()` and
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  open ([\#382](https://github.com/Athospd/targetsboard/issues/382)).
  The old pipeline keeps its store, with nothing outdated. Its gotchas
  add projects’ paths, `TAR_PROJECT`’s silent fallback and new stores in
  `.gitignore`.

### Documentation

- An article, “Bayesian pipelines with stantargets”
  ([\#443](https://github.com/Athospd/targetsboard/issues/443), phase
  5): what the board does for stantargets’ targets (family boxes, kinds,
  compiling, fit health, previews), a healthy and an unhealthy fit side
  by side, what it doesn’t do, and the gotchas. The skill lists the
  gotchas too.

- The Options article has a Themes section
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)): the
  theme picker and the light/dark button, what the browser remembers and
  what `targetsboard.theme` overrides, the themes, and a theme of your
  own ([\#614](https://github.com/Athospd/targetsboard/issues/614)).

- A new article, “Pipelines with cloud storage”
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)): values
  in an AWS or Google Cloud bucket and their Download and preview, cloud
  file targets, metadata in the cloud and the download button, and what
  an exported page leaves out.

- A new article, “A board on another machine”
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)): the
  board next to a pipeline on a server, opened through an SSH tunnel or
  an editor’s port forwarding,
  [`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  in the foreground, what changes there, and why not to serve it on a
  shared network.

- A new article, “Functions and globals”
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)): the
  Functions and globals switch, what the graph draws for them, a
  function’s code and where the board looks for it, a global’s pane and
  value, and opening either in your editor.

- A new article, “Reports and kinds of target”
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)): what a
  node’s icon and subtitle say, the kinds the board tells apart and the
  line each gets in the Value pane, a Quarto or R Markdown report and a
  Quarto project in the pane, and how other file targets preview.

- A new article, “Watching a run”
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)): the run
  summary, the legend and Times and Sizes, the Log tab’s timeline and
  output, the Console tab, and the Workers tab for crew.

- A new article, “Set up \_targetsboard.R”
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)): what
  the file holds, where it goes (the folder the board runs in), when the
  board reads it, and what to keep out of it. Looking at values and the
  databases article now say it’s read again whenever it changes, not
  only on Refresh.

- Two new articles
  ([\#434](https://github.com/Athospd/targetsboard/issues/434)):
  “Keyboard and mouse shortcuts”, every key and gesture the board
  answers to; and “What the board runs and writes”, what it reads on its
  own, what it runs only when asked, the files it writes (in the store’s
  `user/` folder and the session’s temporary folder), and who can reach
  it.

### Bug fixes

- A focused target’s toolbar no longer covers its family box’s name and
  fold button
  ([\#610](https://github.com/Athospd/targetsboard/issues/610)): the box
  takes the toolbar in as part of its target, so the header sits above
  it, at any zoom. A folded family’s node does the same.

- During a `tar_make()` from the console, the board draws the graph
  again once, when the run ends, as before
  [\#608](https://github.com/Athospd/targetsboard/issues/608): it had
  started to after each target’s record
  ([\#621](https://github.com/Athospd/targetsboard/issues/621)). Console
  changes to the store that aren’t a run (`tar_invalidate()`,
  `tar_delete()`, `tar_prune()`) still show at once.

- The board follows changes to the store made outside it
  ([\#608](https://github.com/Athospd/targetsboard/issues/608)):
  `tar_invalidate()`, `tar_delete()` or `tar_prune()` in the console
  draw the graph again, as `tar_visnetwork()` shows it. Before, the
  board kept its old statuses until the script changed or a run ended.

- A stored arrow Dataset’s Value pane shows its stored-value card, not
  “Error: Invalid , external pointer to null”
  ([\#592](https://github.com/Athospd/targetsboard/issues/592)): a value
  whose shape can’t be read gets its class without one.

- A lazy table’s summary in the Value pane reads `? × 3` rather than
  `NA × 3`: its rows live in the database until **Count rows**
  ([\#585](https://github.com/Athospd/targetsboard/issues/585)).

- A copy button inside a dialog (Profile the whole run, a hint, a
  glimpse) copies in an IDE’s Viewer, such as Positron’s
  ([\#577](https://github.com/Athospd/targetsboard/issues/577)). Where
  the Clipboard API is refused, the fallback’s text box went outside the
  dialog, and the dialog took focus back before the copy: nothing was
  copied, though the button said it was.

- `tar_board_code(branch, "debug_run")` runs the branch’s pattern when
  the branch has no metadata, as after `tar_invalidate()`
  ([\#575](https://github.com/Athospd/targetsboard/issues/575)). It gave
  the branch’s own name to `tar_make(names = )`, which fails.

- The `judicial` example’s scanned PDF no longer raises a warning
  ([\#569](https://github.com/Athospd/targetsboard/issues/569)). Its
  `pdf_text` branch builds with 0 characters and a note in its value, “A
  scan with no text layer: needs OCR”, so the node has no warning mark.

- A branch’s Inputs section, and Reproduce for a branch, work for
  scripts that find their files through `tar_path_script()`, such as the
  `judicial` example run from the installed package
  ([\#570](https://github.com/Athospd/targetsboard/issues/570)). The
  board gives
  [`targets::tar_branches()`](https://docs.ropensci.org/targets/reference/tar_branches.html)
  the pattern from the manifest, so the script isn’t run again, which
  also opens the section faster. Before, it said “Its inputs aren’t
  known: the pipeline changed since it ran” on a green pipeline.

- An errored pattern’s failed branch no longer shows Profile in its
  Debug section
  ([\#573](https://github.com/Athospd/targetsboard/issues/573)). The
  board read the error from the pattern’s own record, which has none; it
  now reads the branch’s too.

- A run with Keep going or Stop at warnings no longer rebuilds targets
  that depend on `tar_path_script()`, and no longer leaves them outdated
  for a plain `tar_make()`
  ([\#567](https://github.com/Athospd/targetsboard/issues/567)). The run
  gave the script’s absolute path where a plain run gives the path as
  passed.

- An errored target’s Value pane shows Reproduce and Debug run once, in
  its Debug section
  ([\#565](https://github.com/Athospd/targetsboard/issues/565)). The
  problem part keeps the error, traceback, inputs and failed branches,
  and each failed branch has a “Debug this branch” link that points
  Debug at it, opens it and scrolls to it. Debug’s title names the
  branch, and an errored pattern opens on its first failed branch.
  Debug’s open or closed is now one choice for every target, kept in the
  board’s settings: close it once and it stays closed, across targets
  and page reloads, until you open it again.

- On a project that hasn’t run yet,
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  and
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  no longer print targets’ “No local metadata. Did you remember to run
  tar_meta_download()?”
  ([\#562](https://github.com/Athospd/targetsboard/issues/562)). The
  board doesn’t read metadata that isn’t there, and keeps only that one
  message from `tar_sitrep()`; targets’ other messages and warnings
  still show.

- Keep going after errors, Stop at warnings and debug runs work on
  scripts that find their files with
  [`targets::tar_path_script()`](https://docs.ropensci.org/targets/reference/tar_path_script.html),
  as the example pipelines do
  ([\#539](https://github.com/Athospd/targetsboard/issues/539)). Those
  runs go through a wrapper script, and `tar_path_script()` used to name
  the wrapper, in a temp folder: the judicial example’s `pdf_file`
  failed with “cannot open the connection”.

- A target that completes during a run, downstream of a target that
  errored, was canceled or is outdated, stays outdated on the board, as
  [`targets::tar_visnetwork()`](https://docs.ropensci.org/targets/reference/tar_visnetwork.html)
  and `tar_watch()` show it
  ([\#532](https://github.com/Athospd/targetsboard/issues/532)). Before,
  it turned up to date, then back to outdated once the run was over.

- A pattern unfolded before the board has read the script shows its
  branches by number with “Labels once the script is read…”, rather than
  numbers that turn into labels with no word
  ([\#527](https://github.com/Athospd/targetsboard/issues/527)).

- Reproduce no longer loads a stale workspace
  ([\#512](https://github.com/Athospd/targetsboard/issues/512)). targets
  keeps a target’s workspace after it’s fixed and builds again; the
  board took it for current, so the Value pane’s Debug section and
  [`tar_board_code()`](https://athospd.github.io/targetsboard/reference/tar_board_code.md)
  loaded the failed build’s inputs. A workspace older than the target’s
  last good build is now skipped: Reproduce loads today’s inputs, and
  says so, with the code that clears old workspaces. The Problems pane
  no longer shows a traceback from it either.

- The Log tab’s timeline keeps one target after another on one lane when
  their times disagree by a few milliseconds, as they can on a busy
  machine ([\#492](https://github.com/Athospd/targetsboard/issues/492)).

- “Why it is outdated” still names the function that changed after a run
  that built only some of its targets: the ones left outdated said
  “Something it depends on changed.” The board remembers it while it’s
  open (targets keeps no older version of a function to compare with)
  ([\#457](https://github.com/Athospd/targetsboard/issues/457)).

- On Windows, the board no longer misses a change to the script now and
  then: reading the graph at the moment it was rewritten could fail, and
  the board kept the old graph until the next change
  ([\#466](https://github.com/Athospd/targetsboard/issues/466)).

- `options(targetsboard.workers = )` set before
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  reaches the board: it was read in the board’s own process, which never
  got it, so a `tar_make_future()` or `tar_make_clustermq()` run used
  the `plan()`’s workers, or 1
  ([\#468](https://github.com/Athospd/targetsboard/issues/468)).

- The value’s card opens on its first tab (its preview) again after a
  target with no value yet: that card’s Command tab was kept as if
  picked, so every later card opened on Command
  ([\#453](https://github.com/Athospd/targetsboard/issues/453)).

- `tar_board_state()$problems` no longer lists targets removed from the
  script, whose old errors stay in the store: it lists what the Problems
  pane lists. The Problems pane, the Value pane, the graph’s warning
  marks and
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  now read problems one way
  ([\#400](https://github.com/Athospd/targetsboard/issues/400)).

- In the preview gallery example, `report_html` writes `page.html`: it
  and `report_qmd` both wrote `report.html`, so `report_qmd`’s Preview
  could show the other page
  ([\#350](https://github.com/Athospd/targetsboard/issues/350)). The
  gallery’s test no longer fails when the `cran_page` download does
  ([\#329](https://github.com/Athospd/targetsboard/issues/329)).

- An exported page has no full-screen buttons on its graph and value
  cards, whose tooltips logged errors without Shiny: opened from disk,
  its console is clean
  ([\#351](https://github.com/Athospd/targetsboard/issues/351)).

- The layout and the “Functions and globals” switch set before a
  project’s first run are kept
  ([\#349](https://github.com/Athospd/targetsboard/issues/349)). With no
  store to write to yet, they wait, and are saved once the run makes it.

- When the script is gone after its pipeline was drawn, the board shows
  the “No pipeline here yet” notice alone, not over the last graph, and
  draws the pipeline again once the file is back
  ([\#385](https://github.com/Athospd/targetsboard/issues/385)).

- Small fixes from the 0.4.0 regression round
  ([\#353](https://github.com/Athospd/targetsboard/issues/353)):

  - The Invalidate confirm says “this target” for one.
  - A group’s Run and Invalidate count only its targets, not the
    functions and globals selected with them.
  - Printed says “Prints nothing to the console.” for a widget or a
    ggplot.
  - Back on the store’s own script, the same-store notice gives the
    other scripts a store of their own, not it.
  - A target whose input errored says so above targets’ message.
  - Stop at warnings errors with “Stopped at its warning (Stop at
    warnings): …”.
  - Focus leaves a closing dialog first, so the browser doesn’t warn
    about `aria-hidden`.
  - Time left without records says “no record of its last build”.
  - The power button asks first while the board’s own run is going.

- The Workers tab no longer leaves the board blank
  ([\#597](https://github.com/Athospd/targetsboard/issues/597)). It
  starts hidden, until the board finds crew, so it can’t be opened in
  the page’s first moment; and if it hides while open (Refresh on a
  pipeline without crew), Board opens.

## targetsboard 0.4.0

### New features

- A **Functions and globals** switch under the run controls draws the
  functions and global objects the targets use, or takes them away,
  while the board runs
  ([\#305](https://github.com/Athospd/targetsboard/issues/305), its
  first step): the graph loads again as Load loads a script, and a large
  one asks first. The switch is remembered per script, in the store’s
  user folder: the board starts, and a script loads, as it was left.
  `tar_board(targets_only = )` overrides it at the start.

- [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  reads what the board shows, from any R process: each target’s status,
  its problems, why outdated targets are outdated, the run going, and
  the board open on the store
  ([\#286](https://github.com/Athospd/targetsboard/issues/286)).
  [`tar_board_code()`](https://athospd.github.io/targetsboard/reference/tar_board_code.md)
  gives a target’s read, reproduce and debug-run code, as the board
  gives it to copy. For a coding assistant, or a script, working next to
  the board. A running board records itself in
  `_targets/user/targetsboard_session.json`.

- A Claude Code plugin from this repository teaches Claude to work next
  to the board
  ([\#286](https://github.com/Athospd/targetsboard/issues/286)): read
  what it shows with
  [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md),
  explain and reproduce a failed target with
  [`tar_board_code()`](https://athospd.github.io/targetsboard/reference/tar_board_code.md),
  say what will rerun before running, run around the store’s lock
  without unblocking it silently, and open or share the board. Install
  it with
  `/plugin install targetsboard --marketplace Athospd/targetsboard`. The
  skill is in `inst/skills/targetsboard/`.

- Functions and global objects on the graph (`targets_only = FALSE`)
  read as not targets
  ([\#305](https://github.com/Athospd/targetsboard/issues/305)): a
  dashed outline in their status’s colour, thicker when a change made
  them outdated, and no fill. Their menus and toolbars offer no Run or
  Invalidate, and Run on a selected group leaves them out.

- [`tar_board_export()`](https://athospd.github.io/targetsboard/reference/tar_board_export.md)
  writes the board as one HTML page that opens in any browser, with no R
  and no Shiny
  ([\#284](https://github.com/Athospd/targetsboard/issues/284), its
  first step): the graph as it is now, and a click on a target shows its
  Value pane: facts, views (tables, widgets, plots as images), printed
  value and command. It says which targets’ values went in; `names`
  picks them. Values in the cloud, over `max_bytes` (10 MB), or whose
  store runs code to read them are left out with their facts. A pattern
  shows its first 20 branches, picked from a menu; a file target, its
  first 20 files as the board shows them (images, PDFs, HTML reports,
  tables, text), in the page, each within `max_bytes`. `max_total` (50
  MB) caps the page: past it, what’s left is listed with its facts
  ([\#284](https://github.com/Athospd/targetsboard/issues/284), step 2).

- An **Export** button under the run controls saves the board as one
  HTML page
  ([\#309](https://github.com/Athospd/targetsboard/issues/309)), as
  [`tar_board_export()`](https://athospd.github.io/targetsboard/reference/tar_board_export.md)
  does: a dialog picks the targets on the board or the selected ones and
  the size cap, estimates the page, and shows the same in R. The page
  builds in a background process, with Cancel, and the browser then
  saves it.

- Pipelines written as Quarto or R Markdown documents
  ([`tarchetypes::tar_tangle()`](https://docs.ropensci.org/tarchetypes/reference/tar_tangle.html),
  [\#136](https://github.com/Athospd/targetsboard/issues/136)). A `.qmd`
  or `.Rmd` loads from the script bar or `tar_board(script = )`, through
  a script the board writes to its temporary folder; the Script tab
  shows the document. A script that calls `tar_tangle()` refreshes when
  its document changes, and Open in editor goes to a target’s line in
  the document. parsermd is in Suggests.

- When the graph draws functions and global objects, the Metadata tab
  shows their records too (`tar_meta(targets_only = FALSE)`), with a
  filter on the type column
  ([\#305](https://github.com/Athospd/targetsboard/issues/305)).
  Problems, the run summary and the leftovers stay targets only.

- Loading a script onto a store another script used this session says so
  ([\#245](https://github.com/Athospd/targetsboard/issues/245)): targets
  with the same names are shared, so up-to-date marks and records can
  belong to the other pipeline. The notice gives a `_targets.yaml`
  project with a store of its own, to copy. The Metadata tab’s leftovers
  notice adds that they may be another pipeline’s.

- A global object on the graph (`targets_only = FALSE`) has its own
  Value pane
  ([\#305](https://github.com/Athospd/targetsboard/issues/305)): its
  definition as the script writes it, with where it is, the targets that
  use it, its hash as targets recorded it, and the code that loads the
  pipeline’s globals in your session; and its value, printed by the
  background process that reads the script for the graph, as the script
  makes it. The board never runs the script in its own process.

- Profile a target with profvis
  ([\#141](https://github.com/Athospd/targetsboard/issues/141)), from
  the Value pane’s Debug section: off by default, a switch there turns
  it on for the session, and `options(targetsboard.profile = TRUE)` from
  the start. It gives the code to copy, and a Profile action that
  re-runs the target once, with its inputs from the store, in a
  background process, then links its flame graph. A target whose last
  build took over a minute asks first. profvis is in Suggests.

- A report target’s files (`tar_quarto()`, `tar_render()`) open on the
  rendered report or site, with its sources and inputs in one closed
  list below it
  ([\#275](https://github.com/Athospd/targetsboard/issues/275)). Every
  multi-file target labels its files by their path in the folder they
  share (`posts/first/index.qmd`), not their file name alone.

- torch targets (`tar_torch()`, `tar_aws_torch()`,
  [\#228](https://github.com/Athospd/targetsboard/issues/228)): a model
  shows its layers as a tree and a table of its parameters, with how
  many train; a tensor its shape, dtype, device and first values. torch
  isn’t a dependency. A value whose format needs a package that isn’t
  installed (torch, keras, qs2, arrow, fst) says which to install, under
  its metadata, instead of no value.

- A JSON file is a tree you can fold, like a list
  ([\#250](https://github.com/Athospd/targetsboard/issues/250)): objects
  `{n}`, arrays `[n]`, strings, numbers, bools and nulls, 8 levels deep
  within a budget of nodes; `.ndjson`/`.jsonl` one item a line. Its raw
  text is a click away. A file too big, or not valid JSON, shows its
  text as before, with why.

- Invalidate counts only targets with a record left to invalidate
  ([\#252](https://github.com/Athospd/targetsboard/issues/252)).
  Invalidate all, and the graph’s Invalidate on a selection, leave out
  targets already invalidated or never built; the confirmation says how
  many it left out, and with none left it says there is nothing to
  invalidate.

- Which inputs a branch came from: a pattern’s branch has an Inputs
  section in the Value pane. Opened, it names the slice of each target
  the branch mapped (“`x`, slice 2 of 3”, or an upstream pattern’s
  branch), with the code that reads it and a few printed lines of it,
  for `map()`, `cross()`, `slice()`, lists and groups
  ([\#142](https://github.com/Athospd/targetsboard/issues/142)).

- Leftovers: the Metadata tab tells of stored targets the script no
  longer has, their size, and
  [`targets::tar_prune()`](https://docs.ropensci.org/targets/reference/tar_prune.html)
  to copy, which removes them from the store
  ([\#112](https://github.com/Athospd/targetsboard/issues/112)).

- A function’s code where the board names it: under “Why it is
  outdated”, each changed function has a section with its code, as
  written, and the file and line it’s defined in. With
  `targets_only = FALSE`, a function on the canvas shows the same in the
  Value pane. Functions are read from the script and the files it
  sources, without running them
  ([\#153](https://github.com/Athospd/targetsboard/issues/153)).

- A target’s settings: the value has a Settings tab, beside Preview and
  Printed ([\#217](https://github.com/Athospd/targetsboard/issues/217)),
  with its pattern, iteration, memory, storage, retrieval, deployment,
  error, priority, repository and resources (the kinds set, and crew’s
  controller). Those that differ from targets’ defaults are in bold. A
  note says when a target runs on a worker but the main process writes
  or reads its value
  ([\#130](https://github.com/Athospd/targetsboard/issues/130)).

- Why a run skips a target: an up-to-date target’s Value pane says that
  its command, what it uses and its settings haven’t changed since its
  last build, with when that was. Its cue is named when it changes that:
  `tar_cue(mode = "never")`, or a cue that doesn’t check, say, its
  command ([\#187](https://github.com/Athospd/targetsboard/issues/187)).

- Stand-ins from `error = "null"`: a branch or target that errored under
  `tar_option_set(error = "null")` stored `NULL` in its place, and the
  Value pane now says so instead of showing `NULL` as its result. All of
  a pattern’s branches together name the branches left out, since
  `tar_read()` drops their `NULL`s
  ([\#151](https://github.com/Athospd/targetsboard/issues/151)).

- Quarto websites, books and slide decks in the Value pane. A rendered
  site’s folder (what `tar_quarto()` returns for a project) shows its
  front page, served from the site’s root, so its links work and pages
  in subfolders keep their styles. Each source shows the page it
  rendered to in `_site/` or `_book/`, where it used to say “Not
  rendered”. A revealjs deck can go fullscreen
  ([\#134](https://github.com/Athospd/targetsboard/issues/134),
  [\#194](https://github.com/Athospd/targetsboard/issues/194)).

- A status legend on the canvas, under the Tidy buttons: each status’s
  colour, the nodes’ own in every theme and mode, with how many targets
  have it. A click on one selects those targets, for the group’s Run and
  Invalidate. It folds away, and the browser remembers; hide it with
  `targetsboard_options(legend = FALSE)`
  ([\#102](https://github.com/Athospd/targetsboard/issues/102)).

- An icon in each target’s top-right corner tells its kind: a pattern, a
  file (`format = "file"`), a Quarto or R Markdown report, a function or
  an object. A plain target has none. Hover it for its name. The icons
  take the node’s text colour, so they read in every status, theme and
  mode ([\#103](https://github.com/Athospd/targetsboard/issues/103)).

- A run summary in the Control Panel, under the run buttons: while a run
  goes, its clock and how many targets it built, skipped, is running,
  saw error and has still to go, with a thin bar of those parts; after
  it, the last run’s time and counts, until the next one. Only its clock
  ticks: the rest is drawn again when a count changes. As
  `tar_progress_summary()` counts, from targets’ own files, so a run
  started from the console shows too
  ([\#140](https://github.com/Athospd/targetsboard/issues/140)).

- Build times and sizes: two switches in the legend, Times and Sizes,
  show each built target’s last build time and stored size in small text
  in its bottom-left corner (a pattern’s summed over its branches). The
  slowest and largest tenth get a warm dot. The browser remembers the
  switches. The Metadata tab (was `tar_meta()`) shows `seconds` and
  `bytes` readably, slowest first, and the run summary estimates the
  time left from the targets’ last builds
  ([\#107](https://github.com/Athospd/targetsboard/issues/107)).

- tarchetypes’ rerun rules are said in the board’s words. The Value pane
  states a target’s rule whatever its status: `tar_age()` (and when it
  is due), `tar_force()`, `tar_skip()` (a skipped target looks up to
  date), `tar_change()`, and the cues `tar_cue_age()`,
  `tar_cue_force()`, `tar_cue_skip()`. Why it is outdated names the rule
  rather than the “always” cue or the `_change` helper it sets, and a
  URL’s file says it is remote
  ([\#155](https://github.com/Athospd/targetsboard/issues/155)).

- A target’s description (`tar_target(description = )`, or
  `tarchetypes::tar_map(descriptions = )`’s) shows when hovering it on
  the canvas, before why it is outdated, and at the top of its Value
  pane ([\#143](https://github.com/Athospd/targetsboard/issues/143)).

- The board redraws when a function changes in any file the script
  sources: the literal paths of its `tar_source()` and
  [`source()`](https://rdrr.io/r/base/source.html) calls (a folder, or a
  file), not only `R/`
  ([\#152](https://github.com/Athospd/targetsboard/issues/152)).

- The value has a Command tab, kept when another target is shown, and in
  a card of its own for a target without a value
  ([\#217](https://github.com/Athospd/targetsboard/issues/217)): the
  target’s command as it runs, from `tar_manifest()`, highlighted and
  copyable. For targets made by `tar_map()`, `tar_eval()`,
  `tar_combine()` or hooks, that is not always what the author wrote
  ([\#144](https://github.com/Athospd/targetsboard/issues/144)).

- The Value pane has a Debug section, closed at first, for any target
  and not only failing ones: the Problems pane’s Reproduce code (its
  globals, inputs and seed, then its command) and debug run, for a
  target that runs but gives a wrong value. A branch gets its debug run,
  and Reproduce when it has a workspace
  ([\#150](https://github.com/Athospd/targetsboard/issues/150)).

- Six fewer Bootswatch themes in the picker: Brite, Flatly, Litera, Lux,
  Sketchy and Yeti are gone. A browser that remembered one starts on
  Targets board; `options(targetsboard.theme = )` naming one is an error
  that lists the themes.

- The Control Panel’s title is set as the tab names are, and the run
  summary’s “Last run” or “Running” is small and muted, so its counts
  lead ([\#177](https://github.com/Athospd/targetsboard/issues/177)).

- A folder with no targets script yet: the board says no targets
  pipeline file was detected, links the targets manual’s walkthrough,
  and draws the pipeline once the script exists. It writes nothing
  ([\#190](https://github.com/Athospd/targetsboard/issues/190)).

- Run uses `tar_make_future()` or `tar_make_clustermq()` for a project
  whose script sets up future
  ([`future::plan()`](https://future.futureverse.org/reference/plan.html))
  or clustermq (`options(clustermq.scheduler = )`), and the run summary
  and the Log say which, with the workers: a literal `workers =` in
  `plan()`, or `options(targetsboard.workers = )`, else 1
  ([\#162](https://github.com/Athospd/targetsboard/issues/162)).

- A failing branch in a pattern’s problems has the Inputs section too:
  the slices it failed on, and their values
  ([\#227](https://github.com/Athospd/targetsboard/issues/227)).

- More kinds of target get an icon, with a line in the Value pane that
  says what the kind means: batched replications (`tar_rep()`,
  `tar_rep2()`, `tar_map_rep()`), URLs (`format = "url"`), grouped data
  (`iteration = "group"`, as `tar_group_by()` gives) and storage formats
  other than rds (`qs`, `parquet`, …), from `tar_manifest()`
  ([\#157](https://github.com/Athospd/targetsboard/issues/157)).

- A `tar_map()` family gets a labelled box on the canvas around its
  targets, which the layout keeps together. Its button folds the family
  into one node, `fit (3)`, which takes the family’s edges and its worst
  status, and unfolds it again. Families are read from the script’s
  `tar_map()` calls
  ([\#113](https://github.com/Athospd/targetsboard/issues/113)).

- A value stored in the cloud (`repository = "aws"` or `"gcp"`): the
  Value pane says so, with its size, and reads it only on “Download and
  preview”, through a temporary file. A cloud file target isn’t
  downloaded, since that writes over its path: the pane gives the
  `tar_read()` to run. A download that fails says why
  ([\#131](https://github.com/Athospd/targetsboard/issues/131)).

- A Console tab: every run, invalidation and value read from the board,
  as the R call that does it in the console
  (`targets::tar_make(names = a)`, `targets::tar_read(a)`, …), in the
  order of the session. Each has a Copy button, and Copy all gives the
  session as a script
  ([\#185](https://github.com/Athospd/targetsboard/issues/185)).

- A pipeline whose metadata lives in the cloud
  (`repository_meta = "aws"` or `"gcp"`): a notice says the board shows
  the local copy, and a button runs `tar_meta_download()` once
  confirmed. It never downloads on its own
  ([\#111](https://github.com/Athospd/targetsboard/issues/111)).

- “Open in editor”, in a target’s right-click menu: its `tar_*()` call,
  or a function’s definition, in the script or `R/`, opened at its line
  in RStudio, Positron or VS Code. Without one of them (a plain browser
  and terminal), the item isn’t there
  ([\#189](https://github.com/Athospd/targetsboard/issues/189)).

- A pattern unfolds into its branches: its toolbar’s Branches button
  shows them under it as small nodes in their status’s colours, failing
  ones first, up to 50 and then how many more. A click on one opens the
  pattern’s Value pane on that branch; Fold folds it. One pattern at a
  time ([\#147](https://github.com/Athospd/targetsboard/issues/147)).

- A run queue: Run on targets while a run goes queues them, with a clock
  on each in the warning mark’s place. Requests merge into one
  `tar_make(names = )` that starts by itself when the run ends. Run on a
  queued target reads Unqueue and takes it out; Clear queue, under the
  run summary, and Stop empty the queue
  ([\#106](https://github.com/Athospd/targetsboard/issues/106)).

- A Workers tab, shown when the pipeline uses crew: one row per
  controller, and one for `deployment = "main"` targets, with how many
  of their targets run, are built and errored, live during a run, and
  the last run’s targets and seconds from `tar_crew()`. targets records
  nothing finer: no per-worker counts, and no worker per target
  ([\#137](https://github.com/Athospd/targetsboard/issues/137)).

### Bug fixes

- [`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)
  finds a board opened before the project’s first run: the board records
  itself once the run makes the store. Until then it says it can’t tell,
  rather than that no board is open
  ([\#362](https://github.com/Athospd/targetsboard/issues/362)).

- A run’s outcome is one notification at a time: the next run’s replaces
  it, and a new run, from the board or a console, clears it. A failed
  run’s notification used to stay after later runs succeeded
  ([\#364](https://github.com/Athospd/targetsboard/issues/364)).

- Targets added to the script that land out of sight bring the view to
  them; in sight, the view stays as you left it
  ([\#365](https://github.com/Athospd/targetsboard/issues/365)).

- Tables keep their faint row lines after the theme is switched more
  than once. A second switch emptied reactable’s theme, and the lines
  went near-white, glaring in dark mode
  ([\#355](https://github.com/Athospd/targetsboard/issues/355)).

- The Workers tab no longer errors (“arguments imply differing number of
  rows”) before a run has finished: its last-run columns show a dash
  until then
  ([\#354](https://github.com/Athospd/targetsboard/issues/354)).

- targetsboard needs targets 1.11.1 or later, up from 1.9.0
  ([\#336](https://github.com/Athospd/targetsboard/issues/336)): on
  older versions, error messages, `error = "null"` stand-ins, the stop
  at warnings and target settings read differently. bslib 0.7.0, the
  oldest allowed, passes every test, the nested full-screen cards
  ([\#276](https://github.com/Athospd/targetsboard/issues/276))
  included. A CI job now checks both minimums.

- A folder without a targets script shows a quiet empty state in the
  middle of the canvas, not a grey alert box
  ([\#342](https://github.com/Athospd/targetsboard/issues/342)): “No
  pipeline here yet”, the file the board waits for (wrapping between
  folders, never inside a name),
  [`targets::use_targets()`](https://docs.ropensci.org/targets/reference/use_targets.html)
  to copy, and the walkthrough.

- CI runs the tests it skipped: tarchetypes, future and clustermq are in
  Suggests, the example-pipelines test reads the installed package’s
  examples, and a test skipped for a package CI didn’t install now fails
  the job ([\#282](https://github.com/Athospd/targetsboard/issues/282)).

- A value of an unexpected shape from the page, such as a stale page’s
  focus, node action, layout, clicked row or project, no longer ends the
  board’s session: it reads as none
  ([\#283](https://github.com/Athospd/targetsboard/issues/283)).

- The Value pane’s Expand button shows while the board is expanded, and
  Escape leaves one level at a time: the pane, then the board, which no
  longer also closes the Value pane
  ([\#276](https://github.com/Athospd/targetsboard/issues/276)).

- A debug run left with `Q` no longer blocks the board’s next Run with
  targets’ “Process ID … is already running a {targets} pipeline”
  ([\#279](https://github.com/Athospd/targetsboard/issues/279)).
  [`mark_run_ended()`](https://athospd.github.io/targetsboard/reference/mark_run_ended.md),
  which the debug run code calls on exit, now removes the store’s lock
  (`tar_unblock_process()`) when it is this session’s. A store an R
  session still blocks, as one from an older snippet: Run, or Stop, says
  so and offers **Unblock and run** (or **Unblock**); never without
  asking, as the session might really be running.

- targets’ messages show without terminal colour codes: in “Run failed”,
  the Problems pane and the Value pane
  ([\#280](https://github.com/Athospd/targetsboard/issues/280)).

- A store with custom R code (`tar_format()`, `tar_repository_cas()`) no
  longer blocks the board. targets asked before each read at a console
  prompt the browser doesn’t show. The preview now asks instead, with
  **Trust this store and read**, and the board’s own reads of a trusted
  store skip the prompt; your `TAR_ASK` setting is left as it is. The
  header names the format “custom (tar_format())” instead of its encoded
  code ([\#237](https://github.com/Athospd/targetsboard/issues/237)).

- Stop no longer kills your R session. A run in an interactive R session
  (a debug run, or `tar_make(callr_function = NULL)` in the console) is
  left alone, with a note to stop it there. The debug run code now marks
  its end on exit, even when left with `Q` in the debugger, so the board
  no longer takes your session for a run still going. New
  [`mark_run_ended()`](https://athospd.github.io/targetsboard/reference/mark_run_ended.md)
  does this for your own code
  ([\#257](https://github.com/Athospd/targetsboard/issues/257)).

- Four smaller fixes from a code review
  ([\#243](https://github.com/Athospd/targetsboard/issues/243)):

  - The run summary no longer gives a console run the scope of a board
    run that ended between two polls.
  - The Value pane offers Debug for targets only, not for a global
    object shown with `targets_only = FALSE`.
  - The rule line, the skipped “why” and the Metadata tab’s leftovers
    notice no longer redraw on every metadata write during a run, which
    reset their Copy buttons.
  - Rerun rules read positional arguments as R matches them:
    `tar_force(x, command = f(), TRUE)` is Forced.

- A rendered report (Quarto, R Markdown, a site’s page) is framed at a
  URL that carries its file’s time, so after it renders again the Value
  pane loads it fresh: a cached copy could point to assets Quarto had
  renamed, and show the report unstyled
  ([\#251](https://github.com/Athospd/targetsboard/issues/251)).

- The Value pane follows the focused target’s value, not each redraw:
  sections opened in it, a failing branch’s Inputs among them, stay open
  when the board redraws
  ([\#264](https://github.com/Athospd/targetsboard/issues/264)).

- “Open in editor” is offered only in an interactive session with an
  IDE. A script started from Positron’s or VS Code’s terminal inherits
  the IDE’s variables but can’t open files in it, and offered it anyway.
  The editor bridge stops when the board’s process can’t be asked
  ([\#263](https://github.com/Athospd/targetsboard/issues/263)).

- The Value pane keeps a tab picked on a card that fell back to its
  first tab: after Plot on one target, Settings on one without a plot is
  kept for the next
  ([\#241](https://github.com/Athospd/targetsboard/issues/241)).

- An open Debug section stays open while the board redraws: it follows
  its target, not each redraw, and its debug run part follows the run on
  its own ([\#242](https://github.com/Athospd/targetsboard/issues/242)).

- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)’s
  filters work as in `tar_visnetwork()`: bare target names that are also
  functions (`names = c(raw, data)`) stay target names, and a session
  variable in a selection (`names = any_of(my_targets)`) reaches the
  board’s redraws, which run in another process
  ([\#239](https://github.com/Athospd/targetsboard/issues/239)).

- A `tar_age()` target says its last build is too old only when that is
  why it is outdated, not beside another reason
  ([\#240](https://github.com/Athospd/targetsboard/issues/240)).

- Run no longer ends the board’s session on a script with an empty
  subscript, such as `x[, 1]`: reading the script for its parallel setup
  skips empty arguments, and falls back to `tar_make()` if it fails. A
  run or an invalidation that errors says so in a notification, and the
  board goes on
  ([\#253](https://github.com/Athospd/targetsboard/issues/253)).

- A script with a call of a call, such as `purrr::partial(f)(x)`, no
  longer stops the poller or the rerun rules
  ([\#238](https://github.com/Athospd/targetsboard/issues/238)).

- A target stored in a custom format (`tar_format()`) is named as one,
  not by its encoded code (“Stored as format_custom&read=…”).

- A target new in the pipeline no longer lands on top of a target the
  author moved to its spot: it moves across the flow until the spot is
  free ([\#205](https://github.com/Athospd/targetsboard/issues/205)).

- The Problems pane no longer cuts one warning into several at “.”:
  targets stores a target’s warnings joined by “.”, so they are shown as
  stored ([\#203](https://github.com/Athospd/targetsboard/issues/203)).

- A run the user stopped no longer shows the green “done” dot with its
  canceled targets in the bar’s red: the summary says it stopped, with a
  grey dot, and canceled targets have a grey part of the bar
  ([\#204](https://github.com/Athospd/targetsboard/issues/204)).

- Dark mode is remembered: a page reloaded in dark mode stays dark, as
  the theme already did. A dark-only theme’s dark isn’t taken for yours,
  and with the `targetsboard.theme` option your mode is still remembered
  ([\#216](https://github.com/Athospd/targetsboard/issues/216)).

- For a moment after a run started, the run summary showed the last
  run’s clock and counts (“Running 0:28” at once, its targets as built).
  Until targets records the new run, it now shows the run starting:
  nothing done yet, all to go, the clock once known
  ([\#183](https://github.com/Athospd/targetsboard/issues/183)).

- The run summary of a run of a few targets, from the graph’s menus or
  toolbars, counted the rest of the pipeline as still to go (“13 to go”
  after its three were built), and estimated the time left from it. It
  now counts only the targets asked for and what they depend on. A run
  from the console still counts the whole pipeline
  ([\#181](https://github.com/Athospd/targetsboard/issues/181)).

- The run summary still flickered while a run went: each new count or
  estimate drew the whole block again, blanking the clock and restarting
  the running dot. The block is now drawn once and its numbers change in
  place; the bar’s parts slide to their new widths
  ([\#173](https://github.com/Athospd/targetsboard/issues/173)).

- The preview of a target that errored or warned took seconds to open,
  with the whole board waiting: it ran the pipeline’s script for the
  target’s command, and again for a pattern’s branch positions, and did
  it all over at every redraw of the graph or start of a run. The
  command now comes from what the board already reads, the positions
  from the store’s metadata, and the problem is built again only when
  the target’s own records change: milliseconds, whatever the script
  ([\#176](https://github.com/Athospd/targetsboard/issues/176)).

- Focusing a target highlighted its whole lineage, everything upstream
  and downstream at every level, so a target near the start of the
  pipeline lit up nearly the whole graph. It now highlights its direct
  inputs and outputs and the edges to them, as `tar_visnetwork()` does;
  a selected group, the same around each of its targets. The menu’s
  Select its lineage still selects the whole lineage
  ([\#172](https://github.com/Athospd/targetsboard/issues/172)).

- A redraw of the graph could drop an outdated target’s hover text (why
  it is outdated) until the board next worked it out.

- A click on a legend entry with a single target selected it without
  marking it on the canvas: now it focuses it too, as a click on the
  target does.

- The Problems and Metadata tables could turn white after picking
  another theme on the board, barely readable in a dark one: reactable’s
  own stylesheet, loaded again by the switch, won over the theme’s
  colours. The board’s rules now win whatever the order
  ([\#165](https://github.com/Athospd/targetsboard/issues/165)).

- `tar_board(names = , allow = , exclude = , ...)` kept the subset only
  for the first drawing: the first change to the pipeline brought back
  the whole graph. The board now redraws with them every time,
  tidyselect expressions such as `names = starts_with("model")`
  included. Another script loaded from the board is drawn whole
  ([\#148](https://github.com/Athospd/targetsboard/issues/148)).

### Internal

- Dragging with a target focused is smoother on large pipelines: the
  highlighting no longer gives React Flow a new object for every target
  and edge on each render. Measured on 400 targets: 17-20 ms frames,
  down from 46-66 ms
  ([\#206](https://github.com/Athospd/targetsboard/issues/206)).

- targetsboard needs targets 1.9.0 or later, for `tar_unblock_process()`
  ([\#283](https://github.com/Athospd/targetsboard/issues/283)).
  Contract tests check the columns and fields the board reads from
  targets, and that the R code the board gives to copy parses for any
  target name and path.

- Four fewer dependencies: dplyr, purrr, zeallot and digest. The
  widget’s graph conversion is base R and about 15 times as fast (5,000
  targets: 1.2 s to 0.08 s), with the same JSON
  ([\#160](https://github.com/Athospd/targetsboard/issues/160)).

## targetsboard 0.3.0

### New features

- targets projects: the board follows `_targets.yaml`’s projects
  ([\#114](https://github.com/Athospd/targetsboard/issues/114)). It
  starts on the project `TAR_PROJECT` names, `"main"` unless set, or on
  `tar_board(project = )` (also `tar_board_app(project = )`), with that
  project’s script and store. A Project field left of the script bar
  switches project, store included; it shows only when `_targets.yaml`
  has more than one project or the board isn’t on `"main"`, so a plain
  pipeline looks as before. Loading another project’s script switches to
  that project; a script no project names stays on the current project’s
  store. The field waits for a run to end, and follows `_targets.yaml`
  as it changes. The board’s project is its own: your R session’s
  `TAR_PROJECT` is never changed, and the Script tab gives the
  `Sys.setenv(TAR_PROJECT = )` line to make it follow. Copied code (a
  debug run, `tar_read()` in the preview) names the project’s store.

### Bug fixes

- In a narrow window with the sidebar open, the board fits the window:
  its card no longer runs off the right edge on every tab, and the tab
  bar wraps
  ([\#125](https://github.com/Athospd/targetsboard/issues/125)).

## targetsboard 0.2.0

### New features

- A Script tab: the script the board has loaded, as it is on disk, read
  only and coloured as R, with a Copy button; above it, where things
  are: the script, the project folder, the data store and its metadata,
  progress, values and workspaces, the `_targets.yaml` in use and the
  active `TAR_PROJECT`, each path copied with a click. It follows Load
  and edits to the files
  ([\#123](https://github.com/Athospd/targetsboard/issues/123)).
- An outdated target says why: hovered on the board, and above its value
  in the preview. Its command changed, which function or object changed
  (`f` changed), what upstream is outdated, no record in the store, its
  cue, file, format or seed: targets’ cues (`tar_sitrep()`), with what
  changed named from `tar_network()`. Computed in the background after
  the graph, which doesn’t wait for it. In the preview, the reasons sit
  in a card in the outdated status’s colour, each with an icon of its
  kind.
- Themes: the board’s look is the “Targets board” theme, and a few
  Bootswatch themes, checked for readable text in light and dark mode,
  can replace it: pick one in the top bar, and the browser remembers it,
  or start the board with one with `options(targetsboard.theme = )`,
  e.g. `"Cosmo"`. A Bootswatch theme also colours the canvas and the
  minimap from its own colours, and a dark one keeps the page in dark
  mode and hides the switch. Six editor themes, Catppuccin, Tokyo Night,
  Nord, Gruvbox, Solarized and Glow Night (dark only), bring their own
  palettes, light and dark, to the page and the canvas; and “Flow”, the
  board’s own, takes React Flow’s website’s pink and slate. A theme
  other than “Targets board” colours the whole canvas from its own
  colours: the targets by status (its success, info, danger and
  warning), their outlines and labels, edges and running edges, the
  focus ring and selection, and the zoom controls, checked for contrast
  in both modes.
- The script the board draws is chosen in a bar above the board’s tabs,
  as a browser’s address bar: Refresh, the script’s path, and Load. The
  path is free text. Focused, it lists the known scripts, filtered as
  one types; Enter, or a pick from the list, loads it. The sidebar keeps
  the run controls.
- The focused target’s toolbar has a Copy button, which copies its name,
  quoted as an R string, as “Copy its name” in its right-click menu. A
  selected group’s toolbar has none.
- The value preview shows a value in a frame: a header with its class,
  shape, size in the store, format and build time, its `tar_read()` call
  on a button that copies it, with a copy icon, and a tab per view of
  the value, the last one “Printed”, with what
  [`print()`](https://rdrr.io/r/base/print.html) shows. A preview that
  fails falls back to Printed with a note, and the frame opens
  full-screen.
- [`tar_board_preview()`](https://athospd.github.io/targetsboard/reference/tar_board_preview.md)
  is a public hook: a method for a class gives the views of its values,
  and
  [`tar_board_preview_plot()`](https://athospd.github.io/targetsboard/reference/tar_board_preview_plot.md)
  makes a plot one of them. Methods come from packages, or from a
  project’s `_targetsboard.R`, which the board reads at start and on
  Refresh.
- A data frame previews as two tables: Rows, its first 1,000 rows, 10 a
  page, with each column’s type and, for numbers and dates, a histogram
  of all its rows in the header, searchable, filterable by column and
  sortable; and Columns, one line per column with its type, missing and
  unique counts, a summary and a small histogram. A vector previews as
  its summary and its distribution, with its names or its values’ counts
  (its values are in Printed); a single value shows in full. Tables
  follow dark mode. skimr is no longer suggested.
- A plot in the value preview is drawn at the preview’s width, 0.65 of
  it high, at twice the pixels, with ragg if installed; its text reads
  at the size its theme gives. A plot or an htmlwidget fills the frame
  in full-screen, and Escape leaves full-screen without closing the
  preview.
- A file target previews its files by type: images, PDF and HTML files
  in place (a PDF as images of its first 20 pages, with pdftools, in
  viewers without a PDF viewer, such as RStudio’s and Positron’s), CSV
  and TSV files as tables, with their rows and columns counted, Markdown
  rendered, a Quarto or R Markdown file as the document it was rendered
  to (or its source, with its chunks as code, if it wasn’t), and the
  first 200 lines of text files. Several files show as sections, 50 at a
  time, each read only when opened. Each path is dispatched as
  `tar_board_file_<extension>`, so a method adds a type.
- R code is in colour: R files in the preview, and the Problem pane’s
  code and traceback (highlight.js, bundled).
- A list previews as a tree, two levels deep and 50 items a level, each
  item with its type and first values. A model previews as its estimates
  and fit, from broom when it knows the model (lm, glm, tests, kmeans
  and many more), or else as its
  [`summary()`](https://rdrr.io/r/base/summary.html); other objects made
  of a list, as a tree.
- The preview gallery, an example pipeline with one target per kind of
  view (`TAR_PROJECT = "preview_gallery"` in `inst/examples/pipelines`),
  is built and checked by the tests.
- A pattern previews one branch at a time, as
  `tar_read(name, branches = i)` reads it, opening on the first, with
  previous and next and a branch number; “All branches” combines them
  while their size is under the preview’s limit.
- Opening a value preview no longer runs the pipeline’s script, unless
  the target has a problem to show: it took about 2 s for every target,
  and 4 s for a pattern.
- The value preview reads a value larger than 100 MB in the store only
  when asked; set the limit with
  `options(targetsboard.preview_bytes = )`. It shows a spinner while it
  reads, and keeps the last few previews, so going back to a target is
  instant until it is built again.
- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  and
  [`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  gain `scripts`: other targets scripts to switch to. The Script field
  lists them under `script`, the one shown on launch and filters them as
  you type; only these can be chosen. Load switches to the chosen one.
- Load shows it is loading until the chosen script’s graph is drawn or
  the script turns out not to load: a large pipeline can take a while.
  The button shows a spinner, and a shinycssloaders spinner over the
  Board pane keeps the old graph and its preview from being used
  meanwhile.
- Load asks before drawing a script with more than 500 targets on its
  graph, which can use up the browser’s memory; Cancel keeps the current
  graph. Set the limit with `options(targetsboard.confirm_nodes = )`.

### Minor changes

- A brand: the Pulse mark, a live signal reaching a target, in one
  colour. With the name it makes the wordmark that replaces the top
  bar’s title, in the theme’s text colour; it’s the browser tab’s icon;
  the loading spinner is the mark, animated; and a new hex sticker
  carries it, in the style of targetfy’s
  ([\#105](https://github.com/Athospd/targetsboard/issues/105)). The
  scripts that make every file from the one mark, and the other
  concepts, are kept on the `logo-concepts` branch.
- The Value pane’s button that copies the
  [`targets::tar_read()`](https://docs.ropensci.org/targets/reference/tar_read.html)
  call is in the theme’s red, its danger colour, so it stands out;
  readable in every theme and mode
  ([\#104](https://github.com/Athospd/targetsboard/issues/104)).
- The confirmation before invalidating counts the targets in its title
  (“Invalidate 5 targets?”), lists up to 50 of them in a list that
  scrolls, and closes on Escape or a click outside. Modals have a
  compact title with an icon, and dividers, like the board’s cards.
- The board’s look is evened out: one type scale (`--tb-font-size-*`),
  Bootstrap’s radii, sizes in rem, one button style in two sizes (the
  page’s, bslib’s default; the canvas’s, the toolbar’s, which Tidy now
  shares), and the app’s title above the sidebar’s in weight and size.
  The canvas’s menus and buttons take the page’s Bootstrap surfaces in
  light mode too, so they follow a Bootstrap theme.
- The graph’s edges, targets’ outlines and handles, the running spinner
  and the group-selection box are colour tokens too; in dark mode the
  edges are lighter, as React Flow’s nearly vanished on the canvas.
- The board’s colours (canvas, statuses, menus, toolbars) are colour
  tokens, `--tb-*` CSS variables with light and dark values, in one
  place, so the board’s look changes there only.
- The graph opens fitted to the view, as the Fit View button makes it:
  on first render, with a saved layout too (the targets go back where
  they were left, but the saved zoom and pan no longer come back), and
  when Load loads another pipeline, which is now laid out afresh.
- The JavaScript libraries the package bundles, React, React Flow and
  others, are credited in <Authors@R> and listed with their licences in
  `inst/COPYRIGHTS`. The page pins Bootstrap 5.
- The board’s app is built of Shiny modules, one per part: the script,
  runs, graph, value preview and each tab. Its input and output ids are
  namespaced, under `board-` (`board-graph-flow`, `board-run-all`).
- Run all keeps its plain label: it no longer names the run modes that
  are on (“Run all · keep going”). The switches below it show them.

### Bug fixes

- Copy buttons copy in IDE viewers, such as Positron’s and RStudio’s,
  which show the board in an iframe that the clipboard API refuses: the
  board falls back to copying a selected text
  ([\#118](https://github.com/Athospd/targetsboard/issues/118)). The
  same goes for copying targets’ names from the canvas.
- Dark mode: the Problems and `tar_meta()` tables use the value
  preview’s colours, so their text no longer sits light on white; the
  focused target’s toolbar and the right-click menu take the page’s dark
  surfaces; the `tar_visnetwork()` tab’s labels and legend are light; an
  error’s message is Bootstrap’s danger text on its subtle background;
  and the outline buttons (Refresh, Load, Copy) no longer look disabled.
- In dark mode, the ring around a target’s warning mark is the canvas’s
  colour, not the light canvas’s beige.
- Sorting a table in the value preview no longer moves the sorted
  column’s name and histogram aside: the sort arrow sits in the header’s
  corner.
- [`update_targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  and the widget’s other update and command functions find a widget
  inside a Shiny module: they address it by its namespaced id, as the
  widget knows itself.
- On a narrow window the Board pane keeps a usable height. It collapsed
  to a strip above the Control Panel.
- The Load spinner no longer covers the Board pane for a moment when the
  board opens, which blocked clicks and drags until the server’s first
  update. It shows only while Load loads.
- A pattern whose run stopped at a branch’s error (targets’ default,
  `error = "stop"`) shows that branch in its Problem: its error,
  traceback and code to copy. It showed “No value stored for this target
  yet”, because the pattern has no metadata of its own then.
- The code a Problem offers to copy (Reproduce and Debug run) runs as
  pasted for a script other than `_targets.R` or a store other than
  `_targets`: it names them, and says which folder to run it from.
  Reproduce failed with “cannot open file ’\_targets.R’” there.
- A script that stops loading, such as one with a typo, is notified,
  with its error, until it loads again. The board kept its last graph
  without a word.
- The Script field names the script the board draws, in every tab: a tab
  opened after a Load, or open during one, showed the launch script over
  the loaded script’s graph.
- Invalidating a target that errored shows it as outdated. It stayed
  red, because
  [`targets::tar_invalidate()`](https://docs.ropensci.org/targets/reference/tar_invalidate.html)
  keeps its line in the progress file: a target now shows as errored
  only while the metadata still records its error, or one of its
  branches’.

## targetsboard 0.1.0

First release: the 2024 prototype, cleaned up into a board for the
author of a pipeline, with runs, selection of several targets and
debugging.

### Breaking changes

- The public API is
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  and
  [`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md);
  the widget,
  [`targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md),
  with
  [`update_targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md),
  [`update_targetsboard_status()`](https://athospd.github.io/targetsboard/reference/targetsboard.md),
  [`update_targetsboard_focus()`](https://athospd.github.io/targetsboard/reference/targetsboard.md),
  [`update_targetsboard_selection()`](https://athospd.github.io/targetsboard/reference/targetsboard.md),
  [`update_targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard.md),
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md),
  [`targetsboard_fit_view()`](https://athospd.github.io/targetsboard/reference/targetsboard.md),
  [`targetsboard_export_image()`](https://athospd.github.io/targetsboard/reference/targetsboard_export_image.md)
  and
  [`save_targetsboard_image()`](https://athospd.github.io/targetsboard/reference/targetsboard_export_image.md);
  and
  [`debug_run_script()`](https://athospd.github.io/targetsboard/reference/debug_run_script.md).
  The prototype’s `f()`, `%not_in%` and `%<-%` helpers are no longer
  exported. `app_ui()`, `app_server()`, `tar_visnetwork_bg()`, the
  `dataframe_to_reactflow_*()` converters and
  `render_and_output_bundle()` are internal, and the non-working React
  component wrappers (`MiniMap()`, `Controls()`, …) and htmlwidget
  bindings are gone.
- [`targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  and
  [`update_targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  take the `nodes` and `edges` data frames of
  `targets::tar_visnetwork()$x`;
  [`update_targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  no longer takes `value` and `configuration`.
- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)’s
  `metadata` argument moved after `targets_only`.
- The widget reports its selection as `input$<inputId>_selected_nodes`
  (was `input$selected_nodes`).
- The widget calls running targets “running”: their node type is
  `running` (was `dispatched`) and it reports them as
  `input$<inputId>_running_nodes` (was
  `input$<inputId>_dispatched_nodes`; `_dispatched_nodes_incomers` is
  gone). Targets can no longer be connected by dragging between them.
- The board’s value preview is driven by the focused target, not the
  first selected one.

### New features

- `inst/examples/pipelines/` has pipelines to try the board with, each a
  project of its `_targets.yaml` with its own store: a bootstrap with
  dynamic and static branching, row groups, batches and values of
  unusual types; one pipeline per situation the tests cover; and two
  bootstraps at scale.

- While a run goes, a pattern shows how many of its branches are done,
  e.g. “3/6”, in red once one errored.
  [`update_targetsboard_status()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  gains `branches`, for the counts of
  [`targets::tar_progress_branches()`](https://docs.ropensci.org/targets/reference/tar_progress_branches.html).

- A pattern carries the warning mark when its branches warned: targets
  records the warnings on the branches alone.

- **Run all** names the run modes that are on, e.g. “Run all · keep
  going”, and the Log tab starts with what the run was: when it started,
  what it builds and its modes.

- The Copy buttons of the Problem pane say “Copied”, or that copying
  failed.

- The Tidy buttons look like the graph’s other controls, in light and
  dark mode, and no longer sit under the value preview’s toggle.

- A pattern whose branches errored shows only its problem, without “No
  value stored for this target yet.” under it.

- A **Problems** tab lists the targets that errored or warned in their
  latest build, errors first, with a count in its title; a pattern
  counts its branches with problems. A click shows the target on the
  board with its problem. A **Log** tab shows the output of the board’s
  latest run.

- When a board run ends with errors, also a run that keeps going after
  them, its notification names the targets that errored and links to the
  first one’s problem.

- The value preview of a target that errored or warned starts with its
  problem: the error or warnings, the traceback (the pipeline’s own
  functions shown, calls in packages folded), the seed and links to its
  inputs. Two snippets to copy into the console follow: **Reproduce**
  loads what the target had (its workspace, or its inputs, globals and
  seed) and runs its command; **Debug run** runs the pipeline in your
  session, stopped in the debugger inside the target. A pattern lists
  its branches with problems, each with its own. New
  [`debug_run_script()`](https://athospd.github.io/targetsboard/reference/debug_run_script.md)
  writes the script a debug run uses, so your own script is never
  changed.

- Two run modes, switched on in the sidebar under **Run all**, change
  how the board’s runs go, for debugging: **Keep going after errors**
  builds the other targets after one errors, so a run shows every error
  at once; **Stop at warnings** turns a target’s first warning into an
  error, which leaves a workspace and a traceback where it warned. They
  apply to every run the board starts and are off on every start. The
  board never edits the script: the run loads it through a wrapper that
  changes its targets (ADR 0002). If a version of targets changes what
  the wrapper relies on, the switches are disabled and say what to add
  to the script instead.

- Several targets can be selected and handled as a group: Ctrl-click
  (Cmd-click on a Mac) adds a target, Shift-drag selects those in a box,
  and the menu’s “Select what it depends on”, “Select what depends on
  it” and “Select its lineage” select at every level. A group keeps its
  lineage highlighted, gets a toolbar of its own (Run, Invalidate) and,
  with a right-click on one of its targets, the group’s menu, without
  Value. A right-click on any other target selects it alone, and Escape
  clears the selection and the focus. “Copy its name” copies R code:
  `"model"`, or `c("a", "b")` for a group. In the widget, the new
  `node_group_actions` and `toolbar_group_actions` of
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md)
  hold a group’s menu and toolbar, `<id>_node_action` gains `nodes`,
  every target an action covers, and the new
  [`update_targetsboard_selection()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  selects targets from the server.

- The board remembers where you left the targets. It saves their
  positions, the view and the direction of the last layout in
  `_targets/user/targetsboard_layout.json` after each drag, pan, zoom or
  tidy, and opens with them, also on a reload. Targets new since then
  are placed next to their neighbours; the “Tidy” buttons still lay the
  graph out afresh. The widget reports its layout as
  `input$<inputId>_layout`, and
  [`targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  takes one back as `layout`.

- The widget draws the whole graph as an image, whatever the zoom:
  [`targetsboard_export_image()`](https://athospd.github.io/targetsboard/reference/targetsboard_export_image.md)
  asks it for a PNG or an SVG, which arrives as `input$<inputId>_image`,
  and
  [`save_targetsboard_image()`](https://athospd.github.io/targetsboard/reference/targetsboard_export_image.md)
  writes that to a file. With the new `download_image` of
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md),
  a button in its controls downloads the PNG; the board has it.

- A toolbar over the focused target, from the new `toolbar_actions` of
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md),
  reports its buttons as `<id>_node_action`, like the right-click menu.
  The board’s toolbar runs the target, invalidates it (after
  confirmation) or shows its value.

- [`update_targetsboard_focus()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  focuses a target from the server, and
  [`targetsboard_fit_view()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  brings some targets, or all, into view. On the board, a click on a row
  of the **tar_meta()** table shows its target on the **Board** tab:
  focused, with its direct neighbours in view.

- The widget reports more to the server: `<id>_double_clicked_node`,
  `<id>_context_node` (a right-click, which also focuses the target),
  `<id>_viewport` after each pan or zoom, and `<id>_node_action` when an
  item of a target’s right-click menu is chosen. The menu’s items come
  from the new `node_actions` of
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md);
  `copy_name` copies the target’s name in the browser.

- On the board, a click only focuses a target; a double-click shows its
  value. Right-click a target to run it, invalidate it (after
  confirmation), show its value or copy its name.

- [`targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  takes display options from the new
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md):
  `color_mode` (light, dark or the system’s), whether to show the
  minimap and the zoom controls, the `background` pattern, the
  `edge_type`, and `only_render_visible` for big pipelines. The new
  [`update_targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  changes some of them from the server. The minimap colours targets by
  status, and the board has a dark mode switch in its top bar.

- The board’s page is one card of tabs: **Board**, the board’s own
  graph; **tar_visnetwork()**, the graph as that function draws it, the
  view `tar_watch()` shows; and **tar_meta()**. An **Internals** tab,
  with the app’s own inputs, shows only with
  `options(targetsboard.dev = TRUE)`, to develop the board. The node
  table is gone. A power button in the top bar turns the board off,
  which also ends
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)’s
  background process.

- An **Invalidate all** button, under **Stop**, makes every target
  outdated with
  [`targets::tar_invalidate()`](https://docs.ropensci.org/targets/reference/tar_invalidate.html),
  so the next run builds them all again; until then, their values can no
  longer be read. It asks for confirmation, is disabled while a run is
  going, and refreshes the graph. Some targets are invalidated from
  their menu or toolbar.

- The graph is laid out like `tar_visnetwork()`’s: each target in the
  column of its level, and each column stacked compactly and centred,
  with edge crossings reduced. Dagre, which spread dense pipelines
  (every target of a layer feeding every target of the next) into a wide
  diamond, is gone. The board can also zoom out far enough to show big
  pipelines whole.

- Like
  [`targets::tar_watch()`](https://docs.ropensci.org/targets/reference/tar_watch.html),
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  serves the board on a random free port (or the `shiny.port` option)
  instead of 9999, takes a `host` (or the `shiny.host` option), waits
  until the board is up, opens it in the browser (`browse = TRUE`) and
  prints its url and log (`verbose = TRUE`). The url is kept on the
  returned process: `browseURL(attr(app, "url"))`.

- Like
  [`targets::tar_watch()`](https://docs.ropensci.org/targets/reference/tar_watch.html),
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  and
  [`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  need no arguments: `script` defaults to the project’s configured
  script (`targets::tar_config_get("script")`, so `_targets.yaml` is
  respected) instead of `"_targets.R"`. Without a script yet, the board
  starts empty and draws the pipeline once the script appears, instead
  of erroring.

- Clicking a target focuses it: what it depends on and what depends on
  it stay highlighted and the rest of the graph dims. The widget reports
  it as `input$<inputId>_focused_node`; clicking the background clears
  it.

- Targets whose last build raised warnings carry a warning mark. The
  widget functions take `warnings`, and
  [`update_targetsboard_status()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  can send the marks alone.

- When the pipeline changes, targets already drawn keep their place and
  only new ones are placed, next to their neighbours. The layout buttons
  are now **Tidy vertically** and **Tidy horizontally**, to lay out
  everything again.

- The project’s language is in `GLOSSARY.md`, and its scope in
  `docs/adr/0001-local-read-only-companion.md`.

- [`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  returns the board as a Shiny app object, to run in the foreground or
  deploy.

- The board follows changes to the pipeline itself: added, removed and
  rewired targets appear in the DAG.

- A **Load** button switches the pipeline script; the script box no
  longer reloads on every keystroke.

- The board’s output goes to a log file:
  `readLines(app$get_output_file())`.

- [`update_targetsboard_status()`](https://athospd.github.io/targetsboard/reference/targetsboard.md)
  updates target statuses in place, without resending or laying out the
  graph again.

- A **Refresh** button recomputes the graph on demand.

- **Run all** and **Stop** buttons run the pipeline from the board:
  `tar_make()` of everything; a target’s or a group’s menu and toolbar
  run just those and what they depend on. Stop also stops a run started
  outside the board. The buttons follow whether a run is going, and the
  board tells how its own runs ended.

- The board tells a running pipeline by its process (`tar_process()`),
  not by targets marked dispatched: a killed run’s targets show as
  canceled instead of running forever.

### Bug fixes and performance

- The board no longer opens, now and then, zoomed all the way in on a
  corner of the graph: the first fit of the view raced the first layout.

- Backspace and Delete no longer remove the selected targets and their
  edges from the board. React Flow deletes them on those keys by
  default, which a read-only board must not do.

- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  lists `parallelly` among its dependencies. Its default port comes from
  [`targets::tar_random_port()`](https://docs.ropensci.org/targets/reference/tar_random_port.html),
  which needs `parallelly`, but `targets` only suggests it, so on a
  fresh install
  [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  failed with “The package”parallelly” is required”.

- [`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
  errors when its port is already in use, typically by a board started
  before, instead of returning a background process that has already
  died.

- The background poller no longer keeps a CPU core busy, is shared by
  all browser sessions and stops with the app. It no longer recomputes
  `tar_visnetwork()` every second: only when the script or a file in
  `R/` changes, when a run ends, or on **Refresh**. In between, the
  board follows runs through the cheap `<store>/meta/progress` file,
  twice a second. A broken script no longer stops it.

- Every targets status has a node style: `completed`, `skipped`,
  `canceled` and others no longer fall back to React Flow’s default
  node.

- The board no longer freezes after a while (unread output pipes) or
  errors on half-written files.

- Only the previewed HTML report’s folder is served over HTTP, not the
  whole working directory.

- Per-status text colours, the initial layout and the animation of the
  edges feeding running targets work reliably; the tar_meta table keeps
  its sorting and scrolling.

- All dependencies are declared; golem is no longer needed. ggplot2,
  plotly and skimr are optional.
