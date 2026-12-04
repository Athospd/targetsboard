# Working with Claude Code

A Claude Code plugin teaches Claude to work next to the board: read what
it shows
([`tar_board_state()`](https://athospd.github.io/targetsboard/reference/tar_board_state.md)),
explain and reproduce a failed target
([`tar_board_code()`](https://athospd.github.io/targetsboard/reference/tar_board_code.md)),
run safely around the store’s lock, and open or share the board. Install
it from this repository:

    /plugin install targetsboard --marketplace Athospd/targetsboard

Or from a shell:

    claude plugin install targetsboard --marketplace Athospd/targetsboard

Or, on Claude Code before 2.1.275:

    /plugin marketplace add Athospd/targetsboard
    /plugin install targetsboard@targetsboard

## What it does, and what it doesn’t

- **It’s instructions only.** The plugin is two Markdown files Claude
  reads:
  [`SKILL.md`](https://github.com/Athospd/targetsboard/blob/main/inst/skills/targetsboard/SKILL.md)
  and
  [`targets-gotchas.md`](https://github.com/Athospd/targetsboard/blob/main/inst/skills/targetsboard/references/targets-gotchas.md),
  a few minutes’ reading. No hooks, servers or scripts, and no
  `allowed-tools`: it grants no permissions, so Claude Code still asks
  before each command, as your permission settings say.
- **Why the install warns you.** Claude Code shows the same warning for
  every plugin from a marketplace other than Anthropic’s: a plugin
  *could* run code. This one has none to run.
- **What Claude reads, and runs.** It reads the board’s state, the
  errors and your code. It runs your pipeline (`tar_make()`, or the code
  that reproduces a target) only when you ask it to run or to fix and
  run, after saying what will rerun and which targets write outside the
  store (files, reports, databases): your pipeline’s code runs with its
  side effects.
- **What it never does without asking:** delete or invalidate the store,
  unlock a store another R session holds, read values from the cloud,
  start a long run, or share an export (which holds your targets’
  values). It never installs packages, writes outside the project’s
  folder, or changes Claude Code’s settings.
- **Before letting Claude edit**, commit your work, so every change is a
  diff you can review or undo.
- **Updates are yours to take.** Claude Code doesn’t update plugins from
  marketplaces other than Anthropic’s unless you turn auto-update on
  (the Marketplaces tab of `/plugin`). To stay on a version you’ve read,
  add the marketplace at its tag,
  e.g. `/plugin marketplace add Athospd/targetsboard#v0.4.0`.
- **To remove it:** `/plugin uninstall targetsboard`, or
  `/plugin marketplace remove targetsboard` to remove the marketplace
  with it.
