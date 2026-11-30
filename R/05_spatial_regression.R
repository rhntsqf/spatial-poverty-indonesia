# =============================================================================
# 05_spatial_regression.R
# Uji LM untuk memilih SAR vs SEM, estimasi keduanya, dan impacts SAR
# =============================================================================
library(sf); library(dplyr); library(spdep); library(spatialreg)

dat <- st_read("data/processed/data_final.gpkg", quiet = TRUE)
ols <- readRDS("output/ols.rds")
lw  <- readRDS("output/lw.rds")
f   <- readRDS("output/formula.rds")

# 0. Catatan: graf k-NN terpecah menjadi beberapa sub-graf. Lihat ukurannya:
comp <- n.comp.nb(lw$neighbours)
table(comp$comp.id)                   # ukuran tiap sub-graf (untuk README)

# 1. Uji Lagrange Multiplier (spdep >= 1.3); versi lama: lm.LMtests()
lm_tests <- if (exists("lm.RStests")) lm.RStests(ols, lw, test = "all") else
  lm.LMtests(ols, lw, test = "all")
print(lm_tests)

# 2. Estimasi SAR dan SEM
sar <- lagsarlm(f, data = dat, listw = lw)
sem <- errorsarlm(f, data = dat, listw = lw)
summary(sar)
summary(sem)

# 3. SAR: koefisien bukan efek marginal -> direct / indirect / total impacts
set.seed(2026)
imp <- impacts(sar, listw = lw, R = 500)
summary(imp, zstats = TRUE, short = TRUE)

# 4. Apakah residual masih mengelompok?
moran.test(residuals(sar), lw)
moran.test(residuals(sem), lw)

# 5. AIC
c(OLS = AIC(ols), SAR = AIC(sar), SEM = AIC(sem))

saveRDS(sar, "output/sar.rds")
saveRDS(sem, "output/sem.rds")

# =============================================================================
# 6. Uji ketahanan: bandingkan SEM dengan k terpilih vs k = 6 (graf terpecah).
#    Kalau koefisien mirip, hasil tidak bergantung pada pilihan k.
# =============================================================================
coords <- st_coordinates(st_point_on_surface(st_geometry(dat)))
lw6    <- nb2listw(knn2nb(knearneigh(coords, k = 6, longlat = TRUE)), style = "W")
sem6   <- errorsarlm(f, data = dat, listw = lw6)

robust <- data.frame(
  koef   = names(coef(sem)),
  k_pilih = round(coef(sem), 4),
  k6      = round(coef(sem6), 4)
)
robust
c(AIC_k_pilih = AIC(sem), AIC_k6 = AIC(sem6))
write.csv(robust, "output/tables/robustness_k.csv", row.names = FALSE)
