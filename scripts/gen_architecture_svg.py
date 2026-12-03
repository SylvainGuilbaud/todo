#!/usr/bin/env python3
"""Génère docs/architecture.svg : origine des données, flux d'alimentation, tables, cubes temps réel et tableaux de bord.
Usage : python3 scripts/gen_architecture_svg.py   (à relancer si l'architecture change)"""
from html import escape
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "docs" / "architecture.svg"
W, H = 1560, 720
out = []


def box(x, y, w, h, title, lines=(), fill="#ffffff", stroke="#4b5563", dashed=False, title_color="#111827"):
    dash = ' stroke-dasharray="7 5"' if dashed else ""
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="9" fill="{fill}" stroke="{stroke}" stroke-width="1.6"{dash}/>')
    out.append(f'<text x="{x + 12}" y="{y + 22}" font-weight="700" font-size="14" fill="{title_color}">{escape(title)}</text>')
    for i, line in enumerate(lines):
        out.append(f'<text x="{x + 12}" y="{y + 43 + i * 17}" font-size="12" fill="#374151">{escape(line)}</text>')


def arrow(x1, y1, x2, y2, color="#2563eb", dashed=False, label=None, lx=None, ly=None):
    dash = ' stroke-dasharray="7 5"' if dashed else ""
    marker = "ah-dash" if dashed else {"#dc2626": "ah-red", "#db2777": "ah-pink"}.get(color, "ah")
    out.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="2.2"{dash} marker-end="url(#{marker})"/>')
    if label:
        out.append(f'<text x="{lx if lx is not None else (x1 + x2) / 2}" y="{ly if ly is not None else (y1 + y2) / 2 - 6}" '
                   f'font-size="11" fill="{color}" text-anchor="middle" font-weight="600">{escape(label)}</text>')


def column_title(x, w, text):
    out.append(f'<text x="{x + w / 2}" y="30" text-anchor="middle" font-size="15" font-weight="700" fill="#111827">{escape(text)}</text>')
    out.append(f'<line x1="{x}" y1="40" x2="{x + w}" y2="40" stroke="#d1d5db" stroke-width="1.5"/>')


