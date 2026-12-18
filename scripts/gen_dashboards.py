#!/usr/bin/env python3
"""Génère les pivots et tableaux de bord IRIS BI (format DFI) de src/Meteo/Analytics/.

Les tableaux de bord s'affichent dans DSW (http://localhost:8480/dsw/index.html) et dans le portail IRIS (Analytics).
Ils s'appuient sur les cubes MeteoObservation et MeteoTemperature (src/Meteo/Cube/).

Usage : python3 scripts/gen_dashboards.py        puis        scripts/load-dashboards.sh
        python3 scripts/gen_dashboards.py --col  : mêmes pivots et tableaux de bord sur les cubes MeteoObservationCol et MeteoTemperatureCol
                                                   (tables à stockage colonne), dans src/Meteo/AnalyticsCol/ et le dossier BI « MeteoCol » (sans tiret : dans un nom de document DFI,
                                                   le tiret sépare les dossiers, « Meteo-Col » créerait Meteo/Col).
"""
import sys
from html import escape
from pathlib import Path

COL = "--col" in sys.argv       # variante « stockage colonne » : autres cubes, autre dossier, autre sortie
ROOT = Path(__file__).resolve().parent.parent / "src" / "Meteo"
OUT = ROOT / ("AnalyticsCol" if COL else "Analytics")
PIVOT_DIR, DASH_DIR = ("MeteoCol/Pivots", "MeteoCol") if COL else ("Meteo/Pivots", "Meteo")
TITLE_SUFFIX = " (stockage colonne)" if COL else ""
TIME = "2026-12-02T12:00:00.000Z"

# --- Dimensions des cubes ---------------------------------------------------------------------------------------------
PAYS = "[Geographie].[H1].[Pays]"
REGION = "[Geographie].[H1].[Region]"
DEPARTEMENT = "[Geographie].[H1].[Departement]"
VILLE = "[Geographie].[H1].[Ville]"
ANNEE = "[Date].[H1].[Annee]"
JOUR = "[Date].[H1].[Jour]"
MOIS = "[MoisAnnee].[H1].[MoisDeLAnnee]"
SOURCE = "[Source].[H1].[Source]"
ORIGINE = "[Origine].[H1].[Origine]"
OBS, TEMP = ("METEOOBSERVATIONCOL", "METEOTEMPERATURECOL") if COL else ("METEOOBSERVATION", "METEOTEMPERATURE")
TOP_VILLES_DETAIL = 30   # villes du tableau « par ville et par jour » du tableau de bord Prévisions (plus large que les graphiques)
TOP_VILLES = 10          # villes affichées par défaut (les plus peuplées) tant qu'aucun filtre Ville n'est choisi


# --- Pivots -----------------------------------------------------------------------------------------------------------
def _level(tag, spec, text="", head=None, order=None, key="", value="", direction="BDESC", where=None):
    head_attrs = f'headEnabled="true" headCount="{head}"' if head else 'headEnabled="false" headCount=""'
    filter_attrs = (f'filterEnabled="true" filterExpression="{escape(where, quote=True)}"' if where
                    else 'filterEnabled="false" filterExpression=""')
    order_attrs = (f'orderEnabled="true" orderExpression="{escape(order)}" orderDirection="{direction}"'
                   if order else f'orderEnabled="false" orderExpression="" orderDirection="{direction}"')
    return (f'<{tag} spec="{escape(spec, quote=True)}" key="{escape(key, quote=True)}" value="{escape(value, quote=True)}" text="{escape(text, quote=True)}" '
            f'{head_attrs} {filter_attrs} {order_attrs} aggEnabled="false" aggFunction="" '
            f'aggFunctionParm="" levelCaption="" levelFormat="" levelSummary="" levelType="" drillLevel="0" advanced="false" '
            f'levelStyle="" levelHeaderStyle="" suppress8020="false" drilldownSpec="" enabled="true"></{tag}>')


def members(level):
    """Tous les membres d'un niveau géographique, sans le membre « Non renseigné » (lieu sans pays ni ville : département sans région...)."""
    if level in (PAYS, VILLE):
        return f"EXCEPT({level}.Members,{level}.&[Non renseigné])"
    return f"{level}.Members"


