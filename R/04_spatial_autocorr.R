# =============================================================================
# 04_spatial_autocorr.R
# Matriks bobot k-NN, Moran's I global, Moran's I residual OLS, dan LISA
# =============================================================================
library(sf); library(dplyr); library(spdep); library(ggplot2)

dat <- st_read("data/processed/data_final.gpkg", quiet = TRUE)
ols <- readRDS("output/ols.rds")

# 1. Matriks bobot k-nearest neighbours (Indonesia kepulauan -> contiguity
#    membuat banyak pulau tanpa tetangga), row-standardized.
#    Aturan memilih k: k terkecil yang membuat graf tetangga TERHUBUNG
#    (satu komponen). Dengan k = 6 graf terpecah 3 blok (206/160/131),
#    sehingga ketergantungan spasial antarblok tidak tertangkap.
coords <- st_coordinates(st_point_on_surface(st_geometry(dat)))
n_komponen <- sapply(4:12, function(k)
  n.comp.nb(knn2nb(knearneigh(coords, k = k, longlat = TRUE)))$nc)
names(n_komponen) <- 4:12
n_komponen                                   # jumlah komponen per k
k_pilih <- as.integer(names(n_komponen)[which(n_komponen == 1)[1]])
k_pilih
saveRDS(k_pilih, "output/k_pilih.rds")
nb <- knn2nb(knearneigh(coords, k = k_pilih, longlat = TRUE))
lw <- nb2listw(nb, style = "W")
saveRDS(lw, "output/lw.rds")

# 2. Moran's I global untuk log(p0)
y <- log(dat$p0)
moran.test(y, lw)
set.seed(2026)
moran.mc(y, lw, nsim = 999)

# 3. Moran scatterplot
png("output/figures/04_moran_scatter.png", width = 1800, height = 1600, res = 300)
moran.plot(y, lw, xlab = "log(penduduk miskin %)", ylab = "Lag spasial")
dev.off()

# 4. Moran's I pada residual OLS  (signifikan = OLS melanggar asumsi independensi)
lm.morantest(ols, lw)

# 5. LISA
lisa <- localmoran(y, lw)
z    <- as.numeric(scale(y))
lagz <- lag.listw(lw, z)
p    <- lisa[, 5]

dat$lisa <- case_when(
  p >= 0.05          ~ "Tidak signifikan",
  z > 0 & lagz > 0   ~ "High-High",
  z < 0 & lagz < 0   ~ "Low-Low",
  z > 0 & lagz < 0   ~ "High-Low",
  z < 0 & lagz > 0   ~ "Low-High"
)
table(dat$lisa)

# Daftar kantong kemiskinan (High-High) per provinsi
dat |> st_drop_geometry() |> filter(lisa == "High-High") |>
  count(provinsi, sort = TRUE)

p_lisa <- ggplot(dat) +
  geom_sf(aes(fill = lisa), color = "white", linewidth = 0.05) +
  scale_fill_manual(values = c("High-High" = "#d7191c", "Low-Low" = "#2c7bb6",
                               "High-Low" = "#fdae61", "Low-High" = "#abd9e9",
                               "Tidak signifikan" = "grey90"),
                    name = "Klaster LISA") +
  theme_void()
ggsave("output/figures/05_peta_lisa.png", plot = p_lisa, width = 10, height = 4.5, dpi = 300)

st_write(dat, "data/processed/data_final.gpkg", delete_dsn = TRUE, quiet = TRUE)
