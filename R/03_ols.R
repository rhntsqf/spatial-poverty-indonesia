# =============================================================================
# 03_ols.R
# Model pembanding: OLS global + uji asumsi
# =============================================================================
library(sf); library(dplyr); library(car); library(lmtest)

dat <- st_read("data/processed/data_final.gpkg", quiet = TRUE)

# Y = log(p0) karena p0 menceng ke kanan (lihat 02_EDA.R)
f <- log(p0) ~ rls + tpt + ahh
saveRDS(f, "output/formula.rds")

ols <- lm(f, data = dat)
summary(ols)

vif(ols)                       # multikolinearitas
bptest(ols)                    # heteroskedastisitas
shapiro.test(residuals(ols))   # normalitas residual

# Efek dalam persen: (exp(b) - 1) * 100
round((exp(coef(ols)[-1]) - 1) * 100, 1)

saveRDS(ols, "output/ols.rds")
write.csv(broom::tidy(ols), "output/tables/ols_coef.csv", row.names = FALSE)
