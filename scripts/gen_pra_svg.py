#!/usr/bin/env python3
"""Génère les schémas d'architecture de PRA-IRIS-generique.md dans docs/pra/ (SVG).

    python3 scripts/gen_pra_svg.py
"""
from html import escape
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "docs" / "pra"
COL = {"iris": ("#dbe8f7", "#3b6ea5"), "sauv": ("#fdeccb", "#c98a1b"), "dr": ("#dff0e3", "#4f9d69"),
       "arb": ("#eee", "#777"), "cli": ("#fff", "#555"), "imm": ("#f6dcdc", "#c0504d")}


class Svg:
    def __init__(self, w, h):
        self.w, self.h, self.p = w, h, []

    def site(self, x, y, w, h, label):
        self.p.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="10" fill="#f7f8fa" stroke="#aab" stroke-dasharray="6 4"/>')
        self.p.append(f'<text x="{x + 12}" y="{y + 20}" font-size="12" fill="#667" font-weight="bold">{escape(label)}</text>')

    def box(self, x, y, w, h, lines, kind="iris"):
        fill, stroke = COL[kind]
        self.p.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="8" fill="{fill}" stroke="{stroke}" stroke-width="1.6"/>')
        n = len(lines)
        for i, t in enumerate(lines):
            yy = y + h / 2 + (i - (n - 1) / 2) * 16 + 4
            wt = "bold" if i == 0 else "normal"
            self.p.append(f'<text x="{x + w / 2}" y="{yy}" font-size="12.5" text-anchor="middle" font-weight="{wt}" fill="#222">{escape(t)}</text>')

    def arrow(self, x1, y1, x2, y2, label="", dashed=False, both=False, color="#444", lx=0, ly=-6):
        dash = ' stroke-dasharray="7 5"' if dashed else ""
        ms = ' marker-start="url(#a)"' if both else ""
        self.p.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{color}" stroke-width="1.8"{dash} marker-end="url(#a)"{ms}/>')
        if label:
            self.p.append(f'<text x="{(x1 + x2) / 2 + lx}" y="{(y1 + y2) / 2 + ly}" font-size="11.5" text-anchor="middle" fill="{color}">{escape(label)}</text>')

    def save(self, name, title):
        body = "\n".join(self.p)
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.w} {self.h}" width="{self.w}" height="{self.h}" '
               f'font-family="Helvetica,Arial,sans-serif">\n<title>{escape(title)}</title>\n'
               f'<defs><marker id="a" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse">'
               f'<path d="M0,0 L10,5 L0,10 z" fill="#444"/></marker></defs>\n<rect width="{self.w}" height="{self.h}" fill="white"/>\n{body}\n</svg>\n')
        (OUT / name).write_text(svg)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    W = 760

    # 0. RPO / RTO / MTPD : niveau de service en fonction du temps
    s = Svg(800, 510)
    ax, ay, top, full = 80, 340, 50, 120      # origine des axes, haut de l'axe, niveau de service nominal
    xb, xi, xr0, xd, xd2, xf, xend = 170, 300, 430, 510, 575, 650, 735   # sauvegarde, incident, début de reprise, service dégradé...
    xm = 610                                  # limite MTPD / DMIA
    P = s.p.append
    P(f'<line x1="{ax}" y1="{ay + 20}" x2="{ax}" y2="{top}" stroke="#333" stroke-width="1.8" marker-end="url(#a)"/>')
    P(f'<line x1="{ax - 30}" y1="{ay}" x2="750" y2="{ay}" stroke="#333" stroke-width="1.8" marker-end="url(#a)"/>')
    P(f'<text x="{ax - 14}" y="{(full + ay) / 2}" font-size="12.5" font-weight="bold" fill="#333" text-anchor="middle" '
      f'transform="rotate(-90 {ax - 14} {(full + ay) / 2})">niveau de service</text>')
    P(f'<text x="745" y="{ay + 18}" font-size="12.5" font-weight="bold" fill="#333" text-anchor="end">temps</text>')
    # courbe du niveau de service
    P(f'<polyline points="{ax + 4},{full} {xi},{full}" fill="none" stroke="#6fdc4a" stroke-width="5"/>')
    P(f'<polyline points="{xi},{full} {xi},{ay}" fill="none" stroke="#e03a2a" stroke-width="5"/>')
    P(f'<polyline points="{xi},{ay} {xr0},{ay}" fill="none" stroke="#e03a2a" stroke-width="5"/>')
    P(f'<polyline points="{xr0},{ay} {xd},230" fill="none" stroke="#e8772e" stroke-width="5"/>')
    P(f'<polyline points="{xd},230 {xd2},230" fill="none" stroke="#f2c14e" stroke-width="5"/>')
    P(f'<polyline points="{xd2},230 {xf},{full}" fill="none" stroke="#c6ee4a" stroke-width="5"/>')
    P(f'<polyline points="{xf},{full} {xend},{full}" fill="none" stroke="#6fdc4a" stroke-width="5"/>')
    P(f'<text x="{(xd + xd2) / 2}" y="212" font-size="12.5" text-anchor="middle" fill="#8a6d1b" font-weight="bold">service dégradé</text>')
    P(f'<text x="790" y="{full - 16}" font-size="12.5" text-anchor="end" fill="#3d7d54" font-weight="bold">service pleinement opérationnel</text>')
    # incident
    P(f'<rect x="{xi - 32}" y="{full - 62}" width="64" height="26" rx="3" fill="#e03a2a" stroke="#7a1d14"/>')
    P(f'<text x="{xi}" y="{full - 44}" font-size="13" font-weight="bold" text-anchor="middle" fill="white">incident</text>')
    # dernière sauvegarde utilisable
    P(f'<line x1="{xb}" y1="{full - 40}" x2="{xb}" y2="{ay + 40}" stroke="#333" stroke-dasharray="3 3"/>')
    P(f'<text x="{xb}" y="{full - 62}" font-size="12" text-anchor="middle" fill="#222" font-weight="bold">dernière sauvegarde</text>')
    P(f'<text x="{xb}" y="{full - 47}" font-size="12" text-anchor="middle" fill="#222" font-weight="bold">utilisable</text>')
    # RPO / PDMA
    s.arrow(xb, 262, xi, 262, "", both=True, color="#c98a1b")
    P(f'<text x="{(xb + xi) / 2}" y="284" font-size="13" text-anchor="middle" fill="#c98a1b" font-weight="bold">PDMA / RPO</text>')
    P(f'<text x="{(xb + xi) / 2}" y="299" font-size="11" text-anchor="middle" fill="#c98a1b">données perdues</text>')
    # RTO : de l'incident au service minimal rétabli
    P(f'<line x1="{xd}" y1="230" x2="{xd}" y2="{ay + 40}" stroke="#333" stroke-dasharray="3 3"/>')
    s.arrow(xi, ay + 30, xd, ay + 30, "", both=True, color="#3b6ea5")
    P(f'<text x="{(xi + xd) / 2}" y="{ay + 52}" font-size="13" text-anchor="middle" fill="#3b6ea5" font-weight="bold">RTO</text>')
    P(f'<text x="{(xi + xd) / 2}" y="{ay + 66}" font-size="11" text-anchor="middle" fill="#3b6ea5">durée d\'indisponibilité</text>')
    # MTPD / DMIA : limite à ne pas dépasser
    P(f'<line x1="{xm}" y1="200" x2="{xm}" y2="{ay + 90}" stroke="#c0504d" stroke-dasharray="6 4" stroke-width="1.8"/>')
    P(f'<text x="{xm + 8}" y="{ay + 76}" font-size="12" text-anchor="start" fill="#c0504d" font-weight="bold">dommage grave</text>')
    s.arrow(xi, ay + 84, xm, ay + 84, "", both=True, color="#c0504d")
    P(f'<text x="{(xi + xm) / 2}" y="{ay + 104}" font-size="13" text-anchor="middle" fill="#c0504d" font-weight="bold">MTPD / DMIA</text>')
    P(f'<text x="{(xi + xm) / 2}" y="{ay + 118}" font-size="11" text-anchor="middle" fill="#c0504d">interruption maximale admissible</text>')
    P(f'<text x="440" y="{ay + 148}" font-size="12" text-anchor="middle" fill="#333">Objectifs à respecter : RPO ≤ perte tolérée, RTO ≤ MTPD / DMIA</text>')
    s.save("00-rpo-rto-mtpd.svg", "RPO, RTO et MTPD / DMIA : niveau de service en fonction du temps")

    # 1. sauvegarde quotidienne sur place
    s = Svg(W, 170)
    s.site(20, 15, 720, 140, "Site principal")
    s.box(60, 55, 220, 70, ["Serveur IRIS", "bases + journaux"])
    s.box(480, 55, 220, 70, ["Stockage de sauvegarde", "(même site)"], "sauv")
    s.arrow(280, 90, 480, 90, "sauvegarde quotidienne", lx=0)
    s.save("01-sauvegarde-sur-place.svg", "Sauvegarde quotidienne sur place")

    # 2. + copie hors site
    s = Svg(W, 300)
    s.site(20, 15, 720, 130, "Site principal")
    s.site(20, 165, 720, 120, "Site distant")
    s.box(60, 50, 220, 70, ["Serveur IRIS", "bases + journaux"])
    s.box(480, 50, 220, 70, ["Stockage de sauvegarde", "(même site)"], "sauv")
    s.arrow(280, 85, 480, 85, "sauvegarde quotidienne")
    s.box(480, 195, 220, 70, ["Stockage hors site", "(copie des sauvegardes)"], "sauv")
    s.arrow(590, 120, 590, 195, "copie", lx=30, ly=0)
    s.save("02-copie-hors-site.svg", "Sauvegarde et copie hors site")

    # 3. + journaux archivés hors site
    s = Svg(W, 300)
    s.site(20, 15, 720, 130, "Site principal")
    s.site(20, 165, 720, 120, "Site distant")
    s.box(60, 50, 220, 70, ["Serveur IRIS", "bases + journaux"])
    s.box(480, 50, 220, 70, ["Stockage de sauvegarde", "(même site)"], "sauv")
    s.arrow(280, 85, 480, 85, "sauvegarde quotidienne")
    s.box(60, 195, 640, 70, ["Stockage hors site", "sauvegardes + journaux"], "sauv")
    s.arrow(590, 120, 590, 195, "copie", lx=28, ly=0)
    s.arrow(170, 120, 170, 195, "journaux archivés à la fermeture", dashed=True, lx=75, ly=0)
    s.save("03-journaux-hors-site.svg", "Sauvegardes et journaux archivés hors site")

    # 4. mirroring failover (HA) : réseau du miroir et réseau distinct de l'arbitre
    s = Svg(W, 360)
    P = s.p.append
    s.box(300, 12, 160, 36, ["Clients"], "cli")
    s.arrow(380, 48, 380, 80, "", color="#444")
    P('<text x="392" y="68" font-size="11.5" fill="#444">adresse virtuelle / répartiteur</text>')
    s.site(20, 80, 720, 265, "Site principal")
    s.box(60, 120, 190, 70, ["Primaire", "actif"])
    s.box(510, 120, 190, 70, ["Secours", "(failover)"])
    # réseau du miroir : lien direct entre les deux membres
    s.arrow(250, 155, 510, 155, "", both=True, color="#3b6ea5")
    P('<text x="380" y="141" font-size="11.5" text-anchor="middle" fill="#3b6ea5" font-weight="bold">réseau du miroir</text>')
    P('<text x="380" y="176" font-size="11" text-anchor="middle" fill="#3b6ea5">journaux, synchrone</text>')
    # réseau distinct : bus reliant l'arbitre aux deux membres
    yb = 235
    P(f'<line x1="155" y1="{yb}" x2="605" y2="{yb}" stroke="#777" stroke-width="2.2" stroke-dasharray="7 5"/>')
    for x in (155, 605):
        P(f'<line x1="{x}" y1="190" x2="{x}" y2="{yb}" stroke="#777" stroke-width="2.2" stroke-dasharray="7 5"/>')
    P(f'<line x1="380" y1="{yb}" x2="380" y2="262" stroke="#777" stroke-width="2.2" stroke-dasharray="7 5"/>')
    P(f'<text x="255" y="{yb - 7}" font-size="11.5" text-anchor="middle" fill="#666" font-weight="bold">réseau distinct</text>')
    P(f'<text x="505" y="{yb - 7}" font-size="11" text-anchor="middle" fill="#666">liens avec l\'arbitre</text>')
    s.box(285, 262, 190, 44, ["Arbitre"], "arb")
    P('<text x="380" y="330" font-size="11.5" text-anchor="middle" fill="#444">Deux réseaux distincts : la perte du réseau du miroir n\'isole pas les membres de l\'arbitre</text>')
    s.save("04-mirroring-failover.svg", "Mirroring failover (haute disponibilité)")

    # 5. + DR asynchrone : mêmes réseaux que le schéma 4, plus un membre distant
    s = Svg(800, 370)
    P = s.p.append
    s.box(190, 12, 160, 36, ["Clients"], "cli")
    s.arrow(270, 48, 270, 80, "", color="#444")
    P('<text x="282" y="68" font-size="11.5" fill="#444">adresse virtuelle / répartiteur</text>')
    s.site(20, 80, 500, 275, "Site principal")
    s.box(40, 120, 160, 70, ["Primaire", "actif"])
    s.box(340, 120, 160, 70, ["Secours", "(failover)"])
    s.arrow(200, 155, 340, 155, "", both=True, color="#3b6ea5")
    P('<text x="270" y="141" font-size="11.5" text-anchor="middle" fill="#3b6ea5" font-weight="bold">réseau du miroir</text>')
    P('<text x="270" y="176" font-size="11" text-anchor="middle" fill="#3b6ea5">journaux, synchrone</text>')
    yb = 235
    P(f'<line x1="120" y1="{yb}" x2="420" y2="{yb}" stroke="#777" stroke-width="2.2" stroke-dasharray="7 5"/>')
    for x in (120, 420):
        P(f'<line x1="{x}" y1="190" x2="{x}" y2="{yb}" stroke="#777" stroke-width="2.2" stroke-dasharray="7 5"/>')
    P(f'<line x1="270" y1="{yb}" x2="270" y2="262" stroke="#777" stroke-width="2.2" stroke-dasharray="7 5"/>')
    P(f'<text x="195" y="{yb - 7}" font-size="11.5" text-anchor="middle" fill="#666" font-weight="bold">réseau distinct</text>')
    P(f'<text x="355" y="{yb - 7}" font-size="11" text-anchor="middle" fill="#666">liens avec l\'arbitre</text>')
    s.box(185, 262, 170, 44, ["Arbitre"], "arb")
    P('<text x="270" y="335" font-size="11" text-anchor="middle" fill="#444">Réseau du miroir et réseau de l\'arbitre distincts</text>')
    s.site(580, 80, 200, 275, "Site distant")
    s.box(595, 120, 170, 80, ["Membre DR", "asynchrone", "(promotion manuelle)"], "dr")
    s.arrow(500, 160, 595, 160, "", dashed=True)
    P('<text x="550" y="150" font-size="10" text-anchor="middle" fill="#2f6b45" font-weight="bold">asynchrone</text>')
    s.save("05-mirroring-dr-asynchrone.svg", "Mirroring failover avec membre DR asynchrone")


if __name__ == "__main__":
    main()
