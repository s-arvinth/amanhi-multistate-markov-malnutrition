# Parameters

Each model is one JSON file, `inst/extdata/params/models/<model_id>.json`. `inst/extdata/params/models.csv` is the index. Numbers are written with 17 significant digits, so reading a file gives back the fitted values exactly.

## Model identifiers

`<scope>__<time structure>__<covariates>`

- scope: `pooled`, or one stratum such as `site-tanzania`, `sex-female`, `edu-none`, `birth-term-sga`;
- time structure: `constant`, `age_6_12`, `age_3_6_12_18`;
- covariates: `none`, or short names joined by hyphens in a fixed order: `site`, `sex`, `edu`, `season`, `birth`.

## Fields

| Field | Unit | Meaning |
|---|---|---|
| `states` | | the nine state codes, in matrix order |
| `transitions.from`, `.to` | | allowed transitions, in parameter order |
| `log_baseline_intensity` | log of events per child-day | rate of each transition with every term at its sample mean |
| `age_breakpoints_days` | days | ages at which rates change (empty for constant-rate models) |
| `terms[].variable`, `.level`, `.reference` | | which covariate level the term stands for, and its reference level |
| `terms[].mean` | proportion | sample mean of the term's 0/1 indicator |
| `terms[].log_hazard_ratio` | log ratio | one value per transition |
| `terms[].estimated` | | `false` where the effect was held at zero (rare transition) |
| `fit.log_likelihood`, `fit.AIC` | natural-log units | |
| `fit.n_children`, `fit.n_observations` | count | children and rows the model was fitted to |
| `provenance.*` | | how this parameter set was obtained (see `docs/provenance.md`) |

Terms of the variable `age_band` have levels `2`, `3`, ... and reference `1` (the youngest band).

## Covariates and levels

| Covariate | Reference | Other levels |
|---|---|---|
| `site` | Bangladesh | Pakistan, Tanzania |
| `sex` | male | female |
| `maternal_education` | none | up to 10 years, more than 10 years |
| `season` | dry (November to April) | wet (May to October) |
| `birth_category` | preterm SGA | preterm AGA, term SGA, term AGA |

## Changing parameters

- One child profile: `child_profile(model, site = "Tanzania")`.
- One rate: `scale_transition(model, "N", "S", 0.5)`.
- Anything else: edit the list returned by `load_model()` (`model$log_q`, `model$beta`) and pass it to any function. `validate_model()` checks it. `write_model()` saves it.
- Your own parameter folder: `options(amanhimarkov.params_dir = "<folder>")`, same layout.
