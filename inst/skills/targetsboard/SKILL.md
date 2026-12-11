---
name: targetsboard
description: Work on a {targets} pipeline next to targetsboard, the board that shows it live. Read what the board shows (statuses, problems, why targets are outdated, the run going, the open board) with targetsboard::tar_board_state(), explain and reproduce a failed target with tar_board_code(), run and rerun safely around the store's lock, open or find the board, share it as one HTML page, and put a pipeline aside as a `_targets.yaml` project and start a fresh one, and change targets options (tar_option_set()) when asked, without disturbing a run going. Use this whenever the user mentions targetsboard, tar_board(), "the board", or, in a folder with a _targets.R, asks why a target failed or is outdated, what will rerun, to debug, reproduce or look at a target, to run or stop the pipeline, or to change its options (errors, workers, storage format, packages), even if they don't name the package.
---

# Working next to targetsboard

The board (`targetsboard::tar_board()`) is where the user *sees* their
pipeline: the graph, each target's status, its value, its problems. You work
in R next to it. You don't need the page: the board's own helpers give you
what it shows, from any R process, and the board follows whatever you do to
the pipeline on its own (it watches the script and the store).

Run R from the pipeline's folder (`Rscript -e '...'`): the script, the store
and the paths inside the pipeline are relative to it.

## Check the helpers are there

```sh
Rscript -e 'cat(exists("tar_board_state", asNamespace("targetsboard")))'
```

`FALSE` (or an error) means an older targetsboard, or none: use targets' own
functions (`tar_meta()`, `tar_outdated()`, `tar_sitrep()`) and suggest
installing the current one from GitHub. Ask the function, not the version
number: a development build keeps the last release's number.

## 1. Read the state: start here

```sh
Rscript -e 'print(targetsboard::tar_board_state())'
```

It prints a summary, and the object holds:

- `board`: the board open on this store (`url`, `pid`), or `NULL`;
- `run`: the run going (`pid`, `r_session`), or `NULL`;
- `targets`: `name`, `type`, `status` (built, outdated, errored, ...);
- `problems`: `name`, `error`, `warnings`, without colour codes;
- `outdated`: for each outdated target, the board's sentences saying why
  ("Its command changed.", "Upstream, `a` is outdated.");
- `timeline`: the last run, a bar per target with its start and end, and
  `hints`: the targets manual's performance advice that fits these builds.
  Start here when the user asks why a run is slow;
- `settings`: the pipeline-wide settings and where each is set;
- `stan`: for stantargets pipelines, Stan's checks of each built fit;
- `errors`: anything it couldn't read, such as a script that fails to load.

Quote its sentences to the user rather than guessing: they are what the
board's tooltips say, so you and the board agree. It reads the script in a
separate process, as `tar_manifest()` does, so it takes a few seconds and
runs nothing in the pipeline.

The statuses are targets' own: the board never calls a target up to date
when targets wouldn't. If the board and targets seem to disagree, read both
(`targets::tar_outdated()`, `targets::tar_meta()`) and report it as a bug
in the board, rather than explaining it away.

**Projects.** If the folder has a `_targets.yaml` with several projects, the
board may show any of them: pass `project = "name"` (or set `TAR_PROJECT`),
and say which one you read.

**A script or store of its own.** When the pipeline runs with
`tar_make(script = , store = )`, give every helper the same two:
`tar_board_state(script = , store = )`, `tar_board_code(..., script = ,
store = )`, `tar_board(script = , store = )`. Without them they read the
project's defaults, another store.

## 2. Find or open the board

- **One is open** (`state$board` isn't `NULL`): give the user its URL. Don't
  start a second board on the same store: two boards poll the same files and
  the user won't know which one is current.
- **Can't tell yet** (`state$board` is `NULL` and there's no store, as in a
  new project before its first run): a board records itself in the store,
  so one may well be open. Ask, or say you can't see it yet; don't tell the
  user their board isn't attached, or to restart it. After the first run,
  an open board shows up within a few seconds.
