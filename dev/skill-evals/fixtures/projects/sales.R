library(targets)
list(
  tar_target(orders, data.frame(id = 1:3, amount = c(5, 7, 9))),
  tar_target(revenue, sum(orders[, "amonut"])),
  tar_target(report, paste("Revenue:", revenue))
)
