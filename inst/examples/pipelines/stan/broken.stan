// A syntax error on purpose: stanc's message reaches the fit target.
parameters {
  real mu
}
model {
  mu ~ normal(0, 1);
}
