
\<!– README.md is generated from README.Rmd. Please edit that file –\>

# jiptest <img src="man/figures/logo.png" align="right" height="139"/>

Fast and reproducible analysis of *OJIP* induction curves measured with
the **LI-6800** portable photosynthesis system.  
The package implements the **JIP-test** as described by:

\> Tsimilli-Michael, M. (2019). Revisiting JIP-test: an educative review
on concepts, assumptions, approximations, definitions and terminology.
*Photosynthetica* **57**(SI): 90-107.

While the code is validated against the equations in the reference
above, **always cross-verify results before scientific publication**.
Issues, feature requests, and pull requests are warmly welcome.

## Installation

Currently you can only install it from GitHub or gitee with:

``` r
# Install devtools if not already installed
if (!requireNamespace("devtools", quietly = TRUE)) {
  install.packages("devtools")
}

# Install jiptest
devtools::install_github("zhujiedong/jiptest")
devtools::install_git("https://gitee.com/zhu_jie_dong/jiptest")
```

## Quick Workflow

The package streamlines OJIP analysis into 5 intuitive steps:

| Step                   | Function               | Purpose             |
|------------------------|------------------------|---------------------|
| 1\. Read single file   | `read_induction()`     | tidy OJIP curve     |
| 2\. Read entire folder | `read_all_induction()` | bind many files     |
| 3\. Compute parameters | `jip_test()`           | run JIP-test        |
| 4\. Visualise          | `plot()`               | OJIP curve          |
| 5\. PCA                | `jip_pca()`            | ready-to-use matrix |

## Data import

### Single file

mport a single OJIP Excel file (output from LI-6800) and return a tidy
data frame:

``` r
library(jiptest)
ojip_single = read_induction("inst/extdata/ojip/INDUCTION-4188-20201116-10_53_39.xlsx")
knitr::kable(head(ojip_single[, c("SOURCE", "MILLI_SEC", "DC", "FLUOR")]))
```

|     | SOURCE                           | MILLI_SEC |     DC | FLUOR |
|:----|:---------------------------------|----------:|-------:|------:|
| 7   | INDUCTION-4188-20201116-10_53_39 | 0.0020266 |  96040 |   621 |
| 8   | INDUCTION-4188-20201116-10_53_39 | 0.0060797 |  98161 |   621 |
| 9   | INDUCTION-4188-20201116-10_53_39 | 0.0101328 | 100331 |   620 |
| 10  | INDUCTION-4188-20201116-10_53_39 | 0.0141859 | 102577 |   649 |
| 11  | INDUCTION-4188-20201116-10_53_39 | 0.0180006 | 104849 |   629 |
| 12  | INDUCTION-4188-20201116-10_53_39 | 0.0220537 | 107214 |   674 |

### Batch Import (Entire Folder)

Efficiently import all OJIP files in a folder (supports pattern to
filter files):

``` r
all_data = ("inst/extdata/ojip")
ojip_all = read_all_induction(all_data, pattern = "\\.xlsx$", verbose = TRUE)
```

    ## Reading file: INDUCTION-18510-20240308-20_40_54.xlsx

    ## Reading file: INDUCTION-18512-20240308-20_42_37.xlsx

    ## Reading file: INDUCTION-18514-20240308-20_44_22.xlsx

    ## Reading file: INDUCTION-26-20201026-16_07_50.xlsx

    ## Reading file: INDUCTION-2896-20180802-09_27_02.xlsx

    ## Reading file: INDUCTION-4188-20201116-10_53_39.xlsx

    ## Reading file: INDUCTION-484-20171225-13_15_58.xlsx

    ## Reading file: INDUCTION-485-20171225-14_12_14.xlsx

    ## Reading file: INDUCTION-486-20171225-14_33_46.xlsx

    ## Reading file: INDUCTION-487-20171225-14_33_46.xlsx

``` r
# Check data structure
cat("Number of samples:", length(unique(ojip_all$SOURCE)), "\n")
```

    ## Number of samples: 10

``` r
cat("Total data rows:", nrow(ojip_all), "\n")
```

    ## Total data rows: 7212

## Run JIP-test

The JIP-test calculates ~20 key chlorophyll fluorescence parameters
(e.g., Fo, Fm, Fv/Fm, PI_ABS).

- Default: Uses the DC (continuous) signal (higher signal-to-noise
  ratio).
