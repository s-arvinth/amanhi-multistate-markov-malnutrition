"""data-raw/export_tables.py

Authors' export script: copies the aggregate tables of the original analysis into the
repository with the internal codes replaced by the names used in this package. No table
has one row per child. Readers cannot run it (the source folders are not public); it is
kept so that the origin of every file under inst/extdata/observed and
inst/extdata/published is on record.

Run:  python data-raw/export_tables.py <original analysis root> <repo>
"""
import sys, os, re, pandas as pd
SRC, REPO = sys.argv[1], sys.argv[2]
OBS = os.path.join(REPO, "inst/extdata/observed"); PUB = os.path.join(REPO, "inst/extdata/published")
idx = pd.read_csv(os.path.join(REPO, "inst/extdata/params/models.csv")); CELL = dict(zip(idx.source_cell, idx.model_id))
# replacements applied to every text cell and column name (longest first)
REP = [("BIRTH_CAT", "birth_category"), ("medu_cat", "maternal_education"), ("baby_sex", "sex"), ("SITE", "site"),
       ("PT+SGA", "preterm SGA"), ("PT+AGA", "preterm AGA"), ("TRM+SGA", "term SGA"), ("TRM+AGA", "term AGA"),
       ("No Education", "none"), ("Upto 10 Years", "up to 10 years"), ("10+ years", "more than 10 years"),
       ("pci_3_6_12_18", "age_3_6_12_18"), ("pci_6_12", "age_6_12"), ("homogeneous", "constant"),
       ("EUD_months", "months_undernourished"), ("EUD", "months_undernourished"), ("unhealthy", "undernourished"), ("loso", "leave_one_site_out"), ("LOSO", "leave_one_site_out")]
DROP = ["fit_mode", "spec_profile", "tier1_mask", "tier2_mask", "restart_id", "path", "spec_key", "elapsed_min", "errors", "unit"]
def clean_text(v):
    if not isinstance(v, str): return v
    v = CELL.get(v, v)
    for a, b in REP: v = v.replace(a, b)
    v = re.sub(r"\bsex=1\b", "sex=male", v); v = re.sub(r"\bsex=2\b", "sex=female", v)
    v = re.sub(r"T1-[0-9A-F]{2}_T2-[0-9A-F]{2}_[HP]\d?_R\d", lambda m: CELL.get(m.group(0), m.group(0)), v)
    return v
def export(src, dst, sex_cols=()):
    d = pd.read_csv(os.path.join(SRC, src))
    d = d.drop(columns=[c for c in DROP if c in d.columns])
    for c in d.columns:
        if d[c].dtype == object or str(d[c].dtype).startswith("str"): d[c] = d[c].map(clean_text)
    for c in sex_cols:
        if c in d.columns: d[c] = d[c].map(lambda v: {"1": "male", "2": "female", 1: "male", 2: "female"}.get(v, v))
    d.columns = [clean_text(c).replace("cell_id", "model_id").replace("source_cell", "model_id").replace("base_cell", "model_id").replace("pci_name", "time_structure") for c in d.columns]
    assert not any(re.search(r"T1-[0-9A-F]{2}_T2", str(v)) for c in d.columns if d[c].dtype == object for v in d[c].unique()), src
    os.makedirs(os.path.dirname(dst), exist_ok=True); d.to_csv(dst, index=False); print(f"{len(d):7d} rows  {os.path.relpath(dst, REPO)}")

DF = "analysis/tables/data_facts/"
for f in ["participant_flow", "observation_counts", "visit_completion_by_site_round", "age_at_visit_by_round", "measured_visits_per_child", "state_by_round", "state_by_site_round",
          "empirical_transition_counts", "covariates_by_site", "covariates_child_level", "deaths_by_site_age", "died_last_state", "lost_by_site_last_visit", "lost_last_state",
          "absorbing_rows_by_site", "zscore_boundary_counts", "state_counts_8_state_audit"]:
    export(DF + f + ".csv", os.path.join(OBS, {"covariates_child_level": "covariate_distribution", "empirical_transition_counts": "transition_counts"}.get(f, f) + ".csv"), sex_cols=("level",) if f.startswith("covariates") else ())
