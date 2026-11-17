# 01 --- what the model says about one kind of child
library(amanhimarkov)
project()                                                     # average child, main model
p <- project(site = "Tanzania", birth_category = "term SGA")
p$months_undernourished                                       # months, of the first 24
head(p$occupancy)                                             # probability of each state by age
p$time_in_states                                              # expected months in each state
