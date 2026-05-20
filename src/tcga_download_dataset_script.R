# Install (run once)
install.packages("dplyr")
install.packages("stringr")
install.packages("tibble")
install.packages("readr")
install.packages("BiocManager", repos = "https://cloud.r-project.org")
BiocManager::install("TCGAbiolinks")
BiocManager::install("SummarizedExperiment", force = TRUE)

library(TCGAbiolinks)
library(SummarizedExperiment)
library(dplyr)
library(stringr)
library(readr)
library(tibble)

# Helper: download, prepare, and annotate one TCGA project
get_tcga_expression_with_subtypes <- function(project_id,
                                              workflow = "STAR - Counts",
                                              sample_type = "Primary Tumor") {
  message("Processing: ", project_id)

  # Derive tumor code used by TCGAquery_subtype (e.g. TCGA-BRCA -> "brca")
  tumor_code <- tolower(gsub("^TCGA-", "", project_id))

  # ---- Query ----
  query <- GDCquery(
    project      = project_id,
    data.category = "Transcriptome Profiling",
    data.type     = "Gene Expression Quantification",
    workflow.type = workflow,
    sample.type   = sample_type
  )

  # ---- Download ----
  GDCdownload(query, method = "api", files.per.chunk = 20)

  # ---- Prepare ----
  se <- GDCprepare(query)

  # ---- Expression matrix ----
  expr <- assay(se)

  # Remove gene version suffix (ENSG000001.15 → ENSG000001)
  rownames(expr) <- str_replace(rownames(expr), "\\.[0-9]+$", "")

  # Aggregate duplicates if needed
  if (anyDuplicated(rownames(expr))) {
    expr <- rowsum(expr, rownames(expr))
  }

  # Convert to samples × genes
  expr_df <- as.data.frame(t(expr))
  expr_df <- rownames_to_column(expr_df, "sample_id")
  expr_df$patient_id <- substr(expr_df$sample_id, 1, 12)

  # ---- Subtypes ----
  # Try to get tumor-specific subtype table
  sub <- tryCatch(
    TCGAquery_subtype(tumor = tumor_code),
    error = function(e) NULL
  )

  subtype_df <- NULL

  if (!is.null(sub)) {
    # Harmonize patient identifiers
    if ("patient" %in% colnames(sub)) {
      sub$patient_id <- sub$patient
    } else if ("patient_id" %in% colnames(sub)) {
      # already present
    } else if ("barcode" %in% colnames(sub)) {
      # fall back: barcodes are full TCGA barcodes; take first 12 chars
      sub$patient_id <- substr(sub$barcode, 1, 12)
    }

    # Heuristic: pick a reasonable subtype column if present
    candidate_cols <- c(
      "BRCA_Subtype_PAM50",   # BRCA PAM50
      "Subtype_Selected",     # Pan-cancer curated subtype (if present)
      "Subtype",              # generic
      "subtype"               # generic
    )
    subtype_col <- intersect(candidate_cols, colnames(sub))
    if (length(subtype_col) > 0) {
      subtype_col <- subtype_col[1]
      subtype_df <- sub %>%
        transmute(
          patient_id = patient_id,
          subtype    = .data[[subtype_col]]
        ) %>%
        filter(!is.na(subtype), subtype != "")
    }
  }

  # If no subtype info found, create NA subtype to keep structure consistent
  if (is.null(subtype_df)) {
    subtype_df <- expr_df %>%
      distinct(patient_id) %>%
      mutate(subtype = NA_character_)
  }

  # ---- Merge and tidy ----
  final_df <- expr_df %>%
    inner_join(subtype_df, by = "patient_id") %>%
    mutate(
      cancer_type = gsub("^TCGA-", "", project_id)  # e.g. "BRCA"
    ) %>%
    select(sample_id, cancer_type, subtype, everything(), -patient_id)

  return(final_df)
}

# Choose the TCGA projects you want
projects <- c(
  "TCGA-BRCA",  # Breast invasive carcinoma
  "TCGA-LUAD",  # Lung adenocarcinoma
  "TCGA-LUSC",  # Lung squamous cell carcinoma
  "TCGA-COAD",
  "TCGA-READ"
)

# Run for all projects and combine
all_results <- lapply(projects, get_tcga_expression_with_subtypes)
tcga_multi_expression <- bind_rows(all_results)

# Save one combined file
write_csv(tcga_multi_expression, "tcga_multi_cancer_expression.csv")

# Inspect a few columns
print(head(tcga_multi_expression[, 1:5], 3))
