test_that("the package reproduces the published values", {
  r <- paper_check(); expect_true(all(r$passed[!is.na(r$passed)]))
})

test_that("headline numbers of the paper", {
  m <- load_model()
  expect_equal(round(expected_time_undernourished(m), 1), 8.3)
  P <- transition_probability(m, 730)["N", ]; expect_equal(unname(round(100 * P[c("N", "S", "US")])), c(48, 26, 14))
  expect_equal(round(sojourn_times(m)$sojourn_months[3], 1), 9.4)
  expect_equal(round(expected_time_undernourished(m, profile = child_profile(m, birth_category = "preterm SGA")), 1), 14.3)
  ci <- bootstrap_interval(bootstrap_replicates(), "months_undernourished_from_N"); expect_equal(round(c(ci$lower, ci$upper), 1), c(7.5, 8.9)); expect_equal(ci$n, 148)
})

test_that("the grid is uniform and seeds depend on identity only", {
  expect_equal(length(model_grid(time_structure = "constant")), 32); expect_equal(length(model_grid()), 96)
  g <- model_grid(strata = "all", covariate_subsets = "none_and_full", time_structure = "constant"); expect_equal(length(g), 2 * (1 + 3 + 2 + 3 + 4))
  expect_true(main_model_id() %in% names(model_grid()))
  expect_equal(spec_seed("a__b", 2), spec_seed("a__b", 2)); expect_false(spec_seed("a__b", 1) == spec_seed("a__c", 1))
  shipped <- list_models("pooled")$model_id; expect_true(all(shipped %in% names(model_grid())))
})

test_that("shipped tables carry no internal codes and no child rows", {
  for (set in c("observed", "published")) for (n in list_tables(set)) {
    d <- read_table(n, set); expect_false(any(grepl("WHOBID|child_id", names(d))), info = n)
    txt <- unlist(lapply(d, function(x) if (is.character(x)) unique(x)))
    expect_false(any(grepl("T1-[0-9A-F]{2}_T2|baby_sex|BIRTH_CAT|medu_cat", txt)), info = n)
  }
})
