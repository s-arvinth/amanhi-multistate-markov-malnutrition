# paper.R --- the paper part, kept apart from the model. Everything here is a fixed recipe:
# which models, profiles and ages the paper reports. Changing the model never changes this
# file, and nothing outside this file knows what the paper contains.

#' Models named in the paper
#' @return Named character vector of model identifiers: `main`, `no_covariates`,
#'   `age_varying` (the best-fitting model with rates changing at 6 and 12 months).
#' @export
paper_models <- function() c(main = main_model_id(), no_covariates = "pooled__constant__none", age_varying = "pooled__age_6_12__site-sex-edu-season-birth")

#' Regenerate the tables behind the paper's model-based figures
#'
#' @description Recomputes, from the shipped parameters only, the tables that the figure
#'   code reads: monthly transition rates, state occupancy curves, expected time
#'   undernourished by child profile, sojourn times, hazard ratios and age-band rates.
#' @param out_dir Folder to write CSV files into.
#' @return Character vector of the files written.
#' @export
paper_tables <- function(out_dir = "paper/tables") {
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE); pm <- paper_models(); files <- character(0)
  w <- function(d, name) { f <- file.path(out_dir, paste0(name, ".csv")); utils::write.csv(d, f, row.names = FALSE); files <<- c(files, f) }
  ms <- lapply(pm, load_model); main <- ms$main
  w(do.call(rbind, lapply(names(ms), function(n) { p <- project(ms[[n]], step_months = 1); cbind(model = n, model_id = pm[[n]], p$rates_per_month) })), "transition_rates_per_month")
  ps <- profile_set(main)
  w(do.call(rbind, lapply(seq_len(nrow(ps)), function(i) cbind(profile_id = ps$profile_id[i], variable = ps$variable[i], level = ps$level[i],
      state_occupancy(main, profile = ps$profile[[i]], ages_days = c(seq(0, 23, by = 1) * days_per_month(), 730))))), "occupancy_by_profile")
  w(do.call(rbind, lapply(names(ms), function(n) cbind(model = n, state_occupancy(ms[[n]], ages_days = c(seq(0, 23, by = 1) * days_per_month(), 730))))), "occupancy_by_model")
  ci <- read_table("bootstrap/main_model_intervals", "published")
  eud <- data.frame(profile_id = ps$profile_id, variable = ps$variable, level = ps$level,
                    months_undernourished = vapply(ps$profile, function(p) expected_time_undernourished(main, profile = p), 0), stringsAsFactors = FALSE)
  key <- ifelse(eud$profile_id == "mean", "months_undernourished_from_N", paste0("months_undernourished_from_N|", eud$profile_id)); k <- match(key, ci$quantity)
  eud$lower95 <- ci$L95[k]; eud$upper95 <- ci$U95[k]; w(eud, "months_undernourished_by_profile")
  w(do.call(rbind, lapply(names(ms), function(n) cbind(model = n, sojourn_times(ms[[n]])))), "sojourn_times")
  w(hazard_ratios(main), "hazard_ratios_main_model")
  w(cbind(model = "age_varying", hazard_ratios(ms$age_varying)[hazard_ratios(ms$age_varying)$variable == "age_band", ]), "age_band_rate_ratios")
  w(list_models(), "model_comparison")
  files
}

#' Check the package against the published values
#'
#' @description Recomputes headline quantities from the shipped parameters and compares them
#'   with the values the original analysis obtained with the msm package from the fitted
#'   objects. This is the evidence that the parameter files and this code reproduce the
#'   paper.
#' @param tolerance Largest absolute difference accepted (probability, or months).
#' @return A data frame with one row per check: `check`, `n_values`, `max_abs_difference`,
#'   `tolerance`, `passed`.
#' @export
#' @examples
#' paper_check()
paper_check <- function(tolerance = 1e-8) {
  idx <- list_models(); P <- read_table("reference/transition_probabilities_msm", "published"); E <- read_table("reference/months_undernourished_msm", "published")
  S <- read_table("reference/sojourn_msm", "published"); dp <- 0; np <- 0; de <- c(constant = 0, age = 0); ne <- c(constant = 0, age = 0); ds <- 0; ns <- 0
  for (id in idx$model_id) {
    m <- load_model(id); p <- P[P$model_id == id, ]
    for (t in unique(p$t_days)) { mine <- transition_probability(m, t)["N", ]; pub <- p[p$t_days == t, ]; dp <- max(dp, abs(mine[pub$to] - pub$probability)); np <- np + nrow(pub) }
    e <- E[E$model_id == id & E$profile_id == "mean", ]; k <- if (length(m$breaks_days)) "age" else "constant"
    de[k] <- max(de[k], abs(expected_time_undernourished(m) - e$expected_undernourished_months)); ne[k] <- ne[k] + 1
    if (!length(m$breaks_days)) { s <- S[S$model_id == id, ]; mine <- sojourn_times(m); ds <- max(ds, abs(mine$sojourn_months[match(s$state, mine$state)] - s$sojourn_months), na.rm = TRUE); ns <- ns + nrow(s) }
  }
  out <- data.frame(check = c("state probabilities from normal at birth, all models, 5 ages", "expected months undernourished, constant-rate models",
                              "mean length of stay, constant-rate models", "expected months undernourished, age-varying models (known difference, see docs/known-issues.md)"),
                    n_values = c(np, ne[["constant"]], ns, ne[["age"]]), max_abs_difference = c(dp, de[["constant"]], ds, de[["age"]]), tolerance = c(tolerance, tolerance, tolerance, NA), stringsAsFactors = FALSE)
  out$passed <- ifelse(is.na(out$tolerance), NA, out$max_abs_difference <= out$tolerance)
  out
}
