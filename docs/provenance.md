# Provenance

This file records where every shipped number comes from and how it was obtained. It is the honest counterpart of the uniform code: the code applies one procedure to every model, and this file says which steps each shipped parameter set actually went through.

## Where the files come from

| Shipped | Source | Export script |
|---|---|---|
| `inst/extdata/params/` | the fitted msm objects of the original analysis, best start of each model | `data-raw/export_parameters.R` |
| `inst/extdata/observed/` | aggregate tables computed from the analysis panel | `data-raw/export_tables.py` |
| `inst/extdata/published/` | results that needed the individual data | `data-raw/export_tables.py` |

The export scripts replaced the internal codes of the original analysis by the names used here. Each parameter file keeps the original identifier in `provenance.source_cell`.

## The procedure in the code

`R/fit.R` applies the same five steps to every specification: subset, restrict covariate effects on rare transitions, several starting values, re-optimisation with numeric gradients until the gain is small, export.

## What the original analysis did

The analysis grew in stages, and the steps were not applied to every model. The table gives the facts for the 86 shipped models. Each model's own record is in `models.csv` (`restarts_fitted`, `optimiser_path`, `reoptimised`, `log_likelihood_before_reoptimisation`) and in its JSON file.

| Scope | Rates | Shipped | Possible in the grid | Re-optimised |
|---|---|---|---|---|
| All children | constant | 32 | 32 | 6 |
| All children | change at 6 and 12 months | 22 | 32 | 21 |
| All children | change at 3, 6, 12 and 18 months | 8 | 32 | 8 |
| One stratum | constant, no covariates | 12 | 12 | 12 |
| One stratum | constant, all remaining covariates | 12 | 12 | 8 |

- **Models not fitted.** 34 age-varying covariate subsets were not fitted, because each takes days to weeks of computation. The paper says the age-varying subsets were fitted as far as the computation allowed.
- **Re-optimisation.** The first optimiser path (analytic gradients) stopped early on many models. A second pass with numeric gradients raised the log-likelihood by up to several hundred units. It was run on the models whose first pass used analytic gradients. Models whose first pass already used numeric gradients (31 of the 86) were not re-optimised. Where both exist for the same model, the second pass on a numeric first pass gained 2 to 11 log-likelihood units.
- **Starting values.** Three starts were run per model. For covariate models the warm start from the no-covariate model replaced the perturbed starting values, so the three starts of those models are the same fit. The uniform code perturbs after the warm start.
- **Stratum models with covariates** were refitted with a corrected version of the fitter after an error in how fixed parameters were passed. Only the corrected fits are shipped.
- **Bootstrap.** 148 replicates for the main model (two runs with different base seeds, 100 and 48) and 100 for the no-covariate model. No other model has bootstrap intervals.
- **Sensitivity refits** (leave-one-site-out, interactions, loss as censoring with and without weights, near-cut-off exclusion) were run for the main model only.
- **Software.** R 4.4.2 and 4.5.3, msm 1.8.2. The server environment is recorded in the original analysis archive.

## What this means for a reader

- Every shipped parameter set is the best fit found for that model, and `paper_check()` shows that this package reproduces the published quantities from it.
- AIC comparisons between a re-optimised and a not re-optimised model carry an uncertainty of a few log-likelihood units, as the 2 to 11 unit gains show.
- Refitting the whole grid with `fit_grid()` on the individual data would give uniformly treated estimates. That has not been done.
