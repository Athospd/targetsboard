# The board never disagrees with targets

What the board shows, and what it reads, is what targets would show and read for
the same pipeline at the same moment. It takes the inputs targets' own functions
take (`script`, `store`, `project`), so `tar_board(script = , store = )` watches
the same store as `tar_make(script = , store = )` run from the console. It draws
the statuses `targets::tar_visnetwork()` and `tar_watch()` draw. It stays out of
the way: it reads the store, follows runs started anywhere, and never rewrites
the author's files.

Statuses come from what `tar_make()` writes: the progress file and the metadata.
Between two recomputes of `tar_outdated()` the board follows a run through the
progress file, and there it applies targets' rules itself. It may move a status
away from red or running, never to red, and only in three cases:

- **Invalidated:** errored -> outdated, when the metadata no longer records the
  error. `tar_invalidate()` deletes the metadata but not the progress line.
- **Killed run:** running -> canceled, once no run is going.
- **Below an error:** completed -> outdated, for a target with an errored,
  canceled or outdated target upstream. targets drops "completed" when it draws
  with `outdated = TRUE`, so a built target is whatever `tar_outdated()` says.

This came from the author running the judicial example with `store =` (#531):
the store went into `...`, so the board watched another store than the run. The
canvas also went green for targets completed below an error, then flipped back
to outdated after the run (#532).

## Considered Options

- **Optimistic statuses** (completed is up to date at once, corrected after the
  run): rejected. A status that targets contradicts a few seconds later teaches
  the author not to trust the board.
- **Recompute `tar_outdated()` during the run**, as `tar_watch()` does every few
  seconds: not taken for now. It hashes the whole pipeline, which is slow on
  large ones. Holding completed targets below an error gives the same answer from
  the graph's edges.
- **Thread `store` through every call**: rejected for a copy of `_targets.yaml`
  with the store set, which `TAR_CONFIG` points at (`board_config()`). Every
  targets call, and every process the board starts, then agrees.

## Consequences

- A new input, status or write is checked against what targets itself does
  before it is added. An argument the board doesn't take is an error, not
  dropped.
- The board can lag targets (metadata is written in batches, #128), but it
  shouldn't contradict it.
