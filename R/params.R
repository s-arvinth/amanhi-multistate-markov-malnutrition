# params.R --- reading, validating and writing parameter sets. A parameter set is one JSON
# file holding everything needed to compute any quantity of one fitted model. It holds no data.

#' Folder that holds the parameter sets
#'
#' @description By default the folder shipped with the package. Set
#'   `options(amanhimarkov.params_dir = "<folder>")` to use your own folder with the same
#'   layout (`models.csv` and `models/<model_id>.json`).
#' @return A single character string, the folder path.
#' @export
params_dir <- function() {
  getOption("amanhimarkov.params_dir", system.file("extdata", "params", package = "amanhimarkov"))
}

#' Identifier of the main model of the paper
#'
#' @return A single character string: the pooled constant-rate model with site, sex,
#'   maternal education, season and birth category.
#' @export
main_model_id <- function() "pooled__constant__site-sex-edu-season-birth"

#' List the available models
#'
#' @param scope Optional filter: `"pooled"` or `"stratum"`.
#' @param time_structure Optional filter: `"constant"`, `"age_6_12"` (rates change at 6
#'   and 12 months) or `"age_3_6_12_18"`.
#' @return A data frame with one row per model: `model_id`, `scope`, `stratifier`,
#'   `stratum`, `time_structure`, `covariates`, `n_covariates`, `log_likelihood`
#'   (natural-log units), `AIC`, parameter counts, `n_children`, `n_observations`
#'   (measured visits plus absorbing entries), and the fitting record (`restarts_fitted`,
#'   `optimiser_path`, `reoptimised`, `log_likelihood_before_reoptimisation`).
#' @export
#' @examples
#' head(list_models(time_structure = "constant")[, c("model_id", "AIC")])
list_models <- function(scope = NULL, time_structure = NULL) {
  x <- utils::read.csv(file.path(params_dir(), "models.csv"), stringsAsFactors = FALSE, na.strings = "NA")
  if (!is.null(scope)) x <- x[x$scope %in% scope, ]
  if (!is.null(time_structure)) x <- x[x$time_structure %in% time_structure, ]
  rownames(x) <- NULL
  x
}

#' Load one model
#'
#' @param model_id Model identifier (see [list_models()]). Default: the main model.
#' @param path Optional path to a JSON parameter file. Overrides `model_id`.
#' @return An object of class `amm_model`: a list with
#'   * `model_id`, `scope`, `stratifier`, `stratum`, `time_structure`, `covariates`;
#'   * `states` (9 codes) and `transitions` (data frame `from`, `to`, in parameter order);
#'   * `log_q` log transition intensities **per day** with every term at its sample mean;
#'   * `terms` data frame, one row per covariate term (`variable`, `level`, `reference`,
#'     `mean` = sample mean of the 0/1 indicator, i.e. a proportion);
#'   * `beta` matrix (transitions x terms) of log hazard ratios, and `estimated`, a
#'     logical matrix of the same shape (`FALSE` = held at zero because the transition was
#'     too rare for the effect to be estimated);
#'   * `breaks_days` ages in days at which rates change (empty for constant-rate models);
#'   * `fit` and `provenance` lists.
#' @export
#' @examples
#' m <- load_model()
#' m
load_model <- function(model_id = main_model_id(), path = NULL) {
  if (is.null(path)) path <- file.path(params_dir(), "models", paste0(model_id, ".json"))
  if (!file.exists(path)) stop("No parameter file for model '", model_id, "'. See list_models().", call. = FALSE)
  j <- jsonlite::fromJSON(path, simplifyVector = TRUE, simplifyDataFrame = FALSE)
  tr <- data.frame(from = unlist(j$transitions$from), to = unlist(j$transitions$to), stringsAsFactors = FALSE)
  nt <- nrow(tr); terms <- j$terms; k <- length(terms)
  term_df <- data.frame(variable = vapply(terms, function(t) t$variable, ""), level = vapply(terms, function(t) as.character(t$level), ""),
                        reference = vapply(terms, function(t) as.character(t$reference), ""), mean = vapply(terms, function(t) t$mean, 0), stringsAsFactors = FALSE)
  beta <- matrix(0, nt, k); est <- matrix(TRUE, nt, k)
  for (i in seq_len(k)) { beta[, i] <- as.numeric(terms[[i]]$log_hazard_ratio); est[, i] <- as.logical(terms[[i]]$estimated) }
  nm <- if (k) paste(term_df$variable, term_df$level, sep = "=") else character(0)
  dimnames(beta) <- dimnames(est) <- list(paste(tr$from, tr$to, sep = "->"), nm)
  m <- list(model_id = j$model_id, scope = j$scope, stratifier = j$stratifier, stratum = j$stratum, time_structure = j$time_structure,
            covariates = as.character(unlist(j$covariates)), states = as.character(unlist(j$states)), transitions = tr,
            log_q = as.numeric(unlist(j$log_baseline_intensity)), terms = term_df, beta = beta, estimated = est,
            breaks_days = as.numeric(unlist(j$age_breakpoints_days)), fit = j$fit, provenance = j$provenance)
  class(m) <- "amm_model"
  validate_model(m)
}