- Set use_PAM = TRUE to use the AC (PAM) signal instead.

``` r
# Calculate parameters for single sample (DC signal)
params_single = jip_test(ojip_single, verbose = TRUE)
```

    ## Processing sample: INDUCTION-4188-20201116-10_53_39

``` r
# Calculate parameters for all samples (PAM signal)
params_all_pam = jip_test(ojip_all, use_PAM = TRUE, verbose = TRUE)
```

    ## Processing sample: INDUCTION-18510-20240308-20_40_54

    ## Processing sample: INDUCTION-18512-20240308-20_42_37

    ## Processing sample: INDUCTION-18514-20240308-20_44_22

    ## Processing sample: INDUCTION-26-20201026-16_07_50

    ## Processing sample: INDUCTION-2896-20180802-09_27_02

    ## Processing sample: INDUCTION-4188-20201116-10_53_39

    ## Processing sample: INDUCTION-484-20171225-13_15_58

    ## Processing sample: INDUCTION-485-20171225-14_12_14

    ## Processing sample: INDUCTION-486-20171225-14_33_46

    ## Processing sample: INDUCTION-487-20171225-14_33_46

    ## Warning in jip_comp(sample_data, use_PAM = use_PAM): Insufficient data points
    ## for area calculation in INDUCTION-487-20171225-14_33_46

``` r
# Calculate parameters for all samples (continous signal)
params_all= jip_test(ojip_all, verbose = TRUE)
```

    ## Processing sample: INDUCTION-18510-20240308-20_40_54

    ## Processing sample: INDUCTION-18512-20240308-20_42_37

    ## Processing sample: INDUCTION-18514-20240308-20_44_22

    ## Processing sample: INDUCTION-26-20201026-16_07_50

    ## Processing sample: INDUCTION-2896-20180802-09_27_02

    ## Processing sample: INDUCTION-4188-20201116-10_53_39

    ## Processing sample: INDUCTION-484-20171225-13_15_58

    ## Processing sample: INDUCTION-485-20171225-14_12_14

    ## Processing sample: INDUCTION-486-20171225-14_33_46

    ## Processing sample: INDUCTION-487-20171225-14_33_46

``` r
# View part of the parameters

knitr::kable(
  subset(
    params_single, 
    select = c(SOURCE, Fo, Fm, Fv, phi_Po, PI_ABS, PI_total)
  )
)
```

| SOURCE | Fo | Fm | Fv | phi_Po | PI_ABS | PI_total |
|:---|---:|---:|---:|---:|---:|---:|
| INDUCTION-4188-20201116-10_53_39 | 104849 | 402308 | 297459 | 0.739381 | 0.584275 | 0.379135 |

For a full list of calculated parameters and their definitions, see
?jip_test.

## Visualization

The `plot()` method generates publication-ready OJIP curves with
flexible customization. Fluorescence data are automatically normalized
to the range \[0, 1\] for easy comparison:

$$F=\frac{Fm−Fo}{Ft−Fo}​$$

### Single measurement

Compare DC and PAM signals for a single sample:

``` r
plot(ojip_single, main = "OJIP Curve (DC Signal)")
```

![](README_files/figure-gfm/unnamed-chunk-4-1.png)<!-- -->

``` r
plot(ojip_single, use_PAM = TRUE, main = "OJIP Curve (PAM Signal)")
```

![](README_files/figure-gfm/unnamed-chunk-4-2.png)<!-- -->

### Grouped Samples (Treatment Comparison)

Assign samples to experimental groups and plot aggregated curves:Grouped
Samples (Treatment Comparison) Assign samples to experimental groups and
plot aggregated curves:

``` r
list_data_source = unique(ojip_all$SOURCE)
# Define groups (match order of unique samples)
groups = c("2020_species", "2018_species", "2020_species", rep("2017_species", 4), rep("2024_species", 3))

# Assign groups to data
ojip_grouped = set_category_base(
  df = ojip_all,
  category = groups,
  new_col_name = "SOURCE"  # Overwrite SOURCE with group names
)

# Plot grouped curves
plot(ojip_grouped, main = "OJIP Curves by Treatment Group")
```

![](README_files/figure-gfm/unnamed-chunk-5-1.png)<!-- -->

``` r
# USE PAM signal
# plot(ojip_grouped, use_PAM = TRUE, main = "OJIP Curves by Treatment Group")
```

### Customization Parameters

