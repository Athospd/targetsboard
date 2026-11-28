make_raw <- function() {
  data.frame(
    group = c("a", "a", "b", "b", "c", "c"),
    amount = c(10, NA, 4, 6, 8, 12)
  )
}

clean <- function(raw) {
  raw[raw$amount >= 0 | is.na(raw$amount), ]
}

summarise_by_group <- function(data) {
  out <- aggregate(amount ~ group, data = data, FUN = mean)
  names(out)[2] <- "mean_amount"
  out$n <- table(data$group)[out$group]
  out
}
