# Run from the repository root. Input: already-filtered phytoplankton ASV table.
PR2_VERSION <- "5.1.1"
PR2_URL <- "https://github.com/pr2database/pr2database/releases/download/v5.1.1/pr2_version_5.1.1_taxonomy.xlsx"
pr2_path <- function() file.path("reference", basename(PR2_URL))
fetch_pr2 <- function(path = pr2_path()) {
  if (!file.exists(path)) {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    tmp <- tempfile(fileext = ".xlsx"); on.exit(unlink(tmp), add = TRUE)
    old <- options(timeout = max(300, getOption("timeout"))); on.exit(options(old), add = TRUE)
    status <- download.file(PR2_URL, tmp, mode = "wb", method = "libcurl")
    if (status != 0L || !file.copy(tmp, path)) stop("PR2 download failed; download the linked workbook manually.")
  }
  path
}
# Find the workbook sheet with the required columns (do not assume sheet name).
read_hab_reference <- function(path = fetch_pr2()) {
  sheets <- readxl::excel_sheets(path)
  matches <- sheets[vapply(sheets, function(s) {
    n <- tolower(trimws(names(readxl::read_excel(path, sheet=s, n_max=0))))
    all(c("species", "hab_species") %in% n)
  }, logical(1))]
  if (length(matches) != 1L) stop("Expected exactly one PR2 sheet with species and HAB_species columns.")
  x <- readxl::read_excel(path, sheet=matches[1], col_types="text")
  names(x) <- tolower(trimws(names(x)))
  extract_hab_reference(x)
}
extract_hab_reference <- function(x) {
  stopifnot(all(c("species", "hab_species") %in% names(x)))
  hit <- !is.na(x$hab_species) & tolower(trimws(x$hab_species)) == "hab species"
  species <- sort(unique(trimws(x$species[hit])))
  species <- species[!is.na(species) & nzchar(species)]
  if (!length(species)) stop("No HAB species annotations found; inspect the workbook annotation values.")
  # Prefer explicit genus column; if missing, derive from PR2 species labels.
  genus <- if ("genus" %in% names(x)) trimws(x$genus[hit]) else sub("_.*$", "", species)
  genus <- sort(unique(genus[!is.na(genus) & nzchar(genus)]))
  if (!length(genus)) stop("No HAB genus labels found.")
  list(species=species, genus=genus)
}
read_table <- function(path) read.csv(path, check.names=FALSE, stringsAsFactors=FALSE, na.strings=c("", "NA"), colClasses="character")
metadata_fields <- c("sampleID", "eventDate", "decimalLatitude", "decimalLongitude", "method")
validate_metadata <- function(meta) {
  if (anyDuplicated(names(meta)) || !all(metadata_fields %in% names(meta))) stop("Metadata requires: ", paste(metadata_fields, collapse=", "))
  meta <- meta[, metadata_fields, drop=FALSE]
  if (!nrow(meta) || anyNA(meta) || any(vapply(meta, function(x) any(!nzchar(trimws(as.character(x)))), logical(1))) || anyDuplicated(meta$sampleID)) stop("Metadata fields must be complete; sampleID must be unique.")
  # Allow date only, or full ISO 8601 date-time with optional offset. Never invent timezone.
  s <- as.character(meta$eventDate)
  date <- substr(s, 1, 10)
  pattern <- "^\\d{4}-\\d{2}-\\d{2}(T([01]\\d|2[0-3]):[0-5]\\d:[0-5]\\d(\\.\\d+)?(Z|[+-]([01]\\d|2[0-3]):[0-5]\\d)?)?$"
  parsed <- suppressWarnings(as.Date(date, format="%Y-%m-%d"))
  if (any(!grepl(pattern, s, perl=TRUE)) || anyNA(parsed) || any(format(parsed, "%Y-%m-%d") != date)) stop("eventDate must contain a valid ISO 8601 date or date-time; remove trailing T if time unknown.")
  for (field in c("decimalLatitude", "decimalLongitude")) {
    value <- suppressWarnings(as.numeric(meta[[field]])); bound <- if (field == "decimalLatitude") 90 else 180
    if (any(!is.finite(value) | abs(value)>bound)) stop("Invalid ", field)
    meta[[field]] <- value
  }
  meta
}
classify_asvs <- function(data, samples, ref) {
  if (anyDuplicated(names(data))) stop("Duplicate input column names.")
  # Accept the conventional lowercase or uppercase PR2 rank names, not both.
  for (rank in c("Genus", "Species")) {
    i <- which(tolower(names(data)) == tolower(rank))
    if (length(i) != 1L) stop("One ", rank, " column required.")
    names(data)[i] <- rank
  }
  if (!length(samples) || anyDuplicated(samples) || !all(samples %in% names(data)) || any(samples %in% c("Genus", "Species", "is_phyto", "is_hab", "taxo_phyto"))) stop("Sample IDs must match distinct count columns.")
  if ("is_phyto" %in% names(data) && (anyNA(data$is_phyto) || any(data$is_phyto != "Yes"))) stop("Input must contain only phytoplankton (is_phyto == Yes). Use phyto-tax-pr2 first.")
  for (id in intersect(c("asv_id", "ASV", "sequence"), names(data))) if (anyNA(data[[id]]) || anyDuplicated(data[[id]]) || any(!nzchar(data[[id]]))) stop("Nonunique or empty ASV identifier: ", id)
  for (s in samples) {
    v <- suppressWarnings(as.numeric(data[[s]]))
    if (any(!is.finite(v) | v < 0 | v != floor(v))) stop("Invalid raw read counts in ", s)
    data[[s]] <- v
  }
  for (rank in c("Genus", "Species")) {
    v <- trimws(as.character(data[[rank]])); v[!is.na(v) & !nzchar(v)] <- NA_character_
    data[[rank]] <- v
  }
  # Historical rule: missing species or Genus_sp / Genus_sp. only.
  s <- data$Species
  data$is_hab <- ifelse(s %in% ref$species, "Yes", ifelse((is.na(s) | grepl("_sp\\.?$", s)) & data$Genus %in% ref$genus, "Potentially", "No"))
  data
}
pct <- function(n,d) ifelse(d>0, 100*n/d, NA_real_)
compute_eov <- function(data, samples) {
  counts <- as.matrix(data[,samples,drop=FALSE]); storage.mode(counts) <- "double"
  total <- function(mask) unname(colSums(counts[mask,,drop=FALSE]))
  d <- total(rep(TRUE,nrow(data))); h <- total(data$is_hab == "Yes"); p <- total(data$is_hab == "Potentially")
  stopifnot(all(h+p <= d))
  data.frame(sampleID=samples, phytoplankton_reads=d, hab_species_reads=h, potential_hab_reads=p,
    inclusive_hab_reads=h+p, hab_species_pct=pct(h,d), inclusive_hab_pct=pct(h+p,d),
    hab_species_proportion=ifelse(d>0,h/d,NA_real_), inclusive_hab_proportion=ifelse(d>0,(h+p)/d,NA_real_))
}
format_eov <- function(meta, summary, field) {
  stopifnot(identical(as.character(meta$sampleID), as.character(summary$sampleID)), field %in% c("hab_species_proportion", "inclusive_hab_proportion"))
  data.frame(meta, BioEco_EOV="Phytoplankton Biomass and Diversity", EOV_subvariable="Number of HAB Events",
    EOV_derivedproducts="Diversity Indices", CorrespondingEBVclass="Ecosystem Functioning", CorrespondingEBVname="Ecosystem Disturbances",
    relativeAbundance=summary[[field]], check.names=FALSE)
}
export_eov <- function(data, meta, out_dir, ref, reference_path, input_paths) {
  meta <- validate_metadata(meta); samples <- as.character(meta$sampleID)
  summary <- compute_eov(data,samples)
  dir.create(out_dir, recursive=TRUE, showWarnings=FALSE)
  write <- function(x,f) write.csv(x,file.path(out_dir,f), row.names=FALSE, na="NA")
  write(format_eov(meta,summary,"hab_species_proportion"),"EOV-HAB_species.csv")
  write(format_eov(meta,summary,"inclusive_hab_proportion"),"EOV-HAB_inclusive.csv")
  write(cbind(meta,summary[,-1,drop=FALSE]),"sample_summary.csv")
  write(data,"classified_phytoplankton_asvs.csv")
  write(data[data$is_hab=="Yes",,drop=FALSE],"hab_species_asvs.csv")
  write(data[data$is_hab!="No",,drop=FALSE],"hab_inclusive_asvs.csv")
  write(data.frame(species=ref$species),"reference_HAB_species.csv")
  write(data.frame(genus=ref$genus),"reference_HAB_genera.csv")
  files <- c(input_paths, reference_path)
  write(data.frame(file=files,md5=unname(tools::md5sum(files))),"input_checksums.csv")
  write(data.frame(pr2_version=PR2_VERSION,pr2_url=PR2_URL,denominator="All reads in supplied phytoplankton table",unit="proportion",zero_denominator="NA"),"workflow_settings.csv")
  capture.output(sessionInfo(),file=file.path(out_dir,"sessionInfo.txt"))
  invisible(summary)
}
run_workflow <- function(phyto_path, metadata_path, out_dir, reference_path=fetch_pr2()) {
  meta <- validate_metadata(read_table(metadata_path)); ref <- read_hab_reference(reference_path)
  data <- classify_asvs(read_table(phyto_path), meta$sampleID, ref)
  summary <- export_eov(data,meta,out_dir,ref,reference_path,c(phyto_path,metadata_path))
  list(data=data, metadata=meta, summary=summary)
}
# Figure helper: average sample percentages, not sum; EOV remains sample-level.
share_by_date <- function(summary, metadata, field) {
  sample_ids <- if ("sampleID" %in% names(summary)) summary$sampleID else summary$Sample
  date <- metadata$Date[match(sample_ids,metadata$Sample)]
  if (anyNA(date)) stop("Missing dates for plot samples.")
  df <- data.frame(Date=as.Date(date),rel_abund=summary[[field]])
  df %>% dplyr::group_by(Date) %>% dplyr::summarise(rel_abund=if(all(is.na(rel_abund))) NA_real_ else mean(rel_abund,na.rm=TRUE),.groups="drop")
}
