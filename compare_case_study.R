args <- commandArgs(trailingOnly=TRUE)
if(length(args)!=1L || !args[1] %in% c("SOMLIT-Astan","NEREA")) stop("Usage: Rscript compare_case_study.R SOMLIT-Astan|NEREA")
case <- file.path("case-studies",args[1]); orig <- read.csv(file.path(case,"expected","EOV-HAB_original.csv"),check.names=FALSE)
for (mode in c("species","inclusive")) {
  gen <- read.csv(file.path(case,"outputs",paste0("EOV-HAB_",mode,".csv")),check.names=FALSE)
  stopifnot(!anyDuplicated(orig$sampleID),!anyDuplicated(gen$sampleID))
  x <- merge(orig[,c("sampleID","relativeAbundance")],gen[,c("sampleID","relativeAbundance")],by="sampleID",all=TRUE,suffixes=c("_original","_generated"))
  x$difference <- x$relativeAbundance_generated-x$relativeAbundance_original
  write.csv(x,file.path(case,"outputs",paste0("comparison_",mode,".csv")),row.names=FALSE)
  cat(mode,": matched samples =",sum(x$sampleID %in% orig$sampleID & x$sampleID %in% gen$sampleID),"; differences above 1e-8 =",sum(abs(x$difference)>1e-8,na.rm=TRUE),"; missing comparisons =",sum(is.na(x$difference)),"\n")
}
