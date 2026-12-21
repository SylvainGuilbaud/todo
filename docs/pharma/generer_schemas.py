"""Génère les schémas PNG de README-PHARMA.md.

Usage : python3 docs/pharma/generer_schemas.py
Principe : pages HTML/SVG rendues en PNG (x2) par Google Chrome en mode headless.
"""
import os, subprocess, tempfile

OUT = os.path.dirname(os.path.abspath(__file__))
CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

CSS = """
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:-apple-system,'Helvetica Neue',Arial,sans-serif;color:#0b2545;background:#f4f7fb;position:relative;overflow:hidden}
.hdr{position:absolute;left:0;top:0;right:0;height:84px;background:linear-gradient(100deg,#0b2545,#13407a 60%,#1b6ca8);color:#fff;padding:18px 40px}
.hdr h1{font-size:28px;font-weight:700;letter-spacing:.2px}.hdr p{font-size:14px;opacity:.8;margin-top:5px}
.abs{position:absolute}
.card{position:absolute;background:#fff;border-radius:14px;box-shadow:0 2px 4px rgba(11,37,69,.08),0 8px 24px rgba(11,37,69,.08);overflow:hidden}
.card .top{height:6px}
.card .in{padding:14px 18px}
.card h3{font-size:17px;font-weight:700;display:flex;align-items:center;gap:10px}
.ic{width:34px;height:34px;border-radius:10px;display:inline-flex;align-items:center;justify-content:center;font-size:19px;flex:none}
.card ul{list-style:none;margin-top:10px}.card li{font-size:13.5px;line-height:1.35;color:#2b3d55;padding:3px 0 3px 16px;position:relative}
.card li:before{content:'';position:absolute;left:2px;top:10px;width:6px;height:6px;border-radius:50%;background:var(--c,#13a89e)}
.sub{font-size:12.5px;color:#5b6b82;margin-top:4px;font-weight:500}
.zone{position:absolute;border:2px dashed #1b6ca8;border-radius:20px;background:rgba(27,108,168,.05)}
.zt{position:absolute;font-size:15px;font-weight:700;color:#1b6ca8;letter-spacing:.4px}
.chip{display:inline-block;font-size:11.5px;font-weight:600;border-radius:20px;padding:3px 10px;margin:3px 4px 0 0}
.mono{font-family:'SF Mono',Menlo,monospace;font-size:12px;background:#eef2f8;border-radius:6px;padding:2px 6px;color:#14315c}
.pill{display:inline-flex;align-items:center;gap:6px;border-radius:10px;padding:9px 12px;font-size:12.5px;font-weight:600;line-height:1.25;text-align:center}
.lbl{position:absolute;font-size:12px;font-weight:700;background:#fff;border-radius:12px;padding:3px 10px;box-shadow:0 1px 4px rgba(11,37,69,.18);white-space:nowrap}
svg{position:absolute;left:0;top:0;overflow:visible}
"""
BLUE, TEAL, AMBER, ROSE, VIOLET, GREY, NAVY = "#2f6fed", "#13a89e", "#f4a62a", "#e0556b", "#7a5af8", "#8793a6", "#0b2545"
TINT = {BLUE: "#e5edff", TEAL: "#dff5f2", AMBER: "#fdf0d9", ROSE: "#fbe3e7", VIOLET: "#ece7ff", GREY: "#eceff4", NAVY: "#dde4ee"}


def card(x, y, w, h, titre, icone, col, lignes=(), sous="", extra=""):
    li = "".join(f"<li>{l}</li>" for l in lignes)
    ul = f"<ul style='--c:{col}'>{li}</ul>" if li else ""
    s = f"<div class='sub'>{sous}</div>" if sous else ""
    return (f"<div class='card' style='left:{x}px;top:{y}px;width:{w}px;height:{h}px'><div class='top' style='background:{col}'></div>"
            f"<div class='in'><h3><span class='ic' style='background:{TINT[col]}'>{icone}</span>{titre}</h3>{s}{ul}{extra}</div></div>")


def arrows(w, h, chemins):
    """chemins : (points, couleur, double)"""
    d = "<defs>" + "".join(
        f"<marker id='m{c[1:]}' viewBox='0 0 10 10' refX='8' refY='5' markerWidth='7' markerHeight='7' orient='auto-start-reverse'><path d='M0,0 L10,5 L0,10 z' fill='{c}'/></marker>"
        for c in {c for _, c, _ in chemins}) + "</defs>"
    p = ""
    for pts, c, dbl in chemins:
        path = "M" + " L".join(f"{x},{y}" for x, y in pts)
        p += f"<path d='{path}' fill='none' stroke='{c}' stroke-width='2.5' stroke-linejoin='round' marker-end='url(#m{c[1:]})'" + (f" marker-start='url(#m{c[1:]})'" if dbl else "") + "/>"
    return f"<svg width='{w}' height='{h}'>{d}{p}</svg>"


