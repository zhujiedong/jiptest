
<!-- README.md and README.html are generated from README.Rmd. Please edit README.Rmd. -->

# jiptest <img src="man/figures/logo.png" align="right" height="139"/>

`jiptest` 用于读取、计算和可视化 LI-6800
测量的快速叶绿素荧光诱导曲线（OJIP），并提供批量处理、PCA 数据整理和一键
HTML 报告功能。JIP-test 的参数定义与公式主要依据 Strasser 等和
Tsimilli-Michael 的经典文献 ([Strasser, Srivastava, and Tsimilli-Michael
2000](#ref-Strasser2000); [Strasser, Tsimilli-Michael, and Srivastava
2004](#ref-Strasser2004); [Tsimilli-Michael
2020](#ref-TsimilliMichael2020))。

> 本包已按文献公式进行数值测试，但 JIP-test
> 的解释依赖暗适应、饱和光强和曲线质量等实验前提。用于论文前，仍应检查原始曲线并独立验证结果。

# 理论与计算

## OJIP 曲线与特征点

暗适应样品受到足够强的连续光照射后，PSII
反应中心逐渐关闭，荧光由初始水平上升至峰值。常在**对数时间坐标**上展示曲线，以辨认不同相位，但参数积分必须使用原始线性时间
([Strasser, Tsimilli-Michael, and Srivastava 2004](#ref-Strasser2004);
[Tsimilli-Michael 2020](#ref-TsimilliMichael2020))。

| 符号           | 目标时间 | 含义                   |
|:---------------|---------:|:-----------------------|
| $F_{20\mu s}$  |  0.02 ms | 最小可靠初始荧光的近似 |
| $F_{50\mu s}$  |  0.05 ms | 初始斜率计算起点       |
| $F_{100\mu s}$ |   0.1 ms | 早期动力学参考点       |
| $F_{300\mu s}$ |   0.3 ms | 初始斜率计算终点       |
| $F_J$          |     2 ms | J-step 荧光            |
| $F_I$          |    30 ms | I-step 荧光            |
| $F_P$          | 曲线峰值 | 最大记录荧光           |

程序选择离目标时间最近的实测点。默认要求时间偏差不超过目标时间的
25%；超出时返回 `NA`
并发出警告，避免在数据缺段时静默使用不合适的点。可通过
`anchor_tolerance` 调整，`Inf` 表示不限制。

只有当光强足以使反应中心完全关闭时，才能近似认为
$F_P=F_M$；否则得到的是表观参数，而不是严格意义上的标准 JIP-test 参数
([Tsimilli-Michael 2020](#ref-TsimilliMichael2020))。

## DC 与调制荧光信号

LI-6800 直接测量非调制荧光 `DC`，并由采样信号计算调制荧光
`FLUOR`。本包默认使用 `DC`，也可通过 `use_PAM = TRUE` 使用 `FLUOR`
([LI-COR Biosciences 2026](#ref-LICOR2026))。

两种信号的绝对强度不同，因此 `Area_lower` 和 `Area_upper`
的绝对值不应直接跨信号比较。光化光变化处的首个调制荧光值可能跨越不同阶段计算而产生尖峰；遇到首点即最大值的曲线，应检查原始数据和仪器的
despike 处理，而不是把该峰值直接当作可靠的 $F_M$ ([LI-COR Biosciences
2026](#ref-LICOR2026))。

## 基础参数与标准化

初始荧光、最大荧光和最大可变荧光定义为：

$$
F_o \approx F_{20\mu s}, \qquad F_m=F_P, \qquad F_v=F_m-F_o.
$$

J 点和 I 点的相对可变荧光为：

$$
V_J=\frac{F_J-F_o}{F_v}, \qquad
V_I=\frac{F_I-F_o}{F_v}.
$$

绘图使用的 `NORM_DC` 和 `NORM_FLUOR` 是完整曲线的相对可变荧光：

$$
\boxed{V_t=\frac{F_t-F_o}{F_m-F_o}}.
$$

这不是简单的全曲线 min–max 缩放。程序不会把数值强制截断到
$[0,1]$，因此早期噪声点可以略小于 0；当 $F_v\leq 0$ 时，标准化结果设为
`NA` 并警告。

## 曲线下部与上部面积

### 下部面积

从荧光零基线到曲线之间的几何面积：

$$
\boxed{Area_{\mathrm{lower}}=\int_0^{t_{Fm}}F_t\,dt}.
$$

它包含 $F_o$ 所贡献的大块基线面积，作为独立几何参数输出，不用于标准
$S_m$。

### 上部互补面积

荧光曲线与 $F_m$ 水平线之间的面积：

$$
\boxed{Area_{\mathrm{upper}}=\int_0^{t_{Fm}}(F_m-F_t)\,dt}.
$$

标准 JIP-test 的 `Area` 指这一互补面积 ([Strasser, Tsimilli-Michael, and
Srivastava 2004](#ref-Strasser2004); [Tsimilli-Michael
2020](#ref-TsimilliMichael2020))。两块面积满足：

$$
Area_{\mathrm{lower}}+Area_{\mathrm{upper}}=F_m\,t_{Fm}.
$$

### 数值积分算法

程序在**原始线性时间**上使用梯形法。对相邻实测点 $(t_i,F_i)$ 和
$(t_{i+1},F_{i+1})$：

$$
A_i=\frac{F_i+F_{i+1}}{2}(t_{i+1}-t_i).
$$

若首个记录晚于 $t=0$，则将 $F_o$ 近似延拓到时间零点。上部面积通过
$F_m t_{Fm}-Area_{\mathrm{lower}}$ 得到。对数时间只用于绘图，因为

$$
\int F_t\,d\log t \neq \int F_t\,dt.
$$

梯形法会自然利用真实采样间隔，无需为了积分而人为加密数据，也避免了高阶样条在噪声曲线上过冲的风险。

## 面积及初始斜率派生参数

初始相对斜率、归一化互补面积和 O–J 相近似面积为：

$$
M_O=4\frac{F_{300\mu s}-F_{50\mu s}}{F_v},
$$

$$
\boxed{S_m=\frac{Area_{\mathrm{upper}}}{F_v}}, \qquad
S_s=\frac{V_J}{M_O}.
$$

总电子载体容量和 $Q_A$ 周转数为：

$$
EC_0/RC=S_m, \qquad N=S_m\frac{M_O}{V_J}.
$$

因此，`Sm`、`ECo_RC` 和 `N` 均使用 `Area_upper`，而不是 `Area_lower`
([Tsimilli-Michael 2020](#ref-TsimilliMichael2020))。

## 量子产额与传递概率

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

## 单位反应中心能量通量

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

这些公式与文献附录中的定义一致 ([Tsimilli-Michael
2020](#ref-TsimilliMichael2020))。

## 反应中心比例与性能指数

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

关于互补面积的生物学来源及其与 $Q_A$ 还原、电子传递周转的关系，也可参见
Kalaji 等的实践综述 ([Kalaji et al. 2014](#ref-Kalaji2014))。

# 使用

## 一键快速查看数据（推荐首先运行）

`jiptest_quickview()` 可批量读取一个目录中的 LI-6800 Excel 文件，计算 DC
和 PAM 参数，绘制曲线，并一次生成 HTML 报告及两个 CSV
结果文件。此处仅演示，不在构建 README 时运行：

``` r
library(jiptest)

jiptest_quickview(
  input_dir = "path/to/induction_files",
  output_dir = "path/to/quickview_output"
)
```

输出文件：

- `jiptest_quickview.html`：曲线和参数报告；
- `jiptest_quickview_dc.csv`：DC 信号计算结果；
- `jiptest_quickview_pam.csv`：PAM 信号计算结果。

也可为每个输入文件指定分组标签：

``` r
my_groups = c("control", "control", "treatment", "treatment")
jiptest_quickview(
  input_dir = "path/to/induction_files",
  output_dir = "path/to/quickview_output",
  groups = my_groups
)
```

## 安装

目前可从 GitHub 或 Gitee 安装开发版本：

``` r
if (!requireNamespace("devtools", quietly = TRUE)) {
  install.packages("devtools")
}

devtools::install_github("zhujiedong/jiptest")
devtools::install_git("https://gitee.com/zhu_jie_dong/jiptest")
```

## 工作流程

| 步骤 | 函数                   | 用途                 |
|:-----|:-----------------------|:---------------------|
| 1    | `read_induction()`     | 读取单条诱导曲线     |
| 2    | `read_all_induction()` | 批量读取目录         |
| 3    | `jip_test()`           | 计算 JIP-test 参数   |
| 4    | `plot()`               | 绘制 $V_t$ OJIP 曲线 |
| 5    | `jip_pca()`            | 整理 PCA 输入数据    |

``` r
library(jiptest)
```

## 数据导入

### 单个文件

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

### 批量读取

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

## 计算 JIP-test 参数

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

上述 PAM
批量计算若出现首点峰值警告，是数据质量检查在起作用，应回到原始曲线排查。完整参数说明见
`?jip_comp`。

### 单独计算面积

``` r
area_cal(ojip_single, use_PAM = FALSE, type = "lower")
```

    ## [1] 63944575

``` r
area_cal(ojip_single, use_PAM = FALSE, type = "upper")
```

    ## [1] 5251596

## 可视化

绘图纵轴为 $V_t$，横轴默认使用对数时间。`type` 和其他图形参数会传递给
`points()`，不会再重复传给坐标轴和图例函数。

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

常用参数：

| 参数          | 含义                                |
|:--------------|:------------------------------------|
| `use_PAM`     | `FALSE` 使用 DC；`TRUE` 使用 PAM    |
| `type`        | `"p"`、`"l"`、`"b"`、`"o"` 等       |
| `col`         | 自定义颜色                          |
| `legend_pos`  | 图例位置                            |
| `add_f0`      | 是否绘制 20 μs 参考线，默认 `FALSE` |
| `show_labels` | 是否在曲线末端显示样本名            |
| `alpha`       | 颜色透明度                          |

### 分组显示

下面的操作把不同文件映射到处理组；同一组内的重复曲线使用相同颜色，并不会自动计算组平均曲线：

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

`jip_pca()` 会保留 `SOURCE` 并整理数值参数。以下示例在安装 `FactoMineR`
和 `factoextra` 后运行：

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

## 引用本项目

如果在研究中使用了本包，请引用 `jiptest` ([Zhu
2025](#ref-jiptest2025))，并引用与所用理论和公式相对应的方法文献。

### 常规格式

> Zhu, J. (2025). *jiptest: JIP-test analysis for LI-6800 OJIP curves*
> (R package version 0.0.0.9000).
> <https://github.com/zhujiedong/jiptest>

### BibTeX 格式

``` bibtex
@misc{jiptest2025,
  author = {Zhu, Jiedong},
  title  = {jiptest: JIP-test analysis for LI-6800 OJIP curves},
  year   = {2025},
  note   = {R package version 0.0.0.9000},
  url    = {https://github.com/zhujiedong/jiptest}
}
```

在 R 中也可以直接获取这两种格式：

``` r
citation("jiptest")
toBibtex(citation("jiptest"))
```

README 的参考文献由根目录 `references.bib` 统一管理，R
包引用信息同时保存在 `inst/CITATION`。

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
