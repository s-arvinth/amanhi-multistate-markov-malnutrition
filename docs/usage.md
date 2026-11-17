# Usage

## Install

```r
install.packages(c("expm", "jsonlite"))
install.packages(".", repos = NULL, type = "source")     # from the repository folder
# for fitting and its tests: install.packages(c("msm", "digest", "testthat"))
```

`renv.lock` records the versions used. `renv::restore()` installs exactly those.

## From R

```r
library(amanhimarkov)
list_models(time_structure = "constant")
m <- load_model()                               # main model
project(m, site = "Pakistan")                   # one call
state_occupancy(m, ages_months = c(6, 12, 24))
expected_time_undernourished(m, profile = child_profile(m, birth_category = "term AGA"))
hazard_ratios(m, reportable_only = TRUE)
bootstrap_interval(bootstrap_replicates(), "months_undernourished_from_N")
```

`project()` takes a model or its identifier, any covariate levels, the state at birth (`start`), and the horizon in months.

## From the command line

`exec/amm <command>` works from the repository folder without installing the package.

| Command | Does |
|---|---|
| `units` | prints the unit of every quantity |
| `models [--scope=pooled] [--time=constant]` | lists models |
| `params [--model=<id>]` | prints rates and the largest reportable hazard ratios |
| `run [--model=<id>] [--<covariate>=<level>] [--start=N] [--months=24] [--out=dir]` | projects one child, optionally writing CSV tables |
| `fit --data=panel.csv [--covariates=a,b] [--time=constant] [--cache=dir] [--out=file.json]` | fits one model to your panel |
| `paper check` | checks the package against the published values |
| `paper tables [--out=dir]` | regenerates the tables behind the paper's figures |

## Your own data

`panel_columns()` describes the input: one row per observation of a child, with `child_id`, `age_days`, `state`, `obstype` and the covariates. `validate_panel()` checks it. Then `fit_model()` or `fit_grid()`.

Fitting settings are in `fit_settings()`: number of starting values, the minimum number of observed transitions for a covariate effect to be estimated, optimiser tolerance, and the re-optimisation rule. They are part of the cache key.

## Scenarios

- Another kind of child: `child_profile()`.
- Another rate: `scale_transition()`.
- Another specification: `model_spec()` with any covariate subset, any breakpoints, any stratum.
- A grid of specifications: `model_grid()`.

## Sensitivity analyses

`leave_one_site_out()`, `loss_as_censoring()`, `exclude_near_cutoff()` and `bootstrap_refit()` take any specification. `compare_refit()` tabulates the change in the main quantities.

## Figures

```
exec/amm paper tables
python figures/amm_figures.py [fig2 fig3 fig5 fig6 figS3_2] [--tables=dir] [--out=dir]
```

Needs Python with matplotlib, numpy and pandas. The drawing functions (`draw_occupancy`, `draw_months_undernourished`, `draw_hazard_ratios`, `draw_observed_expected`, `draw_state_diagram`) take a matplotlib axis and a table, so they can be used for any model: write tables with `exec/amm run --out=dir` or from R, then call the function.

To write figures without their white background, add `--transparent`.
