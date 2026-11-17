# fit.R --- estimation. One procedure, applied identically to every specification:
#   1. keep the children of the stratum with complete covariates;
#   2. allow the transitions observed at least once; estimate covariate effects only on
#      transitions observed at least `min_events` times (others are held at hazard ratio 1);
#   3. maximise the likelihood from `n_starts` starting values (BFGS, analytic gradients,
#      falling back to numeric gradients);
#   4. re-optimise the best start with numeric gradients from its own estimates, and repeat
#      until the log-likelihood gain is below `reopt_tolerance`;
#   5. return a parameter set (no data inside).
# Fitting needs the msm package and the individual-level panel, which is not public.

#' Settings of the fitting procedure
#'
#' @param n_starts Number of starting values per model (the first is the crude estimate,
#'   the others multiply every initial rate by a random factor between 0.5 and 2).
#' @param min_events Minimum number of observed transitions for covariate effects on a
#'   transition to be estimated (count of consecutive-visit pairs).
#' @param reltol Relative convergence tolerance of the optimiser (no unit).
#' @param maxit Maximum optimiser iterations.
#' @param reoptimise Re-optimise the best start with numeric gradients (step 4).
#' @param reopt_tolerance Stop re-optimising when a round gains less than this many
#'   log-likelihood units.
#' @param max_reopt_rounds Upper limit on re-optimisation rounds.
#' @return A named list of settings, used by [fit_model()] and included in its cache key.
#' @export
fit_settings <- function(n_starts = 3L, min_events = 20L, reltol = 1e-7, maxit = 10000L, reoptimise = TRUE, reopt_tolerance = 10, max_reopt_rounds = 5L) {
  list(n_starts = as.integer(n_starts), min_events = as.integer(min_events), reltol = reltol, maxit = as.integer(maxit),
       reoptimise = reoptimise, reopt_tolerance = reopt_tolerance, max_reopt_rounds = as.integer(max_reopt_rounds))
}

# Internal: subset of the panel a specification is fitted to.
#' @noRd
panel_for_spec <- function(panel, spec) {
  if (!is.null(spec$stratifier)) panel <- panel[!is.na(panel[[spec$stratifier]]) & as.character(panel[[spec$stratifier]]) == spec$stratum, , drop = FALSE]
  for (v in spec$covariates) panel <- panel[!is.na(panel[[v]]), , drop = FALSE]
  panel
}

# Internal: convert an msm fit into a parameter set.
#' @noRd
model_from_msm <- function(fit, spec, fixed, record) {
  s <- states()$all; im <- fit$qmodel$imatrix; w <- which(t(im) == 1, arr.ind = TRUE); from <- w[, 2]; to <- w[, 1]; nt <- length(from)
  labs <- fit$qcmodel$covlabels; k <- length(labs); beta <- matrix(0, nt, k); est <- matrix(TRUE, nt, k)
  terms <- data.frame(variable = character(k), level = character(k), reference = character(k), mean = numeric(k), stringsAsFactors = FALSE)
  for (i in seq_len(k)) {
    beta[, i] <- fit$Qmatrices[[labs[i]]][cbind(from, to)]; est[, i] <- !((i * nt + seq_len(nt)) %in% fixed)
    if (startsWith(labs[i], "timeperiod")) terms[i, 1:3] <- c("age_band", as.character(match(sub("^timeperiod", "", labs[i]), levels(fit$data$mf$timeperiod))), "1")
    else { v <- spec$covariates[vapply(spec$covariates, function(n) startsWith(labs[i], n), logical(1))][1]
           terms[i, 1:3] <- c(v, sub(paste0("^", v), "", labs[i]), levels(fit$data$mf[[v]])[1]) }
    terms$mean[i] <- unname(fit$qcmodel$covmeans[labs[i]])
  }
  nm <- if (k) paste(terms$variable, terms$level, sep = "=") else character(0)
  dimnames(beta) <- dimnames(est) <- list(paste(s[from], s[to], sep = "->"), nm)
  m <- list(model_id = spec$model_id, scope = if (is.null(spec$stratifier)) "pooled" else "stratum", stratifier = spec$stratifier, stratum = spec$stratum,
            time_structure = spec$time_structure, covariates = spec$covariates, states = s, transitions = data.frame(from = s[from], to = s[to], stringsAsFactors = FALSE),
            log_q = unname(fit$Qmatrices$logbaseline[cbind(from, to)]), terms = terms, beta = beta, estimated = est, breaks_days = as.numeric(spec$breaks_days),
            fit = list(log_likelihood = as.numeric(stats::logLik(fit)), AIC = stats::AIC(fit), n_estimated_parameters = length(fit$opt$par), n_fixed_parameters = length(fixed),
                       n_children = length(unique(fit$data$mf$`(subject)`)), n_observations = nrow(fit$data$mf)), provenance = record)
  class(m) <- "amm_model"
  validate_model(m)
}

