source("R/eov.R")
old <- read.csv("reference/hab_species_case_study_PR2_v5.1.0.csv")$species
new <- read_hab_reference()$species
print(list(old_n=length(old),new_n=length(new),historical_only=setdiff(old,new),PR2_5.1.1_only=setdiff(new,old)))
