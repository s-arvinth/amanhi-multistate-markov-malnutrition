# observed.R --- aggregate observed data and published result tables shipped with the package.
# These are counts and summaries only. No table has one row per child.

#' List the shipped tables
#'
#' @param set `"observed"` (aggregate counts from the cohort) or `"published"` (results of
#'   analyses that need the individual-level data: goodness of fit, bootstrap replicates,
#'   sensitivity refits, and the reference values computed with msm).
#' @return Character vector of table names, usable in [read_table()].
#' @export
#' @examples
#' list_tables("observed")
list_tables <- function(set = c("observed", "published")) {
  set <- match.arg(set); d <- system.file("extdata", set, package = "amanhimarkov")
  sub("\\.csv$", "", list.files(d, pattern = "\\.csv$", recursive = TRUE))
}

#' Read one shipped table
#'
#' @param name Table name from [list_tables()], for example `"transition_counts"` or
#'   `"bootstrap/main_model_intervals"`.
#' @param set `"observed"` or `"published"`. Guessed from the name if omitted.
#' @return A data frame. Column meanings and units are in `inst/extdata/README.md`.
#' @export
#' @examples
#' read_table("state_by_round")
read_table <- function(name, set = NULL) {
  if (is.null(set)) set <- if (name %in% list_tables("observed")) "observed" else "published"
  f <- system.file("extdata", set, paste0(name, ".csv"), package = "amanhimarkov")
  if (!nzchar(f)) stop("No table '", name, "'. See list_tables().", call. = FALSE)
  utils::read.csv(f, stringsAsFactors = FALSE, check.names = FALSE)
}

#' Observed and model-expected prevalence of each state at each visit
#'
#' @description The goodness-of-fit comparison of the paper. The expected counts were
#'   computed with the individual-level data (they depend on each child's observed starting
#'   state and visit ages), so they are shipped, not recomputed.
#' @param model_id Model identifier. Default: the main model.
#' @return A data frame: `t_days` (age, days), `state`, `observed_n`, `expected_n` (children),
#'   `observed_pct`, `expected_pct` (percent of children observed at that age),
#'   `diff_pct_points` (percentage points).
#' @export
observed_vs_expected <- function(model_id = main_model_id()) {
  d <- read_table("goodness_of_fit/prevalence_observed_expected", "published")
  d <- d[d$model_id == model_id, c("t_days", "state", "observed_n", "expected_n", "observed_pct", "expected_pct", "diff_pct_points")]
  if (!nrow(d)) stop("No goodness-of-fit table for model ", model_id, call. = FALSE)
  rownames(d) <- NULL; d
}
