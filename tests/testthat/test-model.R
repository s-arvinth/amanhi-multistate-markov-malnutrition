test_that("state space is the nine-state model", {
  s <- states()
  expect_equal(length(s$all), 9); expect_equal(length(s$undernourished), 6)
  A <- allowed_transitions()
  expect_equal(sum(A), 7 * 8 - 1); expect_false(A["USW", "W"]); expect_false(any(A[c("D", "L"), ]))
})

test_that("classification follows the -2 SD rule, boundary included", {
  expect_equal(classify_state(c(0, -2, -3, -3, 0), c(0, 0, -2.5, -2.5, 0), c(0, 0, 0, -2, -2)), c("N", "U", "US", "USW", "W"))
  expect_true(is.na(classify_state(NA, 0, 0)))
})

test_that("every shipped parameter set loads and is consistent", {
  idx <- list_models(); expect_equal(nrow(idx), 86); expect_false(anyDuplicated(idx$model_id) > 0)
  for (id in idx$model_id) {
    m <- load_model(id); Q <- intensity_matrix(m, band = 1)
    expect_equal(unname(rowSums(Q)), rep(0, 9), tolerance = 1e-12)
    expect_equal(m$fit$log_likelihood, idx$log_likelihood[idx$model_id == id])
  }
})

test_that("transition probabilities are probabilities and compose over age", {
  for (id in c(main_model_id(), "pooled__age_6_12__site-sex-edu-season-birth")) {
    m <- load_model(id); P <- transition_probability(m, 730)
    expect_true(all(P >= -1e-12)); expect_equal(unname(rowSums(P)), rep(1, 9), tolerance = 1e-10)
    expect_equal(transition_probability(m, 300) %*% transition_probability(m, 730, start_days = 300), P, tolerance = 1e-10, ignore_attr = TRUE)
  }
})

test_that("expected time adds up and matches numerical integration", {
  m <- load_model("pooled__age_6_12__none"); e <- expected_time_in_states(m)
  expect_equal(sum(e$days), 730, tolerance = 1e-8)
  tt <- seq(0, 730, by = 1); occ <- vapply(tt, function(t) sum(transition_probability(m, t)["N", states()$undernourished]), 0)
  expect_equal(expected_time_undernourished(m), sum((head(occ, -1) + occ[-1]) / 2) / days_per_month(), tolerance = 1e-4)
})

test_that("profiles change only the covariate that is set", {
  m <- load_model(); p0 <- child_profile(m); p1 <- child_profile(m, site = "Tanzania")
  expect_equal(unname(p1[c("site=Pakistan", "site=Tanzania")]), c(0, 1)); expect_equal(p1[-(1:2)], p0[-(1:2)])
  expect_error(child_profile(m, site = "Mars")); expect_error(child_profile(load_model("pooled__constant__none"), site = "Tanzania"))
  h <- contrast_hazard_ratio(m, "site", "Tanzania", versus = "Bangladesh"); Q0 <- intensity_matrix(m, child_profile(m, site = "Bangladesh")); Q1 <- intensity_matrix(m, p1)
  expect_equal(Q1["N", "S"] / Q0["N", "S"], h$hazard_ratio[h$from == "N" & h$to == "S"], tolerance = 1e-12)
})

test_that("changing a rate changes the result in the expected direction", {
  m <- load_model(); m2 <- scale_transition(m, "N", "S", 0.5)
  expect_lt(expected_time_undernourished(m2), expected_time_undernourished(m)); expect_true(is.na(m2$fit$AIC))
  expect_equal(intensity_matrix(m2)["N", "S"], intensity_matrix(m)["N", "S"] / 2)
})

test_that("a model survives a write and read at full precision", {
  m <- load_model(); f <- tempfile(fileext = ".json"); write_model(m, f); m2 <- load_model(path = f)
  expect_identical(m$log_q, m2$log_q); expect_identical(unname(m$beta), unname(m2$beta))
})
