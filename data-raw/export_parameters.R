# data-raw/export_parameters.R
#
# Authors' export script. It reads the fitted msm objects of the original analysis
# (which embed the child-level data and are therefore NOT in this repository) and
# writes, for every model, a plain JSON parameter file that contains no data.
#
# Readers cannot run this script (they do not have the fit objects). It is kept so
# that the origin of every file under inst/extdata/params/ is on record.
#
# Run from the original analysis folder `pipeline/`:
#   Rscript <repo>/data-raw/export_parameters.R <repo>
suppressPackageStartupMessages({ library(msm); library(jsonlite) })
repo <- commandArgs(trailingOnly = TRUE)[1]
out_dir <- file.path(repo, "inst", "extdata", "params")
inv <- read.csv("outputs/analysis/A01_inventory/cells_inventory.csv", stringsAsFactors = FALSE)
restarts <- table(inv$spec_key)
inv <- inv[inv$best_restart & inv$usable, ]

VAR <- c(SITE = "site", baby_sex = "sex", medu_cat = "maternal_education", season = "season", BIRTH_CAT = "birth_category")
LEV <- list(site = c(Bangladesh = "Bangladesh", Pakistan = "Pakistan", Tanzania = "Tanzania"),
            sex = c(`1` = "male", `2` = "female"),
            maternal_education = c(`No Education` = "none", `Upto 10 Years` = "up to 10 years", `10+ years` = "more than 10 years"),
            season = c(dry = "dry", wet = "wet"),
            birth_category = c(`PT+SGA` = "preterm SGA", `PT+AGA` = "preterm AGA", `TRM+SGA` = "term SGA", `TRM+AGA` = "term AGA"))
SHORT <- c(site = "site", sex = "sex", maternal_education = "edu", season = "season", birth_category = "birth")
FAMILY <- c(homogeneous = "constant", pci_6_12 = "age_6_12", pci_3_6_12_18 = "age_3_6_12_18")
slug <- function(x) gsub("[^a-z0-9]+", "-", tolower(x))

index <- list()
for (i in seq_len(nrow(inv))) {
  m <- inv[i, ]; r <- readRDS(m$path); fit <- r$fit
  labels <- c("N", "U", "S", "W", "US", "UW", "USW", "D", "L")[seq_len(fit$qmodel$nstates)]
  stopifnot(fit$qmodel$nstates == 9)
  im <- fit$qmodel$imatrix; w <- which(t(im) == 1, arr.ind = TRUE)     # row-major = msm parameter order
  from <- w[, 2]; to <- w[, 1]; ntr <- length(from)
  logq <- fit$Qmatrices$logbaseline[cbind(from, to)]
  covs_raw <- if (is.na(m$covariates) || m$covariates == "") character(0) else strsplit(m$covariates, "+", fixed = TRUE)[[1]]
  covs <- unname(VAR[covs_raw])
  # which parameters were held fixed (rare transitions whose covariate effects are not estimable)
  fixed <- r$fixedpars; if (is.null(fixed)) fixed <- integer(0)
  terms <- list(); covlabels <- fit$qcmodel$covlabels; k <- 0
  for (lab in covlabels) {
    k <- k + 1
    beta <- fit$Qmatrices[[lab]][cbind(from, to)]
    est <- !((k * ntr + seq_len(ntr)) %in% fixed)
    if (startsWith(lab, "timeperiod")) {
      variable <- "age_band"; level <- as.character(match(sub("^timeperiod", "", lab), levels(fit$data$mf$timeperiod))); reference <- "1"
    } else {
      v <- names(VAR)[sapply(names(VAR), function(n) startsWith(lab, n))][1]; variable <- VAR[[v]]
      if (lab == v) { level <- "female"; reference <- "male" }      # sex is coded 1 = male, 2 = female; effect is per unit
      else { rawlev <- sub(paste0("^", v), "", lab); level <- LEV[[variable]][[rawlev]]; reference <- LEV[[variable]][[1]] }
    }
    mean_k <- unname(fit$qcmodel$covmeans[lab]); if (lab == "baby_sex") mean_k <- mean_k - 1
    terms[[k]] <- list(variable = variable, level = level, reference = reference, mean = mean_k,
                       log_hazard_ratio = unname(beta), estimated = est)
  }
  family <- FAMILY[[m$pci_name]]
  scope <- if (m$fit_mode == "pooled") "pooled" else paste0(SHORT[[VAR[[m$stratifier]]]], "-", slug(LEV[[VAR[[m$stratifier]]]][[as.character(m$stratum)]]))
  id <- paste(scope, family, if (length(covs)) paste(SHORT[covs], collapse = "-") else "none", sep = "__")
  obj <- list(
    model_id = id, scope = if (m$fit_mode == "pooled") "pooled" else "stratum",
    stratifier = if (m$fit_mode == "pooled") NULL else VAR[[m$stratifier]],
    stratum = if (m$fit_mode == "pooled") NULL else LEV[[VAR[[m$stratifier]]]][[as.character(m$stratum)]],
    time_structure = family, age_breakpoints_days = if (is.null(fit$pci)) numeric(0) else as.numeric(fit$pci),
    covariates = covs, time_unit = "day", states = labels,
    transitions = list(from = labels[from], to = labels[to]),
    log_baseline_intensity = unname(logq),
    baseline_note = "log transition intensity per day with every covariate term at its sample mean (and, for age-varying models, the age-band indicators at their sample means)",
    terms = terms,
    fit = list(log_likelihood = m$loglik, AIC = m$AIC, n_estimated_parameters = m$n_opt_params, n_fixed_parameters = m$n_fixed,
               n_children = m$n_kids_used, n_observations = m$n_rows_used, hessian_positive_definite = isTRUE(m$hessian_pd)),
    provenance = list(source_cell = m$cell_id, restarts_fitted = unname(as.integer(restarts[[m$spec_key]])), optimiser_path = m$method_used,
                      reoptimised = isTRUE(m$polished), log_likelihood_before_reoptimisation = if (isTRUE(m$polished)) m$loglik_unpolished else NULL,
                      fitter_version = m$fitter, msm_version = as.character(packageVersion("msm")), status = m$status))
  writeLines(toJSON(obj, auto_unbox = TRUE, digits = I(17), pretty = TRUE, null = "null"), file.path(out_dir, "models", paste0(id, ".json")))
  index[[i]] <- data.frame(model_id = id, scope = obj$scope, stratifier = m$stratifier, stratum = as.character(m$stratum), time_structure = family,
                           covariates = paste(covs, collapse = "+"), n_covariates = length(covs), log_likelihood = m$loglik, AIC = m$AIC,
                           n_estimated_parameters = m$n_opt_params, n_fixed_parameters = m$n_fixed, n_children = m$n_kids_used, n_observations = m$n_rows_used,
                           restarts_fitted = obj$provenance$restarts_fitted, optimiser_path = m$method_used, reoptimised = isTRUE(m$polished),
                           log_likelihood_before_reoptimisation = m$loglik_unpolished, fitter_version = m$fitter, source_cell = m$cell_id, stringsAsFactors = FALSE)
}
idx <- do.call(rbind, index)
idx$stratifier <- ifelse(is.na(idx$stratifier), "", unname(VAR[idx$stratifier])); idx$stratum[is.na(idx$stratum)] <- ""
stopifnot(!anyDuplicated(idx$model_id))
write.csv(idx, file.path(out_dir, "models.csv"), row.names = FALSE)
cat("exported", nrow(idx), "models to", out_dir, "\n")
