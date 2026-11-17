# specs.R --- model specifications and the uniform grid. A specification says WHAT is fitted;
# how it is fitted is the same for every specification (see fit.R).

#' Covariates available to the models
#' @return Character vector of the five covariate names, in the order used in model identifiers.
#' @export
covariate_names <- function() c("site", "sex", "maternal_education", "season", "birth_category")

#' Time structures available to the models
#' @return A named list: for each time structure, the ages in days at which transition
#'   rates are allowed to change (empty = constant rates).
#' @export
time_structures <- function() list(constant = numeric(0), age_6_12 = c(180, 365), age_3_6_12_18 = c(90, 180, 365, 545))

#' Specify one model
#'
#' @param covariates Character vector, any subset of [covariate_names()].
#' @param time_structure Name in [time_structures()], or a numeric vector of your own
#'   breakpoints in days (then give `time_label`).
#' @param stratifier,stratum Fit to one stratum only: covariate name and level. The
#'   stratifying covariate cannot also be a covariate. `NULL` = all children.
#' @param time_label Label used in the identifier for custom breakpoints.
#' @return An object of class `amm_spec`: list with `model_id`, `covariates`,
#'   `time_structure`, `breaks_days`, `stratifier`, `stratum`.
#' @export
#' @examples
#' model_spec(c("site", "sex"))$model_id
#' model_spec(character(0), time_structure = c(120, 365), time_label = "age_4_12")$model_id
model_spec <- function(covariates = character(0), time_structure = "constant", stratifier = NULL, stratum = NULL, time_label = NULL) {
  short <- c(site = "site", sex = "sex", maternal_education = "edu", season = "season", birth_category = "birth")
  bad <- setdiff(covariates, covariate_names()); if (length(bad)) stop("Unknown covariate(s): ", paste(bad, collapse = ", "), call. = FALSE)
  covariates <- intersect(covariate_names(), covariates)
  if (is.numeric(time_structure)) { breaks <- sort(time_structure); if (is.null(time_label)) stop("Give `time_label` for custom breakpoints.", call. = FALSE) }
  else { ts <- time_structures(); if (!time_structure %in% names(ts)) stop("Unknown time structure.", call. = FALSE); breaks <- ts[[time_structure]]; time_label <- time_structure }
  if (!is.null(stratifier) && stratifier %in% covariates) stop("The stratifying covariate cannot also be a covariate.", call. = FALSE)
  scope <- if (is.null(stratifier)) "pooled" else paste0(short[[stratifier]], "-", gsub("[^a-z0-9]+", "-", tolower(stratum)))
  structure(list(model_id = paste(scope, time_label, if (length(covariates)) paste(short[covariates], collapse = "-") else "none", sep = "__"),
                 covariates = covariates, time_structure = time_label, breaks_days = breaks, stratifier = stratifier, stratum = stratum), class = "amm_spec")
}

#' The uniform model grid
#'
#' @description
#' Every combination of: a scope (all children, or one stratum of one covariate), a time
#' structure, and a subset of the covariates (minus the stratifying covariate). The
#' default arguments give the full grid. The analysis of the paper fitted part of this
#' grid; `docs/provenance.md` lists which part.
#' @param time_structure Names in [time_structures()] to include.
#' @param covariate_subsets `"all"` (every subset, 32 for the pooled scope), `"none_and_full"`
#'   (no covariates and all available covariates), or a list of character vectors.
#' @param strata Named list: covariate name -> levels to fit separately. `NULL` = pooled only.
#'   `"all"` = every level of every covariate.
#' @return A list of `amm_spec` objects, named by `model_id`.
#' @export
#' @examples
#' length(model_grid(time_structure = "constant"))            # 32 pooled constant-rate models
#' length(model_grid(strata = "all", covariate_subsets = "none_and_full"))
model_grid <- function(time_structure = names(time_structures()), covariate_subsets = "all", strata = NULL) {
  all_levels <- list(site = c("Bangladesh", "Pakistan", "Tanzania"), sex = c("male", "female"), maternal_education = c("none", "up to 10 years", "more than 10 years"),
                     season = c("dry", "wet"), birth_category = c("preterm SGA", "preterm AGA", "term SGA", "term AGA"))
  if (identical(strata, "all")) strata <- all_levels[setdiff(names(all_levels), "season")]   # season varies within a child, so it cannot define a stratum of children
  scopes <- list(list(NULL, NULL)); for (v in names(strata)) for (l in strata[[v]]) scopes[[length(scopes) + 1]] <- list(v, l)
  out <- list()
  for (sc in scopes) {
    avail <- setdiff(covariate_names(), sc[[1]])
    subsets <- if (is.list(covariate_subsets)) covariate_subsets else if (covariate_subsets == "none_and_full") list(character(0), avail) else
      unlist(lapply(0:length(avail), function(k) utils::combn(avail, k, simplify = FALSE)), recursive = FALSE)
    for (ts in time_structure) for (cv in subsets) { s <- model_spec(cv, ts, sc[[1]], sc[[2]]); out[[s$model_id]] <- s }
  }
  out
}

#' Random seed of a specification
#'
#' @description The seed depends only on what the specification is (its identifier) and on
#'   the index of the starting value or bootstrap replicate, never on its position in a
#'   list. Adding or removing models therefore never changes the seed of another model.
#' @param model_id Model identifier.
#' @param index Integer index of the start or replicate (1, 2, ...).
#' @param base Base seed. Default 20260914, the seed of the original analysis.
#' @return A single integer seed.
#' @export
spec_seed <- function(model_id, index = 1L, base = 20260914L) {
  h <- sum(utf8ToInt(model_id) * seq_along(utf8ToInt(model_id))) %% 1000003L
  as.integer((base + 7919L * h + 1009L * as.integer(index)) %% .Machine$integer.max)
}
