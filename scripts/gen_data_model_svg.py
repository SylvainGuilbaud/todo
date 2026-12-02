#!/usr/bin/env python3
"""Génère docs/data-model.svg : diagramme du modèle de données Meteo (classes de src/Meteo/*.cls).
Usage : python3 scripts/gen_data_model_svg.py"""
from html import escape
from pathlib import Path

ROW, HEAD, W = 22, 32, 270
REF, FACT, FREE = "#2563eb", "#ea580c", "#6b7280"          # référentiel / faits / série autonome

# nom -> (x, y, couleur, rôle, [(colonne, type, marque)]) ; marque : PK, FK ou ""
T = {
    "DataSource": (40, 80, REF, "référentiel", [("SourceCode", "VARCHAR(12)", "PK"), ("Name", "", ""), ("Provider", "", ""), ("License", "", ""), ("Url", "", "")]),
    "Country": (40, 270, REF, "référentiel", [("CountryCode", "VARCHAR(2)", "PK"), ("Name", "", "")]),
    "Station": (380, 80, REF, "référentiel", [("StationId", "VARCHAR(20)", "PK"), ("Source", "→ DataSource", "FK"), ("Name", "", ""), ("Country", "→ Country", "FK"),
                                              ("Department", "→ Department", "FK"), ("Latitude", "", ""), ("Longitude", "", ""), ("Elevation", "", ""),
                                              ("City", "→ City", "FK"), ("CityDistanceKm", "km", "")]),
    "Observation": (720, 80, FACT, "faits · station × jour", [("ID", "", "PK"), ("Station", "→ Station", "FK"), ("ObsDate", "DATE", ""), ("PrecipMm", "", ""),
                                                             ("TempMin", "", ""), ("TempMax", "", ""), ("TempAvg", "", ""), ("WindAvg", "", ""), ("Created", "TIMESTAMP", "")]),
    "GlobalAnomaly": (1060, 80, FREE, "série mondiale · mois", [("ID", "", "PK"), ("Year", "INT", ""), ("Month", "INT", ""), ("AnomalyC", "°C", "")]),
    "Region": (40, 470, REF, "référentiel", [("RegionCode", "VARCHAR(3)", "PK"), ("Name", "", ""), ("Country", "→ Country", "FK")]),
    "Department": (380, 470, REF, "référentiel", [("DepartmentCode", "VARCHAR(3)", "PK"), ("Name", "", ""), ("Region", "→ Region", "FK")]),
    "City": (720, 470, REF, "référentiel", [("CityCode", "VARCHAR(5)", "PK"), ("Name", "", ""), ("Department", "→ Department", "FK"), ("Population", "INT", ""),
                                            ("Latitude", "", ""), ("Longitude", "", ""), ("Elevation", "", ""), ("Timezone", "", "")]),
    "Temperature": (1060, 470, FACT, "faits · ville × jour (prévisions + historique)", [("ID", "", "PK"), ("RunAt", "TIMESTAMP", ""), ("Origin", "FORECAST | OBSERVATION", ""), ("City", "→ City", "FK"), ("ForecastDate", "DATE", ""),
                                                             ("TempMax", "", ""), ("TempMin", "", ""), ("TempMean", "", ""), ("CurrentTemp", "", ""), ("CurrentTime", "", ""), ("Created", "TIMESTAMP", "")]),
}

# (table source, colonne FK, table cible)
LINKS = [("Station", "Source", "DataSource"), ("Station", "Country", "Country"), ("Station", "Department", "Department"),
         ("Station", "City", "City"), ("Region", "Country", "Country"),
         ("Observation", "Station", "Station"), ("Department", "Region", "Region"),
         ("City", "Department", "Department"), ("Temperature", "City", "City")]


def height(name):
    return HEAD + ROW * len(T[name][4])


def row_y(name, column):
    rows = T[name][4]
    index = next(i for i, r in enumerate(rows) if r[0] == column)
    return T[name][1] + HEAD + ROW * index + ROW / 2


out = []
add = out.append
add('<svg xmlns="http://www.w3.org/2000/svg" width="1370" height="800" viewBox="0 0 1370 800" font-family="Helvetica, Arial, sans-serif">')
add('<defs><marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#374151"/></marker></defs>')
add('<rect width="100%" height="100%" fill="#ffffff"/>')
add('<text x="40" y="38" font-size="22" font-weight="bold" fill="#111827">Modèle de données Meteo (namespace TODO)</text>')
add('<text x="40" y="60" font-size="13" fill="#4b5563">Classes persistantes src/Meteo/*.cls · les flèches sont des propriétés de type référence : en SQL, Station-&gt;Country-&gt;Name remplace une jointure</text>')

