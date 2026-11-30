# =============================================================================
# 06_gwr.R
# Geographically Weighted Regression + peta koefisien + perbandingan model
# =============================================================================
library(sf); library(dplyr); library(GWmodel); library(spdep); library(ggplot2)

dat <- st_read("data/processed/data_final.gpkg", quiet = TRUE)
dat$logp0 <- log(dat$p0)
f_gwr  <- logp0 ~ rls + tpt + ahh        # sama dengan model lain, Y sudah di-log
dat_sp <- as(dat, "Spatial")             # GWmodel memakai objek sp

# 1. Bandwidth optimal (jumlah tetangga), kernel bisquare adaptif, kriteria AICc
bw <- bw.gwr(f_gwr, data = dat_sp, approach = "AICc",
             kernel = "bisquare", adaptive = TRUE, longlat = TRUE)
bw

# 2. Estimasi GWR
gwr <- gwr.basic(f_gwr, data = dat_sp, bw = bw,
                 kernel = "bisquare", adaptive = TRUE, longlat = TRUE)
gwr
saveRDS(gwr, "output/gwr.rds")

gwr_sf <- st_as_sf(gwr$SDF)

# 3. Ringkasan koefisien lokal
summary(st_drop_geometry(gwr_sf)[, c("rls", "tpt", "ahh", "Local_R2")])

# Berapa persen wilayah yang efeknya signifikan (|t| > 1,96)?
sapply(c("rls", "tpt", "ahh"),
       function(v) round(mean(abs(gwr_sf[[paste0(v, "_TV")]]) > 1.96) * 100, 1))

# 4. Peta koefisien, dalam % perubahan kemiskinan, hanya yang signifikan
label <- c(rls = "+1 tahun rata-rata lama sekolah",
           tpt = "+1 poin pengangguran terbuka",
           ahh = "+1 tahun harapan hidup")
for (v in names(label)) {
  gwr_sf$efek <- ifelse(abs(gwr_sf[[paste0(v, "_TV")]]) > 1.96,
                        (exp(gwr_sf[[v]]) - 1) * 100, NA)
  p <- ggplot(gwr_sf) +
    geom_sf(aes(fill = efek), color = NA) +
    scale_fill_gradient2(low = "#2166ac", mid = "#f7f7f7", high = "#b2182b",
                         midpoint = 0, na.value = "grey85",
                         name = "Perubahan\nkemiskinan (%)") +
    labs(title = paste("Efek lokal:", label[v]),
         subtitle = "Abu-abu = tidak signifikan (|t| < 1,96)") +
    theme_void()
  ggsave(paste0("output/figures/06_gwr_", v, ".png"), plot = p,
         width = 10, height = 4.8, dpi = 300)
}

# 5. Peta R2 lokal
p_r2 <- ggplot(gwr_sf) +
  geom_sf(aes(fill = Local_R2), color = NA) +
  scale_fill_viridis_c(option = "viridis", name = "R² lokal") +
  theme_void()
ggsave("output/figures/07_gwr_r2.png", plot = p_r2, width = 10, height = 4.5, dpi = 300)

# 6. Perbandingan model
ols <- readRDS("output/ols.rds"); sar <- readRDS("output/sar.rds")
sem <- readRDS("output/sem.rds"); lw  <- readRDS("output/lw.rds")

aicc <- function(model) {
  ll <- logLik(model); k <- attr(ll, "df"); n <- length(residuals(model))
  AIC(model) + 2 * k * (k + 1) / (n - k - 1)
}
moran_res <- function(res) {
  m <- moran.test(res, lw)
  c(I = unname(m$estimate[1]), p = m$p.value)
}