All plotting functions support these flexible arguments:

| Argument      | Type      | Meaning                                 |
|---------------|-----------|-----------------------------------------|
| `use_PAM`     | logical   | `FALSE` = DC (default), `TRUE` = PAM    |
| `legend_pos`  | character | “topleft”, “bottomright”, … or `c(x,y)` |
| `col`         | vector    | Custom colours (recycled if needed)     |
| `show_labels` | logical   | Print sample IDs next to curves         |
| `alpha`       | numeric   | Transparency 0–1 (default 0.6)          |

## Principal Component Analysis (PCA)

Combine jip_test() and jip_pca() with FactoMineR/factoextra for
dimensionality reduction and group comparison:

``` r
library(FactoMineR)
library(factoextra)
library(ggplot2)  # Explicitly load ggplot2 for ggtitle()

# 1. Calculate JIP parameters (DC signal = continuous)
all_data_continuous = jip_test(ojip_all, use_PAM = FALSE, verbose = TRUE)

# 2. Preprocess with jip_pca() - SOURCE = original file names
pca_df = jip_pca(all_data_continuous)

# 3. Verify original SOURCE names (matches your 7 samples)
unique(pca_df$SOURCE)
```

    ##  [1] "INDUCTION-18510-20240308-20_40_54" "INDUCTION-18512-20240308-20_42_37"
    ##  [3] "INDUCTION-18514-20240308-20_44_22" "INDUCTION-26-20201026-16_07_50"   
    ##  [5] "INDUCTION-2896-20180802-09_27_02"  "INDUCTION-4188-20201116-10_53_39" 
    ##  [7] "INDUCTION-484-20171225-13_15_58"   "INDUCTION-485-20171225-14_12_14"  
    ##  [9] "INDUCTION-486-20171225-14_33_46"   "INDUCTION-487-20171225-14_33_46"

``` r
# 4. Define treatment groups 
treatment = c("2020_species", "2018_species", "2020_species", rep("2017_species", 4), rep("2024_species", 3))


# 5. Assign groups (use set_category_base())
pca_df = set_category_base(
  df = pca_df,
  category = treatment,
  new_col_name = "SOURCE"
)

# Verify groups 
unique(pca_df$SOURCE)
```

    ## [1] "2020_species" "2018_species" "2017_species" "2024_species"

``` r
# 6. Run PCA (no changes)
df = pca_df[, -1]  # Remove SOURCE column
final_pca = PCA(df, graph = FALSE)

# 7. Error-Free Plots (use ggtitle() instead of main=)
# Scree Plot (fixed: no main argument)
fviz_eig(final_pca, addlabels = TRUE) +
  ggtitle("Scree Plot (Continuous Signal)") +
  theme_minimal()
```

![](README_files/figure-gfm/unnamed-chunk-6-1.png)<!-- -->

``` r
# Variable Loadings Plot (fixed: no main argument)
fviz_pca_var(final_pca) +
  ggtitle("Variable Loadings (Continuous Signal)") +
  theme_minimal()
```

![](README_files/figure-gfm/unnamed-chunk-6-2.png)<!-- -->

``` r
# Sample Scores Plot (fixed: no main argument)
fviz_pca_ind(
  final_pca,
  repel = TRUE,
  col.ind = pca_df$SOURCE,
  palette = c("#E74C3C", "#3498DB", "#2ECC71", "#CDAD00"),  # 2017=Red, 2018=Blue, 2020=Green
  legend.title = element_text("Treatment Group")  # Proper legend title formatting
) +
  ggtitle("Sample Scores (Continuous Signal)") +
  theme_minimal()
```

![](README_files/figure-gfm/unnamed-chunk-6-3.png)<!-- -->

Full help: `?jiptest`

## Citation

If you use jiptest in a publication please cite:

@misc{jiptest2025,

author = {Zhu, Jiedong},

title = {jiptest: JIP-test analysis for LI-6800 OJIP curves},

year = {2025},

url = {<https://github.com/zhujiedong/jiptest>}

}

Also cite the foundational JIP-test reference:

@article{Strasser2000,

title={The fluorescence transient as a tool to characterize and screen
photosynthetic samples},

author={ Strasser, R. J. and Srivastava, A. and Tsimilli-Michael, M. },

journal={Probing Photosynthesis Mechanisms Regulation & Adaptation},

year={2000},

}

## License

MIT © Jiedong Zhu
