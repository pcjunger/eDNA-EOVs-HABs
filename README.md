# eDNA-based EOVs: harmful algal bloom (HAB) taxa

Reproducible workflow for calculating the relative read abundance of HAB-associated phytoplankton in 18S rRNA metabarcoding samples and exporting sample-level EOV datasets. Developed in the context of MARCO-BOLO (European Union Horizon Europe, grant 101082021).

## 1. Prepare phytoplankton reads

Start with a protist 18S ASV read-abundance table. Use the version-appropriate workflows in [phyto-tax-pr2](https://github.com/pcjunger/phyto-tax-pr2/tree/main) to extract protists and identify phytoplankton. Retain the phytoplankton subset (`is_phyto == "Yes"` if that flag is available); do not pass the entire protist community or already normalized relative abundances. Record the upstream repository commit, classification rules and PR2 assignment version. This repository does not duplicate those rules or infer trophic status. Taxonomy should use PR2 labels compatible with the HAB reference; reconcile taxonomy versions explicitly rather than silently remapping labels.

## 2. Identify HAB-associated taxa using PR2

The default reference is [PR2 v5.1.1 taxonomy](https://github.com/pr2database/pr2database/releases/download/v5.1.1/pr2_version_5.1.1_taxonomy.xlsx), available on the [PR2 release page](https://github.com/pr2database/pr2database/releases/tag/v5.1.1). The script downloads the fixed-version workbook on first use and caches it in `reference/`. Alternatively download it manually and supply its path as the fourth argument. It identifies the sheet containing `species` and `HAB_species`, selects records annotated `HAB species`, deduplicates labels, and records the file checksum and extracted reference lists. Exact species labels (including any annotated `:plas` labels) are retained.

Each phytoplankton ASV is classified as:

- **Yes:** exact species-label match to an annotated HAB species.
- **Potentially:** genus matches an annotated HAB genus and species is missing or ends in `_sp` or `_sp.` (the historical case-study rule).
- **No:** all other assignments, including named species in a HAB-associated genus that lack a HAB annotation. This does not imply absence of harmful properties.

Unresolved labels such as PR2 placeholders ending in `_X` are not automatically treated as potential HABs; the historical rule is intentionally retained. The official v5.1.1 workbook was not available to inspect or execute in the preparation environment; the reader checks required columns and fails if no annotations are extracted. Run `Rscript reference/compare_pr2.R` to compare with the historical 153-label snapshot. The snapshot is archival, not the default reference.

## 3. Input files

`phytoplankton.csv`: one row per ASV and one count column per selected sample, with exact sample identifiers. `Genus` and `Species` (or lowercase equivalents) must be present. Keep `asv_id` where available. `taxo_phyto` is required for case-study composition plots, but not for EOV export. `is_phyto` is optional for already filtered tables; if present all rows must be `Yes`. Counts must be raw, finite, nonnegative integers. Sample columns are selected by metadata identifiers, so ensure metadata covers exactly the samples intended for analysis. Other columns are not included in the denominator.

Example:

```csv
asv_id,Genus,Species,is_phyto,taxo_phyto,S1,S2
a,Alexandrium,Alexandrium_minutum,Yes,Dinophyceae,20,0
b,Alexandrium,Alexandrium_sp,Yes,Dinophyceae,10,0
c,Micromonas,Micromonas_commoda,Yes,Other Chlorophyta,70,100
```

`metadata.csv`: one row per selected sample. Required columns:

```csv
sampleID,eventDate,decimalLatitude,decimalLongitude,method
S1,2020-01-15T11:00:00,40.808717,14.249883,18S rRNA V9
S2,2020-02-01,40.727250,14.463633,18S rRNA V9
```

Use ISO 8601 dates or date-times; do not append `T` if the time is unknown. Use decimal degrees. Preserve sample IDs exactly. Do not invent times, time zones or coordinates. Metadata dates and coordinate ranges are validated.

## 4. Run

From the repository root in an R installation:

```sh
Rscript -e 'install.packages("readxl", repos="https://cloud.r-project.org")'
Rscript run_eov.R phytoplankton.csv metadata.csv outputs
```

Optional offline workbook:

```sh
Rscript run_eov.R phytoplankton.csv metadata.csv outputs /path/to/pr2_version_5.1.1_taxonomy.xlsx
```

Use the specified version even when supplying a local workbook: its filename alone does not establish version provenance. For use in R:

```r
source("R/eov.R")
result <- run_workflow("phytoplankton.csv", "metadata.csv", "outputs")
```

## 5. Calculation and output

For each sample independently, divide HAB-associated reads by all reads in the supplied phytoplankton ASV table. Species-only uses `Yes`; inclusive uses `Yes` plus `Potentially`. If phytoplankton reads are positive and HAB reads are zero, return zero. If phytoplankton reads are zero, return `NA`. Do not sum sample proportions. Do not divide by total protist reads. A relative read abundance is not a cell abundance, biomass, toxicity measurement, or an observed bloom event.

Two EOV exports preserve the supplied 11-column structure and metadata vocabulary, including the mapping to `Number of HAB Events` and `Diversity Indices` as provided by the case studies. This is a molecular indicator relevant to HAB monitoring, not a count of confirmed HAB events. These are Darwin Core–aligned flat tables (standard event/date/coordinate fields alongside project-specific columns); they are not complete Darwin Core Archives or formal eMoF extensions.

| Field | Value / definition |
|---|---|
| sampleID | Sample identifier |
| eventDate | ISO 8601 date or date-time |
| decimalLatitude | Latitude in decimal degrees |
| decimalLongitude | Longitude in decimal degrees |
| method | Marker and region, e.g. 18S rRNA V9 |
| BioEco_EOV | Phytoplankton Biomass and Diversity |
| EOV_subvariable | Number of HAB Events |
| EOV_derivedproducts | Diversity Indices |
| CorrespondingEBVclass | Ecosystem Functioning |
| CorrespondingEBVname | Ecosystem Disturbances |
| relativeAbundance | HAB reads / phytoplankton reads (proportion 0–1) |

| File | Description |
|---|---|
| EOV-HAB_species.csv | Species-only indicator, proportion |
| EOV-HAB_inclusive.csv | Species and potential HAB taxa, proportion |
| sample_summary.csv | Numerators, denominators, both proportions and percentages (0–100) |
| classified_phytoplankton_asvs.csv | Annotated input |
| hab_species_asvs.csv | Exact HAB species matches |
| hab_inclusive_asvs.csv | Species and potential HAB taxa |
| reference_HAB_species.csv / reference_HAB_genera.csv | Extracted reference labels |
| input_checksums.csv / workflow_settings.csv / sessionInfo.txt | Provenance |

For example, 20 species-level HAB reads and 10 potential HAB reads out of 100 phytoplankton reads produce 0.20 and 0.30 in the EOV files (20% and 30% in plots).

## 6. Reproduce the case studies and figures

Install plotting packages with `Rscript setup.R`. Pandoc is required for HTML rendering. Place the upstream-filtered ASV table and metadata in `case-studies/SOMLIT-Astan/data/` or `case-studies/NEREA/data/` as `phytoplankton.csv` and `metadata.csv`. Follow the case-study input README for sample selection. The notebooks use the same HAB code and plot sample percentages (mean of sample percentages when aggregating a date); composition figures have a different denominator: total HAB reads in the specified group.

```sh
Rscript run_case_study.R SOMLIT-Astan
Rscript run_case_study.R NEREA
```

The original EOV CSVs supplied for comparison are preserved unchanged in each `expected/` directory. The extracted metadata templates repair the trailing `T` in SOMLIT-Astan dates and the single malformed latitude `48..771667` (sample RA111219_3) to `48.771667`, consistent with the other station records; confirm against source metadata before use. The original EOVs do not state whether they used strict or inclusive HABs. Compare both against the reference values using `Rscript compare_case_study.R SOMLIT-Astan` or `NEREA` after generating outputs. Original notebooks are retained under `legacy/` as historical records. The upstream raw ASV inputs are not included; case-study outputs and plots have not yet been rerun or verified.

## 7. Tests and reproducibility

```sh
Rscript tests/test_workflow.R
```

The synthetic test uses a mock reference to test exact matching, unresolved genus labels, zero abundance, zero denominators, export schema and metadata validation without internet access. GitHub Actions is configured to run it. After actual execution, record a validated R environment with `renv::init()` / `renv::snapshot()` and archive the versioned release on Zenodo. Add an appropriate licence and cite the manuscript and PR2 database. This package was prepared but not executed in R; the workbook and original read-count inputs are still required for validation.

## Acknowledgements
This repository was created under the framework of the EU-project [MARCO-BOLO](https://marcobolo-project.eu/). The MARCO-BOLO project is funded by the European Union under the Horizon Europe Programme, Grant Agreement No. 101082021 (MARCO-BOLO). Views and opinions expressed are however those of the author(s) only and do not necessarily reflect those of the European Union or the European Research Executive Agency (REA). Neither the European Union nor the granting authority can be held responsible for them. UK participants in MARCO-BOLO are supported by the UKRI’s Horizon Europe Guarantee under the Grant No. 10068180 (MS); No. 10063994 (MBA); No. 10048178 (NOC).

![Fig1](figures_readme/MARCO-BOLO_logo_col.png)
