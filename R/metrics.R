# metrics.R --- quantities derived from a model. Each is a pure function of the parameters.

#' Probability of each state over age
#'
#' @param model An `amm_model`.
#' @param ages_months Ages at which to evaluate, in months. Default 3, 6, 12, 18, 24 months
#'   (the scheduled visits, 90, 180, 365, 545 and 730 days).
#' @param start State at birth (code). Default `"N"`.
#' @param profile Child profile. `NULL` = average child.
#' @param ages_days Alternative to `ages_months`: ages in days.
#' @return A data frame with one row per age and state: `age_days`, `age_months`, `state`,
#'   `probability` (no unit, sums to 1 within an age).
#' @export
#' @examples
#' state_occupancy(load_model(), ages_months = 24)
state_occupancy <- function(model, ages_months = NULL, start = "N", profile = NULL, ages_days = c(90, 180, 365, 545, 730)) {
  if (!is.null(ages_months)) ages_days <- ages_months * days_per_month()
  out <- lapply(ages_days, function(a) {
    p <- transition_probability(model, a, 0, profile)[start, ]
    data.frame(age_days = a, age_months = a / days_per_month(), state = names(p), probability = unname(p), stringsAsFactors = FALSE)
  })
  do.call(rbind, out)
}

#' Mean length of a stay in each state
#'
#' @description The mean sojourn time of a state is 1 / (total rate of leaving it).
#' @param model An `amm_model`.
#' @param profile Child profile. `NULL` = average child.
#' @return A data frame: `band` (age band index), `state` (the seven nutritional states),
#'   `sojourn_days`, `sojourn_months`.
#' @export
sojourn_times <- function(model, profile = NULL) {
  liv <- states()$living
  do.call(rbind, lapply(seq_len(n_age_bands(model)), function(b) {
    d <- -diag(intensity_matrix(model, profile, b))[liv]
    data.frame(band = b, state = liv, sojourn_days = 1 / d, sojourn_months = 1 / d / days_per_month(), stringsAsFactors = FALSE)
  }))
}

#' Probability of each next state
#'
#' @param model An `amm_model`.
#' @param profile Child profile. `NULL` = average child.
#' @return A data frame: `band`, `from`, `to`, `probability` (no unit) that a child who
#'   leaves `from` moves next to `to`. Sums to 1 within `band` and `from`.
#' @export
next_state_probability <- function(model, profile = NULL) {
  liv <- states()$living
  do.call(rbind, lapply(seq_len(n_age_bands(model)), function(b) {
    Q <- intensity_matrix(model, profile, b)
    do.call(rbind, lapply(liv, function(f) { q <- Q[f, ]; q[f] <- 0; q <- q[q > 0]
      data.frame(band = b, from = f, to = names(q), probability = unname(q / sum(q)), stringsAsFactors = FALSE) }))
  }))
}

#' Expected time spent in each state
#'
#' @description The expected time in state j between two ages for a child starting in
#'   state s is the integral of the occupancy probability P(s, j) over that interval. It is
#'   computed exactly from the matrix exponential, piece by piece for age-varying models.
#' @param model An `amm_model`.
#' @param start State at `start_days` (code). Default `"N"`.
#' @param horizon_days Age at the end of the interval, in days. Default 730 (24 months).
#' @param start_days Age at the start, in days. Default 0.
#' @param profile Child profile. `NULL` = average child.
#' @return A data frame with one row per state: `state`, `days`, `months`. The values sum
#'   to the length of the interval. Time in `D` and `L` is time after death or loss.
#' @export
#' @examples
#' expected_time_in_states(load_model())
expected_time_in_states <- function(model, start = "N", horizon_days = 730, start_days = 0, profile = NULL) {
  s <- model$states; k <- length(s); pi0 <- as.numeric(s == start); tot <- numeric(k)
  pc <- age_pieces(model, start_days, horizon_days)
  for (i in seq_len(nrow(pc))) {
    Q <- intensity_matrix(model, profile, pc$band[i])
    # exp of [[Q, I], [0, 0]] * t has the integral of exp(Qu) du over [0, t] in its upper-right block
    E <- expm::expm(rbind(cbind(Q, diag(k)), matrix(0, k, 2 * k)) * pc$length[i])
    tot <- tot + as.numeric(pi0 %*% E[1:k, k + 1:k]); pi0 <- as.numeric(pi0 %*% E[1:k, 1:k])
  }
  data.frame(state = s, days = tot, months = tot / days_per_month(), stringsAsFactors = FALSE)
}

#' Expected time undernourished
#'
#' @description The headline quantity of the paper: the expected number of months, out of
#'   the first 24, that a child spends in any of the six undernourished states.
#' @inheritParams expected_time_in_states
#' @return A single number, in months.
#' @export
#' @examples
#' expected_time_undernourished(load_model())                                   # 8.3
#' m <- load_model(); expected_time_undernourished(m, profile = child_profile(m, birth_category = "preterm SGA"))
expected_time_undernourished <- function(model, start = "N", horizon_days = 730, start_days = 0, profile = NULL) {
  e <- expected_time_in_states(model, start, horizon_days, start_days, profile)
  sum(e$months[e$state %in% states()$undernourished])
}