def lbl(x, y, t, col=NAVY):
    return f"<div class='lbl' style='left:{x}px;top:{y}px;color:{col};border:1.5px solid {col}'>{t}</div>"


def page(nom, w, h, titre, sous, corps):
    html = f"<!doctype html><meta charset=utf-8><style>{CSS}body{{width:{w}px;height:{h}px}}</style><body><div class='hdr'><h1>{titre}</h1><p>{sous}</p></div>{corps}</body>"
    with tempfile.TemporaryDirectory() as d:
        f = os.path.join(d, nom + ".html")
        open(f, "w", encoding="utf-8").write(html)
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=2",
                        f"--window-size={w},{h}", f"--screenshot={os.path.join(OUT, nom + '.png')}", "file://" + f],
                       check=True, capture_output=True)


# 1. Architecture ---------------------------------------------------------
c = ""
c += "<div class='zone' style='left:330px;top:112px;width:930px;height:760px'></div><div class='zt' style='left:355px;top:124px'>INTERSYSTEMS IRIS · NAMESPACE PHARMA · UNE SEULE PLATEFORME</div>"
c += card(30, 170, 260, 150, "Portail pharmacien", "💊", BLUE, ["Disponibilités, prix, conditions", "Commandes et réassort"], "Application Angular")
c += card(30, 340, 260, 150, "Portail de workflow", "✅", BLUE, ["Worklist par utilisateur", "Valider / refuser, Visual Trace"], "Application Angular")
c += card(30, 510, 260, 150, "Mobile, service client, chatbot", "📱", BLUE, ["Assistant B2B en langage naturel", "Mêmes API REST"], "Canaux digitaux")
c += card(30, 700, 260, 150, "Swagger UI", "🧭", AMBER, ["Toutes les API de l'instance", "OpenAPI 3 · connexion basic"], "Port 4203")
piliers = [
    ("Applications", "🧩", AMBER, ["API REST <span class='mono'>/pharma/api</span>", "Catalogue, tarifs, stocks", "Commandes, suggestions", "Validations, supervision"], "API"),
    ("Interopérabilité", "🔀", TEAL, ["Production pyprod (Python)", "4 canaux : portail, mobile, EDI, téléphone", "BP commande, logistique, réception", "Business Operations"], "pyprod"),
    ("Stockage multi-modèle", "🗄️", VIOLET, ["Relationnel et objets", "Columnar : lignes, mouvements", "Vecteurs (assistant B2B)", "Globals / SQL / documents"], "multi-model"),
    ("Analytics", "📊", BLUE, ["Cubes PharmaVentes, PharmaStocks", "Synchro temps réel (triggers)", "Analyzer, MDX, listings", "Prêt pour DSW"], "DeepSee"),
]
for i, (t, ic, col, ls, s) in enumerate(piliers):
    c += card(355 + i * 225, 170, 210, 330, t, ic, col, ls, f"Pilier {i+1}")
c += card(355, 520, 440, 150, "Workflow humain", "👥", ROSE, ["Tâches « Validation commandes » / « Direction commerciale »", "BP pyprod (1 niveau) et BPL graphique (2 niveaux)"], "EnsLib.Workflow")
c += card(815, 520, 420, 150, "Simulateurs temps réel", "⚡", GREY, ["Commandes sur 4 canaux", "Avancement logistique, réceptions, réappro"], "pyprod")
c += card(355, 690, 880, 160, "Visual Trace · traçabilité de bout en bout", "🔍", NAVY, ["Chaque commande : API → BS → BP → tâche humaine → BO, dans une seule session", "Messages, files, journaux d'événements : le fil complet du workflow humain est visible"], "Portail de gestion IRIS")
c += card(1295, 170, 275, 150, "ERP des filiales", "🏭", GREY, ["Référentiels, prix, conditions"], "Système tiers (simulé)")
c += card(1295, 340, 275, 150, "Stocks et entrepôts", "📦", GREY, ["5 agences, stocks, mouvements"], "Système tiers (simulé)")
c += card(1295, 510, 275, 150, "CRM et données clients", "🤝", GREY, ["58 pharmacies, remises négociées"], "Système tiers (simulé)")
c += card(1295, 700, 275, 150, "Transport et livraison", "🚚", GREY, ["Préparée, expédiée, livrée"], "Système tiers (simulé)")
ar = [([(290, 245), (330, 245)], BLUE, True), ([(290, 415), (330, 415)], BLUE, True), ([(290, 585), (330, 585)], BLUE, True), ([(290, 775), (330, 775)], AMBER, True)]
ar += [([(1260, y), (1295, y)], GREY, True) for y in (245, 415, 585, 775)]
c += arrows(1600, 900, ar)
page("architecture", 1600, 900, "PHARMA · 4 technologies, un seul produit", "Applications (API) · Interopérabilité · Stockage multi-modèle · Analytics, sur InterSystems IRIS", c)

