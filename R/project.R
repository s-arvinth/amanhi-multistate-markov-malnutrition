# project.R --- the one-call interface.

#' Project a child through the model
#'
#' @description
#' One call that returns everything the model says about one kind of child: the
#' probability of each state over age, the expected time in each state, the expected time
#' undernourished, the mean length of a stay in each state and the monthly transition
#' rates.
#' @param model An `amm_model` or a model identifier. Default: the main model.
#' @param ... Covariate levels of the child, for example `site = "Tanzania"` (see
#'   [child_profile()]). Nothing = the average child.
#' @param start State at birth (code). Default `"N"`.
#' @param horizon_months Age up to which to project, in months. Default 24.
#' @param step_months Spacing of the occupancy curve, in months. Default 1.
#' @return An object of class `amm_projection`, a list with `model_id`, `profile`
#'   (description), `occupancy` (see [state_occupancy()]), `time_in_states` (see
#'   [expected_time_in_states()]), `months_undernourished` (single number, months),
#'   `sojourn` (see [sojourn_times()]) and `rates_per_month` (data frame `band`, `from`,
#'   `to`, `rate`, in events per child-month).
#' @export
#' @examples
#' project()
#' project(site = "Tanzania", birth_category = "term SGA")$months_undernourished
project <- function(model = main_model_id(), ..., start = "N", horizon_months = 24, step_months = 1) {
  if (is.character(model)) model <- load_model(model)
  set <- list(...); prof <- do.call(child_profile, c(list(model), set))
  horizon_days <- if (horizon_months == 24) 730 else horizon_months * days_per_month()
  ages <- unique(c(seq(0, horizon_months, by = step_months), horizon_months)) * days_per_month(); ages[length(ages)] <- horizon_days
  rates <- do.call(rbind, lapply(seq_len(n_age_bands(model)), function(b) {
    Q <- intensity_matrix(model, prof, b, per = "month")
    data.frame(band = b, from = model$transitions$from, to = model$transitions$to, rate = Q[cbind(model$transitions$from, model$transitions$to)], stringsAsFactors = FALSE) }))
  out <- list(model_id = model$model_id, profile = if (length(set)) paste(names(set), unlist(set), sep = " = ", collapse = ", ") else "average child",
              start = start, horizon_months = horizon_months, occupancy = state_occupancy(model, start = start, profile = prof, ages_days = ages),
              time_in_states = expected_time_in_states(model, start, horizon_days, profile = prof),
              months_undernourished = expected_time_undernourished(model, start, horizon_days, profile = prof),
              sojourn = sojourn_times(model, prof), rates_per_month = rates)
  class(out) <- "amm_projection"
  out
}

#' @export
print.amm_projection <- function(x, ...) {
  cat("Model:   ", x$model_id, "\nChild:   ", x$profile, "\nStart:   ", states()$names[[x$start]], "at birth\n")
  cat(sprintf("Expected time undernourished in the first %g months: %.1f months\n", x$horizon_months, x$months_undernourished))
  last <- x$occupancy[x$occupancy$age_days == max(x$occupancy$age_days), ]
  cat(sprintf("State at %g months (%%):\n", x$horizon_months)); print(stats::setNames(round(100 * last$probability, 1), last$state))
  invisible(x)
}
