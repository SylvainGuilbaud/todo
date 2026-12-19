#!/usr/bin/env python3
"""Génère les pivots et le tableau de bord IRIS BI (format DFI) de src/Admin/Analytics/ : taille des globales de TODO_DATA.

Ils s'appuient sur le cube AdminGlobalSize (src/Admin/Cube/GlobalSize.cls, source Admin.GlobalSize) et réutilisent les fabriques de
``scripts/gen_dashboards.py`` (pivots, widgets, tableaux de bord), avec le dossier BI « Admin ».

Usage : python3 scripts/gen_admin_dashboards.py        puis        scripts/load-dashboards.sh
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_dashboards as gd                                    # noqa: E402
from gen_dashboards import Widget, dashboard, measure, pivot   # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "src" / "Admin" / "Analytics"
gd.PIVOT_DIR, gd.DASH_DIR = "Admin/Pivots", "Admin"           # les fabriques lisent ces constantes à chaque appel

CUBE = "ADMINGLOBALSIZE"
FAMILLE = "[Famille].[H1].[Famille]"
CLASSE = "[Classe].[H1].[Classe]"
GLOBALE = "[Globale].[H1].[Globale]"
TAILLE = "[Taille].[H1].[Tranche]"
JOUR = "[Date].[H1].[Jour]"
CLICHE = "[Cliche].[H1].[Cliche]"

# Les pivots « instantané » ne portent que sur le dernier cliché (sinon plusieurs jours s'additionneraient)
DERNIER = [(CLICHE, "&[Dernier cliché]", "Dernier cliché")]
FILTRES = [(FAMILLE, "Famille"), (CLASSE, "Classe"), (JOUR, "Jour")]


def members(level):
    return dict(spec=f"{level}.Members")


def top(level, n):
    return dict(spec=f"{level}.Members", head=n, order="[Measures].[MoUtilises]")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.xml"):
        old.unlink()
    pivots, dashboards = {}, {}
    m = measure

    pivots["Famille_Taille"] = pivot("Famille_Taille", CUBE, [members(FAMILLE)], [m("MoUtilises")], DERNIER, "Taille par famille de globales (Mo)")
    pivots["Top_Globales"] = pivot("Top_Globales", CUBE, [top(GLOBALE, 25)], [m("MoUtilises")], DERNIER, "25 plus grosses globales (Mo)")
    pivots["Top_Classes"] = pivot("Top_Classes", CUBE, [top(CLASSE, 15)], [m("MoUtilises")], DERNIER, "15 classes les plus volumineuses (Mo)")
    pivots["Synthese_Familles"] = pivot("Synthese_Familles", CUBE, [members(FAMILLE)],
                                        [m("MoUtilises"), m("MoAlloues"), m("PlusGrosse"), m("Globales")], DERNIER, "Synthèse par famille")
    pivots["Evolution_Totale"] = pivot("Evolution_Totale", CUBE, [members(JOUR)], [m("MoUtilises"), m("MoAlloues")], (),
                                       "Évolution de l'espace utilisé et alloué (Mo)")
    pivots["Evolution_Familles"] = pivot("Evolution_Familles", CUBE, [members(JOUR)], [members(FAMILLE), m("MoUtilises")], (),
                                         "Évolution par famille (Mo)")

    # Détail classe × globale : plus grosse taille atteinte (Mo), filtrable par classe et par globale
    pivots["Classe_Globale"] = pivot("Classe_Globale", CUBE, [dict(spec=f"{CLASSE}.Members"), dict(spec=f"{GLOBALE}.Members")],
                                     [m("PlusGrosse")], (), "Plus grosse taille par classe et par globale (Mo)")
    # Total par classe (somme des globales de la classe : données + index + flux...), dernier cliché, du plus gros au plus petit :
    #   SELECT NON EMPTY {[Measures].[MoUtilises],[Measures].[MoAlloues],[Measures].[Globales]} ON 0,
    #          NON EMPTY ORDER([Classe].[H1].[Classe].Members,[Measures].[MoUtilises],BDESC) ON 1
    #   FROM [ADMINGLOBALSIZE] %FILTER [Cliche].[H1].[Cliche].&[Dernier cliché]
    pivots["Classe_Total"] = pivot("Classe_Total", CUBE, [dict(spec=f"{CLASSE}.Members", order="[Measures].[MoUtilises]")],
                                   [m("MoUtilises"), m("MoAlloues"), m("Globales")], DERNIER, "Total par classe (Mo)")
    # Sous-total d'une classe : la classe (total de ses globales) PUIS ses globales. Une ligne « classe » et ses lignes « globale » ne sont
    # voisines que pour la classe choisie par le filtre Classe du tableau de bord ; sans filtre, toutes les classes sont listées d'abord, puis toutes les globales.
    #   SELECT {MoUtilises, MoAlloues, Globales} ON 0,
    #          NON EMPTY {[Classe].[H1].[Classe].Members,[Classe].[H1].[GlobalName].Members} ON 1
    #   FROM [ADMINGLOBALSIZE] %FILTER [Cliche]...&[Dernier cliché] %FILTER [Classe].[H1].[Classe].&[Meteo.Temperature]
    pivots["Classe_SousTotal"] = pivot("Classe_SousTotal", CUBE,
                                       [dict(spec=f"{{{CLASSE}.Members,[Classe].[H1].[GlobalName].Members}}")],
                                       [m("MoUtilises"), m("MoAlloues"), m("Globales")], DERNIER, "Classe : sous-total puis globales (Mo)")
    dashboards["GlobalesParClasse"] = dashboard(
        "GlobalesParClasse", "Globales par classe",
        "Taille (plus grosse valeur, Mo) de chaque globale rattachée à sa classe ; filtres Classe, Globale et Taille (cube AdminGlobalSize).", [
            Widget("TotalClasse", "Total par classe (Mo)", "Classe_Total", "pivot", 0, 0, 12, 5,
                   filters=[(CLASSE, "Classe"), (GLOBALE, "Globale"), (TAILLE, "Taille")]),
            Widget("SousTotal", "Classe choisie : sous-total puis globales (Mo)", "Classe_SousTotal", "pivot", 0, 5, 5, 7),
            Widget("ClasseGlobale", "Plus grosse taille par classe et par globale (Mo)", "Classe_Globale", "pivot", 5, 5, 7, 7),
        ])

    dashboards["Globales"] = dashboard(
        "Globales", "Taille des globales de TODO_DATA",
        "Taille exacte des globales (tâche quotidienne de midi, table Admin.GlobalSize, cube AdminGlobalSize) : par famille, classe, globale et dans le temps.", [
            Widget("Familles", "Taille par famille (Mo)", "Famille_Taille", "column", 0, 0, 5, 5, filters=FILTRES),
            Widget("Evolution", "Évolution de l'espace utilisé et alloué (Mo)", "Evolution_Totale", "line", 0, 5, 5, 7),
            Widget("TopGlobales", "25 plus grosses globales (Mo)", "Top_Globales", "bar", 5, 0, 5, 6),
            Widget("TopClasses", "15 classes les plus volumineuses (Mo)", "Top_Classes", "bar", 5, 6, 5, 6),
            Widget("EvolutionFamilles", "Évolution par famille (Mo)", "Evolution_Familles", "column", 10, 0, 4, 6),
            Widget("Synthese", "Synthèse par famille", "Synthese_Familles", "pivot", 10, 6, 4, 6),
        ])

    for name, xml in pivots.items():
        (OUT / f"{gd.PIVOT_DIR.replace('/', '-')}-{name}.pivot.xml").write_text(xml, encoding="utf-8")
    for name, xml in dashboards.items():
        (OUT / f"{gd.DASH_DIR}-{name}.dashboard.xml").write_text(xml, encoding="utf-8")
    print(f"{len(pivots)} pivots et {len(dashboards)} tableaux de bord écrits dans {OUT}")


if __name__ == "__main__":
    main()
