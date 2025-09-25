### MBO D2.4. eDNA-based EBVs

#Selecting HABs in eDNA metaB data for generating EBVs

#### data input ####
#phytoplankton or protist dataset
data<-read.table("./data.tsv",header = TRUE, sep = "\t")
head(data);dim(data) #152155   1017

#### selecting HAB in PR2 taxonomy ####
#download 'pr2_version_5.1.0_taxonomy.csv' in PR2 website
pr2_tax<-read.csv2("./pr2_version_5.1.0_taxonomy.csv", header = TRUE)
dim(pr2_tax) #57315    20
hab_pr2<-pr2_tax %>% filter(HAB_species %in% "HAB species")
dim(hab_pr2) #148  20

hab_species <- paste0(hab_pr2$species, collapse = "|")

#### selecting HAB species in your dataset
data_hab <- data %>% filter(str_detect(taxonomy, hab_species))
dim(data) #424 1017

####  Parse the taxonomy in your dataset if needed, depending on the format of your taxonomy:
#Example 1
data_hab_split <- data_hab %>%
  separate(taxonomy, into = c("root","kingdom_v4", "supergroup_v4", "division_v4", 
                              "class_v4", "order_v4", "family_v4", "genus_v4", "species"), 
           sep = ";", fill = "right", remove = FALSE) %>% select(-root)

dada2_18SV4_hab_tax<-merge(dada2_18SV4_hab_split,hab_pr2,by="species")
dim(dada2_18SV4_hab_tax) #424 1044

write.csv(dada2_18SV4_hab_tax,"./tab_HABs.csv",row.names = FALSE)

#Example 2
data_hab_split <- data_hab %>%
  separate(taxonomy, into = c("kingdom_v4", "supergroup_v4", "division_v4", 
                              "class_v4", "order_v4", "family_v4", "genus_v4", "species"), 
           sep = ";", fill = "right", remove = FALSE)

data_hab_hab_tax<-merge(data_hab_hab_split,hab_pr2,by="species")
dim(data_hab_hab_tax) #757 31

write.csv(data_hab_hab_tax,"./data_taxo_HABs.csv",row.names = FALSE)
