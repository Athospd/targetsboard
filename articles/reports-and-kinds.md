# Reports and kinds of target

Every target on the board is drawn the same way, but they aren’t all the
same kind: a Quarto report, a file, a batch of replications, a URL. Each
node says its kind, and its Value pane shows what that kind makes: a
report as the page it rendered, a file as what it holds.

## What each node says

A node shows an icon on a tile at its left, its name, and under the name
how its value is stored: RDS, QS, FILE, URL, and so on, or FUNCTION or
GLOBAL for a function or a global object on the graph ([Functions and
globals](https://athospd.github.io/targetsboard/articles/functions-and-globals.md)).
The icon tells the kind; hover it for its name.

The kinds, read from `tar_manifest()`’s `format`, `iteration` and
`command`. The first that applies wins:

| Kind | Made by |
|----|----|
| A report | [`tarchetypes::tar_quarto()`](https://docs.ropensci.org/tarchetypes/reference/tar_quarto.html), [`tarchetypes::tar_render()`](https://docs.ropensci.org/tarchetypes/reference/tar_render.html) |
| Batched replications | `tar_rep()`, `tar_rep2()`, `tar_map_rep()` |
| A file | `format = "file"` |
| A URL | `format = "url"` |
| Grouped data | `iteration = "group"`, as `tar_group_by()` gives |
| A storage format other than rds | `format = "qs"`, `"parquet"`, … |
| A pattern | dynamic branching: `pattern = map(x)` |

For the kinds whose icon doesn’t say enough, the Value pane starts with
a line that does:

- **Batched replications:** each branch is a batch of reps, and its
  value has a row per rep.
- **A URL:** targets reruns it when the URL’s ETag or last-modified time
  changes.
- **Grouped data:** a pattern that maps over it gets one branch per
  group.
- **Another storage format:** reading it needs that format’s package. A
  custom format (`tar_format()`) runs the pipeline’s own code to read
  it.

Stan targets, from stantargets, have kinds of their own: see the Stan
example in [Example
pipelines](https://athospd.github.io/targetsboard/articles/example-pipelines.md).

## A report

A `tar_quarto()` or `tar_render()` target is a file target whose files
are the report and its sources. Double-click it: its Value pane opens on
the rendered report, with its own look, and lists its sources and inputs
below it, in a list closed at first.

- **A website, a book or a slide deck** (a Quarto project) shows its
  front page, served from the site’s root, so its links work. Each
  source shows the page it rendered to, in `_site/` or `_book/`. A
  revealjs deck can go full screen.
- **After it renders again**, the pane loads the new page, not a cached
  copy.
- **Only the report’s own folder** is served to the browser, not the
  project around it.

A report that reads targets with `tar_read()` or `tar_load()` is drawn
downstream of them: change one, and the report is outdated too.

The `quarto_outputs` example has a revealjs deck and a Quarto blog, and
`preview_gallery` a single report ([Example
pipelines](https://athospd.github.io/targetsboard/articles/example-pipelines.md)).

## Other files

Any file target previews its files by type: images, PDF and HTML files
in place; CSV and TSV files as tables, with their rows and columns
counted; Markdown rendered; a Quarto or R Markdown file as the document
it was rendered to, or its source if it wasn’t; and the first 200 lines
of other text. Several files show as sections, 50 at a time, each read
only when opened. [Looking at
values](https://athospd.github.io/targetsboard/articles/looking-at-values.md)
has the rest.
