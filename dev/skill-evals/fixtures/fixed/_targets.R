library(targets)
tar_source()
list(
  tar_target(raw, make_raw()),
  tar_target(clean_data, clean(raw)),
  tar_target(stats, summarise_by_group(clean_data)),
  tar_target(top, head(stats[order(-stats$mean_amount), ], 2))
)
