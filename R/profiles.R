# profiles.R --- child profiles: the covariate values at which a model is evaluated.

#' Covariate levels known to a model
#'
#' @param model An `amm_model`.
#' @return A named list, one element per covariate in the model, each a character vector
#'   of levels with the reference level first.
#' @export
#' @examples
#' covariate_levels(load_model())$birth_category
covariate_levels <- function(model) {
  t <- model$terms[model$terms$variable != "age_band", , drop = FALSE]
  lapply(split(t, factor(t$variable, levels = unique(t$variable))), function(d) c(d$reference[1], d$level))
}

#' Build a child profile
#'
#' @description
#' A profile fixes some covariates at chosen levels and leaves the others at their
#' sample means. Leaving everything at the mean gives the average child of the analysed
#' cohort, which is the profile used for every "all children" number in the paper.
#' @param model An `amm_model`.
#' @param ... Named covariate levels, for example `site = "Tanzania"`,
#'   `birth_category = "term AGA"`. See [covariate_levels()]. Covariates not named stay at
#'   their sample means. A covariate that is not in the model is an error.
#' @return A named numeric vector with one value per non-age term of the model: 0 or 1 for
#'   terms of a covariate that was set, the sample proportion otherwise.
#' @export
#' @examples
#' m <- load_model()
#' child_profile(m, site = "Pakistan", sex = "female")
child_profile <- function(model, ...) {
  set <- list(...); t <- model$terms; keep <- t$variable != "age_band"
  x <- stats::setNames(t$mean[keep], colnames(model$beta)[keep]); lv <- covariate_levels(model)
  for (v in names(set)) {
    if (!v %in% names(lv)) stop("Covariate '", v, "' is not in model ", model$model_id, ". It has: ", paste(names(lv), collapse = ", "), call. = FALSE)
    if (!set[[v]] %in% lv[[v]]) stop("Level '", set[[v]], "' of ", v, " is unknown. Levels: ", paste(lv[[v]], collapse = ", "), call. = FALSE)
    idx <- which(t$variable[keep] == v); x[idx] <- as.numeric(t$level[keep][idx] == set[[v]])
  }
  x
}

#' All single-covariate profiles of a model
#'
#' @description The set used for the group comparisons of the paper: the average child,
#'   and each level of each covariate with the other covariates at their sample means.
#' @param model An `amm_model`.
#' @return A data frame with columns `profile_id` (`"mean"` or `"<covariate>=<level>"`),
#'   `variable`, `level`, and a list column `profile` (see [child_profile()]).
#' @export
profile_set <- function(model) {
  out <- data.frame(profile_id = "mean", variable = "", level = "", stringsAsFactors = FALSE); prof <- list(child_profile(model))
  lv <- covariate_levels(model)
  for (v in names(lv)) for (l in lv[[v]]) {
    out <- rbind(out, data.frame(profile_id = paste0(v, "=", l), variable = v, level = l, stringsAsFactors = FALSE))
    prof[[length(prof) + 1]] <- do.call(child_profile, c(list(model), stats::setNames(list(l), v)))
  }
  out$profile <- prof
  out
}
