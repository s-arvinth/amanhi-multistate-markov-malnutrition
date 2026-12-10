# AMANHI multistate Markov model of child undernutrition

A continuous-time Markov model of how children move between nutritional states from birth to 24 months, estimated from the AMANHI-ACT birth cohorts in Bangladesh, Pakistan and Tanzania. This repository is the place to understand the model, run it, check it, change it and extend it. It ships the fitted parameters of all 86 models of the analysis and an R package, `amanhimarkov`, that computes every result from them. Reproducing the paper is one section of the repository, kept apart from the model.

No child-level data are in this repository. See [section 11](#11-data-and-privacy).

## Contents

1. [What the model answers](#1-what-the-model-answers)
2. [The model](#2-the-model)
3. [Quick start](#3-quick-start)
4. [What you can compute](#4-what-you-can-compute)
5. [The models that ship](#5-the-models-that-ship)
6. [Changing the child, the rates and the parameters](#6-changing-the-child-the-rates-and-the-parameters)
7. [Extending the model and fitting your own data](#7-extending-the-model-and-fitting-your-own-data)
8. [Command line](#8-command-line)
9. [Figures](#9-figures)
10. [Reproducing the paper](#10-reproducing-the-paper)
11. [Data and privacy](#11-data-and-privacy)
12. [Repository layout and documentation](#12-repository-layout-and-documentation)
13. [Tests, citation and licence](#13-tests-citation-and-licence)

## 1. What the model answers

Prevalence of stunting, wasting and underweight at a given age says how many children are undernourished. It does not say how children move between states, how long they stay, or through which states combined deficits are reached. This model estimates those movements directly:

- how often children enter and leave each state (transition rates);
- where a child is likely to be at any later age (state probabilities);
- how long a stay in each state lasts;
- how many of the first 24 months a child is expected to spend undernourished;
- how all of these differ by site, sex, maternal education, season and birth category.

## 2. The model

<p align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/img/model_dark.png">
  <img alt="The nine-state model" src="docs/img/model_light.png" width="620">
</picture>
</p>

*The nine-state model. Boxes are the seven nutritional states and the two absorbing states. Dark arrows are the principal pathways and light arrows the other allowed transitions.*

A child is in one of seven nutritional states, defined by which WHO z-scores are at or below -2 SD: normal (N), underweight (U), stunted (S), wasted (W), and the combinations US, UW and USW. Death (D) and loss to follow-up (L) are absorbing states.

The rate of transition r for a child with characteristics x is

q<sub>r</sub>(x) = exp( &alpha;<sub>r</sub> + &Sigma;<sub>k</sub> &beta;<sub>rk</sub> (x<sub>k</sub> &minus; m<sub>k</sub>) )

where &alpha;<sub>r</sub> is the log rate for the average child, &beta;<sub>rk</sub> is the log hazard ratio of characteristic k on transition r, and m<sub>k</sub> is the sample mean of that characteristic. In the age-varying models the rates also change at fixed ages (6 and 12 months, or 3, 6, 12 and 18 months). The probability of each state at a later age follows from the matrix exponential of the rate matrix. The full specification is in [`docs/model.md`](docs/model.md).

## 3. Quick start

```r
# install.packages(c("expm", "jsonlite"))
# from the repository folder:
install.packages(".", repos = NULL, type = "source")
library(amanhimarkov)

project()                                   # the average child, main model
project(site = "Tanzania", birth_category = "term SGA")
```

```
Model:    pooled__constant__site-sex-edu-season-birth
Child:    average child
Start:    Normal at birth
Expected time undernourished in the first 24 months: 8.3 months
State at 24 months (%):
   N    U    S    W   US   UW  USW    D    L
48.2  1.8 26.2  1.4 14.4  2.1  2.7  2.3  0.9
```

Exact package versions are recorded in `renv.lock` (`renv::restore()`).

## 4. What you can compute

| Quantity | Function | Unit |
|---|---|---|
| Transition rates | `intensity_matrix()` | events per child-day or child-month |
| Probability of each state at an age | `transition_probability()`, `state_occupancy()` | proportion |
| Mean length of a stay | `sojourn_times()` | months |
| Next state after leaving a state | `next_state_probability()` | proportion |
| Expected time in each state | `expected_time_in_states()` | months |
| Expected time undernourished | `expected_time_undernourished()` | months |
| Hazard ratios | `hazard_ratios()`, `contrast_hazard_ratio()` | ratio |
| Time until a state is first reached | `first_passage_time()` | months |
| Confidence intervals | `bootstrap_interval()` | as the quantity |
| Everything for one child, in one call | `project()` | |

Every function documents the unit of each argument and return value (`?expected_time_undernourished`).

## 5. The models that ship

`list_models()` lists 86 fitted models, each a plain JSON file under `inst/extdata/params/models/`:

| Scope | Rates | Covariate sets | Models |
|---|---|---|---|
| All children | constant | every subset of the five covariates | 32 |
| All children | change at 6 and 12 months | 22 subsets | 22 |
| All children | change at 3, 6, 12 and 18 months | 8 subsets | 8 |
| One stratum (each site, sex, education level, birth category) | constant | none, and all remaining covariates | 24 |

The main model of the paper is `pooled__constant__site-sex-edu-season-birth` (`main_model_id()`). The code defines a uniform grid (`model_grid()`), and the same fitting procedure applies to every cell of it. The analysis fitted part of that grid, and not every fitted model went through every step. [`docs/provenance.md`](docs/provenance.md) states exactly which steps each shipped parameter set went through.

## 6. Changing the child, the rates and the parameters

```r
m <- load_model()
covariate_levels(m)                                           # what can be set
p <- child_profile(m, sex = "female", maternal_education = "more than 10 years")
expected_time_undernourished(m, profile = p)

m2 <- scale_transition(m, from = "N", to = "S", factor = 0.5)   # halve entry into stunting
expected_time_undernourished(m2)

write_model(m2, "my_model.json"); load_model(path = "my_model.json")
```

To use your own folder of parameter sets, set `options(amanhimarkov.params_dir = "<folder>")`. Details are in [`docs/parameters.md`](docs/parameters.md).

## 7. Extending the model and fitting your own data

A model specification says what is fitted: which covariates, which ages the rates change at, and which children. How it is fitted is the same for every specification.

```r
spec <- model_spec(c("site", "sex"), time_structure = c(120, 365), time_label = "age_4_12")
m <- fit_model(panel, spec, cache_dir = "cache")      # your data, format in panel_columns()

grid <- model_grid(time_structure = "constant", strata = "all")
fits <- fit_grid(panel, grid, cache_dir = "cache")
compare_models(fits)
```

Fits are cached. A fit is redone only when its specification, its data or the fitting settings change. Random seeds depend on the identity of the model, not on its position in the grid. To try the workflow without real data, `simulate_panel()` draws children from any model. See [`docs/usage.md`](docs/usage.md) and the numbered scripts in [`examples/`](examples).

## 8. Command line

```
exec/amm units                      units of every quantity
exec/amm models --time=constant     list models
exec/amm params                     parameters of a model
exec/amm run --site=Pakistan --sex=female --out=results
exec/amm fit --data=panel.csv --covariates=site,sex --cache=cache --out=model.json
exec/amm paper check                check the package against the published values
exec/amm paper tables               regenerate the tables behind the paper's figures
```

## 9. Figures

<img alt="Expected months undernourished by child characteristic" src="docs/img/Fig5_expected_time_undernourished.png" width="640">

*Expected months undernourished from birth to 24 months for a child normal at birth, by child characteristic, in the main model. Whiskers are 95% bootstrap intervals.*

Figures are drawn in Python from tables written by the R package. One drawing function per kind of plot serves both the paper figures and any model or child profile you choose, so your plots look like the paper's. Fira Sans is bundled in `figures/fonts`.

```
exec/amm paper tables
python figures/amm_figures.py            # all ported paper figures -> paper/figures
```

## 10. Reproducing the paper

`paper/` holds the fixed recipes of the paper and nothing else. `exec/amm paper check` recomputes the published quantities from the shipped parameters:

| Check | Values | Largest difference |
|---|---|---|
| State probabilities from normal at birth, all 86 models, 5 ages | 3,870 | 8 &times; 10<sup>&minus;16</sup> |
| Expected months undernourished, 56 constant-rate models | 56 | 6 &times; 10<sup>&minus;14</sup> |
| Mean length of stay, constant-rate models | 392 | 5 &times; 10<sup>&minus;14</sup> |

One quantity does not reproduce, by design: the expected time undernourished of the age-varying models. The value in the original analysis came from a routine that is not consistent with the model's own state probabilities. This package computes the exact value. The evidence and the effect on the reported numbers are in [`docs/known-issues.md`](docs/known-issues.md). See [`paper/README.md`](paper/README.md) for what is and is not yet ported.

## 11. Data and privacy

The individual-level AMANHI-ACT data are held under data-sharing agreements and are not in this repository, in its history, or in any file derived from a fitted object. What ships:

- fitted parameters of every model (numbers only);
- aggregate observed tables: counts of children by state, visit and site, and counts of observed transitions;
- results of analyses that needed the individual data: goodness of fit, bootstrap replicates and sensitivity refits.

The fitting code is complete and tested on simulated children, but it cannot be run on the real cohort without obtaining the data. See [`inst/extdata/README.md`](inst/extdata/README.md).

## 12. Repository layout and documentation

```
R/                 the package, one file per responsibility (docs/code-structure.md)
inst/extdata/      params/ (86 models), observed/ (aggregate counts), published/ (results needing the data)
exec/amm           command line
figures/           Python drawing code, house style, bundled fonts
paper/             the paper part: recipes, regenerated tables and figures
examples/          numbered, runnable scripts
tests/             testthat tests, fast and slow
data-raw/          the authors' export scripts (kept as a record, not runnable without the data)
docs/              model.md, parameters.md, usage.md, code-structure.md, provenance.md, known-issues.md
```

## 13. Tests, citation and licence

```r
testthat::test_local()                                  # fast tests, under a minute
Sys.setenv(AMM_SLOW_TESTS = "1"); testthat::test_local() # also fits a model to simulated children, about 10 minutes
```

Citation: to be added when the paper is published. Code is under the MIT licence (`LICENSE`).
