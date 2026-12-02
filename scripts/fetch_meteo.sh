#!/bin/sh
# Télécharge des jeux de données météo en open data dans data/france et data/monde.
# Sources :
#   France : Météo-France, "Données climatologiques de base - quotidiennes" (data.gouv.fr, Licence Ouverte 2.0)
#   Monde  : NOAA NCEI, GHCN-Daily (domaine public) ; NASA GISS, GISTEMP v4 (domaine public)
# Usage : scripts/fetch_meteo.sh        (relancer ne retélécharge pas les fichiers déjà présents)
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FR="$ROOT/data/france"
WORLD="$ROOT/data/monde"
mkdir -p "$FR" "$WORLD"

MF=https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/QUOT
GHCN=https://www.ncei.noaa.gov/pub/data/ghcn/daily
GHCN_ACCESS=https://www.ncei.noaa.gov/data/global-historical-climatology-network-daily/access

get() {  # get URL DEST
  [ -s "$2" ] && { echo "déjà présent : ${2#$ROOT/}"; return; }
  echo "télécharge  : ${2#$ROOT/}"
  curl -sS -f -L --retry 3 -m 600 -o "$2.part" "$1" && mv "$2.part" "$2"
}

# --- France : quotidiennes, paramètres RR-T-Vent (précipitations, températures, vent) ---
# 75 Paris, 13 Bouches-du-Rhône, 69 Rhône, 33 Gironde, 59 Nord, 67 Bas-Rhin
for dep in 75 13 69 33 59 67; do
  get "$MF/Q_${dep}_previous-1950-2024_RR-T-Vent.csv.gz" "$FR/Q_${dep}_previous-1950-2024_RR-T-Vent.csv.gz"
  get "$MF/Q_${dep}_latest-2025-2026_RR-T-Vent.csv.gz"   "$FR/Q_${dep}_latest-2025-2026_RR-T-Vent.csv.gz"
done
get "$MF/Q_descriptif_champs_RR-T-Vent.csv" "$FR/Q_descriptif_champs_RR-T-Vent.csv"

# --- Monde : catalogue GHCN-Daily ---
get "$GHCN/ghcnd-stations.txt"  "$WORLD/ghcnd-stations.txt"
get "$GHCN/ghcnd-countries.txt" "$WORLD/ghcnd-countries.txt"
get "$GHCN/readme.txt"          "$WORLD/ghcnd-readme.txt"

# --- Monde : séries quotidiennes de quelques stations (CSV) ---
for st in FRM00007156 USW00094728 UKM00003772 JA000047662 RSM00027612 KEM00063741 \
          CHM00054511 SFM00068816 IC000004030 ASN00066062 AR000875850 SG000061641 IN012070800; do
  get "$GHCN_ACCESS/$st.csv" "$WORLD/ghcnd_$st.csv"
done

# --- Monde : anomalie mondiale de température (NASA GISTEMP, mensuel) ---
get "https://data.giss.nasa.gov/gistemp/tabledata_v4/GLB.Ts+dSST.csv" "$WORLD/gistemp_global_monthly.csv"

echo "Terminé."
