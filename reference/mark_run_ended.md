# Mark the latest run as ended

For a run in your own R session, `tar_make(callr_function = NULL)`, as
the board's debug run code does: leaving it with `Q` in the debugger
ends it without targets recording the end. targets would then refuse
every later run on the store while your session lives (its process lock,
`<store>/meta/process`), and the board would take your session for a run
still going. The debug run code calls this on exit: when the store
records this session, it removes the lock
([`targets::tar_unblock_process()`](https://docs.ropensci.org/targets/reference/tar_unblock_process.html)),
as the run here has ended. A lock of another process is left as it is.

## Usage

``` r
mark_run_ended(store = targets::tar_config_get("store"))
```

## Arguments

- store:

  The targets data store. It changes nothing else: the store's lock is
  the file `<store>/meta/process`, and only this call, made by you or by
  the debug run code you ran, removes it.

## Value

Nothing, invisibly.

## Examples

``` r
# A run in this session, in a temporary folder.
targets::tar_dir({
  targets::tar_script(list(targets::tar_target(x, 1)), ask = FALSE)
  local({
    on.exit(mark_run_ended())
    targets::tar_make(callr_function = NULL, reporter = "silent")
  })
})
```
