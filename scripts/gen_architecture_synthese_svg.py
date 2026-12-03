#!/usr/bin/env python3
"""Génère docs/architecture-synthese.svg : version synthétique de l'architecture (5 étapes, de la source au tableau de bord).
Usage : python3 scripts/gen_architecture_synthese_svg.py"""
from html import escape
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "docs" / "architecture-synthese.svg"
W, H = 1470, 330
STEPS = [
    ("1", "Sources ouvertes", ["Open-Meteo, Météo-France", "NASA POWER (India)", "(+ historique NOAA, NASA)"], "#2563eb", "#eff6ff"),
    ("2", "Flux d'interopérabilité", ["production TodoMeteo", "températures : chaque heure", "observations (France, India) : jour"], "#059669", "#ecfdf5"),
    ("3", "Tables IRIS", ["Meteo.Temperature", "Meteo.Observation", "+ référentiels"], "#d97706", "#fffbeb"),
    ("4", "Cubes Analytics", ["MeteoTemperature", "MeteoObservation", "mis à jour à chaque écriture"], "#7c3aed", "#f5f3ff"),
    ("5", "Tableaux de bord", ["IRIS BI et DSW", "pays, carte du monde,", "villes, prévisions"], "#db2777", "#fdf2f8"),
]
BW, BH, GAP, X0, Y0 = 220, 170, 80, 25, 55
out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="Helvetica, Arial, sans-serif">',
       '<defs><marker id="a" markerUnits="userSpaceOnUse" markerWidth="12" markerHeight="10" refX="10" refY="5" orient="auto"><path d="M0,0 L12,5 L0,10 z" fill="#374151"/></marker>'
       '<marker id="r" markerUnits="userSpaceOnUse" markerWidth="12" markerHeight="10" refX="10" refY="5" orient="auto"><path d="M0,0 L12,5 L0,10 z" fill="#dc2626"/></marker></defs>',
       f'<rect width="{W}" height="{H}" fill="#f9fafb"/>']
for i, (num, title, lines, color, fill) in enumerate(STEPS):
    x = X0 + i * (BW + GAP)
    out.append(f'<rect x="{x}" y="{Y0}" width="{BW}" height="{BH}" rx="12" fill="{fill}" stroke="{color}" stroke-width="2.2"/>')
    out.append(f'<circle cx="{x + 28}" cy="{Y0 + 30}" r="15" fill="{color}"/>')
    out.append(f'<text x="{x + 28}" y="{Y0 + 36}" text-anchor="middle" font-size="16" font-weight="700" fill="#fff">{num}</text>')
    out.append(f'<text x="{x + 52}" y="{Y0 + 36}" font-size="16" font-weight="700" fill="#111827">{escape(title)}</text>')
    for j, line in enumerate(lines):
        out.append(f'<text x="{x + 18}" y="{Y0 + 80 + j * 26}" font-size="14" fill="#374151">{escape(line)}</text>')
    if i < len(STEPS) - 1:
        red = i == 2                                   # étape 3 -> 4 : triggers, temps réel
        c, m = ("#dc2626", "r") if red else ("#374151", "a")
        out.append(f'<line x1="{x + BW + 4}" y1="{Y0 + BH / 2}" x2="{x + BW + GAP - 4}" y2="{Y0 + BH / 2}" stroke="{c}" stroke-width="3" marker-end="url(#{m})"/>')
        if red:
            out.append(f'<text x="{x + BW + GAP / 2}" y="{Y0 + BH / 2 - 12}" text-anchor="middle" font-size="12" font-weight="700" fill="{c}">temps réel</text>')
out.append(f'<text x="{W / 2}" y="30" text-anchor="middle" font-size="17" font-weight="700" fill="#111827">'
           'Une donnée écrite par un flux est visible dans les tableaux de bord immédiatement</text>')
out.append(f'<text x="{W / 2}" y="{H - 18}" text-anchor="middle" font-size="12" fill="#6b7280">'
           'Triggers SQL → Meteo.CubeSync (%ProcessFact / %DeleteFact) : ni synchronisation planifiée, ni reconstruction du cube</text>')
out.append("</svg>")
OUT.write_text("\n".join(out), encoding="utf-8")
print("écrit", OUT)