# 2. Cas d'usage ----------------------------------------------------------
cas = [
    ("1", "Portail pharmacien intelligent", "💊", BLUE, ["Disponibilités par entrepôt", "Prix et conditions négociées", "Commandes en cours et statuts", "Suggestions de réassort (requête columnar)", "Alertes de rupture"],
     ["GET /disponibilites", "GET /tarifs", "GET /commandes", "GET /suggestions"], "Disponible", TEAL),
    ("2", "Assistant conversationnel B2B", "💬", VIOLET, ["Questions en langage naturel", "Recherche vectorielle sur les produits", "Appel des mêmes API que le portail", "Réponse sur stock, prix et commandes"],
     ["VECTOR + index HNSW", "GET /catalogue"], "À venir", AMBER),
    ("3", "Prévention des ruptures", "🚨", ROSE, ["Détection continue des stocks bas", "Réappro automatique (flux réception)", "Disponibilité et délais adaptés dans le portail", "Opérations : recherche d'approvisionnement"],
     ["Cube PharmaStocks", "Flux logistique pyprod"], "Socle disponible", TEAL),
]
c = ""
for i, (n, t, ic, col, ls, eps, st, scol) in enumerate(cas):
    x = 40 + i * 513
    chips = "".join(f"<span class='mono' style='margin:3px 4px 0 0;display:inline-block'>{e}</span>" for e in eps)
    extra = (f"<div style='margin-top:14px;font-size:12px;font-weight:700;color:#5b6b82'>POINTS D'ENTRÉE</div><div>{chips}</div>"
             f"<div style='margin-top:14px'><span class='chip' style='background:{TINT[scol]};color:{scol}'>● {st}</span></div>")
    c += card(x, 130, 480, 560, f"Cas n°{n} · {t}", ic, col, ls, "", extra)
    c += f"<div class='abs' style='left:{x+395}px;top:145px;font-size:92px;font-weight:800;color:{TINT[col]};line-height:1'>{n}</div>"
c += card(40, 720, 1520, 100, "Un même socle pour les trois cas", "🧱", NAVY, [], "", "<div class='sub' style='font-size:14px'>Données synthétiques (231 produits, 58 pharmacies, 5 agences, 24 mois d'historique) · API REST · flux pyprod · cubes temps réel · workflow humain</div>")
page("cas-usage", 1600, 860, "Les trois cas d'usage de la démo", "Du portail pharmacien à la prévention des ruptures", c)

# 3. Circuits -------------------------------------------------------------
def pill(txt, col, humain=False):
    bg = TINT[col]
    return f"<span class='pill' style='background:{bg};color:{col if not humain else ROSE};{'border:2px solid '+ROSE if humain else ''}'>{txt}</span>"

def fl(): return "<span style='color:#8793a6;font-size:18px;margin:0 4px'>›</span>"

def lane(y, titre, col, steps, sous, ic="➡️"):
    row = fl().join(steps)
    return card(620, y, 640, 190, titre, ic, col, [], sous, f"<div style='display:flex;align-items:center;margin-top:14px;flex-wrap:nowrap'>{row}</div>")