#' Hazard ratios of a model
#'
#' @description One hazard ratio per covariate term and transition: the factor by which
#'   the transition rate is multiplied for a child at `level` compared with a child at
#'   `reference`. For terms of the variable `age_band` it is the ratio of the rate in that
#'   band to the rate in the youngest band.
#'
#'   A hazard ratio is `reportable` when three conditions hold: the effect was estimated
#'   (the transition was observed often enough), the rate of the transition at the
#'   reference levels is at least `min_reference_rate`, and the estimate has not run away
#'   (absolute log hazard ratio at most `max_abs_log`). The paper reports only these.
#' @param model An `amm_model`.
#' @param reportable_only If `TRUE` (default `FALSE`) keep only reportable hazard ratios.
#' @param min_reference_rate Smallest rate at the reference levels, per child-day, for a
#'   hazard ratio to be reportable. Default 1e-5 (one event per about 270 child-years).
#' @param max_abs_log Largest absolute log hazard ratio that is reportable. Default 5.
#' @return A data frame: `variable`, `level`, `reference`, `from`, `to`, `hazard_ratio`
#'   (no unit), `log_hazard_ratio`, `estimated` (logical), `reference_rate_per_day`,
#'   `reportable` (logical).
#' @export
hazard_ratios <- function(model, reportable_only = FALSE, min_reference_rate = 1e-5, max_abs_log = 5) {
  t <- model$terms; if (!nrow(t)) return(data.frame())
  # Rate with every term at zero. In the original analysis sex was coded 1 = male, 2 = female and
  # entered as a number, so "every term at zero" meant sex code 0, one unit below male. That is
  # kept here so that the set of reportable hazard ratios is the published one (docs/known-issues.md).
  zero <- ifelse(t$variable == "sex", -1, 0)
  ref_rate <- exp(model$log_q + as.numeric(model$beta %*% (zero - t$mean)))
  out <- do.call(rbind, lapply(seq_len(nrow(t)), function(i) data.frame(
    variable = t$variable[i], level = t$level[i], reference = t$reference[i], from = model$transitions$from, to = model$transitions$to,
    hazard_ratio = exp(model$beta[, i]), log_hazard_ratio = model$beta[, i], estimated = model$estimated[, i], reference_rate_per_day = ref_rate, stringsAsFactors = FALSE)))
  out$reportable <- out$estimated & out$reference_rate_per_day >= min_reference_rate & abs(out$log_hazard_ratio) <= max_abs_log
  rownames(out) <- NULL
  if (reportable_only) out[out$reportable, ] else out
}

#' Hazard ratio between any two levels of a covariate
#'
#' @param model An `amm_model`.
#' @param variable Covariate name.
#' @param level,versus The two levels compared (`level` relative to `versus`).
#' @return A data frame: `from`, `to`, `hazard_ratio` (no unit).
#' @export
#' @examples
#' m <- load_model()
#' h <- contrast_hazard_ratio(m, "birth_category", "preterm SGA", versus = "term AGA")
#' h[h$from == "N" & h$to == "S", ]
contrast_hazard_ratio <- function(model, variable, level, versus) {
  b <- function(l) { i <- which(model$terms$variable == variable & model$terms$level == l); if (length(i)) model$beta[, i] else 0 }
  stopifnot(all(c(level, versus) %in% covariate_levels(model)[[variable]]))
  data.frame(from = model$transitions$from, to = model$transitions$to, hazard_ratio = unname(exp(b(level) - b(versus))), stringsAsFactors = FALSE)
}

#' Expected time until a state is first reached
#'
#' @description Expected first-passage times are infinite when a child can die or be lost
#'   before reaching the target. They are therefore computed on the chain of the seven
#'   nutritional states, with exits to death and loss removed: the rates among children who
#'   remain alive and in follow-up. Defined for constant-rate models only.
#' @param model A constant-rate `amm_model`.
#' @param target One or more nutritional state codes. The time is to the first entry into
#'   any of them.
#' @param profile Child profile. `NULL` = average child.
#' @return A data frame: `from` (each nutritional state not in `target`), `days`, `months`.
#' @export
#' @examples
#' first_passage_time(load_model(), target = "S")
first_passage_time <- function(model, target, profile = NULL) {
  if (length(model$breaks_days)) stop("First-passage times are defined here for constant-rate models only.", call. = FALSE)
  liv <- states()$living; Q <- intensity_matrix(model, profile)[liv, liv]; diag(Q) <- 0; diag(Q) <- -rowSums(Q)
  rest <- setdiff(liv, target); e <- solve(-Q[rest, rest, drop = FALSE], rep(1, length(rest)))
  data.frame(from = rest, days = unname(e), months = unname(e) / days_per_month(), stringsAsFactors = FALSE)
}
