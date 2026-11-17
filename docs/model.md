# The model

## States

| Code | State | Definition |
|---|---|---|
| N | Normal | no z-score at or below -2 SD |
| U | Underweight | weight-for-age only |
| S | Stunted | length-for-age only |
| W | Wasted | weight-for-length only |
| US | Underweight and stunted | |
| UW | Underweight and wasted | |
| USW | Underweight, stunted and wasted | |
| D | Died | absorbing, entered at the recorded date of death |
| L | Lost to follow-up | absorbing, entered after the last measured visit |

A value exactly at -2 SD counts as a deficit. Stunted and wasted without underweight was never observed and is not a state. `classify_state()` applies the rule.

## Transitions

Every ordered pair of nutritional states is allowed except USW to W, which was never observed. D and L can be entered from every nutritional state. That gives 55 transitions in the pooled models. A stratum model allows the transitions observed at least once in that stratum (51 to 55).

## Rates

For transition r, child characteristics x and age band b, the rate per day is

q<sub>r</sub>(x, b) = exp( &alpha;<sub>r</sub> + &Sigma;<sub>k</sub> &beta;<sub>rk</sub> (x<sub>k</sub> &minus; m<sub>k</sub>) ).

- &alpha;<sub>r</sub> (`log_q`) is the log rate with every term at its sample mean.
- Each term k is a 0/1 indicator of one level of a covariate. m<sub>k</sub> is its sample mean, a proportion.
- In age-varying models the age bands are terms too: the indicator of band b is 1 inside the band and 0 outside.
- exp(&beta;<sub>rk</sub>) is the hazard ratio of that level against the reference level.

Covariates multiply every transition rate by a transition-specific factor (proportional intensities). Covariate effects on a transition observed fewer than 20 times were not estimated and are held at hazard ratio 1 (`estimated = FALSE` in the parameter files).

## From rates to results

With Q the 9 x 9 matrix of rates (each diagonal entry minus the sum of its row):

- probability of each state after time t: P(t) = exp(Qt). For age-varying models P is the product of the pieces between breakpoints;
- mean length of a stay in state i: &minus;1 / Q<sub>ii</sub>;
- expected time in state j between ages a and b, starting in state s: the integral of P<sub>sj</sub> over the interval, computed exactly from the exponential of an augmented matrix;
- expected time undernourished: the sum of that integral over the six undernourished states, from birth to 730 days.

## Assumptions

1. **Markov property.** The rate of leaving a state depends on the current state, the age band and the covariates, not on earlier states or time already spent in the state.
2. **Constant rates within an age band.** The main model has one band (birth to 24 months).
3. **Interval censoring.** Visits record the state, not the time of change. Death is the exception: its date is known.
4. **Loss to follow-up as a state.** The main model enters loss as an absorbing state. Treating it as censoring is a sensitivity analysis.
5. **No measurement error model.** States are taken as observed.

## Time

Ages are in days. One month is 30.44 days and the 24-month horizon is 730 days.
