# Example pipelines

targetsboard comes with pipelines to try the board on: a few showcases
of what it does with real kinds of work, and smaller ones that each
exercise one thing. They are in the installed package, and run from any
folder.

![The judicial example on the board: a run with a branch per court
process, one red branch whose download timed out, a decision's PDF in
the Value pane, its text in chunks, a glimpse of the database, and the
searches by meaning and by
words](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/judicial.gif)

## Make it yours

To try one, copy it: run from the package, an example’s files can’t be
changed. A copy’s functions, data and models are yours to change, and
the board shows what reruns:

``` r

targetsboard::tar_board_example("judicial")
targetsboard::tar_board()
targets::tar_make()
```

It copies the script into the working folder as `_targets.R`, with the
files it reads (here `judicial/`, with `functions.R`), so a plain
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
and `tar_make()` run it: no
[`setwd()`](https://rdrr.io/r/base/getwd.html), no arguments. Open the
board first, and it follows the run live, target by target. Edit
`judicial/functions.R`, and the board shows the targets that use what
you changed go outdated.

It never overwrites a file: in a folder that has a `_targets.R`, give it
another folder with `path =`, then give targets and the board that
script and a store.
[`tar_board_example()`](https://athospd.github.io/targetsboard/reference/tar_board_example.md)
lists the examples. Only `randomly_breaking` can’t be copied: it reads a
file outside its folder.

### Fix what breaks

The judicial example fails on purpose: the download of process
9162248-09.2024.8.19.0001 times out, so its `pdf_file` branch is red,
labelled by its case number, and everything else builds. (One PDF is a
scan: its text is empty, and its value carries a note rather than a
warning.) To fix it:

1.  Reproduce it: **Debug this branch** in its Value pane.
2.  Give its row in `judicial/processes.csv` a PDF (a file name in
    `judicial/pdfs/`), or delete the row.
3.  targets doesn’t watch that file, only the script and its functions,
    so invalidate `process_list`: **Invalidate** on the board, or
    `targets::tar_invalidate(process_list)`.
4.  Run again. Every download reruns (each reads the list of processes),
    but only the new PDF is read, chunked and embedded again, and what
    follows rebuilds.

Or change `chunk_size` in `_targets.R`: only the chunks and what follows
rerun.

## Run one from the package

To look without copying, give targets and the board the example’s
`script` in the package, and a `store`:

``` r

script <- system.file("examples", "pipelines", "targets_judicial.R", package = "targetsboard")
targetsboard::tar_board(script = script, store = "_targets_judicial")
targets::tar_make(script = script, store = "_targets_judicial")
```

Or open the board first and press **Run all**. The store goes where
`store` says, relative to the working folder, and so do the files an
example writes beside it (a database, copies of its models): nothing is
written into the package.
`targets::tar_destroy(store = "_targets_judicial")` removes the store;
the files beside it stay until you delete them.

Each example needs the packages its script loads, listed at its top.
Open it with `file.edit(script)`.

## The showcases

| Name | What it is | Needs |
|----|----|----|
| `airquality` | A small study of ozone in New York, the pipeline the [Get started](https://athospd.github.io/targetsboard/articles/get-started.md) article uses: a pattern over months, a `tar_map()` over the weather variables, a slow model, plots and descriptions. | tarchetypes, ggplot2, broom |
| `judicial` | Court decisions into a searchable database: search, download one PDF per process (a branch each, named by its case number), read, chunk and embed the text, load it into a database, search it by meaning and by words, and a short Quarto report. Offline and free: eight fictitious decisions, local embeddings, a duckdb file. One download times out and one PDF is a scan, on purpose. | pdftools, DBI, duckdb, dplyr, dbplyr, glue; the report: tarchetypes, quarto and Quarto |
| `stan_demo` | The eight schools, centred and non-centred, fitted with stantargets, and a plot comparing them. Break a line of a model and only its targets rerun. | cmdstanr, stantargets (not on CRAN), posterior, ggplot2, CmdStan |
| `database` | Every case the board meets with databases: collected queries, dbplyr lazy tables, SQL files, a duckdb file, arrow, a stored connection, a global one. See [Pipelines that use a database](https://athospd.github.io/targetsboard/articles/databases.md). | DBI, duckdb, dplyr, dbplyr, arrow |
| `preview_gallery` | One target per kind of preview the Value pane has: tables, plots, widgets, files, reports, lists. | the packages in Suggests |
| `and_tidymodels` | A tidymodels workflow on iris, a target per step: split, recipe, model, workflow, fit, predictions, evaluation. | tidymodels, tarchetypes |

When the judicial example finds `PGHOST` set, it uses PostgreSQL with
pgvector in place of duckdb; its script explains how to start one in a
container. To glimpse its database from the board, copy
`judicial/_targetsboard.R`, next to its script, into the folder the
board runs in.

![The stan_demo example: a line of the non-centred model broken, only
its targets going outdated, its fit failing with Stan's error while the
centred fit stays up to date, then the line fixed and only those targets
rebuilt](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/stan-demo.gif)

## More examples

These are smaller, or exercise one part of the board:

- `bootstrap`: every kind of target the board shows, in one pipeline:
  dynamic branching (map, cross, a pattern over a pattern), row groups,
  batched reps, static branching, a file target, values of unusual
  types, and branches that warn or error.
- `stan`: every pattern of stantargets, a broken fit and a model that
  doesn’t compile included. Needs the same as `stan_demo`.
- `torch`: torch tensors and models stored with
  [`tarchetypes::tar_torch()`](https://docs.ropensci.org/tarchetypes/reference/tar_formats.html).
  Needs torch with its libraries
  ([`torch::install_torch()`](https://torch.mlverse.org/docs/reference/install_torch.html)).
- `quarto_outputs`: a revealjs deck and a Quarto blog rendered by
  `tar_quarto()`, shown in the Value pane.
- `randomly_breaking`: targets that fail now and then, on crew workers,
  for the Problems pane and reruns.
- `long_run`: the tidymodels example with pauses, to watch a run.
- `massive_pipeline`: about 50 targets in fully connected layers, a
  dense web of edges, on crew workers.
- `test_scale_static` and `test_scale_dynamic`: a bootstrap with 1,000
  reps, statically or dynamically branched, for [large
  graphs](https://athospd.github.io/targetsboard/articles/large-graph.md)
  (change `n_reps` for more).
- the other `test_*`: small pipelines for the package’s own tests: a
  chain, islands, warnings, a failing run, problems, run modes.

## From a clone

In a clone of the repository, `inst/examples/pipelines/_targets.yaml`
has them all as targets projects, each with its own store:

``` r

Sys.setenv(TAR_CONFIG = "inst/examples/pipelines/_targets.yaml", TAR_PROJECT = "bootstrap")
targetsboard::tar_board()
targets::tar_make()
```

See [Scripts and
projects](https://athospd.github.io/targetsboard/articles/scripts-and-projects.md)
for how the board follows `TAR_CONFIG` and `TAR_PROJECT`.
