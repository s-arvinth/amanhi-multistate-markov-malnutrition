# states.R --- the state space of the model. Nothing here depends on fitted parameters.

#' State codes of the nine-state model
#'
#' @description
#' The seven nutritional states are the observed combinations of three deficits, each
#' defined as a WHO z-score at or below -2 SD: underweight (U, weight-for-age), stunted
#' (S, length-for-age) and wasted (W, weight-for-length). The combination stunted and
#' wasted without underweight was never observed and is not a state. `D` (died) and `L`
#' (lost to follow-up) are absorbing.
#'
#' @return A named list of character vectors (no units): `all` (9 codes, in the order
#'   used by every matrix in this package), `living` (7), `undernourished` (6),
#'   `absorbing` (2), and `names` (full names, named by code).
#' @export
#' @examples
#' states()$undernourished
states <- function() {
  all <- c("N", "U", "S", "W", "US", "UW", "USW", "D", "L")
  list(all = all, living = all[1:7], undernourished = all[2:7], absorbing = all[8:9],
       names = c(N = "Normal", U = "Underweight", S = "Stunted", W = "Wasted", US = "Underweight and stunted",
                 UW = "Underweight and wasted", USW = "Underweight, stunted and wasted", D = "Died", L = "Lost to follow-up"))
}

#' Days per month used throughout
#'
#' @description Ages are stored in days. One month is 30.44 days, so 24 months is 730 days.
#' @return A single number, days per month.
#' @export
days_per_month <- function() 30.44

#' Allowed transitions of the nine-state model
#'
#' @description
#' Every ordered pair of nutritional states is allowed except USW to W, which was never
#' observed and is fixed at zero. Death and loss can be entered from every nutritional
#' state and are never left.
#'
#' @return A 9 x 9 logical matrix with state codes as dimnames (no units). `TRUE` marks an
#'   allowed instantaneous transition from the row state to the column state.
#' @export
allowed_transitions <- function() {
  s <- states(); k <- length(s$all)
  A <- matrix(FALSE, k, k, dimnames = list(from = s$all, to = s$all))
  A[s$living, s$all] <- TRUE; diag(A) <- FALSE
  A["USW", "W"] <- FALSE
  A
}

#' Classify one measurement into a nutritional state
#'
#' @description A deficit is present when the z-score is at or below the cut-off (values
#'   exactly at the cut-off count as a deficit).
#' @param waz Weight-for-age z-score (SD units, WHO Child Growth Standards). Numeric vector.
#' @param haz Length-for-age z-score (SD units). Numeric vector, same length.
#' @param whz Weight-for-length z-score (SD units). Numeric vector, same length.
#' @param cutoff Cut-off in SD units. Default -2.
#' @return Character vector of state codes (`N`, `U`, `S`, `W`, `US`, `UW`, `USW`), `NA`
#'   where any z-score is missing, and `"SW"` for the unobserved stunted-and-wasted
#'   combination so that the caller can detect it.
#' @export
#' @examples
#' classify_state(waz = c(0, -2.5, -2.1), haz = c(0.3, -2, -1), whz = c(0, -1, -2.4))
classify_state <- function(waz, haz, whz, cutoff = -2) {
  u <- waz <= cutoff; s <- haz <= cutoff; w <- whz <= cutoff
  code <- paste0(ifelse(u, "U", ""), ifelse(s, "S", ""), ifelse(w, "W", ""))
  code[code == ""] <- "N"
  code[is.na(u) | is.na(s) | is.na(w)] <- NA_character_
  code
}
