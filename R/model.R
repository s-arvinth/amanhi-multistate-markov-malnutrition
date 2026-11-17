# model.R --- the model itself: intensity matrix Q and transition probability matrix P.
#
# For transition r and a child with covariate vector x, in age band b,
#   q_r(x, b) = exp( log_q_r + sum_k beta_rk * (x_k - mean_k) ),
# where the age-band indicators are among the terms k. All rates are per day.

#' Number of age bands of a model
#' @param model An `amm_model`.
#' @return Integer: 1 for constant-rate models, number of breakpoints + 1 otherwise.
#' @export
n_age_bands <- function(model) length(model$breaks_days) + 1L

#' Age band that contains an age
#' @param model An `amm_model`.
#' @param age_days Age in days (numeric vector). A breakpoint belongs to the band that
#'   starts at it.
#' @return Integer vector of band indices, 1 = youngest.
#' @export
age_band <- function(model, age_days) findInterval(age_days, model$breaks_days) + 1L

# Internal: full term vector (profile values plus age-band indicators) for one band.
#' @noRd
term_vector <- function(model, profile, band) {
  t <- model$terms; x <- t$mean; keep <- t$variable != "age_band"
  if (!is.null(profile)) {
    if (length(profile) != sum(keep)) stop("Profile does not match the model. Build it with child_profile(model, ...).", call. = FALSE)
    x[keep] <- as.numeric(profile)
  }
  if (any(!keep)) {
    if (is.null(band)) stop("This model has age-varying rates: give `band` or `age_days`.", call. = FALSE)
    x[!keep] <- as.numeric(as.integer(t$level[!keep]) == band)
  }
  x
}

#' Transition intensity matrix Q
#'
#' @param model An `amm_model`.
#' @param profile Child profile from [child_profile()]. `NULL` = average child.
#' @param band Age band index (1 = youngest). Needed only for age-varying models. Use
#'   [age_band()] to get it from an age.
#' @param per Unit of time of the returned rates: `"day"` (the unit of the parameters) or
#'   `"month"` (multiplied by 30.44).
#' @return A 9 x 9 matrix of transition intensities (events per child-`per`), state codes
#'   as dimnames. Off-diagonal entries are rates, each diagonal entry is minus the sum of
#'   its row, and the rows of the absorbing states are zero.
#' @export
#' @examples
#' Q <- intensity_matrix(load_model(), per = "month")
#' round(Q["N", "S"], 3)   # entry into stunting from normal, per child-month
intensity_matrix <- function(model, profile = NULL, band = NULL, per = c("day", "month")) {
  per <- match.arg(per); s <- model$states
  if (length(model$breaks_days) == 0) band <- 1L
  eta <- model$log_q
  if (nrow(model$terms)) eta <- eta + as.numeric(model$beta %*% (term_vector(model, profile, band) - model$terms$mean))
  Q <- matrix(0, length(s), length(s), dimnames = list(from = s, to = s))
  Q[cbind(match(model$transitions$from, s), match(model$transitions$to, s))] <- exp(eta)
  diag(Q) <- -rowSums(Q)
  if (per == "month") Q <- Q * days_per_month()
  Q
}

# Internal: the pieces [start, end] cut at the model's breakpoints, with band index and length.
#' @noRd
age_pieces <- function(model, start_days, end_days) {
  cuts <- c(start_days, model$breaks_days[model$breaks_days > start_days & model$breaks_days < end_days], end_days)
  data.frame(from = utils::head(cuts, -1), to = cuts[-1], band = age_band(model, utils::head(cuts, -1)), length = diff(cuts))
}

#' Transition probability matrix P between two ages
#'
#' @param model An `amm_model`.
#' @param end_days Age at the end of the interval, in days.
#' @param start_days Age at the start of the interval, in days. Default 0 (birth).
#' @param profile Child profile from [child_profile()]. `NULL` = average child.
#' @return A 9 x 9 matrix of probabilities (no unit): entry `[i, j]` is the probability of
#'   being in state `j` at `end_days` for a child in state `i` at `start_days`. Rows sum to 1.
#' @export
#' @examples
#' P <- transition_probability(load_model(), end_days = 730)
#' round(100 * P["N", ], 1)   # where a child normal at birth is at 24 months, in percent
transition_probability <- function(model, end_days, start_days = 0, profile = NULL) {
  stopifnot(length(end_days) == 1, end_days >= start_days)
  s <- model$states; P <- diag(length(s)); dimnames(P) <- list(from = s, to = s)
  if (end_days == start_days) return(P)
  pc <- age_pieces(model, start_days, end_days)
  for (i in seq_len(nrow(pc))) P <- P %*% expm::expm(intensity_matrix(model, profile, pc$band[i]) * pc$length[i])
  dimnames(P) <- list(from = s, to = s)
  P
}

#' Change one or more transition rates of a model
#'
#' @description Multiplies chosen baseline intensities by a factor and returns a new model.
#'   Use it for "what if this rate were halved" calculations. The result is not a fitted
#'   model: its log-likelihood no longer applies and is set to `NA`.
#' @param model An `amm_model`.
#' @param from,to State codes of the transitions to change (vectors of equal length).
#' @param factor Multiplier of the intensity (no unit), recycled.
#' @return A new `amm_model` with `model_id` suffixed by `"+modified"`.
#' @export
#' @examples
#' m2 <- scale_transition(load_model(), from = "N", to = "S", factor = 0.5)
scale_transition <- function(model, from, to, factor) {
  idx <- match(paste(from, to), paste(model$transitions$from, model$transitions$to))
  if (anyNA(idx)) stop("Transition not in the model: ", paste(from[is.na(idx)], to[is.na(idx)], sep = "->", collapse = ", "), call. = FALSE)
  model$log_q[idx] <- model$log_q[idx] + log(factor)
  model$model_id <- paste0(sub("\\+modified$", "", model$model_id), "+modified")
  model$fit$log_likelihood <- NA; model$fit$AIC <- NA
  model
}