#' Fit one model
#'
#' @description Applies the uniform fitting procedure (see the top of `R/fit.R`) to one
#'   specification. Results are cached: calling again with the same specification, data
#'   and settings reads the stored result, and any change to one of the three refits.
#' @param panel Data frame in the format of [panel_columns()].
#' @param spec An `amm_spec` from [model_spec()] or [model_grid()].
#' @param settings From [fit_settings()].
#' @param cache_dir Folder for cached fits. `NULL` = no caching.
#' @param warm_start Optional `amm_model` of the same scope whose baseline rates are used as
#'   the first starting value (the no-covariate model, for a covariate model).
#' @param verbose Print progress.
#' @return An `amm_model` (see [load_model()]) whose `provenance` records every start, the
#'   optimiser path and each re-optimisation round with its log-likelihood.
#' @export
fit_model <- function(panel, spec, settings = fit_settings(), cache_dir = NULL, warm_start = NULL, verbose = TRUE) {
  if (!requireNamespace("msm", quietly = TRUE)) stop("Fitting needs the msm package.", call. = FALSE)
  panel <- validate_panel(panel); d <- panel_for_spec(panel, spec); s <- states()
  key <- NULL
  if (!is.null(cache_dir)) {
    if (!requireNamespace("digest", quietly = TRUE)) stop("Caching needs the digest package.", call. = FALSE)
    key <- digest::digest(list(unclass(spec), settings, digest::digest(d), if (!is.null(warm_start)) warm_start$log_q))
    f <- file.path(cache_dir, paste0(spec$model_id, "__", substr(key, 1, 12), ".json"))
    if (file.exists(f)) { if (verbose) message("cached: ", spec$model_id); return(load_model(path = f)) }
  }
  d$state_num <- as.integer(d$state)
  counts <- transition_counts(d); allowed <- counts > 0; allowed[s$absorbing, ] <- FALSE; diag(allowed) <- FALSE
  Q0 <- matrix(0, 9, 9); Q0[allowed] <- 0.01
  Q0 <- tryCatch(msm::crudeinits.msm(state_num ~ age_days, subject = child_id, data = d, qmatrix = Q0), error = function(e) Q0)
  Q0[!allowed] <- 0; diag(Q0) <- 0; diag(Q0) <- -rowSums(Q0)
  if (!is.null(warm_start)) { Qw <- intensity_matrix(warm_start); Qw[!allowed] <- 0; diag(Qw) <- 0; diag(Qw) <- -rowSums(Qw); Q0 <- unname(Qw) }
  form <- if (length(spec$covariates)) stats::as.formula(paste("~", paste(spec$covariates, collapse = " + "))) else NULL
  # covariate effects on rarely observed transitions are held at zero (hazard ratio 1)
  fixed <- integer(0)
  if (!is.null(form)) {
    tr <- which(t(allowed), arr.ind = TRUE); nt <- nrow(tr); kc <- ncol(stats::model.matrix(form, d)) - 1L
    rare <- which(counts[cbind(tr[, 2], tr[, 1])] < settings$min_events)
    fixed <- sort(as.integer(outer(rare, (seq_len(kc)) * nt, `+`)))
  }
  base <- list(formula = state_num ~ age_days, subject = quote(child_id), data = d, obstype = d$obstype, deathexact = match("D", s$all), method = "BFGS",
               control = list(fnscale = 4000, maxit = settings$maxit, reltol = settings$reltol, trace = 0))
  if (!is.null(form)) base$covariates <- form
  if (length(spec$breaks_days)) base$pci <- spec$breaks_days
  if (length(fixed)) base$fixedpars <- fixed
  try_fit <- function(args) {
    for (g in list(list(label = "analytic", use.deriv = TRUE), list(label = "numeric", use.deriv = FALSE), list(label = "numeric_pade", use.deriv = FALSE, analyticp = FALSE))) {
      lab <- g$label; g$label <- NULL
      r <- tryCatch(do.call(msm::msm, c(args, g)), error = function(e) NULL)
      if (!is.null(r)) return(list(fit = r, gradient = lab))
    }
    NULL
  }
  starts <- list(); best <- NULL
  for (i in seq_len(settings$n_starts)) {
    set.seed(spec_seed(spec$model_id, i)); Qi <- Q0
    if (i > 1) { off <- Qi > 0 & row(Qi) != col(Qi); Qi[off] <- Qi[off] * stats::runif(sum(off), 0.5, 2); diag(Qi) <- 0; diag(Qi) <- -rowSums(Qi) }
    r <- try_fit(c(base, list(qmatrix = Qi)))
    ll <- if (is.null(r)) NA_real_ else as.numeric(stats::logLik(r$fit))
    starts[[i]] <- list(start = i, seed = spec_seed(spec$model_id, i), gradient = if (is.null(r)) NA else r$gradient, log_likelihood = ll)
    if (verbose) message(sprintf("%s start %d: log-likelihood %s", spec$model_id, i, format(ll, nsmall = 2)))
    if (!is.null(r) && (is.null(best) || ll > as.numeric(stats::logLik(best)))) best <- r$fit
  }
  if (is.null(best)) stop("No start converged for ", spec$model_id, call. = FALSE)
  rounds <- list()
  if (settings$reoptimise) for (j in seq_len(settings$max_reopt_rounds)) {
    Qb <- as.matrix(best$Qmatrices$baseline); diag(Qb) <- 0; diag(Qb) <- -rowSums(Qb)
    tr <- which(t(Qb) != 0 & t(row(Qb) != col(Qb)), arr.ind = TRUE)
    ci <- lapply(stats::setNames(nm = best$qcmodel$covlabels), function(l) best$Qmatrices[[l]][cbind(tr[, 2], tr[, 1])])
    args <- c(base, list(qmatrix = Qb, use.deriv = FALSE)); if (length(ci)) args$covinits <- ci
    r <- tryCatch(do.call(msm::msm, args), error = function(e) NULL); if (is.null(r)) break
    gain <- as.numeric(stats::logLik(r)) - as.numeric(stats::logLik(best))
    rounds[[j]] <- list(round = j, log_likelihood = as.numeric(stats::logLik(r)), gain = gain)
    if (verbose) message(sprintf("%s re-optimisation %d: gain %.3f", spec$model_id, j, gain))
    if (gain > 0) best <- r
    if (gain < settings$reopt_tolerance) break
  }
  m <- model_from_msm(best, spec, fixed, list(procedure = "uniform (R/fit.R)", settings = settings, starts = starts, reoptimisation = rounds,
                                               msm_version = as.character(utils::packageVersion("msm")), cache_key = key))
  if (!is.null(cache_dir)) { dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE); write_model(m, f) }
  m
}

