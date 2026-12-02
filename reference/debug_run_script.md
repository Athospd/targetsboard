# Write a script for a debug run of one target

For a debug run in your own console: the run stops inside `name`, in the
debugger, and skips every other target unless it never ran. The script
loads yours and changes its targets for this run only; yours is not
changed. The board's Problem pane gives the code to use it.

## Usage

``` r
debug_run_script(name, script = targets::tar_config_get("script"))
```

## Arguments

- name:

  The target, or branch, to stop in.

- script:

  Your targets script.

## Value

The path of the script, for `targets::tar_make(script = )`.

## Examples

``` r
if (interactive()) {
# Restart R first, then:
targets::tar_make(
  names = "model",
  script = debug_run_script("model"),
  callr_function = NULL, use_crew = FALSE, as_job = FALSE
)
}
```
