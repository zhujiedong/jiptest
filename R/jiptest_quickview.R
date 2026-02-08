#' Quick View of JIP-test Data
#'
#' Scan all LI-6800 induction Excel files in input directory, optionally group
#' them, generate OJIP curve plots (both DC and PAM), and export JIP-test
#' calculation results to CSV and HTML report.
#'
#' @param input_dir Character string. Path to input directory containing
#'   LI-6800 induction Excel files.
#' @param output_dir Character string. Path to output directory for saving
#'   HTML report and CSV results.
#' @param groups Optional character vector for manual grouping. If \code{NULL}
#'   (default), use original file names as grouping. If provided, vector length
#'   must match number of files, and will be used to rename the SOURCE column
#'   in both plotting and results.
#'
#' @return Path to generated HTML file (invisibly). Side effects: writes
#'   \code{jiptest_quickview.html}, \code{jiptest_quickview_dc.csv}, and
#'   \code{jiptest_quickview_pam.csv} to \code{output_dir}.
#'
#' @details
#' This function performs the following steps:
#' \enumerate{
#'   \item Reads all induction files using \code{\link{read_all_induction}}
#'   \item Calculates JIP-test parameters for each file separately (both DC and PAM)
#'   \item Applies optional grouping to rename SOURCE column in results and raw data
#'   \item Generates OJIP curve plots using grouped labels
#'   \item Exports results to CSV files and generates HTML report using litedown
#' }
#'
#' The grouping vector should match the order of files returned by
#' \code{list.files()} in the input directory.
#'
#' @export
#'
#' @examples
#' \dontrun{
#' # Default: use file names as groups
#' jiptest_quickview("data/induction", "output")
#'
#' # Manual grouping - 10 files into 4 groups
#' my_groups <- c("2020_species", "2018_species", "2020_species",
#'                rep("2017_species", 4), rep("2024_species", 3))
#' jiptest_quickview("data/induction", "output", groups = my_groups)
#' }
#'
#' @importFrom stats aggregate setNames
#' @importFrom utils write.csv

jiptest_quickview <- function(input_dir, output_dir, groups = NULL) {
  
  if (!requireNamespace("litedown", quietly = TRUE)) {
    stop("Please install litedown package: install.packages('litedown')")
  }
  
  if (!dir.exists(input_dir)) {
    stop("Input directory does not exist: ", input_dir)
  }
  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE)
  }
  
  # Step 1: Read all files (SOURCE = filename)
  ojip_all <- read_all_induction(input_dir)
  
  # Get original file names (order matches files in folder)
  original_sources <- unique(ojip_all$SOURCE)
  n_files <- length(original_sources)
  
  # Step 2: Calculate JIP-test by original file (before grouping)
  jip_by_file <- lapply(original_sources, function(src) {
    sub_data <- ojip_all[ojip_all$SOURCE == src, ]
    dc <- jip_comp(sub_data, use_PAM = FALSE)
    pam <- jip_comp(sub_data, use_PAM = TRUE)
    list(dc = dc, pam = pam, original_source = src)
  })
  
  # Combine into data frames
  jip_dc <- do.call(rbind, lapply(jip_by_file, `[[`, "dc"))
  jip_pam <- do.call(rbind, lapply(jip_by_file, `[[`, "pam"))
  
  # Step 3: Apply grouping to JIP results (just rename SOURCE)
  if (!is.null(groups)) {
    if (length(groups) != n_files) {
      stop("Length of groups (", length(groups), ") does not match number of files (", n_files, ")")
    }
    
    # Create mapping from file to group
    file_to_group <- setNames(groups, original_sources)
    
    # Replace SOURCE with GROUP name in JIP results
    jip_dc$SOURCE <- file_to_group[jip_dc$SOURCE]
    jip_pam$SOURCE <- file_to_group[jip_pam$SOURCE]
  }
  
  # Step 4: Apply grouping to raw data for plotting (same mapping)
  if (!is.null(groups)) {
    ojip_all$SOURCE <- file_to_group[ojip_all$SOURCE]
  }
  
  # Step 5: Export CSV
  output_html <- file.path(output_dir, "jiptest_quickview.html")
  output_csv_dc <- file.path(output_dir, "jiptest_quickview_dc.csv")
  output_csv_pam <- file.path(output_dir, "jiptest_quickview_pam.csv")
  
  write.csv(jip_dc, output_csv_dc, row.names = FALSE)
  write.csv(jip_pam, output_csv_pam, row.names = FALSE)
  
  # Step 6: Build HTML
  rmd_content <- build_quickview_rmd(ojip_all, jip_dc, jip_pam)
  temp_rmd <- tempfile(fileext = ".Rmd")
  writeLines(rmd_content, temp_rmd)
  litedown::fuse(temp_rmd, output = output_html)
  unlink(temp_rmd)
  
  message("Quick view report: ", normalizePath(output_html))
  message("DC results: ", normalizePath(output_csv_dc))
  message("PAM results: ", normalizePath(output_csv_pam))
  
  invisible(output_html)
}


#' Build Rmd content for quick view report
#' @noRd
build_quickview_rmd <- function(ojip_all, jip_dc, jip_pam) {
  
  n_samples <- nrow(jip_dc)
  group_counts <- table(jip_dc$SOURCE)
  
  c(
    '---',
    'title: "JIP-test Quick View"',
    paste0('date: "`{r} Sys.Date()`"'),
    '---',
    '',
    '```{r, order = 0, include=FALSE}',
    'library(jiptest)',
    'library(litedown)',
    '',
    '# Data passed from function',
    sprintf('n_samples <- %d', n_samples),
    sprintf('group_counts <- c(%s)', paste0('"', names(group_counts), '" = ', group_counts, collapse = ", ")),
    '',
    'jip_dc <- jip_dc',
    'jip_pam <- jip_pam',
    'ojip_all <- ojip_all',
    '```',
    '',
    '## Overview',
    '',
    '- **Total samples**: `{r} n_samples`',
    '- **Samples per group**: `{r} paste(names(group_counts), group_counts, sep = ":", collapse = ", ")`',
    '',
    '---',
    '',
    '## OJIP Curves (DC Fluorescence)',
    '',
    '```{r, fig.width=10, fig.height=6}',
    'plot(ojip_all, use_PAM = FALSE)',
    '```',
    '',
    '---',
    '',
    '## OJIP Curves (PAM Fluorescence)',
    '',
    '```{r, fig.width=10, fig.height=6}',
    'plot(ojip_all, use_PAM = TRUE)',
    '```',
    '',
    '---',
    '',
    '## JIP-test Parameters (DC Fluorescence)',
    '',
    '```{r}',
    'jip_dc',
    '```',
    '',
    '---',
    '',
    '## JIP-test Parameters (PAM Fluorescence)',
    '',
    '```{r}',
    'jip_pam',
    '```',
    '',
    '---',
    '',
    '*Generated by `jiptest::jiptest_quickview()` | `{r} Sys.Date()`*'
  ) |> paste(collapse = "\n")
}
