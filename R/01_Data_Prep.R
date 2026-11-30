# =============================================================================
# 01_Data_Prep.R
# Menggabungkan indikator BPS 2024 (514 kab/kota) dengan batas wilayah GADM 4.1
# Output: data/processed/data_final.gpkg (497 kab/kota)
# =============================================================================
library(sf); library(dplyr); library(stringr); library(readr)

# --- 1. Baca data ---
ind <- read_csv("data/raw/indikator_kabkota.csv", na = c("", "-", "NA"),
                show_col_types = FALSE)
shp <- st_read("data/raw/gadm41_IDN_2.json", quiet = TRUE)

# --- 2. Fungsi normalisasi nama ---
normalize <- function(x) {
  x |>
    str_to_lower() |>
    str_remove_all("^(kabupaten|kab\\.?|kota)\\s+") |>
    str_remove_all("[^a-z]")          # buang spasi, titik, tanda hubung
}

# --- 3. Kunci gabung: tipe (kab/kota) + nama ternormalisasi ---
ind <- ind |>
  mutate(tipe = if_else(str_detect(str_to_lower(kabkota), "^kota"), "kota", "kab"),
         key  = paste(tipe, normalize(kabkota)))

shp <- shp |>
  mutate(tipe = if_else(str_detect(str_to_lower(TYPE_2), "kota"), "kota", "kab"),
         key  = paste(tipe, normalize(NAME_2)))

# --- 4. Cek duplikat kunci (harus kosong) ---
stopifnot(nrow(ind |> count(key) |> filter(n > 1)) == 0)
stopifnot(nrow(shp |> st_drop_geometry() |> count(key) |> filter(n > 1)) == 0)

# --- 5. Tabel perbaikan: nama di GADM (NAME_2) -> nama di BPS ---
fix <- tribble(
  ~NAME_2,             ~kabkota_bps,
  "PakpakBarat",       "Pakpak Bharat",
  "TanjungJabungB",    "Tanjung Jabung Barat",
  "TanjungJabungT",    "Tanjung Jabung Timur",
  "KotawaringinBarat", "Kotawaringin Barat",
  "KotawaringinTimur", "Kotawaringin Timur",
  "KotaBaru",          "Kota Baru",            # Kab. Kotabaru, Kalsel
  "Pontianak",         "Mempawah",             # nama lama Kab. Mempawah
  "Tarakan",           "Kota Tarakan",
  "KotaTanjungbalai",  "Kota Tanjung Balai",
  "KotaSerang",        "Kota Serang",
  "KotaTangerang",     "Kota Tangerang",
  "KotaGorontalo",     "Kota Gorontalo",
  "KotaBandung",       "Kota Bandung",
  "KotaBekasi",        "Kota Bekasi",
  "KotaBogor",         "Kota Bogor",
  "KotaCirebon",       "Kota Cirebon",
  "KotaSukabumi",      "Kota Sukabumi",
  "KotaTasikmalaya",   "Kota Tasikmalaya",
  "KotaMagelang",      "Kota Magelang",
  "KotaPekalongan",    "Kota Pekalongan",
  "KotaSemarang",      "Kota Semarang",
  "KotaTegal",         "Kota Tegal",
  "KotaBlitar",        "Kota Blitar",
  "KotaKediri",        "Kota Kediri",
  "KotaMadiun",        "Kota Madiun",
  "KotaMalang",        "Kota Malang",
  "KotaMojokerto",     "Kota Mojokerto",
  "KotaPasuruan",      "Kota Pasuruan",
  "KotaProbolinggo",   "Kota Probolinggo",
  "KotaPontianak",     "Kota Pontianak",
  "KotaBima",          "Kota Bima",
  "KotaKupang",        "Kota Kupang",
  "KotaJayapura",      "Kota Jayapura",
  "KotaSorong",        "Kota Sorong",
  "KotaSolok",         "Kota Solok",
  "KotaBinjai",        "Kota Binjai",
  "KotaMedan",         "Kota Medan",
  "KotaYogyakarta",    "Kota Yogyakarta"
)

fix <- fix |>
  left_join(ind |> select(kabkota, key_bps = key), by = c("kabkota_bps" = "kabkota"))
stopifnot(!anyNA(fix$key_bps))      # kalau error: ada nama BPS di fix yang salah ketik

shp <- shp |>
  left_join(fix |> select(NAME_2, key_bps), by = "NAME_2") |>
  mutate(key = coalesce(key_bps, key)) |>
  select(-key_bps)

# --- 6. Gabung, cek, simpan ---
# Objek non-wilayah di GADM (Danau Limboto, Waduk Cirata, Waduk Kedungombo,
# Lake Toba, Danau) terbuang otomatis karena tidak punya pasangan di data BPS.
dat <- shp |>
  select(key, provinsi_shp = NAME_1) |>
  inner_join(ind, by = "key") |>
  filter(if_all(c(p0, rls, tpt, ahh), ~ !is.na(.)))

message("Jumlah wilayah: ", nrow(dat))                          # 497
message("Tidak punya poligon (kabupaten pemekaran): ",
        paste(anti_join(ind, st_drop_geometry(dat), by = "key")$kabkota, collapse = ", "))

dat <- st_make_valid(dat)
st_write(dat, "data/processed/data_final.gpkg", delete_dsn = TRUE, quiet = TRUE)
