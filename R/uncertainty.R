# uncertainty.R --- confidence intervals. The Hessian of these models is not positive
# definite, so intervals come from resampling children (non-parametric bootstrap), not from
# standard errors.

#' Bootstrap replicates shipped with the package
#'
#' @description Each replicate is one refit of the model to a sample of children drawn with
#'   replacement, summarised as quantities (no data). Shipped for the main model (148
#'   replicates) and the no-covariate model (100).
#' @param model_id `main_model_id()` or `"pooled__constant__none"`.
#' @return A data frame: `replicate`, `quantity` (for example `Q_per_month`,
#'   `P24_from_N`, `months_undernourished_from_N`, `HR_<term>`), `from`, `to`, `estimate`.
#'   Units follow the quantity: rates per child-month, probabilities, months, ratios.
#' @export
bootstrap_replicates <- function(model_id = main_model_id()) {
  name <- if (model_id == main_model_id()) "bootstrap/main_model_replicates" else if (model_id == "pooled__constant__none") "bootstrap/no_covariate_model_replicates" else
    stop("Bootstrap replicates are shipped only for the main model and the no-covariate model. Use bootstrap_refit() with the data for others.", call. = FALSE)
  read_table(name, "published")
}

#' Percentile confidence interval from bootstrap replicates
#'
#' @param replicates From [bootstrap_replicates()] or [bootstrap_refit()].
#' @param quantity Quantity name; `from`, `to` optional filters (state codes).
#' @param from,to Optional state codes.
#' @param level Confidence level (no unit). Default 0.95.
#' @return A data frame with one row per quantity, `from` and `to`: `mean`, `sd`, `lower`,
#'   `upper` (percentiles of the replicates) and `n` replicates.
#' @export
#' @examples
#' bootstrap_interval(bootstrap_replicates(), "months_undernourished_from_N")
bootstrap_interval <- function(replicates, quantity, from = NULL, to = NULL, level = 0.95) {
  d <- replicates[replicates$quantity %in% quantity, ]
  if (!is.null(from)) d <- d[d$from %in% from, ]; if (!is.null(to)) d <- d[d$to %in% to, ]
  a <- (1 - level) / 2; g <- interaction(d$quantity, d$from, d$to, drop = TRUE, sep = "\r")
  out <- do.call(rbind, lapply(split(d, g), function(x) data.frame(quantity = x$quantity[1], from = x$from[1], to = x$to[1], mean = mean(x$estimate), sd = stats::sd(x$estimate),
    lower = unname(stats::quantile(x$estimate, a)), upper = unname(stats::quantile(x$estimate, 1 - a)), n = nrow(x), stringsAsFactors = FALSE)))
  rownames(out) <- NULL; out
}

#' Summarise one model as bootstrap quantities
#' @param model An `amm_model`.
#' @return Data frame `quantity`, `from`, `to`, `estimate`, the layout of [bootstrap_replicates()].
#' @export
replicate_quantities <- function(model) {
  Q <- intensity_matrix(model, per = "month"); tr <- model$transitions; P <- transition_probability(model, 730)["N", ]
  out <- rbind(data.frame(quantity = "Q_per_month", from = tr$from, to = tr$to, estimate = Q[cbind(tr$from, tr$to)]),
               data.frame(quantity = "P24_from_N", from = "N", to = names(P), estimate = unname(P)),
               data.frame(quantity = "months_undernourished_from_N", from = "N", to = "undernourished", estimate = expected_time_undernourished(model)))
  ps <- profile_set(model)
  for (i in seq_len(nrow(ps))[-1]) out <- rbind(out, data.frame(quantity = paste0("months_undernourished_from_N|", ps$profile_id[i]), from = "N", to = "undernourished",
                                                                 estimate = expected_time_undernourished(model, profile = ps$profile[[i]])))
  h <- hazard_ratios(model)
  if (nrow(h)) out <- rbind(out, data.frame(quantity = paste0("HR_", h$variable, "=", h$level), from = h$from, to = h$to, estimate = h$hazard_ratio))
  out
}

#' Bootstrap a model by refitting to resampled children
#'
#' @description Needs the individual-level panel. Children are drawn with replacement
#'   (all visits of a drawn child are kept together) and the model is refitted, warm-started
#'   from `model`. The seed of replicate `b` depends on the model identifier and `b` only.
#' @param panel Data frame in the format of [panel_columns()].
#' @param spec The `amm_spec` of the model.
#' @param model The fitted `amm_model` (warm start).
#' @param n_replicates Number of replicates.
#' @param settings From [fit_settings()]. Default: one start, no re-optimisation rounds
#'   beyond the first.
#' @param cache_dir Folder for cached replicate fits.
#' @return A data frame in the layout of [bootstrap_replicates()].
#' @export
bootstrap_refit <- function(panel, spec, model, n_replicates = 100L, settings = fit_settings(n_starts = 1L, max_reopt_rounds = 1L), cache_dir = NULL) {
  panel <- validate_panel(panel); ids <- unique(panel$child_id); rows <- split(seq_len(nrow(panel)), panel$child_id); out <- list()
  for (b in seq_len(n_replicates)) {
    set.seed(spec_seed(paste0(spec$model_id, "#bootstrap"), b)); draw <- sample(ids, length(ids), replace = TRUE)
    d <- do.call(rbind, lapply(seq_along(draw), function(j) { x <- panel[rows[[draw[j]]], ]; x$child_id <- paste0(draw[j], "_", j); x }))
    m <- tryCatch(fit_model(d, spec, settings, cache_dir, warm_start = model, verbose = FALSE), error = function(e) NULL)
    if (!is.null(m)) out[[length(out) + 1]] <- cbind(replicate = b, replicate_quantities(m))
  }
  do.call(rbind, out)
}
