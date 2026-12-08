## Submission

This is a new submission. It replaces targetsboard 0.4.0, submitted on
2026-11-30 and still waiting in the newbies queue: please review this
version instead. Its news are in NEWS.md.

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.

## Test environments

* local: Windows 11, R 4.5.3
* GitHub Actions (R CMD check --as-cran): ubuntu-latest (R-devel, R-release,
  R-oldrel-1), windows-latest (R-release), macos-latest (R-release), and
  ubuntu-latest (R-release) with the lowest versions DESCRIPTION allows
  (bslib 0.7.0, targets 1.11.1)
* win-builder: R-release, R-devel
* R-hub (GitHub Actions): linux, windows, macos and macos-arm64, all R-devel

## Notes for the reviewer

* The package bundles JavaScript libraries (React, React Flow and others) in
  inst/htmlwidgets/targetsboard.js, and highlight.js in inst/app/www. Their
  copyright holders are in Authors@R as 'cph', and inst/COPYRIGHTS lists
  each with its version and licence. The JavaScript sources and the files
  that build the bundles are in the package's repository (URL), folder srcjs/.
* Files written: only by the user's own calls. tar_board() writes three
  small JSON files in the targets store's user/ folder (_targets/user/,
  which targets leaves to its users), and only once that store exists:
  its documentation's "Files it writes" section lists them.
  tar_board_export() writes the file it is given; tar_board_summary() prints,
  or writes to the file it is given. mark_run_ended() removes
  the store's lock file, meta/process, when the user's own session holds it.
  The examples and tests write only in tempdir().
* The examples that start Shiny apps run only in interactive sessions
  (`if (interactive())`). tar_board_export()'s example builds a small
  pipeline in a temporary folder, which takes over 5 seconds, so it is in
  \donttest{}, as is tar_board_summary()'s, which does the same.
* Tests that start a Shiny app in a browser are skipped on CRAN. Others run
  small pipelines, in tempdir().
* inst/skills/ holds a plain-text guide for AI coding assistants (a
  Claude Code skill) on using the package's functions: documentation only,
  never run by the package.
* There are no references describing the methods in the package: it is an
  interactive tool for 'targets' pipelines, not an implementation of a
  published method.

## Downstream dependencies

There are currently no downstream dependencies for this package.