def top_villes(level=VILLE, with_measure=None, head=None):
    """Les villes les plus peuplées (mesure Population) ; un filtre Ville les remplace par la sélection.
    with_measure : ne garde que les villes qui ont une valeur pour cette mesure (ex. le vent, absent de beaucoup de postes)."""
    row = dict(spec=members(level), head=head or TOP_VILLES, order="[Measures].[Population]")
    if with_measure:
        row["where"] = f"[Measures].[{with_measure}]>0"
    return row


def measure(name):
    return dict(spec=f"[Measures].[{name}]", text=name)


def pivot(name, cube, rows, columns, filters=(), caption="", measures=()):
    """rows / columns : listes de dict(spec=..., [head=..., order=..., text=...]) ; measures : noms de mesures (croisées avec les colonnes) ;
    filters : [(niveau, "&[clé]", texte)]."""
    # une colonne « [Measures].[X] » est une mesure (élément <measure>), pas un niveau de colonne : elle se croise avec les colonnes
    prefix = "[Measures].["
    # (as_level=True : la mesure reste un niveau de colonne, juxtaposé aux autres colonnes au lieu d'être croisé avec elles)
    measures = list(measures) + [c["spec"][len(prefix):-1] for c in columns if c["spec"].startswith(prefix) and not c.get("as_level")]
    columns = [c for c in columns if not c["spec"].startswith(prefix) or c.get("as_level")]
    parts = [
        '<?xml version="1.0" encoding="UTF-8"?>', '<Export generator="Cache">',
        f'<Document name="{PIVOT_DIR.replace("/", "-")}-{name}.pivot.DFI">',
        f'<pivot xmlns="http://www.intersystems.com/deepsee/library" name="{escape(name)}" folderName="{PIVOT_DIR}" title="{escape(caption)}" '
        f'description="" keywords="" owner="" shared="true" public="false" locked="false" resource="" timeCreated="{TIME}" '
        f'createdBy="_SYSTEM" category="" bookCover="" mdx="" cellWidth="120" columnHeaderStyle="" rowHeaderStyle="" cellStyle="" '
        f'rowLabelSpan="true" columnLabelSpan="true" cellHeight="22" showEmptyRows="false" showEmptyColumns="false" cubeName="{cube}" '
        f'caption="" listing="" listingRows="" showStatus="true" canDrillDown="true" pageSize="100" colorScale="" rowTotals="false" '
        f'columnTotals="false" rowTotalAgg="sum" columnTotalAgg="sum" rowTotalSource="page" showZebra="false" showRowCaption="true" '
        f'printTitle="" printSubtitle="" printSubtitleOn="" showUser="" printPageSize="" printOrientation="1" printMarginTop="" '
        f'printMarginLeft="" printMarginRight="" printMarginBottom="" printLabelWidth="" printCellWidth="" autoExecute="true" '
        f'previewMode="false" manualMode="false" userMDX="" chartMarginTop="" chartMarginLeft="" chartMarginRight="" chartMarginBottom="" '
        f'maxRows="" showFilters="" showListingFilters="" showDate="" nowDisplayFormat="" measureLocation="columns" hideMeasures="1" '
        f'backgroundImage="" backgroundOpacity=".12">',
        '<rowAxisOptions spec="" key="" value="" text="" headEnabled="false" headCount="" filterEnabled="false" filterExpression="" '
        'orderEnabled="false" orderExpression="" orderDirection="BDESC" aggEnabled="false" aggFunction="" aggFunctionParm="" levelCaption="" '
        'levelFormat="" levelSummary="" levelType="" drillLevel="0" advanced="false" levelStyle="" levelHeaderStyle="" suppress8020="false" '
        'drilldownSpec="" enabled="true"></rowAxisOptions>',
        '<columnAxisOptions spec="" key="" value="" text="" headEnabled="false" headCount="" filterEnabled="false" filterExpression="" '
        'orderEnabled="false" orderExpression="" orderDirection="BDESC" aggEnabled="false" aggFunction="" aggFunctionParm="" levelCaption="" '
        'levelFormat="" levelSummary="" levelType="" drillLevel="0" advanced="false" levelStyle="" levelHeaderStyle="" suppress8020="false" '
        'drilldownSpec="" enabled="true"></columnAxisOptions>',
    ]
    for r in rows:
        parts.append(_level("rowLevel", r["spec"], r.get("text", ""), r.get("head"), r.get("order"), direction=r.get("direction", "BDESC"), where=r.get("where")))
    for c in columns:
        parts.append(_level("columnLevel", c["spec"], c.get("text", ""), c.get("head"), c.get("order")))
    for m in measures:
        parts.append(_level("measure", f"[Measures].[{m}]", m))
    for level, key, text in filters:
        # le filtre est le membre complet (niveau + clé) ; sinon IRIS ne le reconstitue pas correctement
        parts.append(_level("filter", f"{level}.{key}", text, key=key, value=text))
    parts += ["<sqlRestriction></sqlRestriction>", "</pivot>", "</Document></Export>"]
    return "\n".join(parts) + "\n"