#' Check that a model object is internally consistent
#'
#' @param model An `amm_model`.
#' @return The model, invisibly unchanged. Stops with a message if a check fails.
#' @export
validate_model <- function(model) {
  s <- states()$all; A <- allowed_transitions()
  stopifnot(identical(model$states, s), length(model$log_q) == nrow(model$transitions), all(is.finite(model$log_q)),
            nrow(model$beta) == nrow(model$transitions), ncol(model$beta) == nrow(model$terms), all(is.finite(model$beta)))
  ok <- A[cbind(match(model$transitions$from, s), match(model$transitions$to, s))]
  if (!all(ok)) stop("Parameter set contains a transition that the model does not allow.", call. = FALSE)
  nb <- sum(model$terms$variable == "age_band")
  if (nb != length(model$breaks_days)) stop("Number of age-band terms does not match the number of breakpoints.", call. = FALSE)
  model
}

#' @export
print.amm_model <- function(x, ...) {
  cat("Multistate model:", x$model_id, "\n")
  cat("  scope:          ", x$scope, if (!is.null(x$stratum)) paste0("(", x$stratifier, " = ", x$stratum, ")"), "\n")
  cat("  rates:          ", if (length(x$breaks_days)) paste("change at", paste(round(x$breaks_days / days_per_month()), collapse = ", "), "months") else "constant over age", "\n")
  cat("  covariates:     ", if (length(x$covariates)) paste(x$covariates, collapse = ", ") else "none", "\n")
  cat("  transitions:    ", nrow(x$transitions), "\n")
  cat("  log-likelihood: ", format(x$fit$log_likelihood, nsmall = 1), " AIC:", format(x$fit$AIC, nsmall = 1), "\n")
  cat("  children:       ", x$fit$n_children, "\n")
  invisible(x)
}

#' Write a model to a JSON parameter file
#'
#' @description Use this to save a model you changed or fitted yourself, so that it can be
#'   loaded again with [load_model()]. Numbers are written with 17 significant digits.
#' @param model An `amm_model`.
#' @param path File to write.
#' @return `path`, invisibly.
#' @export
write_model <- function(model, path) {
  validate_model(model)
  terms <- lapply(seq_len(nrow(model$terms)), function(i) list(variable = model$terms$variable[i], level = model$terms$level[i], reference = model$terms$reference[i],
                                                               mean = model$terms$mean[i], log_hazard_ratio = unname(model$beta[, i]), estimated = unname(model$estimated[, i])))
  obj <- list(model_id = model$model_id, scope = model$scope, stratifier = model$stratifier, stratum = model$stratum, time_structure = model$time_structure,
              age_breakpoints_days = model$breaks_days, covariates = model$covariates, time_unit = "day", states = model$states,
              transitions = list(from = model$transitions$from, to = model$transitions$to), log_baseline_intensity = model$log_q, terms = terms,
              fit = model$fit, provenance = model$provenance)
  writeLines(jsonlite::toJSON(obj, auto_unbox = TRUE, digits = I(17), pretty = TRUE, null = "null"), path)
  invisible(path)
}