# Liens d'abord (sous les tables)
for source, column, target in LINKS:
    sx, sy, _, _, _ = T[source]
    tx, ty, _, _, _ = T[target]
    y1 = row_y(source, column)
    y2 = ty + HEAD / 2 + ROW / 2        # ligne de la clé primaire
    if abs(tx - sx) < 10:               # même colonne : vertical
        x = sx + W - 40
        if ty > sy:                     # cible en dessous (Station -> Department)
            add(f'<path d="M{x},{sy + height(source)} L{x},{ty}" stroke="#374151" stroke-width="1.6" fill="none" marker-end="url(#arrow)"/>')
            add(f'<text x="{x - 6}" y="{sy + height(source) + 18}" font-size="11" text-anchor="end" fill="#374151">{column} (N→1)</text>')
        else:                           # cible au-dessus (Region -> Country)
            add(f'<path d="M{x},{sy} L{x},{ty + height(target)}" stroke="#374151" stroke-width="1.6" fill="none" marker-end="url(#arrow)"/>')
            add(f'<text x="{x - 6}" y="{sy - 8}" font-size="11" text-anchor="end" fill="#374151">{column} (N→1)</text>')
        continue
    if tx < sx:                         # cible à gauche
        x1, x2 = sx, tx + W
        mid = x2 + (x1 - x2) / 2
    else:
        x1, x2 = sx + W, tx
        mid = x1 + (x2 - x1) / 2
        if (source, target) == ("Station", "City"):
            mid += 18                   # évite le trajet Observation -> Station qui emprunte le même couloir
    add(f'<path d="M{x1},{y1} L{mid},{y1} L{mid},{y2} L{x2},{y2}" stroke="#374151" stroke-width="1.6" fill="none" marker-end="url(#arrow)"/>')

# Tables
for name, (x, y, color, role, columns) in T.items():
    h = height(name)
    add(f'<g><rect x="{x}" y="{y}" width="{W}" height="{h}" rx="6" fill="#ffffff" stroke="{color}" stroke-width="2"/>')
    add(f'<path d="M{x},{y + HEAD} L{x},{y + 6} Q{x},{y} {x + 6},{y} L{x + W - 6},{y} Q{x + W},{y} {x + W},{y + 6} L{x + W},{y + HEAD} Z" fill="{color}"/>')
    add(f'<text x="{x + 12}" y="{y + 15}" font-size="15" font-weight="bold" fill="#ffffff">{escape(name)}</text>')
    add(f'<text x="{x + 12}" y="{y + 28}" font-size="10.5" fill="#e5e7eb">{escape(role)}</text>')
    for i, (column, kind, mark) in enumerate(columns):
        cy = y + HEAD + ROW * i
        if i % 2:
            add(f'<rect x="{x + 1}" y="{cy}" width="{W - 2}" height="{ROW}" fill="#f3f4f6"/>')
        tag = {"PK": "PK", "FK": "FK"}.get(mark, "")
        if tag:
            add(f'<text x="{x + 10}" y="{cy + 15}" font-size="10" font-weight="bold" fill="{color}">{tag}</text>')
        weight = "bold" if mark == "PK" else "normal"
        add(f'<text x="{x + 36}" y="{cy + 15}" font-size="13" font-weight="{weight}" fill="#111827">{escape(column)}</text>')
        if kind:
            add(f'<text x="{x + W - 10}" y="{cy + 15}" font-size="11" text-anchor="end" fill="#6b7280">{escape(kind)}</text>')
    add('</g>')

# Légende
ly = 760
for i, (color, label) in enumerate([(REF, "Référentiel (données statiques)"), (FACT, "Faits (mesures + références)"), (FREE, "Série autonome")]):
    lx = 40 + i * 330
    add(f'<rect x="{lx}" y="{ly - 12}" width="16" height="16" rx="3" fill="{color}"/><text x="{lx + 24}" y="{ly + 1}" font-size="13" fill="#111827">{label}</text>')
add('<text x="1000" y="761" font-size="12" fill="#6b7280">PK : clé primaire (clé naturelle = ID) · FK : référence</text>')
add('</svg>')

target = Path(__file__).resolve().parent.parent / "docs" / "data-model.svg"
target.write_text("\n".join(out), encoding="utf-8")
print("écrit :", target)