# --- Tableaux de bord -------------------------------------------------------------------------------------------------
CARTE_CRITERES = [("Température max moyenne (°C)", "TempMax"), ("Température min moyenne (°C)", "TempMin"),
                  ("Température moyenne (°C)", "TempMoy"), ("Record de chaleur (°C)", "TempMaxRecord"),
                  ("Record de froid (°C)", "TempMinRecord"), ("Précipitations moyennes par jour (mm)", "PrecipitationsMoy"),
                  ("Vent moyen", "Vent")]


class Widget:
    def __init__(self, name, title, pivot_name, kind, row, col, rows, cols, filters=(), portlet=False, column_choices=(), sync_widgets=""):
        self.sync_widgets = sync_widgets            # widgets (séparés par des virgules) qui changent de pivot avec la liste « Critère »
        self.column_choices = column_choices        # [(libellé, spécification de colonnes)] -> liste déroulante « chooseColumnSpec »
        self.name, self.title, self.pivot_name, self.kind = name, title, pivot_name, kind
        self.row, self.col, self.rows, self.cols, self.filters, self.portlet = row, col, rows, cols, filters, portlet

    # kind -> (type, subtype, subtypeClass)
    KINDS = {
        "pivot": ("pivot", "pivot", ""),
        "line": ("pivot", "lineChartMarkers", "lineChart"),
        "linesimple": ("pivot", "lineChart", "lineChart"),
        "column": ("pivot", "columnChart", "barChart"),
        "bar": ("pivot", "barChart", "barChart"),
        "area": ("pivot", "areaChart", "lineChart"),
    }

    def xml(self):
        if self.portlet:
            wtype, subtype, subclass = "portlet", "DSW.Addons.worldMap", ""
        else:
            wtype, subtype, subclass = self.KINDS[self.kind]
        head = (f'<widget name="{escape(self.name)}" type="{wtype}" subtype="{subtype}" subtypeClass="{subclass}" '
                f'title="{escape(self.title, quote=True)}" dataSource="{PIVOT_DIR}/{self.pivot_name}.pivot" dataLink="" drillDownDataSource="" '
                f'width="200" height="200" sidebarContent="" showSidebar="false" sidebarWidth="" maximized="false" homeRowL="{self.row}" '
                f'homeColL="{self.col}" colSpanL="{self.cols}" rowSpanL="{self.rows}" showToolbar="true" showToolbarBottomBorder="true" '
                f'showToolbarOnlyWhenMaximized="false" colorToolbar="#F0F0F0" opacityToolbar="1" backgroundColor="#F0F0F0" opacity="1" '
                f'theme="" dataColorList="">')
        controls = []
        for target, label in self.filters:
            controls.append(
                f'<control name="" action="applyFilter" target="*" targetProperty="{escape(target, quote=True)}" location="dashboard" '
                f'type="auto" controlClass="" label="{escape(label, quote=True)}" title="" value="" text="" readOnly="false" valueList="" '
                f'displayList="" activeWhen=""><valueRequired>false</valueRequired></control>')
        if self.column_choices:
            # Liste « Critère » : chooseDataSource change de pivot (un pivot par mesure). Les valeurs sont séparées par des virgules
            # (DSW ne gère pas leur échappement) : on ne passe donc que des chemins de pivots, sans virgule.
            values = ",".join(f"{PIVOT_DIR}/{pivot_name}.pivot" for _, pivot_name in self.column_choices)
            labels = ",".join(label for label, _ in self.column_choices)
            controls.append(
                f'<control name="" action="chooseDataSource" target="{escape(self.sync_widgets, quote=True)}" targetProperty="" location="widget" '
                f'type="auto" controlClass="" label="Critère" title="" value="" text="" readOnly="false" '
                f'valueList="{escape(values, quote=True)}" displayList="{escape(labels, quote=True)}" activeWhen=""><valueRequired>false</valueRequired></control>')
        return head + "".join(controls) + "</widget>"


