check_positive <- function(v) {
  if (v <= 0) stop("value must be positive, got ", v)
  sqrt(v)
}