#' Fit a grid of models
#'
#' @description Fits every specification with the same procedure and settings. Within each
#'   scope the no-covariate constant-rate model is fitted first and warm-starts the others.
#' @param panel Data frame in the format of [panel_columns()].
#' @param grid List of `amm_spec` from [model_grid()].
#' @param settings From [fit_settings()].
#' @param cache_dir Folder for cached fits (strongly recommended: fits are slow).
#' @param verbose Print progress.
#' @return A named list of `amm_model`, one per specification. A specification that fails
#'   is returned as a character string holding the error message.
#' @export
fit_grid <- function(panel, grid, settings = fit_settings(), cache_dir = NULL, verbose = TRUE) {
  scope_of <- function(sp) sub("__.*$", "", sp$model_id); out <- list(); nulls <- list()
  ord <- order(vapply(grid, function(sp) length(sp$covariates) + 10 * length(sp$breaks_days), 0))
  for (sp in grid[ord]) {
    ws <- nulls[[scope_of(sp)]]
    out[[sp$model_id]] <- tryCatch(fit_model(panel, sp, settings, cache_dir, warm_start = if (length(sp$covariates)) ws else NULL, verbose = verbose), error = function(e) conditionMessage(e))
    if (!length(sp$covariates) && !length(sp$breaks_days) && inherits(out[[sp$model_id]], "amm_model")) nulls[[scope_of(sp)]] <- out[[sp$model_id]]
  }
  out[names(grid)]
}

#' Compare fitted models
#'
#' @param models List of `amm_model`.
#' @return A data frame sorted by AIC: `model_id`, `log_likelihood`, `n_parameters`, `AIC`,
#'   `delta_AIC` (difference from the best). AIC values are comparable only between models
#'   fitted to the same children, so the table also gives `n_children`.
#' @export
compare_models <- function(models) {
  models <- Filter(function(m) inherits(m, "amm_model"), models)
  d <- data.frame(model_id = vapply(models, function(m) m$model_id, ""), log_likelihood = vapply(models, function(m) m$fit$log_likelihood, 0),
                  n_parameters = vapply(models, function(m) as.numeric(m$fit$n_estimated_parameters), 0), AIC = vapply(models, function(m) m$fit$AIC, 0),
                  n_children = vapply(models, function(m) as.numeric(m$fit$n_children), 0), stringsAsFactors = FALSE)
  d <- d[order(d$AIC), ]; d$delta_AIC <- d$AIC - min(d$AIC); rownames(d) <- NULL
  d
}
