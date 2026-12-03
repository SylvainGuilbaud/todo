"""Utilitaires du modèle de données météo (schéma SQL ``Meteo``), partagés par la production TodoMeteo
(``pyprod/TodoMeteo.py``) et le notebook de chargement (``notebooks/todo-load-meteo.ipynb``).

Le modèle lui-même est défini par des classes persistantes dans ``src/Meteo/*.cls`` (à charger avec
``scripts/load-classes.sh``). Les liens entre tables sont de vraies propriétés de type référence : en SQL,
on remonte d'une table à l'autre avec la flèche ``->``, sans jointure.

    DataSource ◄── Station ──► Country           Observation ──► Station     station × jour
                      │  └────► City (sa commune, sinon la plus proche)
    Region ◄── Department ◄── City               Temperature ──► City        ville × jour de prévision
                      ▲
                      └── Station (France)       GlobalAnomaly                mondial × mois (sans référentiel)

    SELECT Station->Name, Station->Country->Name, Station->Department->Region->Name, TempMax FROM Meteo.Observation
    SELECT Station->City->Name, ObsDate, TempMax FROM Meteo.Observation       -- ville de la station
    SELECT City->Name, City->Department->Region->Name, ForecastDate, TempMax FROM Meteo.Temperature

Module Python ordinaire (aucune dépendance autre que ``iris``, disponible en Embedded Python).
"""
import json
import math
import urllib.request
from datetime import datetime, timezone

import iris  # pyright: ignore[reportMissingImports]

GEO_API = "https://geo.api.gouv.fr"

MODEL_CLASSES = ("DataSource", "Country", "Region", "Department", "Station", "City",
                 "Observation", "Temperature", "GlobalAnomaly")

DATA_SOURCES = [
    ("METEOFRANCE", "Données climatologiques de base - quotidiennes", "Météo-France", "Licence Ouverte 2.0",
     "https://www.data.gouv.fr/datasets/donnees-climatologiques-de-base-quotidiennes"),
    ("GHCN", "Global Historical Climatology Network - Daily", "NOAA NCEI", "Domaine public",
     "https://www.ncei.noaa.gov/products/land-based-station/global-historical-climatology-network-daily"),
    ("NASAPOWER", "NASA POWER - données quotidiennes (grille)", "NASA Langley Research Center", "Domaine public", "https://power.larc.nasa.gov/"),
    ("OPENMETEO", "Open-Meteo - analyse et prévision (grille)", "Open-Meteo.com", "CC BY 4.0 (gratuit, usage non commercial)", "https://open-meteo.com/"),
]


def require_model():
    """Vérifie que les classes du modèle sont compilées dans le namespace courant."""
    missing = [name for name in MODEL_CLASSES
               if not iris.cls("%Dictionary.CompiledClass")._ExistsId(f"Meteo.{name}")]
    if missing:
        raise RuntimeError("Classes du modèle absentes : " + ", ".join(f"Meteo.{m}" for m in missing)
                           + ". Les charger avec scripts/load-classes.sh (sources dans src/Meteo/).")


def exists(table, column, value):
    return bool(list(iris.sql.exec(f"SELECT 1 FROM {table} WHERE {column} = ?", value)))


def seed_data_sources():
    for code, name, provider, licence, url in DATA_SOURCES:
        if not exists("Meteo.DataSource", "SourceCode", code):
            iris.sql.exec("INSERT INTO Meteo.DataSource (SourceCode, Name, Provider, License, Url) VALUES (?, ?, ?, ?, ?)",
                          code, name, provider, licence, url)


def _get_json(path):
    request = urllib.request.Request(f"{GEO_API}{path}", headers={"User-Agent": "todo-meteo/1.0"})
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def ensure_country(code, name):
    """Garantit qu'un pays existe (référence) ; le notebook de chargement recharge ensuite tout le catalogue."""
    if not exists("Meteo.Country", "CountryCode", code):
        iris.sql.exec("INSERT INTO Meteo.Country (CountryCode, Name) VALUES (?, ?)", code, name)


_COUNTRY_ALIASES = {      # nom du flux -> autres libellés possibles dans Meteo.Country (catalogue GHCN / ISO)
    "czechia": ["czech republic"], "turkiye": ["turkey"], "south korea": ["korea, south"],
    "united states": ["united states of america"], "united kingdom": ["united kingdom of great britain and northern ireland"],
}


def _norm(text):
    import unicodedata
    return unicodedata.normalize("NFKD", text or "").encode("ascii", "ignore").decode().strip().lower()