bandingkan <- data.frame(
  Model = c("OLS", "SAR", "SEM", "GWR"),
  AICc  = round(c(aicc(ols), aicc(sar), aicc(sem), gwr$GW.diagnostic$AICc), 1),
  Moran_I_residual = round(c(moran_res(residuals(ols))["I"], moran_res(residuals(sar))["I"],
                             moran_res(residuals(sem))["I"], moran_res(gwr_sf$residual)["I"]), 3),
  Moran_p = signif(c(moran_res(residuals(ols))["p"], moran_res(residuals(sar))["p"],
                     moran_res(residuals(sem))["p"], moran_res(gwr_sf$residual)["p"]), 3)
)
bandingkan
write.csv(bandingkan, "output/tables/perbandingan_model.csv", row.names = FALSE)

# 7. (Opsional, 10-30 menit) Apakah koefisien benar-benar bervariasi antarwilayah?
set.seed(2026)
mc <- gwr.montecarlo(f_gwr, data = dat_sp, nsims = 99, kernel = "bisquare",
                      adaptive = TRUE, bw = bw, longlat = TRUE)
mc

# =============================================================================
# 8. Diagnostik multikolinearitas LOKAL
#    PENTING: ahh bernilai ~70 dengan variasi kecil (CV 4,8%), sehingga kolom ahh
#    hampir sejajar dengan kolom intercept. Condition number (CN) yang dihitung
#    dari X apa adanya jadi besar karena hal ini saja (CN global = 61 walau VIF
#    global < 1,5). Solusi standar: pusatkan X dulu. Slope GWR tidak berubah
#    karena pemusatan, jadi model tidak perlu dihitung ulang.
#    Ambang praktis: CN lokal > 30 atau VIF lokal > 10 = bermasalah.
# =============================================================================
dat_c <- dat |>
  mutate(rls_c = rls - mean(rls), tpt_c = tpt - mean(tpt), ahh_c = ahh - mean(ahh))
f_c     <- logp0 ~ rls_c + tpt_c + ahh_c
dat_c_sp <- as(dat_c, "Spatial")

col <- gwr.collin.diagno(f_c, data = dat_c_sp, bw = bw, kernel = "bisquare",
                         adaptive = TRUE, longlat = TRUE)
cn  <- col$local_CN
vif <- as.data.frame(col$VIF); names(vif) <- c("vif_rls", "vif_tpt", "vif_ahh")

summary(cn)
summary(vif)
c(CN_gt30 = round(mean(cn > 30) * 100, 1),
  VIF_gt10 = round(mean(apply(vif, 1, max) > 10) * 100, 1))   # % wilayah

# Korelasi lokal antar-X (kolom corr.mat)
colnames(col$corr.mat)

# Wilayah dengan tanda "berbalik" + diagnostiknya
aneh <- data.frame(
  kabkota  = dat$kabkota,
  provinsi = dat$provinsi,
  rls_efek = round((exp(gwr_sf$rls) - 1) * 100, 1),
  rls_t    = round(gwr_sf$rls_TV, 2),
  ahh_efek = round((exp(gwr_sf$ahh) - 1) * 100, 1),
  ahh_t    = round(gwr_sf$ahh_TV, 2),
  CN       = round(cn, 1),
  round(vif, 1),
  round(as.data.frame(col$corr.mat), 2)
)
aneh |> filter(rls_efek > 0 & abs(rls_t) > 1.96) |> arrange(desc(CN))
aneh |> filter(ahh_efek > 0 & abs(ahh_t) > 1.96) |> arrange(desc(CN))

# Peta condition number lokal (versi X dipusatkan)
gwr_sf$CN <- cn
p_cn <- ggplot(gwr_sf) +
  geom_sf(aes(fill = CN), color = NA) +
  scale_fill_viridis_c(option = "inferno", direction = -1,
                       name = "Condition\nnumber lokal") +
  labs(subtitle = "X dipusatkan; > 30 = multikolinearitas lokal serius") +
  theme_void()
ggsave("output/figures/08_gwr_condition_number.png", plot = p_cn,
       width = 10, height = 4.5, dpi = 300)
