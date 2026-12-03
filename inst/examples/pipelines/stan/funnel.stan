// Neal's funnel, centred: it samples badly on purpose (divergences, R-hat).
parameters {
  real y;
  vector[9] x;
}
model {
  y ~ normal(0, 3);
  x ~ normal(0, exp(y / 2));
}
