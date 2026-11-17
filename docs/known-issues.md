# Known issues and release checklist

Each issue is recorded with its evidence and its effect on results. None was fixed quietly.

## 1. Expected time undernourished of age-varying models

**What.** For models whose rates change with age, the original analysis took the expected time in each state from `msm::totlos.msm`. That value is not the integral of the model's own state probabilities. This package computes the integral exactly.

**Evidence.** For the best age-varying model (`pooled__age_6_12__site-sex-edu-season-birth`), a child normal at birth:

| Method | Months undernourished |
|---|---|
| `totlos.msm`, as in the original analysis | 8.72 |
| numerical integration of msm's own `pmatrix.piecewise.msm` at daily steps | 8.29 |
| this package (exact) | 8.29 |

State probabilities of all 86 models agree between this package and msm to 10<sup>&minus;15</sup>, so the model and its parameters are not in question. Only this one routine is. For constant-rate models the two methods agree to 10<sup>&minus;13</sup>. `docs/age_varying_months_undernourished.csv` lists both values for all 30 age-varying models.

**Effect.** The main model and every number derived from it are unaffected. Affected are the values quoted for age-varying models:

| Quantity | Reported | Exact |
|---|---|---|
| best age-varying model | 8.7 | 8.3 |
| range, rates changing at 6 and 12 months | 8.3 to 9.2 | 7.7 to 8.8 |
| range, rates changing at 3, 6, 12 and 18 months | 8.8 to 9.1 | 8.3 to 8.8 |

The conclusion that age-varying rates change the expected time undernourished by less than a month still holds, and the difference from the main model (8.3) becomes smaller. The affected sentences, Table S5.3 and Figure S5.2 of the manuscript need the exact values. **Status: open, authors to decide before submission.**

## 2. Threshold for estimating covariate effects

**What.** The fitting code estimates covariate effects only on transitions observed at least 20 times. The manuscript says "fewer than ten times".

**Evidence.** `min_events = 20` in the original configuration. 21 of the 55 transitions have fewer than 20 observations (11 have fewer than 10), and the main model has 189 fixed parameters, which is 21 transitions times 9 terms.

**Effect.** No number changes. The wording in the manuscript should say 20. **Status: open.**

## 3. Reference point used to decide which hazard ratios are reportable

**What.** A hazard ratio is reported when the rate of its transition "at the reference levels" is at least 10<sup>&minus;5</sup> per day. In the original analysis sex entered as the number 1 (male) or 2 (female), and the reference point was every term at zero, so sex code 0, one unit below male.

**Effect.** It decides only which hazard ratios are shown (209 of 495 in the main model), not their values. `hazard_ratios()` keeps the original rule so that the published set is reproduced. A rule at male sex would be more natural and may change the set slightly. **Status: open, kept as published.**

## 4. Comparisons in two sensitivity tables use an earlier fit of the main model

**What.** The leave-one-site-out table compares against a main-model value of 8.243 months undernourished. The final main model gives 8.263.

**Effect.** Percentage shifts in that table are off by about 0.2 percentage points. **Status: open, recompute against the final fit.**

## 5. Not yet ported to this repository

- Interaction tests and the weighted (inverse-probability) loss-to-follow-up refit: results are shipped, code is not yet in the package.
- Paper figures: 5 of 19 are ported (`paper/README.md` lists them).
- Goodness-of-fit expected counts are shipped, not recomputed, because they depend on each child's visit ages.
- `figures/style_kit.py` is a general toolkit and carries helpers this repository does not use.

## 6. Limits of the shipped bootstrap

Replicates are quantities, not parameter vectors, so intervals can be recomputed for the quantities stored (rates, hazard ratios, state probabilities at 24 months, months undernourished by profile) and not for new ones.

## Release checklist

- [ ] Issues 1 to 4 decided and, where needed, the manuscript corrected.
- [ ] `exec/amm paper check` passes.
- [ ] Fast and slow tests pass.
- [ ] All paper figures ported and compared with the published ones.
- [ ] `git grep` for child identifiers and for the internal codes of the original analysis returns nothing outside `data-raw/` and `provenance.source_cell`.
- [ ] Data availability statement of the paper agrees with section 11 of the README.
- [ ] Citation and DOI added to the README, then the repository made public.
