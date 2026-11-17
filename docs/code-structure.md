# Code structure

One file per responsibility. Nothing outside `R/paper.R` knows what the paper contains.

| File | Responsibility |
|---|---|
| `R/states.R` | the state space, allowed transitions, classification of a measurement |
| `R/params.R` | reading, validating and writing parameter sets |
| `R/inputs.R` | the input data format and its checks |
| `R/profiles.R` | child profiles (covariate values at which a model is evaluated) |
| `R/model.R` | rate matrix Q, transition probabilities P, changing a rate |
| `R/metrics.R` | derived quantities: occupancy, sojourn, time in states, hazard ratios, first passage |
| `R/project.R` | `project()`, the one-call interface |
| `R/specs.R` | model specifications, the uniform grid, seeds |
| `R/fit.R` | the fitting procedure, caching, model comparison |
| `R/simulate.R` | simulating children from a model |
| `R/uncertainty.R` | bootstrap replicates and intervals |
| `R/sensitivity.R` | leave-one-site-out, loss as censoring, near-cut-off exclusion |
| `R/observed.R` | shipped aggregate and published tables |
| `R/paper.R` | the paper part: which models, tables and checks |
| `R/cli.R` | the command line (`exec/amm`) |
| `figures/amm_figures.py` | every drawing function, and the paper figures as recipes at the bottom |
| `figures/plot_style.py`, `style_kit.py`, `fonts/` | the house style |

## Conventions

- Every function, internal ones included, has a roxygen2 block that gives the unit of each argument and of the return value.
- Parameters are per day. Output tables say per month where they convert.
- A model is a plain list (`amm_model`). Functions take a model and return data frames, so results can be piped into any tool.
- Seeds come from `spec_seed(model_id, index)`: the identity of the model and the index of the start or replicate.
- Fits are cached under a key made of the specification, the data it is fitted to and the settings.

## Dependencies

Computing results needs `expm` and `jsonlite`. Fitting needs `msm`, caching needs `digest`, tests need `testthat`. Figures need Python with matplotlib, numpy and pandas.
