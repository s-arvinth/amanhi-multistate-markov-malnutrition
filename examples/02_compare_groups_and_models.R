# 02 --- compare groups of children, and compare models
library(amanhimarkov)
m <- load_model()
ps <- profile_set(m)
data.frame(profile = ps$profile_id, months_undernourished = round(sapply(ps$profile, function(p) expected_time_undernourished(m, profile = p)), 1))

h <- hazard_ratios(m, reportable_only = TRUE)                 # hazard ratios the paper reports
h[h$from == "N" & h$to == "S", c("variable", "level", "reference", "hazard_ratio")]
contrast_hazard_ratio(m, "birth_category", "preterm SGA", versus = "term AGA")[2, ]

idx <- list_models("pooled", "constant")                      # the 32 constant-rate models, best first
head(idx[order(idx$AIC), c("model_id", "AIC")])
