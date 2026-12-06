# Functions and globals

targets tracks more than targets: the functions your targets call and
the global objects they use are part of the pipeline too. Change one,
and every target that uses it is outdated. The board can draw them, show
their code and their values, and open them in your editor.

## Draw them on the graph

By default the board draws targets only, as
`tar_visnetwork(targets_only = TRUE)` does. The **Functions and
globals** switch, in the Control Panel under the run controls, adds the
functions and global objects the targets use, or takes them away. The
graph loads again, as **Load** loads a script; on a large pipeline, the
board asks first.

- The switch is remembered per script, in the store’s `user/` folder:
  the board starts, and a script loads, as you left it.
- `tar_board(targets_only = TRUE)` or `FALSE` sets it at the start
  instead.

They read as not targets: a dashed outline in their status’s colour,
thicker when a change made them outdated, and no fill. They can’t be run
or invalidated, so their menus and toolbars have no **Run** or
**Invalidate**, and **Run** on a selection that holds some leaves them
out.

With the switch on, the Metadata tab lists their records too
(`tar_meta(targets_only = FALSE)`), and its `type` column tells them
apart: type `function` or `object` in its filter. Problems, the run
summary and the leftovers notice stay targets only.

## A function’s code

Click a function, then **Value**, or double-click it: its pane shows its
code as written, with the file and line it’s defined in. The board reads
functions from the script and the files it sources, without running
them.

- It follows `tar_source()` and
  [`source()`](https://rdrr.io/r/base/source.html) calls, with a folder
  or a file, and paths built from literals:
  [`file.path()`](https://rdrr.io/r/base/file.path.html),
  [`paste0()`](https://rdrr.io/r/base/paste.html),
  [`here::here()`](https://here.r-lib.org/reference/here.html), a
  variable set to one, or `dirname(tar_path_script())`.
- A function made another way, in `local({})` or by a call such as
  [`purrr::partial()`](https://purrr.tidyverse.org/reference/partial.html),
  shows its code as R kept it, or as R prints it, labelled so.
- When the code still isn’t found, the pane says why: a file that
  doesn’t parse, or a path the board can’t follow.

You don’t need the switch for this part: when a changed function makes a
target outdated, the target’s pane names it under **Why it is
outdated**, with the same code and place ([Why a target reruns, or
doesn’t](https://athospd.github.io/targetsboard/articles/why-it-reruns.md)).

## A global’s value

A global object, `threshold <- 0.5` at the top of the script, has a pane
of its own:

- its definition as the script writes it, and where it is;
- the targets that use it;
- its hash, as targets recorded it;
- the code that loads the pipeline’s globals in your session, to copy;
- its value, as the script makes it.

The value comes from the background process that reads the script for
the graph. The board never runs your script in its own process.

A global is any top-level assignment: `x <- 5`, `x = list()`, `5 -> x`,
`assign("x", 5)`. An assignment inside a function or a command isn’t
one.

## Open it in your editor

With RStudio, Positron or VS Code, a function’s or a global’s
right-click menu has **Open in editor**, and its pane has an icon beside
its code’s copy icon. Both open the definition at its line. When a name
can’t be found, as for a function from a package, the board says where
it looked. In a plain browser and terminal, they aren’t there.
