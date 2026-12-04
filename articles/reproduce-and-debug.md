# Reproduce and debug a target

[When a target
fails](https://athospd.github.io/targetsboard/articles/when-a-target-fails.md)
shows a failed target and the code that brings its error back. This
article goes further: the Debug section of any target, not only a failed
one; a target that only warned; and the workspaces that Reproduce loads.

![clean warned, and its pane shows the warning with no traceback; Stop
at warnings is turned on, clean is invalidated and run again; it turns
red, stopped at its warning, with a traceback through clean_air(); then
its Debug section's Debug run
code](https://raw.githubusercontent.com/Athospd/targetsboard/media/demo/articles/reproduce-and-debug.gif)

## Try it

The GIF uses the airquality example of [Get
started](https://athospd.github.io/targetsboard/articles/get-started.md),
as it is. Its `clean` target warns: “37 days with no ozone reading
dropped”.

``` r

file.copy(
  system.file("examples", "pipelines", "targets_airquality.R", package = "targetsboard"),
  "_targets.R"
)
targetsboard::tar_board()
```

## The Debug section

Every target’s pane has a **Debug** section. It is open for a target
that errored or warned, under its problem, and closed for the others: a
target can run without a problem and still give a wrong value. Functions
and global objects on the graph have none.

It holds code to copy into your console, each part starting with the
folder to run it from:

- **Reproduce** brings the target’s inputs, the globals and its seed
  into your session, then runs its command. It is the fastest way to
  look at what the target saw.
- **Debug run** runs the pipeline in your session and stops inside the
  target, in R’s debugger.
- **Profile**, when turned on, times the target’s command: see [Profile
  a slow
  target](https://athospd.github.io/targetsboard/articles/profile-a-slow-target.md).

A target never built has no inputs to load yet: the section says which
inputs must be built first, and its Debug run builds them.

## Reproduce

When the target has a **workspace**, Reproduce loads it and runs the
command:

``` r

targets::tar_workspace(clean) # its inputs, the globals and its seed
clean_air(raw)
```

Without one, it loads the same things from the store:

``` r

targets::tar_load_globals()
targets::tar_load(c(raw)) # its inputs
set.seed(-82818548) # its seed
clean_air(raw)
```

Either way, nothing in the store changes: you are in your own session,
with the target’s objects, and can run its command a line at a time,
look at its inputs or try a fix. A branch of a pattern reproduces from
its workspace, or from its slices of what it maps: see [Patterns and
branches](https://athospd.github.io/targetsboard/articles/patterns-and-branches.md).

## Debug run

Reproduce runs the command at the top level. To step through the code
inside it, as it ran in the pipeline, use **Debug run**:

``` r

# Restart R first: a debug run uses this session, and objects left in it
# can change what the pipeline builds.
local({
  on.exit(targetsboard::mark_run_ended())
  targets::tar_make(
    names = "clean",
    script = targetsboard::debug_run_script("clean"),
    callr_function = NULL, use_crew = FALSE, as_job = FALSE
  )
})
```

It is targets’ own debug mode (`tar_option_set(debug = )`, see the
manual’s [debugging
chapter](https://books.ropensci.org/targets/debugging.html)), without
editing your script:
[`debug_run_script()`](https://athospd.github.io/targetsboard/reference/debug_run_script.md)
writes a copy of the run that stops in the debugger when `clean` starts,
and skips every other target unless it was never built. Your
`_targets.R` is not changed.

Restart R before it: the run happens in your session, so objects left in
it can change what the pipeline builds. Leave the debugger with `Q`: the
[`on.exit()`](https://rdrr.io/r/base/on.exit.html) tells the board the
run ended and releases the store’s lock, so the board’s next Run isn’t
blocked.

## The same code from R

The Debug section’s code also comes from R, for a script or a coding
assistant next to the board:

``` r

cat(targetsboard::tar_board_code("clean"))               # Reproduce
cat(targetsboard::tar_board_code("clean", "debug_run"))  # Debug run
cat(targetsboard::tar_board_code("clean", "read"))       # tar_read()
```

## A target that only warned

A target that warned built its value, so targets saved no workspace and
recorded no traceback: its pane has the warning, and nothing on where it
came from.

**Stop at warnings**, in the Control Panel, turns a target’s first
warning into an error, “Stopped at its warning (Stop at warnings): …”.
The target then fails where it warned, with a workspace and a traceback.
The switch applies to every run the board starts, and is off again in a
new session. It doesn’t change your script or what is outdated, so a
target that is up to date is skipped: **invalidate** it first, from the
toolbar over it, then run it. That’s what the GIF does with `clean`.

Turn the switch off and run `clean` once more to get its value back.

## Workspaces

A workspace is a file targets saves for a target, in the store’s
`workspaces/` folder, with what it needs to run the target again: the
target’s inputs, the globals and its seed. targets saves one:

- when a target errors (`tar_option_set(workspace_on_error = TRUE)`, the
  default);
- every time a target named in `tar_option_set(workspaces = )` builds,
  even when it doesn’t fail.

The **Script** tab shows where the store’s workspaces are.

**A workspace outlives the error.** targets keeps it after you fix the
target and it builds again: it holds the failed build’s inputs and seed,
not today’s. The board spots it, a workspace older than the target’s
last good build, and Reproduce skips it: it loads today’s inputs and
says so (#512). The old files stay in the store until you clear them:

``` r

targets::tar_destroy(destroy = "workspaces") # every workspace in the store
```

It deletes nothing else, and targets asks first. To clear one target’s
workspace only, delete its file, `_targets/workspaces/<name>`.
