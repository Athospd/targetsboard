# DAG widget for Shiny

The interactive targets DAG used by the board, as a Shiny input you can
place in your own app. Targets are coloured by status, running targets
show a spinner and their incoming edges are animated, and targets whose
last build raised warnings carry a warning mark.

## Usage

``` r
targetsboard(
  inputId,
  nodes,
  edges,
  height = "100%",
  width = "100%",
  warnings = character(),
  options = targetsboard_options(),
  layout = NULL
)

update_targetsboard(
  session,
  inputId,
  nodes,
  edges,
  height = "100%",
  width = "100%",
  warnings = character(),
  options = NULL
)

update_targetsboard_status(
  session,
  inputId,
  statuses = character(),
  warnings = NULL,
  branches = NULL,
  reasons = NULL,
  kinds = NULL,
  costs = NULL,
  queued = NULL,
  writes = NULL,
  calls = NULL
)

update_targetsboard_focus(session, inputId, node = NULL)

targetsboard_fit_view(
  session,
  inputId,
  nodes = NULL,
  padding = 0.2,
  duration = 400,
  max_zoom = 1.5
)

targetsboard_nudge(session, inputId, axis = c("both", "x", "y"))

update_targetsboard_selection(session, inputId, nodes = NULL)

update_targetsboard_options(session, inputId, ...)
```

## Arguments

- inputId:

  The input slot of the widget.

- nodes:

  For `targetsboard()` and `update_targetsboard()`: the `nodes` data
  frame of `targets::tar_visnetwork()$x`. For `targetsboard_fit_view()`:
  ids of the targets to fit in view; `NULL`, all of them. For
  `update_targetsboard_selection()`: ids of the targets to select,
  instead of those selected; `NULL` clears the selection. Ids not in the
  widget are ignored.

- edges:

  The `edges` data frame of `targets::tar_visnetwork()$x`.

- height, width:

  CSS size of the widget.

- warnings:

  For `update_targetsboard_status()`: `NULL` leaves the warning marks as
  they are; otherwise the ids of all the targets that carry one.

