# simulate.R --- simulate children from a model. Used to test the fitting code and to let
# readers try the full workflow without the individual-level data. Simulated children are
# not real children and must not be reported as data.

#' Simulate a cohort from a model
#'
#' @description Draws each child's covariates, starting state and full path through the
#'   states from the model, then records the state at the scheduled visits (transition
#'   times are hidden, as in the real data) and the exact time of death.
#' @param model An `amm_model`.
#' @param n_children Number of children.
#' @param visit_days Scheduled visit ages in days. Default 0, 90, 180, 365, 545, 730.
#' @param start_probability Named vector of probabilities of the state at birth. Default
#'   90% normal, 10% spread over underweight, stunted and wasted.
#' @param seed Random seed.
#' @return A data frame in the format of [panel_columns()]. Season is drawn once per child
#'   (in real data it changes between visits).
#' @export
#' @examples
#' p <- simulate_panel(load_model("pooled__constant__none"), n_children = 50, seed = 1)
#' head(p)
simulate_panel <- function(model, n_children, visit_days = c(0, 90, 180, 365, 545, 730),
                           start_probability = c(N = 0.90, U = 0.04, S = 0.04, W = 0.02), seed = 1L) {
  set.seed(seed); s <- states(); lv <- covariate_levels(model); out <- vector("list", n_children)
  for (i in seq_len(n_children)) {
    cov <- lapply(stats::setNames(nm = names(lv)), function(v) {
      t <- model$terms[model$terms$variable == v, ]; p <- c(max(0, 1 - sum(t$mean)), t$mean); sample(lv[[v]], 1, prob = p / sum(p)) })
    prof <- do.call(child_profile, c(list(model), cov))
    state <- sample(names(start_probability), 1, prob = start_probability); age <- 0; path_age <- 0; path_state <- state
    while (age < max(visit_days) && !state %in% s$absorbing) {
      b <- age_band(model, age); Q <- intensity_matrix(model, prof, b); rate <- -Q[state, state]
      nxt <- age + stats::rexp(1, rate); edge <- c(model$breaks_days[model$breaks_days > age], Inf)[1]
      if (nxt > edge) { age <- edge; next }                      # rates change at the breakpoint: redraw from there
      q <- Q[state, ]; q[state] <- 0; state <- sample(names(q), 1, prob = q / rate); age <- nxt
      path_age <- c(path_age, age); path_state <- c(path_state, state)
    }
    at <- function(a) path_state[findInterval(a, path_age)]
    end <- if (utils::tail(path_state, 1) %in% s$absorbing) utils::tail(path_age, 1) else Inf
    v <- visit_days[visit_days < end]; rows <- data.frame(child_id = sprintf("sim%05d", i), age_days = v, state = vapply(v, at, ""), obstype = 1L, stringsAsFactors = FALSE)
    if (is.finite(end) && end <= max(visit_days)) {
      last <- utils::tail(path_state, 1)
      # death is recorded at its exact time; loss is recorded at the next scheduled visit
      rows <- rbind(rows, data.frame(child_id = rows$child_id[1], age_days = if (last == "D") end else min(visit_days[visit_days >= end]), state = last, obstype = if (last == "D") 3L else 1L))
    }
    for (vn in names(cov)) rows[[vn]] <- factor(cov[[vn]], levels = lv[[vn]])
    out[[i]] <- rows
  }
  do.call(rbind, out)
}
