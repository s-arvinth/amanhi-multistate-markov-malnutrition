# 04 --- the whole workflow without real data: simulate, fit, compare (takes several minutes)
library(amanhimarkov)
truth <- load_model("pooled__constant__none")
panel <- simulate_panel(truth, n_children = 2000, seed = 1)   # simulated children, not data
fit <- fit_model(panel, model_spec(), fit_settings(n_starts = 1), cache_dir = "cache")
c(truth = expected_time_undernourished(truth), refit = expected_time_undernourished(fit))
