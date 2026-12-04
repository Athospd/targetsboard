# Contributing to targetsboard

- The React front end lives in `srcjs/`. The built bundle in
  `inst/htmlwidgets/` is committed, so installing needs no Node. After
  changing `srcjs/`, run `npm ci` once, then `npm run build` and commit
  the bundle (CI checks it is up to date). `npm run dev` /
  `npm run watch` make a development build with a source map.
- `dev/` holds scripts for running the board while developing; example
  pipelines are in `inst/examples/`.
- Tests: `devtools::test()`. Test files run in parallel, 2 at a time
  unless `TESTTHAT_CPUS` says more: `Sys.setenv(TESTTHAT_CPUS = 8)` cuts
  a full run to less than half. The browser tests (`test-browser-*.R`)
  need Chrome, use the installed targetsboard, and are skipped on CRAN.

Reviews use the checklist in
[`REVIEW.md`](https://athospd.github.io/targetsboard/REVIEW.md), and PRs
follow the [PR
template](https://athospd.github.io/targetsboard/pull_request_template.md).
