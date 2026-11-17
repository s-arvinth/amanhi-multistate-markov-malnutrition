# sensitivity.R --- sensitivity analyses. Each takes any specification, so each can be run
# for any model of the grid. All need the individual-level panel.

#' Leave one site out
#'
#' @param panel Data frame in the format of [panel_columns()].
#' @param spec An `amm_spec`. If `site` is a covariate it is dropped in the refits that leave
#'   only two sites, where it keeps one indicator.
#' @param settings,cache_dir See [fit_model()].
#' @return A named list of `amm_model`, one per site removed.
#' @export
leave_one_site_out <- function(panel, spec, settings = fit_settings(), cache_dir = NULL) {
  sites <- levels(droplevels(factor(panel$site)))
  lapply(stats::setNames(nm = sites), function(s) {
    d <- panel[panel$site != s, ]; d$site <- droplevels(factor(d$site))
    sp <- spec; sp$model_id <- paste0(spec$model_id, "#without-", s)
    fit_model(d, sp, settings, cache_dir)
  })
}

#' Loss to follow-up treated as censoring
#'
#' @description The main analysis enters loss to follow-up as an absorbing state. This
#'   refit removes the loss rows instead, so that a lost child simply stops contributing
#'   after the last measured visit.
#' @inheritParams leave_one_site_out
#' @return An `amm_model` without transitions into `L`.
#' @export
loss_as_censoring <- function(panel, spec, settings = fit_settings(), cache_dir = NULL) {
  sp <- spec; sp$model_id <- paste0(spec$model_id, "#loss-censored")
  fit_model(panel[panel$state != "L", ], sp, settings, cache_dir)
}

#' Exclude measurements close to a cut-off
#'
#' @description Measurement error moves a child across a -2 SD cut-off when the true
#'   z-score is close to it. This refit drops visits at which any z-score lies within
#'   `margin` SD of the cut-off.
#' @inheritParams leave_one_site_out
#' @param near_cutoff Logical vector, one per row of `panel`: `TRUE` where any of the three
#'   z-scores is within the margin of the cut-off (compute it from your z-scores).
#' @return An `amm_model`.
#' @export
exclude_near_cutoff <- function(panel, spec, near_cutoff, settings = fit_settings(), cache_dir = NULL) {
  stopifnot(length(near_cutoff) == nrow(panel)); sp <- spec; sp$model_id <- paste0(spec$model_id, "#near-cutoff-excluded")
  fit_model(panel[!near_cutoff | panel$state %in% states()$absorbing, ], sp, settings, cache_dir)
}

#' Compare a refit with the model it was derived from
#'
#' @param model,refit Two `amm_model`.
#' @return A data frame: `quantity`, `from`, `to`, `estimate_model`, `estimate_refit`,
#'   `pct_change` (percent).
#' @export
compare_refit <- function(model, refit) {
  a <- replicate_quantities(model); b <- replicate_quantities(refit)
  d <- merge(a, b, by = c("quantity", "from", "to"), suffixes = c("_model", "_refit"))
  d$pct_change <- 100 * (d$estimate_refit - d$estimate_model) / d$estimate_model
  d
}