def resolve_country(code, name):
    """Code réel d'un pays dans Meteo.Country. Le catalogue est codé en FIPS (GHCN : AU = Autriche, ES = Salvador, GB = Gabon...), pas en
    ISO : un code ISO ne doit donc être utilisé que s'il désigne bien ce pays. Ordre : ``code`` s'il porte ce nom ; sinon le pays de même nom
    (ou d'un alias) ; sinon ``code`` créé s'il est libre."""
    wanted = {_norm(name), *_COUNTRY_ALIASES.get(_norm(name), [])}
    rows = list(iris.sql.exec("SELECT CountryCode, Name FROM Meteo.Country"))
    by_code = {c: n for c, n in rows}
    if code in by_code and _norm(by_code[code]) in wanted:
        return code
    matches = sorted(c for c, n in rows if _norm(n) in wanted)
    if matches:
        return matches[0]
    if code in by_code:
        raise RuntimeError(f"Code pays {code} déjà pris par {by_code[code]} : impossible d'y créer {name}")
    iris.sql.exec("INSERT INTO Meteo.Country (CountryCode, Name) VALUES (?, ?)", code, name)
    return code


def ensure_area(region_code, department_code, name, country_code):
    """Région et département « pays » (Meteo.City exige un département) : créés s'ils manquent, rattachés au pays ``country_code``."""
    if not exists("Meteo.Department", "DepartmentCode", department_code):
        if not exists("Meteo.Region", "RegionCode", region_code):
            iris.sql.exec("INSERT INTO Meteo.Region (RegionCode, Name, Country) VALUES (?, ?, ?)", region_code, name, country_code)
        iris.sql.exec("INSERT INTO Meteo.Department (DepartmentCode, Name, Region) VALUES (?, ?, ?)", department_code, name, region_code)


def ensure_city(code, name, department, latitude, longitude, elevation="", timezone=""):
    """Ville du référentiel, créée si elle manque ; renvoie son code."""
    if not exists("Meteo.City", "CityCode", code):
        iris.sql.exec("INSERT INTO Meteo.City (CityCode, Name, Department, Latitude, Longitude, Elevation, Timezone) VALUES (?, ?, ?, ?, ?, ?, ?)",
                      code, name, department, latitude, longitude, elevation, timezone)
    return code


def load_french_administrative_areas():
    """Charge les régions et départements français (geo.api.gouv.fr) s'ils sont absents ; renvoie le nombre ajouté.

    Toutes ces régions sont françaises : chacune est rattachée au pays FR (France), y compris celles déjà présentes
    avant l'ajout de la propriété Country.
    """
    ensure_country("FR", "France")
    try:
        iris.sql.exec("UPDATE Meteo.Region SET Country = 'FR'")
    except Exception as e:
        if str(e):                  # un UPDATE sans ligne lève une SQLError sans message (SQLCODE 100)
            raise
    added = 0
    for region in _get_json("/regions"):
        if not exists("Meteo.Region", "RegionCode", region["code"]):
            iris.sql.exec("INSERT INTO Meteo.Region (RegionCode, Name, Country) VALUES (?, ?, 'FR')",
                          region["code"], region["nom"])
            added += 1
    for dept in _get_json("/departements"):
        if not exists("Meteo.Department", "DepartmentCode", dept["code"]):
            iris.sql.exec("INSERT INTO Meteo.Department (DepartmentCode, Name, Region) VALUES (?, ?, ?)",
                          dept["code"], dept["nom"], dept.get("codeRegion") or "")
            added += 1
    return added


def ensure_department(code):
    """Garantit qu'un département existe (référence) ; sans nom connu, le code sert de libellé."""
    if code and not exists("Meteo.Department", "DepartmentCode", code):
        iris.sql.exec("INSERT INTO Meteo.Department (DepartmentCode, Name) VALUES (?, ?)", code, code)