A = "pipeline/outputs/analysis/"; R = "pipeline/outputs/refits/"
for src, dst in [(A + "A09_gof/prevalence_obs_exp.csv", "goodness_of_fit/prevalence_observed_expected.csv"), (A + "A09_gof/prevalence_summary.csv", "goodness_of_fit/prevalence_summary.csv"),
                 (A + "A09_gof/pearson_test.csv", "goodness_of_fit/pearson_test.csv"), (A + "A09_gof/pearson_lowcount_diagnostic.csv", "goodness_of_fit/pearson_lowcount_diagnostic.csv"),
                 (A + "A04_quantities/quantities_EUD.csv", "reference/months_undernourished_msm.csv"), (A + "A04_quantities/quantities_P.csv", "reference/transition_probabilities_msm.csv"),
                 (A + "A04_quantities/quantities_sojourn.csv", "reference/sojourn_msm.csv"),
                 (R + "H02_bootstrap/T1-1F_T2-00_H_R1_replicates.csv", "bootstrap/main_model_replicates.csv"), (R + "H02_bootstrap/T1-1F_T2-00_H_R1_bootstrap_ci.csv", "bootstrap/main_model_intervals.csv"),
                 (R + "H02_bootstrap/T1-00_T2-00_H_R1_replicates.csv", "bootstrap/no_covariate_model_replicates.csv"), (R + "H02_bootstrap/bootstrap_ci.csv", "bootstrap/no_covariate_model_intervals.csv"),
                 (R + "H03_loso/loso_comparison.csv", "sensitivity/leave_one_site_out_comparison.csv"), (R + "H03_loso/loso_fits.csv", "sensitivity/leave_one_site_out_fits.csv"),
                 (R + "H04_interactions/interaction_lrt.csv", "sensitivity/interaction_tests.csv"),
                 (R + "H09_attrition/key_quantities_comparison.csv", "sensitivity/loss_to_follow_up_comparison.csv"), (R + "H09_attrition/refit_summary.csv", "sensitivity/loss_to_follow_up_fits.csv"),
                 (R + "H09_attrition/attrition_by_covariate.csv", "sensitivity/loss_by_covariate.csv"), (R + "H09_attrition/ipw_model.csv", "sensitivity/loss_weight_model.csv"),
                 (R + "H09_attrition/ipw_weights_summary.csv", "sensitivity/loss_weights_summary.csv"), (R + "H09_attrition/loss_timing.csv", "sensitivity/loss_timing.csv"),
                 (R + "H10_boundary_exclusion/key_quantities_comparison.csv", "sensitivity/near_cutoff_exclusion_comparison.csv"), (R + "H10_boundary_exclusion/refit_summary.csv", "sensitivity/near_cutoff_exclusion_fits.csv"),
                 (R + "H10_boundary_exclusion/exclusion_counts.csv", "sensitivity/near_cutoff_exclusion_counts.csv")]:
    export(src, os.path.join(PUB, dst))

# keep the reference set small: values from a child normal at birth only
ref = os.path.join(PUB, "reference")
d = pd.read_csv(os.path.join(ref, "transition_probabilities_msm.csv"), low_memory=False); d = d[(d["from"] == "N") & (d.profile_id == "mean")][["model_id", "t_days", "to", "estimate"]].rename(columns={"estimate": "probability"}); d.to_csv(os.path.join(ref, "transition_probabilities_msm.csv"), index=False)
d = pd.read_csv(os.path.join(ref, "months_undernourished_msm.csv"), low_memory=False); d = d[d["from"] == "N"][["model_id", "time_structure", "profile_id", "expected_undernourished_months"]]; d.to_csv(os.path.join(ref, "months_undernourished_msm.csv"), index=False)
d = pd.read_csv(os.path.join(ref, "sojourn_msm.csv"), low_memory=False); d = d[d.profile_id == "mean"][["model_id", "period", "state", "sojourn_months"]]; d.to_csv(os.path.join(ref, "sojourn_msm.csv"), index=False)
