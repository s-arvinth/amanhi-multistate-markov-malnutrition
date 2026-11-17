# cli.R --- the command line. `exec/amm` calls cli_main(). Every command is a thin wrapper
# around an exported function, so anything done here can also be done from R.

#' Command-line entry point
#'
#' @description Commands:
#'   * `units` units of every quantity;
#'   * `models [--scope=] [--time=]` list models;
#'   * `params [--model=]` print the parameters of a model as monthly rates and hazard ratios;
#'   * `run [--model=] [--<covariate>=<level> ...] [--start=N] [--months=24] [--out=dir]`
#'     project one kind of child (see [project()]); `--out` writes the tables as CSV;
#'   * `fit --data=panel.csv [--covariates=a,b] [--time=constant] [--cache=dir] [--out=file]`
#'     fit one model to your own panel;
#'   * `paper tables|check [--out=dir]` regenerate the tables behind the paper's figures
#'     from the parameters, or check them against the published values.
#' @param args Character vector of command-line arguments.
#' @return Invisibly, the object the command produced. Called for its printed output.
#' @export
cli_main <- function(args = commandArgs(trailingOnly = TRUE)) {
  opt <- list(); pos <- character(0)
  for (a in args) if (grepl("^--", a)) { kv <- strsplit(sub("^--", "", a), "=", fixed = TRUE)[[1]]; opt[[kv[1]]] <- if (length(kv) > 1) paste(kv[-1], collapse = "=") else TRUE } else pos <- c(pos, a)
  cmd <- if (length(pos)) pos[1] else "help"
  model <- function() load_model(if (is.null(opt$model)) main_model_id() else opt$model)
  switch(cmd,
    units = { cat("ages, breakpoints, horizons     days (1 month = 30.44 days; 24 months = 730 days)\n",
                  "parameters (log_q)             log of events per child-day\n",
                  "rates in output                events per child-month unless a column says per day\n",
                  "probabilities                  proportions between 0 and 1\n",
                  "time in states, sojourn        months (and days)\n",
                  "hazard ratios                  ratios of rates, no unit\n", sep = ""); invisible(NULL) },
    models = { x <- list_models(opt$scope, opt$time); print(x[, c("model_id", "time_structure", "n_children", "log_likelihood", "AIC", "reoptimised")], row.names = FALSE); invisible(x) },
    params = { m <- model(); print(m); cat("\nTransition rates per child-month (average child", if (n_age_bands(m) > 1) ", youngest age band", "):\n", sep = "")
               print(round(intensity_matrix(m, band = 1, per = "month"), 4)); h <- hazard_ratios(m, reportable_only = TRUE)
               if (nrow(h)) { cat("\nReportable hazard ratios:", nrow(h), "of", nrow(hazard_ratios(m)), "\n"); print(utils::head(h[order(-abs(h$log_hazard_ratio)), 1:6], 15), row.names = FALSE) }
               invisible(m) },
    run = { m <- model(); set <- opt[intersect(names(opt), m$covariates)]
            p <- do.call(project, c(list(model = m), set, list(start = if (is.null(opt$start)) "N" else opt$start, horizon_months = if (is.null(opt$months)) 24 else as.numeric(opt$months))))
            print(p)
            if (!is.null(opt$out)) { dir.create(opt$out, recursive = TRUE, showWarnings = FALSE)
              for (n in c("occupancy", "time_in_states", "sojourn", "rates_per_month")) utils::write.csv(p[[n]], file.path(opt$out, paste0(n, ".csv")), row.names = FALSE)
              cat("tables written to", opt$out, "\n") }
            invisible(p) },
    fit = { if (is.null(opt$data)) stop("fit needs --data=<panel.csv> (format: see panel_columns()).", call. = FALSE)
            panel <- utils::read.csv(opt$data, stringsAsFactors = TRUE); panel$child_id <- as.character(panel$child_id); panel$state <- as.character(panel$state)
            spec <- model_spec(if (is.null(opt$covariates)) character(0) else strsplit(opt$covariates, ",")[[1]], if (is.null(opt$time)) "constant" else opt$time)
            m <- fit_model(panel, spec, cache_dir = opt$cache); print(m)
            if (!is.null(opt$out)) { write_model(m, opt$out); cat("parameters written to", opt$out, "\n") }
            invisible(m) },
    paper = { sub <- if (length(pos) > 1) pos[2] else "check"
              if (sub == "tables") { out <- if (is.null(opt$out)) "paper/tables" else opt$out; f <- paper_tables(out); cat(length(f), "tables written to", out, "\n"); invisible(f) }
              else { r <- paper_check(); print(r, row.names = FALSE); invisible(r) } },
    { cat("usage: amm <command> [options]\n  units | models | params | run | fit | paper tables | paper check\nSee docs/usage.md.\n"); invisible(NULL) })
}
