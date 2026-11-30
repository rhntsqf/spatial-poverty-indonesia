# =============================================================================
# 02_EDA.R
# Statistik deskriptif, histogram, korelasi, dan peta kemiskinan
# =============================================================================
library(sf); library(dplyr); library(ggplot2); library(corrplot)

dat  <- st_read("data/processed/data_final.gpkg", quiet = TRUE)
vars <- c("p0", "rls", "tpt", "ahh")

# 1. Statistik deskriptif
summary(st_drop_geometry(dat)[, vars])

# 2. Histogram tiap variabel
dat |> st_drop_geometry() |>
  tidyr::pivot_longer(all_of(vars)) |>
  ggplot(aes(value)) + geom_histogram(bins = 30) +
  facet_wrap(~ name, scales = "free") + theme_minimal()
ggsave("output/figures/01_histogram.png", width = 8, height = 5, dpi = 300)

# 3. Korelasi
cm <- cor(st_drop_geometry(dat)[, vars])
png("output/figures/02_korelasi.png", width = 1600, height = 1600, res = 300)
corrplot(cm, method = "number", type = "upper")
dev.off()

# 4. Peta kemiskinan (ggplot, tidak butuh XQuartz/cairo seperti tmap_save)
p_p0 <- ggplot(dat) +
  geom_sf(aes(fill = p0), color = NA) +
  scale_fill_viridis_c(option = "magma", direction = -1, name = "Penduduk\nmiskin (%)") +
  theme_void()
ggsave("output/figures/03_peta_p0.png", plot = p_p0, width = 10, height = 4.5, dpi = 300)

# 5. Kemencengan p0: sebelum vs sesudah log
skew <- function(x) mean((x - mean(x))^3) / sd(x)^3
message("Skewness p0      : ", round(skew(dat$p0), 2))
message("Skewness log(p0) : ", round(skew(log(dat$p0)), 2))
# Keputusan: Y model = log(p0), karena p0 sangat menceng ke kanan.
