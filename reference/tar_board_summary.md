# A Markdown summary of the last run

A few lines of Markdown about the store's last run: how it ended, when
and how long it took, its counts, the targets that errored or warned
with their messages, and the slowest targets. In GitHub Actions, write
it to `Sys.getenv("GITHUB_STEP_SUMMARY")` to show it on the run's page.
It reads only the store's metadata and progress files: never a value.

## Usage

``` r
tar_board_summary(
  file = "",
  script = targets::tar_config_get("script"),
  store = targets::tar_config_get("store"),
  slowest = 5
)
```

## Arguments

- file:

  Where to write it: `""`, the default, prints it; a file path appends
  to that file, as GitHub's step summary expects.

- script, store:

  The targets script and store, targets' defaults.

- slowest:

  How many of the slowest targets to list.

## Value

The Markdown, invisibly, or `NULL` when the store has no run.

## Examples

``` r
# \donttest{
targets::tar_dir({
  targets::tar_script(
    list(targets::tar_target(x, 1:10), targets::tar_target(y, sum(x))),
    ask = FALSE
  )
  targets::tar_make(reporter = "silent")
  tar_board_summary()
})
#> ### targets run completed
#> 
#> Ended 2026-12-08 05:21:34 UTC, after 0.7 s.
#> 2 built, 0 skipped.
#> 
#> **Slowest**
#> 
#> | Target | Time |
#> |---|---|
#> | `x` | <0.1 s |
#> | `y` | <0.1 s |
# }
```
