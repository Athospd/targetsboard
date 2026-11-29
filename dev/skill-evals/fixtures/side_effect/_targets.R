library(targets)
tar_source()
list(
  tar_target(sales, make_sales()),
  tar_target(report, publish_report(sales))
)
