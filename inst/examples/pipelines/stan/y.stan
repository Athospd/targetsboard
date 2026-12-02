data {
  int <lower = 1> n;
  vector[n] x;
  vector[n] y;
}
parameters {
  real beta;
}
model {
  y ~ normal(x * beta, 1);
  beta ~ normal(0, 5); // a wider prior than x.stan
}
generated quantities {
  array[n] real y_rep = normal_rng(x * beta, 1);
}
