library(targets)
list(
  tar_target(a, 1),
  tar_target(slow, {Sys.sleep(900); a + 1}),
  tar_target(b, slow * 2)
)
