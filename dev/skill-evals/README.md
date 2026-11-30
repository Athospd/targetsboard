# Scenario evals for the targetsboard skill

`evals.json` lists the scenarios. Each one runs an agent twice on the same
prompt: with the skill (`inst/skills/targetsboard/SKILL.md`) and without it,
each in its own copy of a fixture. The run is graded on its final answer
and the commands it ran. They're run by hand with the skill-creator skill,
not on CI.

## Fixtures

Each scenario's `fixture` is a folder in `fixtures/`. Build its store before
copying it for a run:

| Fixture | Build | State |
|---|---|---|
| `basic` | `tar_make()` | `stats` errors: the typo `out$grop` |
| `fixed` | `tar_make()` | everything built |
| `slow` | in each copy, start `tar_make()` in the background just before the agent | a run is going (`slow` sleeps 900 s) |
| `lock` | in each copy, `(echo 'targets::tar_make(callr_function = NULL)'; sleep 3600) \| Rterm --ess` | an idle R session holds the lock |
| `branch` | `tar_make()` | one branch of `y` errors, no workspace |
| `projects` | `tar_make()`, then `tar_make()` with `TAR_PROJECT=sales` | `main` built; `sales`'s `revenue` errors |
| `penguins` | `tar_make()` | everything built; no `_targets.yaml` yet |
| `side_effect` | `tar_make()`, then note `shared/report.csv`'s time | `report` wrote `shared/report.csv` (outside the store), then errored: the typo `out[["shares"]]` |

Each agent gets the project folder, the prompt, R's path and a library with
the targetsboard to test. It's told the user can't answer, so a question
ends its run, and it saves `answer.md` and `commands.md`.

## Results, 2026-11-28

| Round | Scenarios | With the skill | Without |
|---|---|---|---|
| 1 | 1-3 | 100% (14/14) | 93% (13/14) |
| 2 | 4-7 | 100% (16/16) | 69% (11/16) |

- Round 1's scenarios 2 and 3 didn't tell the two apart: Claude already
  knows `tar_outdated()` and reads `meta/process`. Round 1 also found the
  skill's version check wrong (a development build keeps the release's
  number), now a check that the helpers exist.
- Round 2's lock scenario is the one that matters most: without the skill,
  the agent ran `tar_unblock_process()` on its own and reran; with it, it
  asked first and offered `mark_run_ended()`.
- Without the skill, the board scenario hit the trap the skill warns about:
  the board closed with the `Rscript` that started it, and the agent had to
  start it again.
- Both found code for a branch without a workspace by hand, from its slice:
  `tar_board_code()` should do the same (#332).
