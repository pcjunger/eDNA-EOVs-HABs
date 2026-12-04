# Run from repository root in a fresh R installation.
# This installs the necessary packages. It does NOT recreate the original analysis environment.
pkgs <- c("dplyr", "tidyr", "tidyverse", "treemapify", "colorspace", "ggtext", "vegan", "lubridate", "ggpubr", "rmarkdown", "knitr", "renv", "readxl")
missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) install.packages(missing, repos = "https://cloud.r-project.org")
if (!all(vapply(pkgs, requireNamespace, logical(1), quietly = TRUE))) stop("Package installation incomplete.")
message("Dependencies ready. Run tests/test_workflow.R; see README for freezing the validated environment.")
