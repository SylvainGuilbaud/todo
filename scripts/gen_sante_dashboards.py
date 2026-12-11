#!/usr/bin/env python3
"""Génère les pivots et tableaux de bord IRIS BI (format DFI) de src/Sante/Analytics/ : qualité de l'air, épidémiologie et leur croisement.

Ils s'appuient sur le cube SanteAirEpi (src/Sante/Cube/AirEpi.cls : département × semaine × pathologie) et réutilisent les fabriques de
``scripts/gen_dashboards.py`` (pivots, widgets, tableaux de bord), avec le dossier « Sante ».

Usage : python3 scripts/gen_sante_dashboards.py        puis        scripts/load-dashboards.sh
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gen_dashboards as gd                                    # noqa: E402
from gen_dashboards import Widget, dashboard, measure, pivot   # noqa: E402

OUT = Path(__file__).resolve().parent.parent / "src" / "Sante" / "Analytics"
gd.PIVOT_DIR, gd.DASH_DIR = "Sante/Pivots", "Sante"           # les fabriques lisent ces constantes à chaque appel

CUBE = "SANTEAIREPI"
PATH = "[Pathologie].[H1].[Pathologie]"
REGION = "[Geographie].[H1].[Region]"
DEP = "[Geographie].[H1].[Departement]"
ANNEE = "[Date].[H1].[Annee]"
MOIS = "[Date].[H1].[Mois]"
MOIS_ANNEE = "[MoisAnnee].[H1].[MoisDeLAnnee]"

# Les taux de santé n'ont de sens que pour une pathologie : par défaut l'asthme (le filtre « Pathologie » du tableau de bord la change)
PAR_DEFAUT = [(PATH, "&[Asthme]", "Asthme")]
FILTRES = [(PATH, "Pathologie"), (REGION, "Région"), (DEP, "Département"), (ANNEE, "Année")]


def members(level):
    return dict(spec=f"{level}.Members")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.xml"):
        old.unlink()
    pivots, dashboards = {}, {}
    m = measure

    # --- pivots : évolution dans le temps (un mois = une ligne) --------------------------------------------------------------
    pivots["Mois_Urgences"] = pivot("Mois_Urgences", CUBE, [members(MOIS)], [m("TauxUrgences")], PAR_DEFAUT,
                                    "Passages aux urgences par mois")
    pivots["Mois_UrgencesSOS"] = pivot("Mois_UrgencesSOS", CUBE, [members(MOIS)], [m("TauxUrgences"), m("TauxSOS")], PAR_DEFAUT,
                                       "Urgences et SOS Médecins par mois")
    pivots["Mois_Atmo"] = pivot("Mois_Atmo", CUBE, [members(MOIS)], [m("IndiceAtmo")], (), "Indice ATMO moyen par mois")
    pivots["Mois_Degrade"] = pivot("Mois_Degrade", CUBE, [members(MOIS)], [m("PartDegradee")], (),
                                   "Communes à l'air dégradé ou pire, par mois (%)")
    pivots["Mois_Polluants"] = pivot("Mois_Polluants", CUBE, [members(MOIS)], [m("PM10"), m("PM25"), m("NO2"), m("O3")], (),
                                     "Concentrations moyennes par mois (µg/m3)")
    pivots["Annee_Pathologies"] = pivot("Annee_Pathologies", CUBE, [members(ANNEE)], [members(PATH), m("TauxUrgences")], (),
                                        "Passages aux urgences par année et pathologie")

    # --- pivots : saisonnalité ---------------------------------------------------------------------------------------------
    pivots["Cycle_Pathologies"] = pivot("Cycle_Pathologies", CUBE, [members(MOIS_ANNEE)], [members(PATH), m("TauxUrgences")], (),
                                        "Cycle saisonnier des passages aux urgences, par pathologie")
    pivots["Cycle_Polluants"] = pivot("Cycle_Polluants", CUBE, [members(MOIS_ANNEE)], [m("PM10"), m("PM25"), m("NO2"), m("O3")], (),
                                      "Cycle saisonnier des polluants (µg/m3)")

    # --- pivots : géographie et pathologies ---------------------------------------------------------------------------------
    pivots["Region_Atmo"] = pivot("Region_Atmo", CUBE, [members(REGION)], [m("IndiceAtmo")], (), "Indice ATMO moyen par région")
    pivots["Region_Urgences"] = pivot("Region_Urgences", CUBE, [members(REGION)], [m("TauxUrgences"), m("TauxSOS")], PAR_DEFAUT,
                                      "Urgences et SOS Médecins par région")
    pivots["Dep_Croisement"] = pivot(
        "Dep_Croisement", CUBE, [dict(spec=members(DEP)["spec"], head=25, order="[Measures].[TauxUrgences]")],
        [m("TauxUrgences"), m("IndiceAtmo"), m("PartDegradee"), m("PM10"), m("PM25"), m("NO2"), m("O3")], PAR_DEFAUT,
        "Les 25 départements où le taux d'urgences est le plus élevé, avec leur qualité de l'air")
    pivots["Dep_Air"] = pivot(
        "Dep_Air", CUBE, [dict(spec=members(DEP)["spec"], head=25, order="[Measures].[IndiceAtmo]")],
        [m("IndiceAtmo"), m("IndiceAtmoMax"), m("PartDegradee"), m("PM10"), m("PM25"), m("NO2"), m("O3"), m("SO2")], (),
        "Les 25 départements à l'indice ATMO moyen le plus élevé")
    pivots["Pathologies"] = pivot(
        "Pathologies", CUBE, [members(PATH)],
        [m("TauxUrgences"), m("TauxUrgencesMax"), m("TauxHospit"), m("TauxSOS"), m("IndiceAtmo"), m("PM10"), m("PM25")], (),
        "Pathologies : activité et qualité de l'air associée")

    # --- tableau de bord 1 : croiser air et santé ----------------------------------------------------------------------------
    dashboards["AirEpi"] = dashboard(
        "AirEpi", "Air et santé : croiser qualité de l'air et épidémiologie",
        "Passages aux urgences et SOS Médecins (Santé publique France) rapprochés de l'indice ATMO et des concentrations de polluants "
        "(Atmo France, Geod'air), par département et semaine. Choisir la pathologie (asthme par défaut), la région, le département ou l'année.", [
            Widget("Urgences", "Passages aux urgences (pour 100 000 passages)", "Mois_Urgences", "linesimple", 0, 0, 5, 6, filters=FILTRES),
            Widget("Atmo", "Indice ATMO moyen (1 bon - 6 extrêmement mauvais)", "Mois_Atmo", "linesimple", 0, 6, 5, 6),
            Widget("Polluants", "Concentrations moyennes (µg/m3)", "Mois_Polluants", "line", 5, 0, 4, 6),
            Widget("Cycle", "Saisonnalité des pathologies", "Cycle_Pathologies", "line", 5, 6, 4, 6),
            Widget("Departements", "Départements : santé et air côte à côte", "Dep_Croisement", "pivot", 9, 0, 4, 8),
            Widget("Pathologies", "Pathologies", "Pathologies", "pivot", 9, 8, 4, 4),
        ])

    # --- tableau de bord 2 : qualité de l'air ---------------------------------------------------------------------------------
    dashboards["Air"] = dashboard(
        "Air", "Qualité de l'air",
        "Indice ATMO (communes agrégées par département) et concentrations de polluants des stations Geod'air.", [
            Widget("RegionAtmo", "Indice ATMO moyen par région", "Region_Atmo", "bar", 0, 0, 5, 5,
                   filters=[(REGION, "Région"), (DEP, "Département"), (ANNEE, "Année")]),
            Widget("Degrade", "Communes à l'air dégradé ou pire (%)", "Mois_Degrade", "linesimple", 0, 5, 5, 7),
            Widget("Polluants", "Concentrations moyennes par mois (µg/m3)", "Mois_Polluants", "line", 5, 0, 4, 7),
            Widget("CyclePol", "Saisonnalité des polluants (µg/m3)", "Cycle_Polluants", "line", 5, 7, 4, 5),
            Widget("DepAir", "Départements à l'air le plus dégradé", "Dep_Air", "pivot", 9, 0, 4, 12),
        ])

    # --- tableau de bord 3 : épidémiologie ------------------------------------------------------------------------------------
    dashboards["Epidemiologie"] = dashboard(
        "Epidemiologie", "Épidémiologie : urgences et SOS Médecins",
        "Surveillance syndromique SurSaUD (Santé publique France) : passages aux urgences (OSCOUR) et actes SOS Médecins.", [
            Widget("Urgences", "Urgences et SOS Médecins par mois", "Mois_UrgencesSOS", "line", 0, 0, 5, 7,
                   filters=[(PATH, "Pathologie"), (REGION, "Région"), (DEP, "Département"), (ANNEE, "Année")]),
            Widget("Regions", "Par région", "Region_Urgences", "column", 0, 7, 5, 5),
            Widget("Annees", "Par année et pathologie", "Annee_Pathologies", "column", 5, 0, 4, 6),
            Widget("Cycle", "Saisonnalité des pathologies", "Cycle_Pathologies", "line", 5, 6, 4, 6),
            Widget("Pathologies", "Pathologies", "Pathologies", "pivot", 9, 0, 4, 12),
        ])

    for name, xml in pivots.items():
        (OUT / f"{gd.PIVOT_DIR.replace('/', '-')}-{name}.pivot.xml").write_text(xml, encoding="utf-8")
    for name, xml in dashboards.items():
        (OUT / f"{gd.DASH_DIR}-{name}.dashboard.xml").write_text(xml, encoding="utf-8")
    print(f"{len(pivots)} pivots et {len(dashboards)} tableaux de bord écrits dans {OUT}")


if __name__ == "__main__":
    main()
