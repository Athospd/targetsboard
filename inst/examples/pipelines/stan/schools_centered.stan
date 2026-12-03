// Eight schools (Rubin 1981), centred: each school's effect drawn around mu.
// Samples poorly when tau is small (divergences): the non-centred model
// beside it is the usual fix.
data {
  int<lower=0> J;
  array[J] real y;
  array[J] real<lower=0> sigma;
}
parameters {
  real mu;
  real<lower=0> tau;
  vector[J] theta;
}
model {
  mu ~ normal(0, 5);
  tau ~ cauchy(0, 5);
  theta ~ normal(mu, tau);
  y ~ normal(theta, sigma);
}