- options:

  Display options, from
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md).
  For `update_targetsboard()`, `NULL` keeps the current ones.

  `update_targetsboard()` replaces the whole graph. Targets already
  drawn keep their place; new ones are placed next to their neighbours,
  and the "Tidy" buttons lay the whole graph out again.
  `update_targetsboard_status()` only changes the status of some
  targets, which is much lighter: use it to follow a running pipeline.
  `update_targetsboard_options()` changes only the display options it
  names, e.g. `color_mode` to follow
  [`bslib::input_dark_mode()`](https://rstudio.github.io/bslib/reference/input_dark_mode.html).
  `update_targetsboard_focus()` focuses a target from the server, and
  `targetsboard_fit_view()` brings targets into view: together, they can
  show a target picked elsewhere in the app.
  `update_targetsboard_selection()` selects targets from the server.
  `targetsboard_nudge()` moves the selected targets, or every target
  when none is selected, a little at random on x, y or both, as the
  Nudge buttons do: at most 15% of a target's spacing, never onto
  another target. The new positions come back in
  `input$<inputId>_layout`.

- layout:

  Optional: a layout the widget reported as `input$<inputId>_layout`.
  The targets in it are drawn where they were, in its direction, and the
  others next to their neighbours; when it has them all, its view is
  restored too, else the graph is fitted into view. The "Tidy" buttons
  lay the graph out afresh.

- session:

  The Shiny session.

- statuses:

  A named character vector: target statuses, as in
  [`targets::tar_progress()`](https://docs.ropensci.org/targets/reference/tar_progress.html),
  named by target. Targets not in the widget are ignored.

- branches:

  For `update_targetsboard_status()`: `NULL` leaves the branch counts on
  patterns as they are; otherwise a data frame as
  [`targets::tar_progress_branches()`](https://docs.ropensci.org/targets/reference/tar_progress_branches.html)
  returns, and the patterns it lists show how many of their branches are
  done (e.g. "3/6"). The others show none, so a data frame without rows
  clears them all.

- reasons:

  For `update_targetsboard_status()`: `NULL` leaves the targets'
  tooltips as they are; else a named character vector, every target's
  text shown on hovering it (why it is outdated), the others showing
  none.

- kinds:

  For `update_targetsboard_status()`: `NULL` leaves the targets' kinds
  as they are; else a named character vector, by target, of the targets
  that are a `"file"`, a `"quarto"` report or an `"rmarkdown"` report,
  for their icons. The others are none of these.

- costs:

  For `update_targetsboard_status()`: `NULL` leaves the targets' time
  and size badges as they are; else a named list, by target, of
  `list(time, size, title, slow, large)`: the badge's text ("42 s", "1.2
  MB"), its hover text, and whether to accent each part. The targets it
  doesn't list show no badge.

- queued:

  For `update_targetsboard_status()`: `NULL` leaves the targets'
  run-queue marks as they are; else the ids of every target in the run
  queue, which shows a clock in place of its warning mark.

- writes:

  For `update_targetsboard_status()`: `NULL` leaves the targets'
  database marks as they are; else the ids of every target that writes
  to a database, which shows a database mark at its bottom left.

- calls:

  For `update_targetsboard_status()`: `NULL` leaves the targets' call
  families as they are; else a data frame with a row per target in a
  stantargets call: `name`, `call` (`"tar_stan_mcmc(fit)"`), drawn as a
  family box like a `tar_map()` family, and `model`, the Stan model it
  belongs to (NA for what the call's models share), which folds into one
  node per model. The others belong to none.

- node:

  For `update_targetsboard_focus()`: the id of the target to focus and
  select alone, as a click does, or `NULL` to clear the focus and the
  selection.

- padding:

  For `targetsboard_fit_view()`: room around them, as a fraction of the
  view.

- duration:

  For `targetsboard_fit_view()`: length of the animation, in
  milliseconds.

- max_zoom:

  For `targetsboard_fit_view()`: the most it zooms in, so a single
  target doesn't fill the view.

- axis:

  For `targetsboard_nudge()`: `"both"`, `"x"` or `"y"`.

- ...:

  For `update_targetsboard_options()`: the options to change, as
  arguments of
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md).

## Value

`targetsboard()` returns a Shiny UI element. The update functions and
`targetsboard_fit_view()` are called for their side effect.

## Details

Clicking a target focuses it: what it depends on and what depends on it
directly are highlighted, as `tar_visnetwork()` does, and the rest of
the graph dims. The menu selects the whole lineage. Clicking the
background, or Escape, clears the focus and the selection.

Several targets can be selected: Ctrl-click (Cmd-click on a Mac) adds
one, and Shift-drag selects those in a box. A group of two or more stays
highlighted with what its targets depend on and what depends on them
directly. A right-click on one of the group opens the group's menu
(`node_group_actions`), and a toolbar over the group holds
`toolbar_group_actions`; a right-click on any other target selects that
one alone.

The widget reports to the server, as Shiny inputs:

- `input$<inputId>_focused_node`: the id of the focused target, or
  `NULL`;

- `input$<inputId>_selected_nodes`: the ids of the selected targets;

- `input$<inputId>_running_nodes`: the ids of the running targets;

- `input$<inputId>_double_clicked_node`: the id of a target
  double-clicked;

- `input$<inputId>_context_node`: the id of a target right-clicked,
  which also focuses it;

- `input$<inputId>_node_action`: `list(action, node, nodes)`, when an
  action of a right-click menu or of a toolbar is chosen (see
  `node_actions`, `toolbar_actions` and their group versions in
  [`targetsboard_options()`](https://athospd.github.io/targetsboard/reference/targetsboard_options.md)):
  `node` is the target it was chosen on, `nodes` every target it covers,
  `node` alone or the selected group, a folded family's node counting as
  all its targets;

- `input$<inputId>_folded_nodes`: what each folded family's node stands
  for, by its id (its first target's): `list(name, members)`, or `NULL`;

- `input$<inputId>_viewport`: `list(x, y, zoom)`, after each pan or
  zoom;

- `input$<inputId>_image`: `list(format, data_url)`, the image asked for
  by
  [`targetsboard_export_image()`](https://athospd.github.io/targetsboard/reference/targetsboard_export_image.md),
  or `list(format, error)`;

- `input$<inputId>_layout`: `list(direction, viewport, positions)`,
  where the targets are (`positions`, named by target, each
  `list(x, y)`), the view (`list(x, y, zoom)`) and the direction of the
  last layout (`"LR"` or `"TB"`): once the targets are laid out, and
  after each drag, pan or zoom. Give it back as `layout` to draw the
  graph as it was.

The event inputs (double-click, right-click, action) fire again for the
same target, so
[`observeEvent()`](https://rdrr.io/pkg/shiny/man/observeEvent.html) sees
every one.

## Examples

``` r
if (interactive()) {
library(shiny)
net <- targets::tar_visnetwork(targets_only = TRUE)$x

ui <- fluidPage(targetsboard("dag", net$nodes, net$edges, height = "600px"))

server <- function(input, output, session) {
  observe({
    invalidateLater(2000)
    net <- targets::tar_visnetwork(targets_only = TRUE)$x
    update_targetsboard(session, "dag", net$nodes, net$edges, height = "600px")
  })
  observe(print(input$dag_focused_node))
}

shinyApp(ui, server)
}
```
