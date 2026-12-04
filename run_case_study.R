args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L || !args[1] %in% c("SOMLIT-Astan", "NEREA")) stop("Usage: Rscript run_case_study.R SOMLIT-Astan|NEREA")
root <- normalizePath(".")
case <- args[1]
case_dir <- file.path(root, "case-studies", case)
file <- file.path(case_dir, paste0("HABs_", case, "_figures.Rmd"))
out <- file.path(case_dir, "outputs")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
rmarkdown::render(file, output_dir = out, knit_root_dir = root, envir = new.env(parent = globalenv()), clean = TRUE)