def dashboard(name, title, description, widgets):
    if COL:
        description = description.replace("MeteoObservation", "MeteoObservationCol").replace("MeteoTemperature", "MeteoTemperatureCol")
    attrs = (f'xmlns="http://www.intersystems.com/deepsee/library" name="{escape(name)}" folderName="{DASH_DIR}" title="{escape(title + TITLE_SUFFIX, quote=True)}" '
             f'description="{escape(description, quote=True)}" keywords="" owner="" shared="true" public="true" locked="false" resource="" '
             f'timeCreated="{TIME}" createdBy="_SYSTEM" category="" bookCover="" scheme="" worklistCount="2" snapTo="true" snapGrid="true" '
             f'gridRows="12" gridCols="12" canResize="true" canModify="true" showTitleBar="true" titleBarOpacity="" titleBarColor="" '
             f'selectedTitleBarOpacity="" selectedTitleBarColor="" titleBarTextColor="" selectedTitleBarTextColor="" titleBarFont="" '
             f'companyName="" companyLogo="" companyStyle="" backgroundColor="white" backgroundImage="none" backgroundRepeat="no-repeat" '
             f'backgroundSize="100% 100%" backgroundOpacity="1" widgetBorders="1px solid #F0F0F0" widgetBordersSwitch="edit" '
             f'widgetBordersColor="#F0F0F0" widgetBordersStyle="solid" widgetBordersWidth="1" widgetBordersToggle="true"')
    body = "\n  ".join(w.xml() for w in widgets)
    return (f'<?xml version="1.0" encoding="UTF-8"?>\n<Export generator="Cache">\n<Document name="{DASH_DIR}-{name}.dashboard.DFI">\n'
            f'<dashboard {attrs}>\n  {body}\n</dashboard>\n</Document></Export>\n')


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*.xml"):
        old.unlink()
    pivots, dashboards = {}, {}

    # ======================================================================================================================
    # 1. Comparer les pays (cube MeteoObservation)
    # ======================================================================================================================
    pays_rows, pays_cols = [dict(spec=members(PAYS))], [dict(spec=members(PAYS))]
    mois = dict(spec=members(MOIS))
    annee = dict(spec=members(ANNEE))
    pivots["Pays_TempMax"] = pivot("Pays_TempMax", OBS, pays_rows, [measure("TempMax")], caption="Température max moyenne par pays")
    # Un pivot par critère (une seule colonne : la mesure), partagé par la carte (addon worldMap corrigé par scripts/patch-dsw-worldmap.py,
    # qui lit les noms de pays dans les libellés de lignes) et par le tableau « Valeurs par pays » : une seule liste « Critère » les pilote.
    for label, m in CARTE_CRITERES:
        # Tri : du plus froid au moins froid pour les critères « min », du plus grand au plus petit pour les autres
        tri = [dict(spec=members(PAYS), order=f"[Measures].[{m}]", direction="BASC" if m in ("TempMin", "TempMinRecord") else "BDESC")]
        pivots[f"Pays_Val_{m}"] = pivot(f"Pays_Val_{m}", OBS, tri, [measure(m)], caption=f"{label} par pays")
    pivots["Pays_CycleSaisonnier"] = pivot("Pays_CycleSaisonnier", OBS, [mois], [pays_cols[0], measure("TempMoy")],
                                           caption="Cycle saisonnier : température moyenne par mois")
    pivots["Pays_EvolutionAnnuelle"] = pivot("Pays_EvolutionAnnuelle", OBS, [annee], [pays_cols[0], measure("TempMoy")],
                                             caption="Évolution annuelle de la température moyenne")
    pivots["Pays_Records"] = pivot("Pays_Records", OBS, pays_rows, [measure("TempMaxRecord"), measure("TempMinRecord")],
                                   caption="Températures records")
    pivots["Pays_Precipitations"] = pivot("Pays_Precipitations", OBS, [mois], [pays_cols[0], measure("PrecipitationsMoy")],
                                          caption="Précipitations moyennes par jour (mm)")
    pivots["Pays_Synthese"] = pivot("Pays_Synthese", OBS, pays_rows,
                                    [measure(m) for m in ("TempMax", "TempMin", "TempMoy", "TempMaxRecord", "TempMinRecord",
                                                          "PrecipitationsMoy", "Vent", "Observations")], caption="Synthèse par pays")
    f_pays = [(PAYS, "Pays"), (ANNEE, "Année"), (MOIS, "Mois de l'année"), (SOURCE, "Source")]
    # Tableau de bord portable : widgets standards uniquement, affichés par le portail IRIS comme par DSW
    dashboards["Pays"] = dashboard("Pays", "Comparer les pays", "Températures, précipitations et vent par pays (cube MeteoObservation).", [
        Widget("TempMax", "Température max moyenne par pays (°C)", "Pays_TempMax", "column", 0, 0, 5, 7, filters=f_pays),
        Widget("Records", "Températures records (°C)", "Pays_Records", "column", 0, 7, 5, 5),
        Widget("CycleSaisonnier", "Cycle saisonnier : température moyenne (°C)", "Pays_CycleSaisonnier", "line", 5, 0, 4, 6),
        Widget("EvolutionAnnuelle", "Évolution annuelle : température moyenne (°C)", "Pays_EvolutionAnnuelle", "linesimple", 5, 6, 4, 6),
        Widget("Precipitations", "Précipitations moyennes par jour (mm)", "Pays_Precipitations", "column", 9, 0, 4, 5),
        Widget("Synthese", "Synthèse par pays", "Pays_Synthese", "pivot", 9, 5, 4, 7),
    ])
    # Carte du monde : le portlet « worldMap » est un composant de DSW (addon Angular). Le portail IRIS ne sait pas
    # l'afficher (il montre « This is a user-defined portlet! ») : ce tableau de bord est donc à ouvrir dans DSW.
    dashboards["PaysCarte"] = dashboard("PaysCarte", "Carte du monde (DSW)",
                                        "Température max moyenne par pays sur une carte. À ouvrir dans DSW : le portlet n'est pas affiché par le portail IRIS.", [
        Widget("Carte", "Carte du monde", "Pays_Val_TempMax", "pivot", 0, 0, 8, 8, filters=f_pays, portlet=True,
               column_choices=[(label, f"Pays_Val_{m}") for label, m in CARTE_CRITERES], sync_widgets="Carte,Valeurs", ),
        Widget("Valeurs", "Valeurs par pays", "Pays_Val_TempMax", "pivot", 0, 8, 8, 4),
        Widget("Synthese", "Synthèse par pays", "Pays_Synthese", "pivot", 8, 0, 4, 12),
    ])

    # ======================================================================================================================
    # 2. Comparer les villes de France : historique des températures (cube MeteoTemperature)
    # ======================================================================================================================
    hist = [(ORIGINE, "&[OBSERVATION]", "OBSERVATION")]
    villes = top_villes()
    pivots["Villes_CycleSaisonnier"] = pivot("Villes_CycleSaisonnier", TEMP, [mois], [villes, measure("TempMoy")], hist,
                                             "Cycle saisonnier : température moyenne par mois")
    pivots["Villes_EvolutionAnnuelle"] = pivot("Villes_EvolutionAnnuelle", TEMP, [annee], [villes, measure("TempMoy")], hist,
                                               "Évolution annuelle de la température moyenne")
    pivots["Villes_Records"] = pivot("Villes_Records", TEMP, [villes], [measure("TempMaxRecord"), measure("TempMinRecord")], hist,
                                     "Températures records")
    pivots["Villes_Amplitude"] = pivot("Villes_Amplitude", TEMP, [villes], [measure("TempMax"), measure("TempMin")], hist,
                                       "Température max et min moyennes")
    pivots["Villes_Synthese"] = pivot("Villes_Synthese", TEMP, [villes],
                                      [measure(m) for m in ("TempMax", "TempMin", "TempMoy", "TempMaxRecord", "TempMinRecord", "Population")],
                                      hist, "Synthèse par ville")
    f_villes = [(VILLE, "Ville"), (DEPARTEMENT, "Département"), (REGION, "Région"), (ANNEE, "Année"), (MOIS, "Mois de l'année")]
    dashboards["Villes"] = dashboard("Villes", "Comparer les villes de France",
                                     "Historique des températures des villes (les 10 plus peuplées par défaut ; filtre Ville pour choisir).", [
        Widget("CycleSaisonnier", "Cycle saisonnier : température moyenne (°C)", "Villes_CycleSaisonnier", "line", 0, 0, 5, 7, filters=f_villes),
        Widget("Records", "Températures records (°C)", "Villes_Records", "bar", 0, 7, 5, 5),
        Widget("EvolutionAnnuelle", "Évolution annuelle : température moyenne (°C)", "Villes_EvolutionAnnuelle", "linesimple", 5, 0, 4, 7),
        Widget("Amplitude", "Température max et min moyennes (°C)", "Villes_Amplitude", "column", 5, 7, 4, 5),
        Widget("Synthese", "Synthèse par ville", "Villes_Synthese", "pivot", 9, 0, 4, 12),
    ])

    # ======================================================================================================================
    # 3. Prévisions par ville (cube MeteoTemperature, origine FORECAST : production TodoMeteo / Open-Meteo)
    # ======================================================================================================================
    prev = [(ORIGINE, "&[FORECAST]", "FORECAST")]
    jour = dict(spec=members(JOUR))
    pivots["Previsions_TempMax"] = pivot("Previsions_TempMax", TEMP, [jour], [villes, measure("TempMax")], prev, "Température max prévue par jour")
    pivots["Previsions_TempMin"] = pivot("Previsions_TempMin", TEMP, [jour], [villes, measure("TempMin")], prev, "Température min prévue par jour")
    # Les 10 villes les plus peuplées (TOPCOUNT), puis tri décroissant par température : un « head » après un « order » garderait
    # les 10 villes les plus chaudes de toute la France, et non les 10 plus peuplées triées par température.
    villes_triees = dict(spec=f"TOPCOUNT({members(VILLE)},{TOP_VILLES},[Measures].[Population])", order="[Measures].[TempCourante]")
    pivots["Previsions_Courante"] = pivot("Previsions_Courante", TEMP, [villes_triees], [measure("TempCourante")], prev,
                                          "Température à la dernière collecte")
    pivots["Previsions_Detail"] = pivot("Previsions_Detail", TEMP, [top_villes(head=TOP_VILLES_DETAIL)],
                                        [dict(spec=members(JOUR)), dict(spec="[Measures].[TempMax]", text="TempMax")], prev,
                                        "Température max prévue par ville et par jour")
    f_prev = [(VILLE, "Ville"), (DEPARTEMENT, "Département"), (REGION, "Région")]
    dashboards["Previsions"] = dashboard("Previsions", "Prévisions de température par ville",
                                         "Prévisions Open-Meteo collectées par la production TodoMeteo (cube MeteoTemperature, origine FORECAST).", [
        Widget("TempMax", "Température max prévue (°C)", "Previsions_TempMax", "line", 0, 0, 5, 6, filters=f_prev),
        Widget("TempMin", "Température min prévue (°C)", "Previsions_TempMin", "line", 0, 6, 5, 6),
        Widget("Courante", "Température à la dernière collecte (°C)", "Previsions_Courante", "bar", 5, 0, 4, 12),
        Widget("Detail", "Température max prévue par ville et par jour", "Previsions_Detail", "pivot", 9, 0, 10, 12),
    ])

    # ======================================================================================================================
    # 4. Villes : précipitations, vent et températures observées par les stations (cube MeteoObservation)
    # ======================================================================================================================
    villes_obs = top_villes()
    pivots["VillesObs_Precipitations"] = pivot("VillesObs_Precipitations", OBS, [mois], [villes_obs, measure("PrecipitationsMoy")],
                                               caption="Précipitations moyennes par jour (mm)")
    pivots["VillesObs_PrecipAnnuelles"] = pivot("VillesObs_PrecipAnnuelles", OBS, [annee], [villes_obs, measure("PrecipitationsMoy")],
                                                caption="Évolution annuelle des précipitations moyennes")
    pivots["VillesObs_Vent"] = pivot("VillesObs_Vent", OBS, [top_villes(with_measure="Vent")], [measure("Vent")], caption="Vent moyen (m/s)")
    pivots["VillesObs_Temperatures"] = pivot("VillesObs_Temperatures", OBS, [villes_obs],
                                             [measure("TempMax"), measure("TempMin"), measure("TempMoy")],
                                             caption="Températures moyennes observées par les stations")
    pivots["VillesObs_Synthese"] = pivot("VillesObs_Synthese", OBS, [villes_obs],
                                         [measure(m) for m in ("TempMax", "TempMin", "TempMoy", "TempMaxRecord", "TempMinRecord",
                                                               "PrecipitationsMoy", "Vent", "Observations")],
                                         caption="Synthèse des observations par ville")
    f_obs = [(VILLE, "Ville"), (DEPARTEMENT, "Département"), (REGION, "Région"), (ANNEE, "Année"), (MOIS, "Mois de l'année")]
    dashboards["VillesObservations"] = dashboard("VillesObservations", "Villes : précipitations, vent et températures observées",
                                                 "Observations des stations Météo-France rattachées aux villes (cube MeteoObservation).", [
        Widget("Precipitations", "Précipitations moyennes par jour (mm)", "VillesObs_Precipitations", "column", 0, 0, 5, 7, filters=f_obs),
        Widget("Vent", "Vent moyen (m/s)", "VillesObs_Vent", "bar", 0, 7, 5, 5),
        Widget("PrecipAnnuelles", "Évolution annuelle des précipitations (mm par jour)", "VillesObs_PrecipAnnuelles", "linesimple", 5, 0, 4, 7),
        Widget("Temperatures", "Températures moyennes observées (°C)", "VillesObs_Temperatures", "column", 5, 7, 4, 5),
        Widget("Synthese", "Synthèse par ville", "VillesObs_Synthese", "pivot", 9, 0, 4, 12),
    ])


    # ======================================================================================================================
    # 5. Températures de TOUS les pays du cube MeteoTemperature, filtrables par origine (OBSERVATION / FORECAST)
    #    Fenêtre glissante : 2 jours passés, aujourd'hui et 3 jours à venir (« NOW » relatif), pour ne pas mélanger l'historique
    #    de 1950 à aujourd'hui des villes françaises avec les mesures et prévisions récentes des autres pays.
    # ======================================================================================================================
    fenetre = [(JOUR, "&[NOW-2]:&[NOW+3]", "Fenêtre glissante : J-2 à J+3")]
    aujourdhui = [(JOUR, "&[NOW]", "Aujourd'hui")]
    pays_all = dict(spec=members(PAYS))
    pivots["PaysTemp_Courante"] = pivot("PaysTemp_Courante", TEMP, [pays_all], [measure("TempCourante")], aujourdhui,
                                        "Température courante par pays (moyenne des relevés du jour)")
    pivots["PaysTemp_MaxMin"] = pivot("PaysTemp_MaxMin", TEMP, [pays_all], [measure("TempMax"), measure("TempMin")], fenetre,
                                      "Température max et min moyennes par pays")
    jours = dict(spec="[Date].[H1].[Jour].&[NOW-2]:&[NOW+3]")
    pivots["PaysTemp_ParJour"] = pivot("PaysTemp_ParJour", TEMP, [pays_all], [jours, measure("TempMoy")], (),
                                       "Température moyenne par pays et par jour (J-2 à J+3)")
    pivots["PaysTemp_Synthese"] = pivot("PaysTemp_Synthese", TEMP, [pays_all],
                                        [measure(m) for m in ("TempMax", "TempMin", "TempMoy", "TempCourante", "TempMaxRecord", "TempMinRecord")],
                                        fenetre, "Synthèse des températures par pays")
    f_tp = [(ORIGINE, "Origine (OBSERVATION / FORECAST)"), (PAYS, "Pays"), (VILLE, "Ville")]
    dashboards["PaysTemperatures"] = dashboard("PaysTemperatures", "Températures par pays : observations et prévisions",
                                               "Tous les pays du cube MeteoTemperature, de J-2 à J+3. Le filtre Origine choisit OBSERVATION (mesures) ou FORECAST (prévisions).", [
        Widget("Courante", "Température courante (°C)", "PaysTemp_Courante", "bar", 0, 0, 5, 5, filters=f_tp),
        Widget("MaxMin", "Température max et min moyennes (°C)", "PaysTemp_MaxMin", "column", 0, 5, 5, 7),
        Widget("ParJour", "Température moyenne par jour (°C)", "PaysTemp_ParJour", "column", 5, 0, 4, 12),
        Widget("Synthese", "Synthèse par pays", "PaysTemp_Synthese", "pivot", 9, 0, 4, 12),
    ])

    for name, xml in pivots.items():
        (OUT / f"{PIVOT_DIR.replace('/', '-')}-{name}.pivot.xml").write_text(xml, encoding="utf-8")
    for name, xml in dashboards.items():
        (OUT / f"{DASH_DIR}-{name}.dashboard.xml").write_text(xml, encoding="utf-8")
    print(f"{len(pivots)} pivots et {len(dashboards)} tableaux de bord écrits dans {OUT}")


if __name__ == "__main__":
    main()
