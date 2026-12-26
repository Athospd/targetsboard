# Display options of the DAG widget

Display options of the DAG widget

## Usage

``` r
targetsboard_options(
  color_mode = c("light", "dark", "system"),
  minimap = TRUE,
  controls = TRUE,
  legend = TRUE,
  background = c("dots", "lines", "cross", "none"),
  edge_type = c("default", "smoothstep", "step", "straight", "simplebezier"),
  only_render_visible = FALSE,
  node_actions = character(),
  toolbar_actions = character(),
  node_group_actions = character(),
  toolbar_group_actions = character(),
  download_image = FALSE
)
```

## Arguments

- color_mode:

  `"light"`, `"dark"`, or `"system"` to follow the browser's preference.
  The board's own beige background is for light mode.

- minimap:

  Show the minimap, with targets coloured by status.

- controls:

  Show the zoom controls.

- legend:

  Show the status legend under the Tidy buttons: each status's colour,
  with how many targets have it; a click selects them.

- background:

  The background pattern: `"dots"`, `"lines"`, `"cross"` or `"none"`.

- edge_type:

  How edges are drawn: `"default"` (curves), `"smoothstep"`, `"step"`,
  `"straight"` or `"simplebezier"`.

- only_render_visible:

  Render only the targets in view, which keeps big pipelines responsive.

- node_actions:

  The right-click menu of a target: a named character vector of labels,
  named by action. Choosing one sets `input$<inputId>_node_action` to
  `list(action = , node = , nodes = )`. The widget does some actions
  itself, without telling the server: `copy_name` copies the target's
  name to the clipboard, quoted as an R string (`"model"`), and
  `select_upstream`, `select_downstream` and `select_lineage` select it
  with all it depends on, all that depends on it, or both. Empty, the
  default: no menu.

- toolbar_actions:

  Buttons over the focused target, as `node_actions`: a named character
  vector of labels, named by action, reported the same way. Empty, the
  default: no toolbar.

- node_group_actions, toolbar_group_actions:

  The menu and the toolbar of a selected group of two or more targets,
  as `node_actions` and `toolbar_actions`; `{n}` in a label is the
  number of targets. `copy_name` copies their names as an R vector,
  `c("a", "b")`, and the selection actions start from all of them.
  `fold_families` and `unfold_families`, also the widget's own, fold or
  unfold the `tar_map()` families of the selected targets at once; each
  shows only when it would change one. Empty, the default: no menu or
  toolbar for a group.

- download_image:

  Add a button to the zoom controls (shown with `controls`) that
  downloads an image of the whole graph, as PNG.

## Value

A list of options for
[`targetsboard()`](https://athospd.github.io/targetsboard/reference/targetsboard.md).

## Examples

``` r
# Dark, with straight edges and no minimap:
targetsboard_options(color_mode = "dark", edge_type = "straight", minimap = FALSE)
#> $color_mode
#> [1] "dark"
#> 
#> $minimap
#> [1] FALSE
#> 
#> $controls
#> [1] TRUE
#> 
#> $legend
#> [1] TRUE
#> 
#> $background
#> [1] "dots"
#> 
#> $edge_type
#> [1] "straight"
#> 
#> $only_render_visible
#> [1] FALSE
#> 
#> $node_actions
#> list()
#> 
#> $toolbar_actions
#> list()
#> 
#> $node_group_actions
#> list()
#> 
#> $toolbar_group_actions
#> list()
#> 
#> $download_image
#> [1] FALSE
#> 
#> attr(,"class")
#> [1] "targetsboard_options"

# A right-click menu on each target, and a toolbar over the focused one:
targetsboard_options(
  node_actions = c(copy_name = "Copy its name", select_upstream = "Select upstream"),
  toolbar_actions = c(run = "Run")
)
#> $color_mode
#> [1] "light"
#> 
#> $minimap
#> [1] TRUE
#> 
#> $controls
#> [1] TRUE
#> 
#> $legend
#> [1] TRUE
#> 
#> $background
#> [1] "dots"
#> 
#> $edge_type
#> [1] "default"
#> 
#> $only_render_visible
#> [1] FALSE
#> 
#> $node_actions
#> $node_actions[[1]]
#> $node_actions[[1]]$id
#> [1] "copy_name"
#> 
#> $node_actions[[1]]$label
#> [1] "Copy its name"
#> 
#> 
#> $node_actions[[2]]
#> $node_actions[[2]]$id
#> [1] "select_upstream"
#> 
#> $node_actions[[2]]$label
#> [1] "Select upstream"
#> 
#> 
#> 
#> $toolbar_actions
#> $toolbar_actions[[1]]
#> $toolbar_actions[[1]]$id
#> [1] "run"
#> 
#> $toolbar_actions[[1]]$label
#> [1] "Run"
#> 
#> 
#> 
#> $node_group_actions
#> list()
#> 
#> $toolbar_group_actions
#> list()
#> 
#> $download_image
#> [1] FALSE
#> 
#> attr(,"class")
#> [1] "targetsboard_options"
```