def haversine_km(lat1, lon1, lat2, lon2):
    """Distance à vol d'oiseau entre deux points, en km."""
    p1, p2 = math.radians(lat1), math.radians(lat2)
    a = math.sin((p2 - p1) / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(math.radians(lon2 - lon1) / 2) ** 2
    return 6371.0 * 2 * math.asin(math.sqrt(a))


def commune_code_of_station(station_id):
    """Code INSEE de la commune d'un poste Météo-France, ou None.

    Un NUM_POSTE a 8 chiffres : les 5 premiers sont le code INSEE de la commune (13001009 -> 13001, Aix-en-Provence).
    Les arrondissements de Paris, Lyon et Marseille sont ramenés à leur commune (75116 -> 75056). Les codes qui
    commencent par 20 (Corse : 2A / 2B) ne sont pas traités.
    """
    if not (station_id and len(station_id) == 8 and station_id.isdigit()):
        return None
    code = station_id[:5]
    if code.startswith("20"):
        return None
    if code.startswith("751"):
        return "75056"                      # Paris
    if code.startswith("6938"):
        return "69123"                      # Lyon
    if code.startswith("132") and 13201 <= int(code) <= 13216:
        return "13055"                      # Marseille
    return code


def load_cities_from_stations():
    """Alimente Meteo.City à partir des observations : une ville par commune ayant au moins un poste Météo-France.

    Le code INSEE vient de l'identifiant du poste ; nom, population, département et centre de la commune viennent
    de geo.api.gouv.fr. Les villes déjà présentes (par exemple celles de la production) ne sont pas modifiées.
    Renvoie (villes ajoutées, déjà présentes, codes INSEE sans commune connue).
    """
    codes = {commune_code_of_station(row[0])
             for row in iris.sql.exec("SELECT StationId FROM Meteo.Station WHERE Source = 'METEOFRANCE'")} - {None}
    communes = {c["code"]: c for c in _get_json("/communes?fields=nom,code,population,codeDepartement,centre&format=json")}
    added, present, unknown = 0, 0, []
    for code in sorted(codes):
        commune = communes.get(code)
        if commune is None:
            unknown.append(code)            # commune fusionnée ou supprimée depuis l'ouverture du poste
            continue
        if exists("Meteo.City", "CityCode", code):
            present += 1
            continue
        ensure_department(commune["codeDepartement"])
        longitude, latitude = (commune.get("centre") or {}).get("coordinates") or ("", "")
        iris.sql.exec("""INSERT INTO Meteo.City (CityCode, Name, Department, Population, Latitude, Longitude, Timezone)
                         VALUES (?, ?, ?, ?, ?, ?, 'Europe/Paris')""",
                      code, commune["nom"], commune["codeDepartement"], commune.get("population") or "",
                      latitude, longitude)
        added += 1
    return added, present, unknown


def assign_station_cities(max_km=100.0):
    """Renseigne Meteo.Station.City et CityDistanceKm.

    Un poste Météo-France est rattaché à sa propre commune (code INSEE de son identifiant) quand elle figure dans
    Meteo.City ; sinon, et pour les autres stations, à la ville la plus proche à moins de ``max_km``.
    À rappeler quand l'ensemble des villes change. Renvoie (stations rattachées, stations mises à jour).
    """
    cities = {code: (float(lat), float(lon)) for code, lat, lon in
              iris.sql.exec("SELECT CityCode, Latitude, Longitude FROM Meteo.City "
                            "WHERE Latitude IS NOT NULL AND Longitude IS NOT NULL")}
    stations = list(iris.sql.exec("SELECT StationId, Latitude, Longitude, City, CityDistanceKm FROM Meteo.Station "
                                  "WHERE Latitude IS NOT NULL AND Longitude IS NOT NULL"))
    update = iris.sql.prepare("UPDATE Meteo.Station SET City = ?, CityDistanceKm = ? WHERE StationId = ?")
    linked = changed = 0
    for station_id, lat, lon, current_city, current_km in stations:
        lat, lon = float(lat), float(lon)
        best_city, best_km = "", ""
        own = commune_code_of_station(station_id)
        if own in cities:
            best_city, best_km = own, round(haversine_km(lat, lon, *cities[own]), 1)
        elif cities:
            city, km = min(((c, haversine_km(lat, lon, clat, clon)) for c, (clat, clon) in cities.items()),
                           key=lambda item: item[1])
            if km <= max_km:
                best_city, best_km = city, round(km, 1)
        if best_city:
            linked += 1
        if (current_city or "") != best_city or (current_km if current_km is not None else "") != best_km:
            update.execute(best_city, best_km, station_id)
            changed += 1
    return linked, changed


def load_temperatures_from_observations(source="METEOFRANCE"):
    """Alimente Meteo.Temperature (Origin = 'OBSERVATION') avec l'historique des fichiers, avant le flux live.

    Pour chaque ville et chaque jour, moyenne des mesures des postes de la commune (``Station->City``) : TempMax,
    TempMin et TempMean (moyenne des TM ; à défaut (max + min) / 2). Seuls les postes de ``source`` sont utilisés :
    les stations d'autres sources ne sont rattachées qu'à la ville la plus proche, ce qui fausserait la moyenne.
    Idempotent (l'historique est remplacé) ; les lignes FORECAST de la production ne sont pas touchées.
    Renvoie le nombre de lignes chargées.
    """
    try:
        iris.sql.exec("DELETE FROM Meteo.Temperature WHERE Origin = 'OBSERVATION'")
    except Exception as e:
        if str(e):                          # un DELETE sans ligne lève une SQLError sans message (SQLCODE 100)
            raise
    run_at = datetime.now().strftime("%Y-%m-%d %H:%M:%S")      # heure locale du container (TZ)
    iris.sql.exec(f"""
        INSERT %NOCHECK %NOINDEX %NOTRIGGER INTO Meteo.Temperature (RunAt, Origin, City, ForecastDate, TempMax, TempMin, TempMean)
        SELECT '{run_at}', 'OBSERVATION', o.Station->City, o.ObsDate,
               ROUND(AVG(o.TempMax), 1), ROUND(AVG(o.TempMin), 1),
               ROUND(COALESCE(AVG(o.TempAvg), (AVG(o.TempMax) + AVG(o.TempMin)) / 2), 2)
        FROM Meteo.Observation o
        WHERE o.Station->Source = ? AND o.Station->City IS NOT NULL
        GROUP BY o.Station->City, o.ObsDate
        HAVING AVG(o.TempMax) IS NOT NULL OR AVG(o.TempMin) IS NOT NULL OR AVG(o.TempAvg) IS NOT NULL""", source)
    iris.sql.exec("BUILD INDEX FOR TABLE Meteo.Temperature")
    return list(iris.sql.exec("SELECT COUNT(*) FROM Meteo.Temperature WHERE Origin = 'OBSERVATION'"))[0][0]
