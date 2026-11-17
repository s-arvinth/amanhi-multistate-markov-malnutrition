# inputs.R --- the input data format ("panel") and its checks. No data ship with the package.

#' Columns of the analysis panel
#'
#' @description The fitting functions take one data frame, one row per observation of a
#'   child. The individual-level AMANHI-ACT data are not public, so this describes the
#'   format for readers who obtain them or who bring their own cohort.
#' @return A data frame describing each column: `column`, `type`, `unit`, `meaning`.
#' @export
panel_columns <- function() {
  data.frame(
    column = c("child_id", "age_days", "state", "obstype", "site", "sex", "maternal_education", "season", "birth_category"),
    type = c("character", "numeric", "character", "integer", "factor", "factor", "factor", "factor", "factor"),
    unit = c("", "days since birth", "state code", "msm code", "", "", "", "", ""),
    meaning = c("child identifier", "age at the observation", "N, U, S, W, US, UW, USW, D or L (see states())",
                "1 = state seen at a visit (transition time unknown), 3 = exact time of entry (used for death)",
                "Bangladesh (reference), Pakistan, Tanzania", "male (reference), female", "none (reference), up to 10 years, more than 10 years",
                "season at the visit: dry (reference, November to April), wet (May to October)",
                "preterm SGA (reference), preterm AGA, term SGA, term AGA"),
    stringsAsFactors = FALSE)
}

#' Check a panel before fitting
#'
#' @param panel Data frame in the format of [panel_columns()].
#' @return The panel, sorted by child and age, with `state` as a factor over the nine
#'   states. Stops with a message naming the first problem found.
#' @export
validate_panel <- function(panel) {
  need <- c("child_id", "age_days", "state", "obstype")
  miss <- setdiff(need, names(panel)); if (length(miss)) stop("Panel lacks column(s): ", paste(miss, collapse = ", "), call. = FALSE)
  s <- states()
  if (!all(panel$state %in% s$all)) stop("Unknown state code(s): ", paste(setdiff(unique(panel$state), s$all), collapse = ", "), call. = FALSE)
  if (any(panel$age_days < 0 | !is.finite(panel$age_days))) stop("age_days must be finite and non-negative.", call. = FALSE)
  panel <- panel[order(panel$child_id, panel$age_days), ]
  dup <- duplicated(panel[, c("child_id", "age_days")]); if (any(dup)) stop("Two observations of one child at the same age (child ", panel$child_id[which(dup)[1]], ").", call. = FALSE)
  last <- !duplicated(panel$child_id, fromLast = TRUE)
  if (any(panel$state %in% s$absorbing & !last)) stop("An observation follows death or loss for at least one child.", call. = FALSE)
  panel$state <- factor(panel$state, levels = s$all)
  panel
}

#' Season of a visit
#'
#' @param date Visit date (`Date`).
#' @param wet_months Calendar months counted as wet. Default May to October.
#' @return Factor with levels `dry`, `wet`.
#' @export
season_of <- function(date, wet_months = 5:10) {
  m <- as.integer(format(date, "%m"))
  factor(ifelse(is.na(m), NA, ifelse(m %in% wet_months, "wet", "dry")), levels = c("dry", "wet"))
}

#' Count observed transitions between consecutive observations
#'
#' @param panel A validated panel.
#' @return A 9 x 9 integer matrix of counts (number of consecutive observation pairs of the
#'   same child), rows = earlier state, columns = later state.
#' @export
transition_counts <- function(panel) {
  panel <- validate_panel(panel); n <- nrow(panel); same <- panel$child_id[-1] == panel$child_id[-n]
  tab <- table(from = panel$state[-n][same], to = panel$state[-1][same])
  matrix(as.integer(tab), nrow(tab), dimnames = dimnames(tab))
}