c = ""
c += card(40, 380, 220, 120, "POST /commandes", "📨", AMBER, [], "API REST PHARMA", "")
c += card(300, 340, 250, 200, "ApiBS · règles métier", "⚖️", TEAL, ["Montant &gt; 3 000 € HT", "Produit onéreux, chaîne du froid", "Tension de stock"], "Analyse du panier")
c += lane(130, "Commande simple", TEAL, [pill("ApiBS", TEAL), pill("CommandeBP<br>(synchrone)", TEAL), pill("CommandeStoreBO", TEAL)], "Aucun motif · réponse 201 immédiate", "⚡")
c += lane(350, "Validation à un niveau (pyprod)", ROSE, [pill("ValidationBP", ROSE), pill("👤 pharmacien.resp<br>Valide", ROSE, True), pill("CommandeBP", ROSE)], "Motif détecté, moins de 10 000 € · réponse 202 En validation", "👤")
c += lane(570, "Validation à deux niveaux (BPL graphique)", VIOLET, [pill("BPL<br>DeuxNiveaux", VIOLET), pill("👤 Validation<br>commandes", ROSE, True), pill("👤 Direction<br>commerciale", ROSE, True), pill("CommandeBP", VIOLET)], "Plus de 10 000 € ou circuit=bpl · réponse 202", "🧬")
c += card(1330, 330, 230, 220, "Commande créée", "✅", NAVY, ["Stock réservé", "Cubes mis à jour", "Visual Trace de la session"], "")
c += arrows(1600, 820, [
    ([(260, 440), (300, 440)], NAVY, False),
    ([(550, 440), (585, 440), (585, 225), (620, 225)], TEAL, False),
    ([(550, 440), (620, 440)], ROSE, False),
    ([(550, 440), (585, 440), (585, 665), (620, 665)], VIOLET, False),
    ([(1260, 225), (1295, 225), (1295, 410), (1330, 410)], TEAL, False),
    ([(1260, 440), (1330, 440)], ROSE, False),
    ([(1260, 665), (1295, 665), (1295, 470), (1330, 470)], VIOLET, False),
])
c += lbl(562, 270, "aucun motif", TEAL) + lbl(562, 462, "motif", ROSE) + lbl(556, 600, "&gt; 10 000 €", VIOLET)
page("circuits-validation", 1600, 820, "Une commande, trois circuits", "Le circuit est choisi automatiquement par ApiBS selon les règles métier", c)

# 4. Scénarios ------------------------------------------------------------
sc = [
    ("1", "Le temps réel", "⚡", GREY, "La production pyprod tourne : commandes sur 4 canaux, statuts qui avancent, réceptions.", "Portail de gestion : Production, Messages"),
    ("2", "L'analytics", "📊", BLUE, "Les cubes bougent en direct. Détail d'une cellule : listing des boîtes vendues.", "Analyzer : PharmaVentes, PharmaStocks"),
    ("3", "Commande simple", "🛒", TEAL, "Paracétamol ×2 : commande créée sans humain, trace d'une seule session.", "Portail pharmacien · Visual Trace"),
    ("4", "Validation à 1 niveau", "👤", ROSE, "Adalimumab ×3 : 202 En validation. pharmacien.resp valide, la commande est créée.", "Portail de workflow · Visual Trace"),
    ("5", "BPL à 2 niveaux", "🧬", VIOLET, "Adalimumab ×30 : pharmacien.resp puis direction.co. Processus graphique BPL.", "Éditeur BPL · Visual Trace"),
    ("6", "Toutes les API", "🧭", AMBER, "Swagger UI : l'ensemble des API REST de l'instance, connexion basic.", "localhost:4203"),
]
c = ""
for i, (n, t, ic, col, d, outil) in enumerate(sc):
    r, k = divmod(i, 3)
    x, y = 40 + k * 513, 130 + r * 340
    extra = (f"<p style='font-size:14px;line-height:1.45;color:#2b3d55;margin-top:12px'>{d}</p>"
             f"<div style='margin-top:14px;font-size:12px;font-weight:700;color:#5b6b82'>À MONTRER</div><span class='chip' style='background:{TINT[col]};color:{col if col != GREY else NAVY};margin-left:0'>{outil}</span>")
    c += card(x, y, 480, 300, f"{t}", ic, col, [], f"Étape {n}", extra)
    c += f"<div class='abs' style='left:{x+410}px;top:{y+18}px;font-size:70px;font-weight:800;color:{TINT[col]};line-height:1'>{n}</div>"
ar = []
for r in (0, 1):
    y = 130 + r * 340 + 150
    ar += [([(520, y), (553, y)], GREY, False), ([(1033, y), (1066, y)], GREY, False)]
c += arrows(1600, 840, ar)
c += card(40, 790, 1520, 0, "", "", NAVY) if False else ""
page("scenarios-demo", 1600, 810, "Scénarios de démonstration", "Parcours conseillé : du temps réel au Visual Trace du workflow humain", c)
