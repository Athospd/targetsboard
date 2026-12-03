// Posterior predictive draws from another call's fit (good_mcmc_x).
data {
  int <lower = 1> n;
  vector[n] x;
}
parameters {
  real beta;
}
generated quantities {
  array[n] real y_rep = normal_rng(x * beta, 1);
}
