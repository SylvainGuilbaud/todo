#!/usr/bin/env python3
"""Génère les pivots et tableaux de bord IRIS BI (format DFI) de src/Pharma/Analytics/ : cubes PharmaVentes et PharmaStocks (namespace PHARMA).

Ils réutilisent les fabriques de ``scripts/gen_dashboards.py`` (pivots, widgets, tableaux de bord) avec les dossiers BI « Pharma/Pivots » et « Pharma ».
Affichage : DSW (http://localhost:8480/dsw/index.html#!/d/Pharma/Ventes.dashboard?ns=PHARMA), portail IRIS (Analytics) et application PHARMA (menu « DeepSee »).

Usage : python3 scripts/gen_pharma_dashboards.py        puis        scripts/load-dashboards.sh   (ou le bootstrap PHARMA)
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_dashboards as gd                                    # noqa: E402
from gen_dashboards import Widget, dashboard, measure, pivot   # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "src" / "Pharma" / "Analytics"
gd.PIVOT_DIR, gd.DASH_DIR = "Pharma/Pivots", "Pharma"         # les fabriques lisent ces constantes à chaque appel

VENTES, STOCKS = "PHARMAVENTES", "PHARMASTOCKS"
L = lambda dim, lvl, hier="H1": f"[{dim}].[{hier}].[{lvl}]"    # noqa: E731

# dimensions communes
ANNEE, MOIS, JOUR = L("Date", "Annee"), L("Date", "Mois"), L("Date", "Jour")
ATC, MOLECULE, PRODUIT, LABO = L("Produit", "ATC1"), L("Produit", "Molecule"), L("Produit", "Produit"), L("Laboratoire", "Laboratoire")
# cube Ventes
REGION, DEPT, PHARMACIE = L("Pharmacie", "Region"), L("Pharmacie", "Departement"), L("Pharmacie", "Pharmacie")
GROUPEMENT, AGENCE, CANAL, STATUT = L("Groupement", "Groupement"), L("Entrepot", "Entrepot"), L("Canal", "Canal"), L("Statut", "Statut")
FROID_V = L("Type", "Froid", "H2")                              # niveau « chaîne du froid » de la dimension Type (hiérarchie H2)
# cube Stocks
REGION_E, ENTREPOT, TYPEMVT, FROID = L("Entrepot", "Region"), L("Entrepot", "Entrepot"), L("TypeMvt", "Type"), L("Froid", "Froid")


def members(level, **kw):
    return dict(spec=f"{level}.Members", **kw)


def top(level, n, by):
    return dict(spec=f"{level}.Members", head=n, order=f"[Measures].[{by}]")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.xml"):
        old.unlink()
    pivots, dashboards = {}, {}
    m = measure

    # Principes de lisibilité : un graphique = une seule unité (jamais € et boîtes ensemble) ; les libellés longs (produits, pharmacies) vont dans des
    # tableaux, pas dans des barres ; les séries temporelles ne couvrent que les 13 derniers mois / 30 derniers jours (le premier mois de chargement
    # initial écraserait l'échelle) ; les tableaux ont assez de largeur pour ne pas être tronqués.
    mois13 = dict(spec=f"TAIL({MOIS}.Members,13)")
    jours30 = dict(spec=f"TAIL({JOUR}.Members,30)")

    # ---- cube PharmaVentes ---------------------------------------------------------------------------------------------
    pivots["V_CA_Mois"] = pivot("V_CA_Mois", VENTES, [mois13], [m("CA")], (), "Chiffre d'affaires par mois (13 derniers mois)")
    pivots["V_CA_Region"] = pivot("V_CA_Region", VENTES, [members(REGION)], [m("CA")], (), "Chiffre d'affaires par région")
    pivots["V_Region_Canal"] = pivot("V_Region_Canal", VENTES, [members(REGION)], [members(CANAL), m("CA")], (), "Chiffre d'affaires par région et par canal")
    pivots["V_Top_Produits"] = pivot("V_Top_Produits", VENTES, [top(PRODUIT, 15, "CA")], [m("CA"), m("Quantite")], (), "15 produits les plus vendus")
    pivots["V_Top_Labos"] = pivot("V_Top_Labos", VENTES, [top(LABO, 10, "CA")], [m("CA")], (), "10 laboratoires par chiffre d'affaires")
    pivots["V_Top_Pharmacies"] = pivot("V_Top_Pharmacies", VENTES, [top(PHARMACIE, 15, "CA")], [m("CA"), m("Quantite")], (), "15 pharmacies par chiffre d'affaires")
    pivots["V_Classes_ATC"] = pivot("V_Classes_ATC", VENTES, [members(ATC)], [m("CA"), m("Quantite")], (), "Chiffre d'affaires par classe thérapeutique (ATC niveau 1)")
    pivots["V_Canal"] = pivot("V_Canal", VENTES, [members(CANAL)], [m("CA")], (), "Chiffre d'affaires par canal de commande")
    pivots["V_Statut"] = pivot("V_Statut", VENTES, [members(STATUT)], [m("CA"), m("Quantite")], (), "Commandes par statut")
    pivots["V_Groupement"] = pivot("V_Groupement", VENTES, [members(GROUPEMENT)], [m("CA")], (), "Chiffre d'affaires par groupement de pharmacies")
    pivots["V_Agence"] = pivot("V_Agence", VENTES, [members(AGENCE)], [m("CA"), m("Quantite")], (), "Chiffre d'affaires par agence")
    pivots["V_Conservation"] = pivot("V_Conservation", VENTES, [members(FROID_V)], [m("CA"), m("Quantite")], (), "Ventes par conservation (chaîne du froid)")
    # Ventes d'aujourd'hui par heure:minute (lignes vides masquées) : lien « Analyzer » des scénarios de démo, pour retrouver la commande qu'on vient de passer
    pivots["V_Commandes_Minute"] = pivot("V_Commandes_Minute", VENTES, [members(L("Heure", "HeureMinute"))], [m("CA"), m("Quantite")],
                                         [(JOUR, "&[NOW]", "Aujourd'hui")], "Ventes d'aujourd'hui par heure:minute")
    pivots["V_Evolution_Jour"] = pivot("V_Evolution_Jour", VENTES, [jours30], [m("CA")], (), "Chiffre d'affaires par jour (30 derniers jours)")

    # ---- cube PharmaStocks ---------------------------------------------------------------------------------------------
    pivots["S_Stock_Entrepot"] = pivot("S_Stock_Entrepot", STOCKS, [members(ENTREPOT)], [m("StockNet")], (), "Stock net par entrepôt (boîtes)")
    pivots["S_Stock_Region"] = pivot("S_Stock_Region", STOCKS, [members(REGION_E)], [m("Valeur")], (), "Valeur du stock par région (€)")
    pivots["S_Flux_Mois"] = pivot("S_Flux_Mois", STOCKS, [mois13], [m("Entrees"), m("Sorties")], (), "Entrées et sorties de stock par mois (13 derniers mois)")
    pivots["S_Top_Produits"] = pivot("S_Top_Produits", STOCKS, [top(PRODUIT, 15, "Valeur")], [m("StockNet"), m("Valeur")], (), "15 produits en stock les plus valorisés")
    pivots["S_Top_Labos"] = pivot("S_Top_Labos", STOCKS, [top(LABO, 10, "Valeur")], [m("Valeur")], (), "10 laboratoires par valeur de stock (€)")
    pivots["S_Type_Mouvement"] = pivot("S_Type_Mouvement", STOCKS, [members(TYPEMVT)], [m("Entrees"), m("Sorties")], (), "Mouvements de stock par type")
    pivots["S_Froid"] = pivot("S_Froid", STOCKS, [members(FROID)], [m("StockNet"), m("Valeur")], (), "Stock par type de conservation (chaîne du froid)")
    pivots["S_Classes_ATC"] = pivot("S_Classes_ATC", STOCKS, [members(ATC)], [m("StockNet"), m("Valeur")], (), "Stock par classe thérapeutique (ATC niveau 1)")
    pivots["S_Evolution_Jour"] = pivot("S_Evolution_Jour", STOCKS, [jours30], [m("Entrees"), m("Sorties")], (), "Entrées et sorties par jour (30 derniers jours)")

    # Widget(nom, titre, pivot, type, colonne, ligne, largeur, hauteur) : grille de 12 colonnes
    fv = [(REGION, "Région"), (LABO, "Laboratoire"), (CANAL, "Canal"), (MOIS, "Mois")]
    dashboards["Ventes"] = dashboard(
        "Ventes", "PHARMA : ventes aux pharmacies",
        "Chiffre d'affaires et boîtes vendues (cube PharmaVentes, mis à jour en temps réel) : par mois, région, canal, produit, laboratoire et statut.", [
            Widget("CAMois", "Chiffre d'affaires par mois (€)", "V_CA_Mois", "column", 0, 0, 8, 4, filters=fv),
            Widget("Canaux", "Chiffre d'affaires par canal (€)", "V_Canal", "column", 8, 0, 4, 4),
            Widget("Regions", "Chiffre d'affaires par région (€)", "V_CA_Region", "bar", 0, 4, 6, 5),
            Widget("TopLabos", "10 laboratoires par chiffre d'affaires (€)", "V_Top_Labos", "bar", 6, 4, 6, 5),
            Widget("TopProduits", "15 produits les plus vendus", "V_Top_Produits", "pivot", 0, 9, 8, 6),
            Widget("Statuts", "Commandes par statut", "V_Statut", "pivot", 8, 9, 4, 3),
            Widget("Evolution", "Chiffre d'affaires par jour, 30 derniers jours (€)", "V_Evolution_Jour", "line", 8, 12, 4, 3),
            Widget("RegionCanal", "Région × canal (€)", "V_Region_Canal", "pivot", 0, 15, 12, 5),
        ])
    dashboards["VentesDetail"] = dashboard(
        "VentesDetail", "PHARMA : ventes, détail",
        "Classes thérapeutiques, pharmacies, groupements, agences et chaîne du froid (cube PharmaVentes).", [
            Widget("ATC", "Classes thérapeutiques (ATC1)", "V_Classes_ATC", "pivot", 0, 0, 7, 6, filters=fv),
            Widget("Groupements", "Groupements de pharmacies (€)", "V_Groupement", "column", 7, 0, 5, 6),
            Widget("Pharmacies", "15 pharmacies par chiffre d'affaires", "V_Top_Pharmacies", "pivot", 0, 6, 8, 7),
            Widget("Agences", "Agences", "V_Agence", "pivot", 8, 6, 4, 4),
            Widget("Froid", "Chaîne du froid", "V_Conservation", "pivot", 8, 10, 4, 3),
        ])
    fs = [(REGION_E, "Région"), (ENTREPOT, "Entrepôt"), (LABO, "Laboratoire"), (MOIS, "Mois")]
    dashboards["Stocks"] = dashboard(
        "Stocks", "PHARMA : stocks et mouvements",
        "Stock net, valeur, entrées et sorties (cube PharmaStocks, mis à jour en temps réel) : par entrepôt, région, produit, laboratoire et type de mouvement.", [
            Widget("StockEntrepot", "Stock net par entrepôt (boîtes)", "S_Stock_Entrepot", "column", 0, 0, 6, 4, filters=fs),
            Widget("StockRegion", "Valeur du stock par région (€)", "S_Stock_Region", "bar", 6, 0, 6, 4),
            Widget("FluxMois", "Entrées et sorties par mois (boîtes)", "S_Flux_Mois", "column", 0, 4, 8, 4),
            Widget("EvolutionFlux", "Entrées et sorties, 30 derniers jours", "S_Evolution_Jour", "line", 8, 4, 4, 4),
            Widget("TopProduits", "15 produits les plus valorisés", "S_Top_Produits", "pivot", 0, 8, 8, 7),
            Widget("TopLabos", "10 laboratoires par valeur de stock (€)", "S_Top_Labos", "bar", 8, 8, 4, 4),
            Widget("Types", "Type de mouvement", "S_Type_Mouvement", "pivot", 8, 12, 4, 2),
            Widget("FroidStock", "Chaîne du froid", "S_Froid", "pivot", 8, 14, 4, 2),
        ])

    for name, xml in pivots.items():
        (OUT / f"{gd.PIVOT_DIR.replace('/', '-')}-{name}.pivot.xml").write_text(xml, encoding="utf-8")
    for name, xml in dashboards.items():
        (OUT / f"{gd.DASH_DIR}-{name}.dashboard.xml").write_text(xml, encoding="utf-8")
    print(f"{len(pivots)} pivots et {len(dashboards)} tableaux de bord écrits dans {OUT}")


if __name__ == "__main__":
    main()
