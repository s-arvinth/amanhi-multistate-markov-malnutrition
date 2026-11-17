# The paper part

Everything specific to the paper lives here and in `R/paper.R`. The model code does not depend on it.

```
exec/amm paper check                     # package versus published values
exec/amm paper tables                    # -> paper/tables/*.csv, from the parameters only
python figures/amm_figures.py            # -> paper/figures/
```

## Figures ported so far

| Paper figure | Function | Compared with the published figure |
|---|---|---|
| Figure 2, the nine-state model | `fig2_state_diagram` | same drawing code |
| Figure 3, observed and model prevalence | `fig3_observed_vs_model` | same drawing code |
| Figure 5, expected time undernourished | `fig5_months_undernourished` | same drawing code |
| Figure 6, hazard ratios | `fig6_hazard_ratios` | identical on visual comparison |
| Figure S3.2, state probabilities by group | `figS3_2_occupancy_by_group` | same drawing code |

Not yet ported: Figure 1 (participant flow), Figure 4 (transition probabilities), Figure 7 (age-varying rates) and the remaining supplementary figures. The tables they need are either shipped or written by `paper tables`.

## Tables

`paper/tables/` is regenerated output and is not tracked. The manuscript tables are built from the same quantities.

## What does not reproduce

The expected time undernourished of age-varying models. See `docs/known-issues.md`, issue 1.
