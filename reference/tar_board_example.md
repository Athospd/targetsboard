# Copy an example pipeline to edit

The example pipelines that come with targetsboard can run from the
installed package, but their files can't be changed there. This copies
one into a folder, as `_targets.R` with the files it reads (its
functions, data, models, SQL), so you can change them and watch what
reruns. Copied to the working folder, the default, it runs with no
arguments:
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
first, to watch the run live, then
[`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html).

## Usage

``` r
tar_board_example(name, path = ".")
```

## Arguments

- name:

  The example, such as `"judicial"`, `"airquality"` or `"database"`.
  Leave it out to list them.

- path:

  The folder to copy it into, created if needed. In another folder than
  the working one, give the board and targets its script and a store:
  `tar_board(script = , store = )`, `tar_make(script = , store = )`.

## Value

The copied script's path, invisibly; with no `name`, the examples'
names.

## Details

It never overwrites a file: if one it would write is already there, it
copies nothing and says which. An example's `_targetsboard.R`, the
board's connection for a glimpse in its database, comes along.

## Examples

``` r
tar_board_example()
#>  [1] "airquality"           "and_tidymodels"       "bootstrap"           
#>  [4] "database"             "judicial"             "long_run"            
#>  [7] "massive_pipeline"     "preview_gallery"      "quarto_outputs"      
#> [10] "randomly_breaking"    "stan"                 "stan_demo"           
#> [13] "test_basic"           "test_branch_progress" "test_chain"          
#> [16] "test_dense_layers"    "test_failing_run"     "test_islands"        
#> [19] "test_problems"        "test_run_modes"       "test_scale_dynamic"  
#> [22] "test_scale_static"    "test_slow"            "test_warning"        
#> [25] "torch"               
dir <- tempfile()
script <- tar_board_example("airquality", dir)
#> ✔ Copied the "airquality" example to /tmp/RtmpuTQDoa/file1f413ed0253b: 1 file.
#> ℹ Open the board, then run it, both with `script =
#>   "/tmp/RtmpuTQDoa/file1f413ed0253b/_targets.R", store =
#>   "/tmp/RtmpuTQDoa/file1f413ed0253b/_targets"`: `targetsboard::tar_board()`,
#>   then `targets::tar_make()`.
list.files(dir, recursive = TRUE)
#> [1] "_targets.R"
unlink(dir, recursive = TRUE)
```
