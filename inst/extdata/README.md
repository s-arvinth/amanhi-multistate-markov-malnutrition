# Shipped files

No file here has one row per child.

## `params/`

`models.csv` (index) and `models/<model_id>.json` (one file per model). Fields and units: `docs/parameters.md`. Origin of each: `docs/provenance.md`.

## `observed/` aggregate counts from the cohort

| Table | Content |
|---|---|
| `participant_flow` | children in the cohort, excluded, analysed, and status at 24 months, by site |
| `observation_counts`, `measured_visits_per_child` | rows of each kind, and visits per child |
| `visit_completion_by_site_round`, `age_at_visit_by_round` | completion (%) and achieved ages (days) per scheduled visit |
| `state_by_round`, `state_by_site_round` | children in each state at each visit |
| `transition_counts` | consecutive-visit pairs, earlier state in rows, later state in columns |
| `covariate_distribution`, `covariates_by_site` | children per covariate level |
| `deaths_by_site_age`, `died_last_state`, `lost_by_site_last_visit`, `lost_last_state`, `absorbing_rows_by_site` | deaths and losses |
| `zscore_boundary_counts`, `state_counts_8_state_audit` | values exactly at -2 SD, and the audit of the unobserved combination |

Some cells are small (rare transitions and rare states).

## `published/` results that needed the individual data

| Folder | Content |
|---|---|
| `goodness_of_fit/` | observed and model-expected prevalence by age and state for each model, Pearson-type tests |
| `bootstrap/` | replicates and 95% percentile intervals, main model (148) and no-covariate model (100) |
| `sensitivity/` | leave-one-site-out, interaction tests, loss to follow-up as censoring with and without weights, near-cut-off exclusion |
| `reference/` | values computed with msm from the fitted objects, used by `paper_check()` |

Rates are per child-month where a column or quantity name says `per_month`, probabilities are proportions, times are months.
