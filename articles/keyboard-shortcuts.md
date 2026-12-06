# Keyboard and mouse shortcuts

Every key and gesture the board answers to, in one table each. On a Mac,
Cmd stands for Ctrl.

## Keys

| Key | Where | What it does |
|----|----|----|
| `/` | anywhere but a text field | Jumps to the search box. |
| Ctrl+F | anywhere | Jumps to the search box, in place of the browser’s own find. |
| Enter | the search box | Shows the highlighted hit’s target on the board, and keeps the query: Enter again steps to the next target ([Finding your way in a large graph](https://athospd.github.io/targetsboard/articles/large-graph.md)). |
| Up, Down | the search box, the script field | Moves through the hits, or the script and project suggestions. |
| Enter | the script field | Picks the highlighted suggestion, then **Load**s the script. |
| Escape | the script field | Closes its suggestions. |
| Escape | the graph | Closes the right-click menu if one is open; otherwise clears the focus and the selection, and folds unfolded branches. |
| Escape | a full-screen card | Leaves full screen: only the innermost, when the value pane is full screen inside the full-screen board. |

Backspace and Delete do nothing on the graph: the board never removes a
target.

## Mouse

| Gesture | On | What it does |
|----|----|----|
| Click | a target | Focuses it: what it depends on and what depends on it stay lit, the rest dims. Its toolbar appears above it. |
| Double-click | a target | Opens its value in the pane on the right ([Looking at values](https://athospd.github.io/targetsboard/articles/looking-at-values.md)). |
| Ctrl+click | a target | Adds it to the selection, or takes it out. |
| Shift+drag | the canvas | Selects the targets in a box; their toolbar acts on them all, as one run. |
| Right-click | a target, or a selection’s box | The menu: run, invalidate, show its value, open it in your editor (when the board finds one), copy its name, and select what it depends on, what depends on it, or its whole lineage ([Running your pipeline](https://athospd.github.io/targetsboard/articles/running.md)). |
| Click | a status in the legend | Selects every target with that status. |
| Click | a bar in the Log tab’s timeline | Shows its target on the board ([Watching a run](https://athospd.github.io/targetsboard/articles/watching-a-run.md)). |
| Drag | the canvas | Moves the view; the scroll wheel zooms. A double-click on the canvas doesn’t zoom: double-clicks are for targets. |