- **None is open:** the best place for it is the user's own R console, where
  it lives as long as their session, and can open definitions in their
  editor. Suggest:

  ```r
  targetsboard::tar_board()
  ```

  If you must start it yourself, keep its R process alive: `tar_board()`
  returns a background process tied to the R that started it, so a plain
  `Rscript -e 'targetsboard::tar_board()'` opens a board that closes the
  moment the command ends. Run this as a long-lived background command
  instead, then read the URL from `tar_board_state()$board`:

  ```sh
  Rscript -e 'app <- targetsboard::tar_board(); while (app$is_alive()) Sys.sleep(1)'
  ```

  Then tell the user it's running in the background, its process id
  (`tar_board_state()$board$pid`), and how to stop it: the power button at the
  board's top right, or ending that process.

## 3. Explain a failure

1. Read `state$problems` for the error and warnings.
2. Get the code that reproduces it, as the board gives it to copy:

   ```sh
   Rscript -e 'cat(targetsboard::tar_board_code("model", "reproduce"))'
   ```

   It loads the target's inputs from the store (or its workspace, for a
   target that errored with one), sets its seed, and runs its command. Start
   by reading: the error and the target's function in `R/` are usually
   enough. Running this code runs the user's command, with its side effects
   (see "Running the user's code" below): ask first.
3. A **branch** gets reproduce code only from its workspace. Without one,
   build it yourself from its slice: read the input as that branch got it
   (`targets::tar_read(x, branches = i)` for a pattern upstream, or the
   `i`-th element or row of a stem, as `map()` cuts it), `targets::tar_source()`
   for the functions, then run the command on it. Also say how to keep a
   workspace next time (`tar_option_set(workspaces = ...)`).
4. Propose the fix as a diff, and say what will rerun (section 4) before
   anything runs.

For a step-by-step look inside, the user needs a debugger, which your
`Rscript` can't drive: give them `tar_board_code(name, "debug_run")` to paste
into their console. It builds only that target and what it needs, and tells
the board the run ended even if they leave the debugger with `Q`.

## 4. Say what will rerun

After an edit, read the state again: `state$outdated` names every target
that will rerun and why, the way the board marks them. Do this *before*
running, so the user knows what a run costs. "Rewrite the cleaning step"
should leave the steps before it cached; if it doesn't, say why.

## 5. Run safely

Check `state$run` first.

- **A run is going:** don't start `tar_make()` on the same store (targets
  refuses it, and the board is already showing that run), and don't
  invalidate, destroy or edit the store. Wait, or ask.
- **`r_session = TRUE`:** an R session holds the store's lock, usually a
  console `tar_make(callr_function = NULL)` or a debug run left with `Q`. It
  blocks every run until that session ends. Tell the user. The fix is
  `targetsboard::mark_run_ended()` in that session, or
  `targets::tar_unblock_process()` with their OK, never silently: it might be
  a real run.
- **To run:** only when the user asked to run, or to fix and run, and after
  saying what will rerun (section 4). Then `Rscript -e 'targets::tar_make()'`
  (in its own process, as by default), or ask the user to press Run on the
  board. The board picks the run up by itself.
- **Done means built:** a run that ends isn't proof. Read the state again:
  `problems` should be empty for what you touched. `tar_validate()` passing
  is not enough.

## 6. Look at a value

`targets::tar_read(name)` in an `Rscript`, then `str()`, `head()` or
`summary()`. Don't add a target just to look at something: the board's Value
pane and `tar_read()` are for that.

Ask before reading a value when:

- it's **large** or in the **cloud** (time, egress cost, credentials);
- its store runs **custom code** to read it (`tar_format()`,
  `tar_repository_cas()`): targets asks the user to trust the store first.
  Never set `TAR_ASK` for them.

## 7. Share the board

```sh
Rscript -e 'targetsboard::tar_board_export("board.html")'
```

One HTML page with the graph and the targets' values, which opens in any
browser with no R. `names =` picks the targets; large values are left out.
Write it in the project's folder, then say where it went and that it holds
the targets' values: whoever gets the file gets that data. Ask before
writing it anywhere else, or sending it anywhere.

