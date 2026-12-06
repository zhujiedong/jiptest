
<!-- README.md is generated from README.Rmd. Please edit README.Rmd. -->

# jiptest <img src="man/figures/logo.png" align="right" height="139"/>

**Language: English \| [中文指南](README.html)**

`jiptest` reads, analyses, and visualises fast chlorophyll fluorescence
induction transients (OJIP) measured with the LI-6800. It also provides
batch processing, PCA data preparation, and one-command HTML reports.
The JIP-test definitions and equations follow the foundational work of
Strasser and Tsimilli-Michael ([Strasser, Srivastava, and
Tsimilli-Michael 2000](#ref-Strasser2000); [Strasser, Tsimilli-Michael,
and Srivastava 2004](#ref-Strasser2004); [Tsimilli-Michael
2020](#ref-TsimilliMichael2020)).

> The package is numerically tested against the published equations.
> Interpretation of the JIP-test nevertheless depends on experimental
> prerequisites such as dark adaptation, saturating irradiance, and
> curve quality. Inspect the raw transients and independently verify
> results before publication.

# Theory and calculations

## OJIP transients and characteristic points

When a dark-adapted sample is exposed to sufficiently strong continuous
light, PSII reaction centres progressively close and fluorescence rises
from its initial level to a peak. Transients are commonly displayed on a
**logarithmic time axis** to resolve the different phases, but all time
integrals must be calculated on the original linear time scale
([Strasser, Tsimilli-Michael, and Srivastava 2004](#ref-Strasser2004);
[Tsimilli-Michael 2020](#ref-TsimilliMichael2020)).

| Symbol         | Target time | Meaning                                                    |
|:---------------|------------:|:-----------------------------------------------------------|
| $F_{20\mu s}$  |     0.02 ms | Approximation to the minimum reliable initial fluorescence |
| $F_{50\mu s}$  |     0.05 ms | Start of the initial-slope calculation                     |
| $F_{100\mu s}$ |      0.1 ms | Early-kinetics reference point                             |
| $F_{300\mu s}$ |      0.3 ms | End of the initial-slope calculation                       |
| $F_J$          |        2 ms | Fluorescence at the J-step                                 |
| $F_I$          |       30 ms | Fluorescence at the I-step                                 |
| $F_P$          |  Curve peak | Maximum recorded fluorescence                              |

The package selects the observation closest to each target time. By
default, the time difference must not exceed 25% of the target time.
Otherwise, the corresponding value is `NA` and a warning is issued,
preventing silent use of inappropriate points when acquisition segments
are missing. Set `anchor_tolerance` to another value, or to `Inf`, to
change or disable this check.

The approximation $F_P=F_M$ is valid only when irradiance is strong
enough to close the reaction centres fully. Otherwise, the results
represent apparent rather than strict JIP-test parameters
([Tsimilli-Michael 2020](#ref-TsimilliMichael2020)).

## DC and modulated fluorescence signals

The LI-6800 measures non-modulated fluorescence (`DC`) directly and
computes modulated fluorescence (`FLUOR`) from the sampled signal. This
package uses `DC` by default; set `use_PAM = TRUE` to use `FLUOR`
([LI-COR Biosciences 2026](#ref-LICOR2026)).

The absolute intensities differ between these signals, so absolute
`Area_lower` and `Area_upper` values should not be compared directly
across signal types. The first modulated value at an actinic transition
can be spurious because its computation can span different illumination
steps. If the first observation is the curve maximum, inspect the raw
data and the instrument’s despike processing rather than accepting that
point as a reliable $F_M$ ([LI-COR Biosciences 2026](#ref-LICOR2026)).

## Basic parameters and normalisation

Initial, maximum, and maximum variable fluorescence are defined as:

$$
F_o \approx F_{20\mu s}, \qquad F_m=F_P, \qquad F_v=F_m-F_o.
$$

Relative variable fluorescence at the J- and I-steps is:

$$
V_J=\frac{F_J-F_o}{F_v}, \qquad
V_I=\frac{F_I-F_o}{F_v}.
$$

The `NORM_DC` and `NORM_FLUOR` columns used for plotting contain
relative variable fluorescence for the complete transient:

$$
\boxed{V_t=\frac{F_t-F_o}{F_m-F_o}}.
$$

This is not whole-curve min–max scaling. Values are not clamped to
$[0,1]$, so noisy early observations can be slightly negative. If
$F_v\leq 0$, normalised values are set to `NA` with a warning.

## Areas below and above the curve

### Lower area

The geometric area between the zero-fluorescence baseline and the curve
is:

$$
\boxed{Area_{\mathrm{lower}}=\int_0^{t_{Fm}}F_t\,dt}.
$$

It includes the substantial baseline contribution from $F_o$. It is
returned as an independent geometric quantity and is not used for the
standard $S_m$ parameter.

### Upper complementary area

The area between the fluorescence curve and the horizontal $F_m$ line
is:

$$
\boxed{Area_{\mathrm{upper}}=\int_0^{t_{Fm}}(F_m-F_t)\,dt}.
$$

The standard JIP-test `Area` denotes this complementary area ([Strasser,
Tsimilli-Michael, and Srivastava 2004](#ref-Strasser2004);
[Tsimilli-Michael 2020](#ref-TsimilliMichael2020)). The two areas
satisfy:

$$
Area_{\mathrm{lower}}+Area_{\mathrm{upper}}=F_m\,t_{Fm}.
$$

### Numerical integration

Integration uses the trapezoidal rule on the **original linear time
scale**. For adjacent observations $(t_i,F_i)$ and $(t_{i+1},F_{i+1})$:

$$
A_i=\frac{F_i+F_{i+1}}{2}(t_{i+1}-t_i).
$$

If the first record occurs after $t=0$, $F_o$ is held constant back to
time zero. The upper area is then obtained as
$F_m t_{Fm}-Area_{\mathrm{lower}}$. Logarithmic time is reserved for
plotting because:

$$
\int F_t\,d\log t \neq \int F_t\,dt.
$$

The trapezoidal rule naturally incorporates the actual sampling
intervals. No artificial densification is required, and the method
avoids the overshoot that high-order splines can produce on noisy
transients.

## Parameters derived from area and initial slope

The normalised initial slope, normalised complementary area, and
approximate O–J phase area are:

$$
M_O=4\frac{F_{300\mu s}-F_{50\mu s}}{F_v},
$$

$$
\boxed{S_m=\frac{Area_{\mathrm{upper}}}{F_v}}, \qquad
S_s=\frac{V_J}{M_O}.
$$

Total electron carriers per reaction centre and the turnover number of
$Q_A$ are:

$$
EC_0/RC=S_m, \qquad N=S_m\frac{M_O}{V_J}.
$$

Consequently, `Sm`, `ECo_RC`, and `N` use `Area_upper`, not `Area_lower`
([Tsimilli-Michael 2020](#ref-TsimilliMichael2020)).

## Quantum yields and transfer probabilities

$$
\phi_{Po}=1-\frac{F_o}{F_m},
$$

$$
\phi_{Eo}=\phi_{Po}(1-V_J), \qquad
\phi_{Ro}=\phi_{Po}(1-V_I),
$$

$$
\psi_{Eo}=1-V_J, \qquad
\delta_{Ro}=\frac{1-V_I}{1-V_J}.
$$

## Energy fluxes per reaction centre

$$
ABS/RC=M_O\frac{1}{V_J}\frac{1}{\phi_{Po}},
$$

$$
TR_0/RC=M_O\frac{1}{V_J},
$$

$$
ET_0/RC=TR_0/RC\,(1-V_J),
$$

$$
RE_0/RC=ET_0/RC\,\delta_{Ro}
      =M_O\frac{1}{V_J}(1-V_I).
$$

These expressions follow the definitions in the appendix of the
revisiting review ([Tsimilli-Michael 2020](#ref-TsimilliMichael2020)).

## Reaction-centre ratios and performance indices

$$
RC/ABS=(ABS/RC)^{-1}=\phi_{Po}\frac{V_J}{M_O},
$$

$$
\gamma_{RC}=\frac{RC/ABS}{1+RC/ABS},
$$

$$
PI_{ABS}=\frac{\gamma_{RC}}{1-\gamma_{RC}}
         \frac{\phi_{Po}}{1-\phi_{Po}}
         \frac{\psi_{Eo}}{1-\psi_{Eo}},
$$

$$
PI_{total}=PI_{ABS}\frac{\delta_{Ro}}{1-\delta_{Ro}}.
$$

For the biophysical origin of the complementary area and its
relationship to $Q_A$ reduction and electron-transport turnover, see
also the practical review by Kalaji and colleagues ([Kalaji et al.
2014](#ref-Kalaji2014)).

# Usage

## One-command data overview (recommended first step)

`jiptest_quickview()` reads all LI-6800 Excel files in a directory,
calculates DC and PAM parameters, plots the transients, and creates an
HTML report plus two CSV result files. The following examples are
demonstrations and are not run while building the README:

``` r
library(jiptest)

jiptest_quickview(
  input_dir = "path/to/induction_files",
  output_dir = "path/to/quickview_output"
)
```

Output files:

- `jiptest_quickview.html`: transient and parameter report;
- `jiptest_quickview_dc.csv`: results calculated from the DC signal;
- `jiptest_quickview_pam.csv`: results calculated from the PAM signal.

Optional group labels can be supplied for the input files:

``` r
my_groups = c("control", "control", "treatment", "treatment")
jiptest_quickview(
  input_dir = "path/to/induction_files",
  output_dir = "path/to/quickview_output",
  groups = my_groups
)
```

## Installation

Install the development version from GitHub or Gitee:

``` r
if (!requireNamespace("devtools", quietly = TRUE)) {
  install.packages("devtools")
}

devtools::install_github("zhujiedong/jiptest")
devtools::install_git("https://gitee.com/zhu_jie_dong/jiptest")
```

## Workflow

| Step | Function               | Purpose                        |
|:-----|:-----------------------|:-------------------------------|
| 1    | `read_induction()`     | Read one induction transient   |
| 2    | `read_all_induction()` | Read a directory of transients |
| 3    | `jip_test()`           | Calculate JIP-test parameters  |
| 4    | `plot()`               | Plot $V_t$ OJIP transients     |
| 5    | `jip_pca()`            | Prepare input data for PCA     |

``` r
library(jiptest)
```

## Data import

### Single file

``` r
ojip_single = read_induction(
  "inst/extdata/ojip/INDUCTION-4188-20201116-10_53_39.xlsx"
)

knitr::kable(
  head(ojip_single[, c("SOURCE", "MILLI_SEC", "DC", "FLUOR", "NORM_DC")])
)
```

|     | SOURCE                           | MILLI_SEC |     DC | FLUOR |    NORM_DC |
|:----|:---------------------------------|----------:|-------:|------:|-----------:|
| 7   | INDUCTION-4188-20201116-10_53_39 | 0.0020266 |  96040 |   621 | -0.0296142 |
| 8   | INDUCTION-4188-20201116-10_53_39 | 0.0060797 |  98161 |   621 | -0.0224838 |
| 9   | INDUCTION-4188-20201116-10_53_39 | 0.0101328 | 100331 |   620 | -0.0151886 |
| 10  | INDUCTION-4188-20201116-10_53_39 | 0.0141859 | 102577 |   649 | -0.0076380 |
| 11  | INDUCTION-4188-20201116-10_53_39 | 0.0180006 | 104849 |   629 |  0.0000000 |
| 12  | INDUCTION-4188-20201116-10_53_39 | 0.0220537 | 107214 |   674 |  0.0079507 |

### Batch import

``` r
ojip_all = read_all_induction(
  "inst/extdata/ojip",
  pattern = "\\.xlsx$",
  verbose = FALSE
)
```

    ## Warning in normalise_vt(df_processed$FLUOR, "FLUOR"): Non-positive variable
    ## fluorescence for FLUOR. NORM_FLUOR set to NA.

``` r
cat("Number of samples:", length(unique(ojip_all$SOURCE)), "\n")
```

    ## Number of samples: 10

``` r
cat("Total data rows:", nrow(ojip_all), "\n")
```

    ## Total data rows: 7212

## Calculate JIP-test parameters

``` r
params_single = jip_test(ojip_single)
params_all = jip_test(ojip_all)
params_all_pam = jip_test(ojip_all, use_PAM = TRUE)
```

    ## Warning in jip_comp(sample_data, use_PAM = use_PAM, anchor_tolerance =
    ## anchor_tolerance): Insufficient data points for area calculation in
    ## INDUCTION-487-20171225-14_33_46

``` r
knitr::kable(
  params_single[, c(
    "SOURCE", "Fo", "Fm", "Fv", "Area_lower", "Area_upper",
    "Sm", "N", "phi_Po", "PI_ABS", "PI_total"
  )],
  digits = 4
)
```

| SOURCE                           |     Fo |     Fm |     Fv | Area_lower | Area_upper |      Sm |       N | phi_Po | PI_ABS | PI_total |
|:---------------------------------|-------:|-------:|-------:|-----------:|-----------:|--------:|--------:|-------:|-------:|---------:|
| INDUCTION-4188-20201116-10_53_39 | 104849 | 402308 | 297459 |   63944575 |    5251596 | 17.6549 | 52.6213 | 0.7394 | 0.5843 |   0.3791 |

A first-point peak warning in the batch PAM calculation indicates a
data-quality issue that should be investigated in the raw transient. See
`?jip_comp` for complete parameter documentation.

### Calculate areas separately

``` r
area_cal(ojip_single, use_PAM = FALSE, type = "lower")
```

    ## [1] 63944575

``` r
area_cal(ojip_single, use_PAM = FALSE, type = "upper")
```

    ## [1] 5251596

## Visualisation

The y-axis shows $V_t$, and the x-axis uses logarithmic time by default.
`type` and other graphical parameters are passed to `points()` without
being forwarded repeatedly to axis and legend functions.

``` r
plot(
  ojip_single,
  type = "o",
  cex = 0.8,
  main = "OJIP Curve (DC Signal)"
)
```

![](README_files/figure-gfm/plot-single-1.png)<!-- -->

``` r
plot(
  ojip_single,
  use_PAM = TRUE,
  type = "l",
  add_f0 = TRUE,
  main = "OJIP Curve (PAM Signal)"
)
```

![](README_files/figure-gfm/plot-pam-1.png)<!-- -->

Frequently used arguments:

| Argument      | Meaning                                           |
|:--------------|:--------------------------------------------------|
| `use_PAM`     | `FALSE` for DC; `TRUE` for PAM                    |
| `type`        | `"p"`, `"l"`, `"b"`, `"o"`, and other point types |
| `col`         | Custom colours                                    |
| `legend_pos`  | Legend position                                   |
| `add_f0`      | Draw the 20 μs reference line; default `FALSE`    |
| `show_labels` | Show sample names at curve endpoints              |
| `alpha`       | Colour transparency                               |

### Grouped display

This example maps files to treatment groups. Replicate transients within
a group share a colour; group mean curves are not calculated
automatically:

``` r
groups = c(
  "2020_species", "2018_species", "2020_species",
  rep("2017_species", 4), rep("2024_species", 3)
)

ojip_grouped = set_category_base(
  df = ojip_all,
  category = groups,
  new_col_name = "SOURCE"
)

plot(ojip_grouped, type = "l", main = "OJIP Curves by Treatment Group")
```

![](README_files/figure-gfm/plot-groups-1.png)<!-- -->

## Principal Component Analysis (PCA)

`jip_pca()` preserves `SOURCE` and prepares the numeric parameters. The
following example runs when `FactoMineR` and `factoextra` are installed:

``` r
library(FactoMineR)
library(factoextra)
library(ggplot2)

pca_df = jip_pca(params_all)
pca_input = pca_df[, -1]
final_pca = PCA(pca_input, graph = FALSE)

fviz_eig(final_pca, addlabels = TRUE) + ggtitle("Scree Plot")
fviz_pca_var(final_pca, repel = TRUE) + ggtitle("Variable Loadings")
fviz_pca_ind(
  final_pca,
  repel = TRUE,
  col.ind = pca_df$SOURCE,
  legend.title = "Sample"
) + ggtitle("Sample Scores")
```

## Cite this project

If you use the package in research, cite `jiptest` ([Zhu
2025](#ref-jiptest2025)) together with the methodological references
relevant to the theory and equations used.

### Plain-text format

> Zhu, J. (2025). *jiptest: JIP-test analysis for LI-6800 OJIP curves*
> (R package version 0.0.0.9000).
> <https://github.com/zhujiedong/jiptest>

### BibTeX format

``` bibtex
@misc{jiptest2025,
  author = {Zhu, Jiedong},
  title  = {jiptest: JIP-test analysis for LI-6800 OJIP curves},
  year   = {2025},
  note   = {R package version 0.0.0.9000},
  url    = {https://github.com/zhujiedong/jiptest}
}
```

Both formats are also available directly in R:

``` r
citation("jiptest")
toBibtex(citation("jiptest"))
```

Bibliographic entries for the README are managed in `references.bib`;
package citation information is also stored in `inst/CITATION`.

## License

MIT © Jiedong Zhu

# References

<div id="refs" class="references csl-bib-body hanging-indent"
entry-spacing="0">

<div id="ref-Kalaji2014" class="csl-entry">

Kalaji, Hazem M., Gert Schansker, Richard J. Ladle, Vasilij Goltsev,
Karolina Bosa, Suleyman I. Allakhverdiev, Marian Brestic, et al. 2014.
“Frequently Asked Questions about in Vivo Chlorophyll Fluorescence:
Practical Issues.” *Photosynthesis Research* 122 (2): 121–58.
<https://doi.org/10.1007/s11120-014-0024-6>.

</div>

<div id="ref-LICOR2026" class="csl-entry">

LI-COR Biosciences. 2026. *Using the LI-6800 Portable Photosynthesis
System: Firmware V2.2*. Lincoln, Nebraska: LI-COR Biosciences.
<https://www.licor.com/support/LI-6800/manuals.html>.

</div>

<div id="ref-Strasser2000" class="csl-entry">

Strasser, Reto J., Alaka Srivastava, and Merope Tsimilli-Michael. 2000.
“The Fluorescence Transient as a Tool to Characterize and Screen
Photosynthetic Samples.” In *Probing Photosynthesis: Mechanisms,
Regulation and Adaptation*, edited by Mohammad Yunus, Uday Pathre, and
Prasanna Mohanty, 445–83. London: Taylor; Francis.

</div>

<div id="ref-Strasser2004" class="csl-entry">

Strasser, Reto J., Merope Tsimilli-Michael, and Alaka Srivastava. 2004.
“Analysis of the Chlorophyll a Fluorescence Transient.” In *Chlorophyll
a Fluorescence: A Signature of Photosynthesis*, edited by George C.
Papageorgiou and Govindjee, 19:321–62. Advances in Photosynthesis and
Respiration. Dordrecht: Springer.
<https://doi.org/10.1007/978-1-4020-3218-9_12>.

</div>

<div id="ref-TsimilliMichael2020" class="csl-entry">

Tsimilli-Michael, Merope. 2020. “Revisiting JIP-Test: An Educative
Review on Concepts, Assumptions, Approximations, Definitions and
Terminology.” *Photosynthetica* 58 (SI): 275–92.
<https://doi.org/10.32615/ps.2019.150>.

</div>

<div id="ref-jiptest2025" class="csl-entry">

Zhu, Jiedong. 2025. “Jiptest: JIP-Test Analysis for LI-6800 OJIP
Curves.” <https://github.com/zhujiedong/jiptest>.

</div>

</div>
