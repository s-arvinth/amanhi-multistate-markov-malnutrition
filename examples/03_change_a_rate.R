# 03 --- what if a transition rate were different
library(amanhimarkov)
m <- load_model()
base <- expected_time_undernourished(m)
for (tr in list(c("N", "S"), c("U", "US"), c("S", "US"))) {
  m2 <- scale_transition(m, tr[1], tr[2], 0.5)
  cat(sprintf("halving %s -> %s changes months undernourished by %+.2f\n", tr[1], tr[2], expected_time_undernourished(m2) - base))
}
# These are properties of the model, not estimates of the effect of any intervention.