## 8. Put this pipeline aside, start a new one

"Keep the sales one as a project and give me room for a new analysis"
means: keep the current pipeline, under the name the user calls it, as a project
of `_targets.yaml`, and give them a blank pipeline to work on next, the one
a plain `tar_make()` and `tar_board()` open. Below, `<current>` is the
user's name for what they have ("the sales one": `sales`), from their
words or the targets' names, never a name copied from here; `<next>` is
what they call the new work, if they say.

1. **Check first:** `tar_board_state()` (no run going, nothing you'd break),
   and `targets::tar_config_projects()` (projects already there).
2. **Put the current pipeline aside**, with targets' own function, never
   YAML by hand: rename its script, and keep its store.

   ```sh
   mv _targets.R <current>.R
   Rscript -e 'targets::tar_config_set(script = "<current>.R", store = "_targets", project = "<current>")'
   ```

   Renaming the script doesn't invalidate a target. **The store stays
   where it is**: moving it is on the "ask first" list. Then check that
   `TAR_PROJECT=<current>` gives an empty `tar_outdated()`. If it doesn't,
   stop and say what it lists.
3. **Start the new one as `main`**, so `tar_make()`, `tar_board()` and
   `tar_board_state()` open it with no arguments: a new `_targets.R` that
   loads (`library(targets)`, `tar_source()`, a list with one placeholder
   target), and its own store.

   ```sh
   Rscript -e 'targets::tar_config_set(script = "_targets.R", store = "_targets_<next>", project = "main")'
   ```

   Use `_targets_main` if they gave it no name. `inherits` only if asked.
4. **`R/`:** `tar_source()` in each script reads all of `R/`, so both
   pipelines share it. Ask whether that's what they want; if you can't
   ask, keep it shared, which changes nothing, and say so.
5. **The board:** one opened before the change may still read the old store:
   ask the user to close it (or close it with their OK) and open
   `tar_board()` again, which shows the new pipeline; the put-aside one is
   in its project selector, or `tar_board(project = "<current>")`. Never a
   second board on the same store.
6. **Confirm** with `tar_board_state()` (the new pipeline: no store until
   its first run, so targets' "No local metadata" message and an outdated
   placeholder are expected) and `tar_board_state(project = "<current>")`
   (all up to date). Then report in a few lines: each project's script
   and store, what's shared, and that a plain `tar_make()` runs the new
   one; `TAR_PROJECT=<current>` (or the board's selector) gets back to
   the old one.

If they'd rather keep the current pipeline as the default, don't make the
new one `main`: say that with no `main`, targets quietly falls back to
`_targets.R` and `_targets` ("could not find file _targets.R" once the
script is renamed), and so does a misspelt `TAR_PROJECT`.

## 9. Databases

A pipeline that reads or writes a database has cases targets doesn't see:

- **A stored connection is dead.** A target that returns a DBI connection,
  a pool or an arrow Dataset builds fine; the targets that read it back
  error ("Invalid connection"), and `state$problems` lists those, not the
  one that stored it: look upstream for it. Open the connection
  inside each target that uses it, with `on.exit(DBI::dbDisconnect(con))`,
  `withr::with_db_connection()` or `tarchetypes::tar_hook_before()`.
- **A global connection** (`con <- DBI::dbConnect(...)` at the top of the
  script) opens on every `tar_make()`, `tar_outdated()` and board refresh,
  and parallel workers get it dead. Same fix.
- **A table change isn't a change to targets.** A target that queries a
  table stays up to date after the table changes. Suggest a change check:
  `tarchetypes::tar_change()`, `tarchetypes::tar_age()`,
  `cue = tar_cue(mode = "always")`, or a `format = "file"` target on a
  database file.
- **A dbplyr lazy table** stores its query, not its rows:
  `dbplyr::remote_query()` on `tar_read()`'s value shows the SQL with no
  connection. To see rows, the board's "Glimpse in the database" uses
  `tar_board_connect(target, backend)` from `_targetsboard.R`, in the
  folder the board runs in (usually beside `_targets.R`): that file is the user's, so write or change it only when asked,
  with a read-only connection and credentials read as the pipeline reads
  them. Don't query the user's database yourself without asking: on a
  warehouse it costs money.

## 10. The example pipelines

To try the board, or show a feature, use the pipelines it comes with,
from any folder:

```sh
Rscript -e 'script <- system.file("examples", "pipelines", "targets_airquality.R", package = "targetsboard"); targets::tar_make(script = script, store = "_targets_airquality")'
```

Then `tar_board(script = script, store = "_targets_airquality")`. Others:
`judicial`, `database`, `preview_gallery`, `and_tidymodels`, `bootstrap`,
`stan_demo` (each needs the packages its script loads). Their stores, and
the files they write beside them, go where `store` says.

To change an example (its functions, data or models), copy it first:
`targetsboard::tar_board_example("judicial")` puts it in the working
folder as `_targets.R` with its files, so a plain `tar_board()`, then
`tar_make()`, run it: the board, opened first, follows the run live. It never overwrites a file: in a folder with a
pipeline already, ask, and use `path =` for another folder. With no name it
lists the examples.

## 11. Change targets options

"Keep going on errors", "use 4 workers", "store as qs", "load dplyr
everywhere": these are targets options. Pipeline-wide ones live in
`tar_option_set()` in the script (see `?targets::tar_option_set`); the
same arguments of `tar_target()` override them for one target.
`state$settings` lists the ones in effect and where each is set.

1. **Check `state$run` first.** If a run is going, tell the user the
   edit won't stop it, and that the run keeps the options it started with
   until it ends. Ask whether to stop it and start it again so the change
   takes effect. Without a yes, edit and leave the run alone; stopping it
   (ending `state$run$pid`) is on the "ask first" list.
2. **Edit the script in place:** change the argument in the existing
   `tar_option_set()` call (add one after `library(targets)` if there is
   none), or in that target's `tar_target()` when the user means one
   target. Don't add a second `tar_option_set()` that overrides the first.
   Common ones:
   - `error`: `"stop"` (default), `"continue"` keeps building the others,
     `"null"` stores `NULL` for an errored target so downstream runs;
   - `packages`: what every target loads;
   - `format`: storage, such as `"qs"`, `"parquet"`, `"file"`;
   - `controller`: parallel workers, e.g.
     `crew::crew_controller_local(workers = 4)`;
   - `memory`, `garbage_collection`, `storage`, `retrieval`,
     `deployment`: memory and where work happens;
   - `repository`: `"local"` or a cloud store (with `resources`);
   - `cue`, `seed`, `workspaces`, `trust_timestamps`.
3. **Say what will rerun** (section 4): some options change a target's
   hash (`format`, `repository`, `iteration`, `seed`), so a "small"
   change can rebuild everything; `state$outdated` says which. Others
   (`error`, `controller`, `memory`) change only how the next run goes.
4. Run only if asked (section 5).

## Running the user's code

`tar_make()`, the reproduce code and a target's function all run the
pipeline's own code, and that code may do more than return a value: rewrite
files (`format = "file"` targets, `tar_quarto()` reports), write to a
database or a bucket, send an email. So, by default, read: the error, the
code, the state. Run only when the user asked to run, or to fix and run, and
first say what will run, naming the targets whose commands write outside
the store. When unsure whether a command has side effects, read it and say
what you saw.

## Ask first, always

`tar_destroy()`, `tar_invalidate(everything())`, `tar_unblock_process()`,
deleting files in the store, moving or renaming a store, setting `TAR_ASK`, reading cloud values,
running the user's code (above), starting a long or costly run. And none of
these while a run is going.

## Never

Install or update packages, write outside the project's folder, or change
Claude Code's settings or permissions. Say what's needed and let the user do
it.

## More

`references/targets-gotchas.md` has the targets behaviours that trip up
work like this: the lock's details, metadata that lags during a run,
`tar_quarto()` reading its sources at load time, options carried over
between script reads, colour codes in messages, Windows consoles. Read it
when something behaves unexpectedly, or before writing pipeline code.
