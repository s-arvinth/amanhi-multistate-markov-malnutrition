# Slow tests: they fit models. Run with AMM_SLOW_TESTS=1.
test_that("the fitting procedure recovers a model from simulated children and caches it", {
  skip_if(Sys.getenv("AMM_SLOW_TESTS") != "1", "slow test (set AMM_SLOW_TESTS=1)")
  skip_if_not_installed("msm"); skip_if_not_installed("digest")
  truth <- load_model("pooled__constant__none")
  panel <- simulate_panel(truth, n_children = 3000, seed = 11)
  expect_silent(validate_panel(panel))
  cache <- tempfile(); spec <- model_spec()
  t1 <- system.time(m <- fit_model(panel, spec, fit_settings(n_starts = 1, max_reopt_rounds = 1), cache_dir = cache, verbose = FALSE))
  common <- c("N->S", "S->N", "N->U", "W->N", "S->US")
  est <- m$log_q[match(common, rownames(m$beta))]; tru <- truth$log_q[match(common, rownames(truth$beta))]
  expect_lt(max(abs(est - tru)), 0.5)
  expect_equal(expected_time_undernourished(m), expected_time_undernourished(truth), tolerance = 0.15)
  t2 <- system.time(m2 <- fit_model(panel, spec, fit_settings(n_starts = 1, max_reopt_rounds = 1), cache_dir = cache, verbose = FALSE))
  expect_identical(m$log_q, m2$log_q); expect_lt(t2[["elapsed"]], t1[["elapsed"]] / 5)
  m3 <- fit_model(panel, spec, fit_settings(n_starts = 1, max_reopt_rounds = 1, min_events = 5L), cache_dir = cache, verbose = FALSE)
  expect_equal(length(list.files(cache)), 2)          # a changed setting is a new cache entry
})
