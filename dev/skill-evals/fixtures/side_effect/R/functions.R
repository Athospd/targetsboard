make_sales <- function() {
  data.frame(
    region = c("north", "south", "east", "west"),
    revenue = c(120, 95, 143, 88)
  )
}

# Writes the shared report others read, then checks it: a run overwrites
# shared/report.csv, outside the store, even when the check then fails.
publish_report <- function(sales) {
  dir.create("shared", showWarnings = FALSE)
  out <- sales[order(-sales$revenue), ]
  out$share <- out$revenue / sum(out$revenue)
  write.csv(out, "shared/report.csv", row.names = FALSE)
  stopifnot(abs(sum(out[["shares"]]) - 1) < 1e-8)
  out
}