out.append(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="Helvetica, Arial, sans-serif">')
out.append('<defs>'
           '<marker id="ah" markerWidth="10" markerHeight="8" refX="9" refY="4" orient="auto"><path d="M0,0 L10,4 L0,8 z" fill="#2563eb"/></marker>'
           '<marker id="ah-dash" markerWidth="10" markerHeight="8" refX="9" refY="4" orient="auto"><path d="M0,0 L10,4 L0,8 z" fill="#9ca3af"/></marker>'
           '<marker id="ah-red" markerWidth="10" markerHeight="8" refX="9" refY="4" orient="auto"><path d="M0,0 L10,4 L0,8 z" fill="#dc2626"/></marker>'
           '<marker id="ah-pink" markerWidth="10" markerHeight="8" refX="9" refY="4" orient="auto"><path d="M0,0 L10,4 L0,8 z" fill="#db2777"/></marker>'
           '</defs>')
out.append(f'<rect width="{W}" height="{H}" fill="#f9fafb"/>')

# colonnes
SX, SW = 20, 250          # sources
FX, FW = 320, 370         # flux
TX, TW = 760, 250         # tables
CX, CW = 1215, 160        # cubes
DX, DW = 1415, 130        # tableaux de bord
column_title(SX, SW, "Origine des données")
column_title(FX, FW, "Alimentation")
column_title(TX, TW, "Tables Meteo (IRIS SQL)")
column_title(CX, CW, "Cubes Analytics")
column_title(DX, DW, "Tableaux de bord")

# --- sources
box(SX, 70, SW, 120, "Open-Meteo (API)", ["geocoding-api.open-meteo.com/v1/search", "api.open-meteo.com/v1/forecast", "prévisions des 100 plus grandes", "villes de France"], fill="#eff6ff", stroke="#2563eb")
box(SX, 250, SW, 150, "Météo-France et NASA POWER", ["data.gouv.fr : données climatologiques", "de base quotidiennes", "un fichier « latest » par département", "(75, 13, 69, 33, 59, 67, 06, 44)", "+ NASA POWER (India, 12 villes) : API quotidienne"], fill="#eff6ff", stroke="#2563eb")
box(SX, 440, SW, 150, "Fichiers historiques (data/)", ["Météo-France : historique des CSV", "NOAA GHCN-Daily (13 stations)", "NASA GISTEMP (anomalies mondiales)", "geo.api.gouv.fr : régions, départements,", "communes (population, centre)"], fill="#f3f4f6", stroke="#6b7280", dashed=True)

# --- flux
box(FX, 55, FW, 150, "Production TodoMeteo — flux températures",
    ["CityListAdapter → CityBS → CityWeatherBP", "   → GeocodingBO · ForecastBO · TemperatureStoreBO", "toutes les heures, au fil de l'eau",
     "pyprod (intersystems_pyprod), disjoncteur anti-429"], fill="#ecfdf5", stroke="#059669")
box(FX, 240, FW, 150, "Production TodoMeteo — flux observations",
    ["MeteoFranceAdapter → MeteoFranceBS → ObservationBP", "   → ObservationStoreBO   (chaque jour à 07:00)", "IndiaAdapter → IndiaBS → IndiaBP → IndiaStoreBO   (08:00)",
     "n'insère que les lignes absentes ; fichiers sources archivés (data/)"], fill="#ecfdf5", stroke="#059669")
box(FX, 440, FW, 150, "Chargement initial — notebook todo-load-meteo",
    ["Embedded Python direct, sans connexion", "référentiels, stations, observations (6,4 M de lignes)", "historique des températures par ville",
     "une seule fois (INSERT %NOTRIGGER)"], fill="#f3f4f6", stroke="#6b7280", dashed=True)

arrow(SX + SW, 130, FX, 130)
arrow(SX + SW, 315, FX, 315)
arrow(SX + SW, 515, FX, 515, color="#9ca3af", dashed=True)

# --- tables
box(TX, 55, TW, 100, "Meteo.Temperature", ["prévisions (FORECAST) et historique", "(OBSERVATION) par ville et par jour", "+ Meteo.City (géocodage)"], fill="#fffbeb", stroke="#d97706")
box(TX, 240, TW, 100, "Meteo.Observation", ["mesures quotidiennes par station", "+ Meteo.Station, Meteo.City créées", "au besoin"], fill="#fffbeb", stroke="#d97706")
box(TX, 400, TW, 190, "Référentiels (liens par ->)", ["DataSource · Country · Region", "Department · Station · City", "", "les faits ne portent que la référence", "et les mesures : pas de jointure,", "SELECT Station->City->Name …"], fill="#fffbeb", stroke="#d97706")

arrow(FX + FW, 130, TX, 105)
arrow(FX + FW, 315, TX, 290)
arrow(FX + FW, 515, TX, 495, color="#9ca3af", dashed=True)
arrow(FX + FW, 480, TX, 330, color="#9ca3af", dashed=True)

# --- triggers temps réel
tx0 = TX + TW + 22
out.append(f'<rect x="{tx0}" y="60" width="{CX - tx0 - 22}" height="290" rx="9" fill="#fef2f2" stroke="#dc2626" stroke-width="1.6"/>')
out.append(f'<text x="{(tx0 + CX - 22) / 2}" y="84" text-anchor="middle" font-size="13" font-weight="700" fill="#991b1b">Temps réel</text>')
for i, t in enumerate(["triggers SQL", "INSERT / UPDATE", "/ DELETE", "", "Meteo.CubeSync", "%ProcessFact", "%DeleteFact", "+ purge du cache"]):
    out.append(f'<text x="{(tx0 + CX - 22) / 2}" y="{108 + i * 18}" text-anchor="middle" font-size="11.5" fill="#7f1d1d">{escape(t)}</text>')
arrow(TX + TW, 105, tx0, 105, color="#dc2626")
arrow(TX + TW, 290, tx0, 290, color="#dc2626")

# --- cubes
box(CX, 55, CW, 100, "MeteoTemperature", ["2,6 M de faits", "origine, date, collecte,", "géographie"], fill="#f5f3ff", stroke="#7c3aed")
box(CX, 240, CW, 100, "MeteoObservation", ["6,4 M de faits", "date, mois, source,", "géographie"], fill="#f5f3ff", stroke="#7c3aed")
arrow(CX - 22, 105, CX, 105, color="#dc2626")
arrow(CX - 22, 290, CX, 290, color="#dc2626")
# reconstruction après chargement massif
out.append(f'<path d="M {TX + TW} 560 L {CX + CW / 2} 560 L {CX + CW / 2} 345" fill="none" stroke="#9ca3af" stroke-width="2.2" stroke-dasharray="7 5" marker-end="url(#ah-dash)"/>')
out.append(f'<text x="{(TX + TW + CX + CW / 2) / 2}" y="552" text-anchor="middle" font-size="11" fill="#6b7280" font-weight="600">%BuildCube (après un chargement massif)</text>')

# --- tableaux de bord
box(DX, 55, DW, 285, "IRIS BI / DSW", ["Meteo/Villes", "Meteo/Previsions", "", "Meteo/Pays", "Meteo/PaysCarte", "Meteo/Villes-", "   Observations", "", "Analyseur, portail", "utilisateur, DSW"], fill="#fdf2f8", stroke="#db2777")
arrow(CX + CW, 105, DX, 105, color="#db2777")
arrow(CX + CW, 290, DX, 290, color="#db2777")

# --- légende
ly = 650
out.append(f'<line x1="20" y1="{ly}" x2="75" y2="{ly}" stroke="#2563eb" stroke-width="2.2" marker-end="url(#ah)"/>')
out.append(f'<text x="85" y="{ly + 4}" font-size="12" fill="#374151">flux au fil de l\'eau</text>')
out.append(f'<line x1="260" y1="{ly}" x2="315" y2="{ly}" stroke="#dc2626" stroke-width="2.2" marker-end="url(#ah-red)"/>')
out.append(f'<text x="325" y="{ly + 4}" font-size="12" fill="#374151">mise à jour du cube en temps réel (à chaque écriture)</text>')
out.append(f'<line x1="640" y1="{ly}" x2="695" y2="{ly}" stroke="#9ca3af" stroke-width="2.2" stroke-dasharray="7 5" marker-end="url(#ah-dash)"/>')
out.append(f'<text x="705" y="{ly + 4}" font-size="12" fill="#374151">chargement initial / ponctuel</text>')
out.append(f'<text x="20" y="{ly + 40}" font-size="12" fill="#6b7280">Diagramme généré par scripts/gen_architecture_svg.py</text>')
out.append("</svg>")
OUT.write_text("\n".join(out), encoding="utf-8")
print("écrit", OUT)
