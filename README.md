# Spatial Heterogeneity of Poverty Determinants in Indonesia

Do education, health, and unemployment relate to poverty in the same way across Indonesia?
This project analyses **497 regencies/municipalities** using BPS 2024 data and shows that
they do not: poverty is strongly clustered in space, and the effects of education and
health vary significantly from region to region.

![LISA clusters of poverty](output/figures/05_peta_lisa.png)

## Key findings

- **Poverty is strongly spatially clustered** (Moran's I = 0.66, p < 0.001). Significant
  poverty hot spots (LISA High-High, 84 regions) are concentrated in Papua (40 regions),
  East Nusa Tenggara (20), Aceh (12) and Maluku (6).
- **OLS is misspecified.** After controlling for education, health and unemployment,
  residuals remain almost as clustered as poverty itself (Moran's I = 0.58).
- **A spatial error model (SEM) fits best among global models** (robust LM-error = 249.2 vs
  LM-lag = 25.6; AIC 268 vs 313 for SAR and 638 for OLS; residual Moran's I p = 0.80).
  λ = 0.82 points to strong, spatially clustered factors not captured by the model.
- **Correcting for spatial dependence halves the apparent health effect.** One more year of
  life expectancy is associated with 6.3% lower poverty under OLS, but only 2.7% under SEM.
  The education effect is stable (−11.1% under OLS, −12.1% under SEM per extra year of schooling).
- **The effects are not uniform (GWR).** GWR has the lowest AICc (257 vs 268 for SEM), and a
  Monte Carlo test confirms that the education and health coefficients vary significantly
  across space (p < 0.01). Education is significant in 62% of regions, strongest in Java and
  Kalimantan (−10% to −25% poverty per extra year of schooling).
- **A local exception.** In South Sumatra, Jambi and Bangka Belitung the education association
  turns positive. Local diagnostics (VIF < 5, condition number < 16) rule out local
  multicollinearity; one hypothesis is commodity-based local economies (tin, oil, coal,
  plantations) where income is less tied to schooling. This needs further variables to test.
- **Unemployment (TPT) is not a reliable poverty indicator here:** not significant globally,
  and its spatial variation is not significant (Monte Carlo p = 0.34).

![GWR coefficient for mean years of schooling](output/figures/06_gwr_rls.png)

## Model comparison

| Model | AICc  | Moran's I of residuals | p       |
|-------|-------|------------------------|---------|
| OLS   | 637.9 | 0.583                  | < 0.001 |
| SAR   | 313.6 | 0.091                  | < 0.001 |
| SEM   | 268.1 | −0.019                 | 0.797   |
| GWR   | 257.4 | 0.038                  | 0.029   |

## Methods

1. **OLS** baseline: `log(P0) ~ RLS + TPT + UHH`. P0 is log-transformed because it is
   strongly right-skewed; coefficients are read as % change via (exp(b) − 1) × 100.
2. **Spatial weights:** k-nearest neighbours (Indonesia is an archipelago, so contiguity
   leaves many islands without neighbours). k = 8 is the **smallest k that gives a connected
   neighbour graph**; with k = 6 the graph splits into three disconnected blocks.
3. **Global and local Moran's I (LISA)** on log(P0) and on OLS residuals.
4. **Spatial regression:** Lagrange Multiplier tests, then SAR and SEM by maximum likelihood.
5. **GWR:** adaptive bisquare kernel, bandwidth chosen by AICc (45 nearest neighbours),
   great-circle distances; Monte Carlo test of non-stationarity (99 simulations);
   local collinearity diagnostics on centred predictors.

## Robustness

- SEM coefficients barely change between k = 8 and k = 6 (education −0.129 vs −0.124,
  health −0.028 vs −0.028; see `output/tables/robustness_k.csv`).
- No local multicollinearity anywhere in the GWR (maximum local VIF 5.0, maximum local
  condition number 15.8, computed on centred predictors).

## Data

| Variable | Description | Source |
|---|---|---|
| `p0`  | Poverty headcount ratio (%), 2024 | BPS |
| `rls` | Mean years of schooling, 2024 | BPS (HDI component) |
| `tpt` | Open unemployment rate (%), August 2024 Sakernas | BPS |
| `ahh` | Life expectancy (years), 2024 | BPS |
| Boundaries | Level-2 administrative boundaries | GADM 4.1 |

The cleaned indicator table is in `data/raw/indikator_kabkota.csv`. Download the boundary
file (GeoJSON, level 2) from <https://gadm.org/download_country.html> and save it as
`data/raw/gadm41_IDN_2.json`.

## Limitations

- **Coverage:** 497 of 514 regencies/municipalities. Seventeen regencies created by recent
  splits (e.g. Pangandaran, Malaka, Mahakam Ulu, Pegunungan Arfak) have no polygon in GADM 4.1.
  Parent polygons still include the area of their split-off regencies.
- **Life expectancy** is the average of the male and female figures published by BPS, not
  the official combined figure; it is suitable for cross-regional comparison only.
- **Sanitation** access was collected but left out because it is missing for three Papua
  regencies with very high poverty, whose exclusion would bias the sample.
- Results are **associations from cross-sectional data**, not causal effects.
- Local significance (|t| > 1.96) in LISA and GWR is not corrected for multiple testing.
- GWR residuals still show weak spatial autocorrelation (Moran's I = 0.04, p = 0.03).

## How to run

Open `spatial-poverty-indonesia.Rproj` in RStudio and run the scripts in `R/` in order:

```
01_Data_Prep.R           merge BPS indicators with GADM boundaries
02_EDA.R                 descriptive statistics, correlations, poverty map
03_ols.R                 OLS baseline and assumption tests
04_spatial_autocorr.R    spatial weights, Moran's I, LISA
05_spatial_regression.R  LM tests, SAR, SEM, robustness to k
06_gwr.R                 GWR, coefficient maps, model comparison, local diagnostics
```

R packages: `sf`, `dplyr`, `tidyr`, `readr`, `stringr`, `ggplot2`, `corrplot`, `car`,
`lmtest`, `broom`, `spdep`, `spatialreg`, `GWmodel`.

## Author

Raihan Tsaqif · Statistics, Universitas Padjadjaran · muhamad.raihan2007@gmail.com
