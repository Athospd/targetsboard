library(targets)
tar_source()
tar_option_set(workspace_on_error = FALSE)
list(
  tar_target(x, c(4, 0, 9)),
  tar_target(y, check_positive(x), pattern = map(x))
)
