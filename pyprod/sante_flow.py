"""Flux « qualité de l'air » et « épidémiologie » : toute la logique non propre à IRIS Interoperability est ici, une seule fois.

Module Python ordinaire (aucune dépendance à intersystems_pyprod) importé par :
  * les hôtes de la production (``pyprod/TodoSante.py``) : collecte au fil de l'eau ;
  * le chargement massif des données historiques (``pyprod/sante_load.py``, ``scripts/load-sante.sh``).
Les deux utilisent exactement les mêmes fonctions de lecture et d'enregistrement : une donnée a le même résultat qu'elle arrive par l'un ou l'autre.

Trois sources ouvertes (Licence Ouverte 2.0), toutes sans clé d'API :

    GEODAIR   Geod'air / LCSQA-INERIS : moyennes horaires validées des stations de mesure, un fichier CSV par jour depuis 2021
              -> agrégat journalier par station et polluant  -> Air.DailyMeasure (+ Air.Station, Air.Pollutant)
    ATMO      Atmo France : indice ATMO quotidien de chaque commune (WFS), historique depuis fin 2023
              -> agrégat par département et par jour        -> Air.AtmoDaily
    SPF       Santé publique France (plateforme Odissé) : passages aux urgences (OSCOUR) et actes SOS Médecins, par département et semaine
              -> Epi.WeeklyActivity (+ Epi.Pathology)

La clé de croisement est le **département** (``Meteo.Department``) et la **semaine** (lundi) : ``Sante.Cross.RefreshWeeks`` reconstruit après
chaque enregistrement la table ``Sante.AirEpiWeek`` et synchronise le cube ``SanteAirEpi``.

Toutes les écritures sont idempotentes : un jour (ou une pathologie × semaines) est *remplacé* dans une transaction, jamais ajouté.
Relancer ne crée donc aucun doublon, et une donnée republiée corrige l'ancienne (les sources révisent leurs derniers jours / semaines).
"""
import csv
import gzip
import io
import json
import os
import re
import time
import urllib.error
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ET
from concurrent.futures import ThreadPoolExecutor
from datetime import date, datetime, timedelta
from typing import Dict, Iterable, List, Optional, Tuple

USER_AGENT = "todo-sante-pyprod/1.0"

GEODAIR_BASE = "https://files.data.gouv.fr/ineris/lcsqa/concentrations-de-polluants-atmospheriques-reglementes/temps-reel"
GEODAIR_FIRST_DAY = date(2021, 1, 1)                    # premier fichier publié
GEODAIR_DATASET_API = ("https://www.data.gouv.fr/api/1/datasets/"
                       "donnees-temps-reel-de-mesure-des-concentrations-de-polluants-atmospheriques-reglementes-1/")
ATMO_WFS = "https://data.atmo-france.org/geoserver/ind/ows"
ATMO_FIRST_DAY = date(2023, 12, 31)                     # premier jour de la couche historique ind:ind_atmo
ODISSE_API = "https://odisse.santepubliquefrance.fr/api/explore/v2.1/catalog/datasets"
GEO_API = "https://geo.api.gouv.fr"

NOT_A_DEPARTMENT = {"978"}  # Saint-Martin (collectivité d'outre-mer) : dans l'indice ATMO, absent de Meteo.Department et des données SPF

REVISION_DAYS = 2           # jours déjà chargés que l'on recharge (la source complète / corrige ses derniers jours)
REVISION_WEEKS = 4          # idem pour les semaines SPF (consolidation des données hospitalières)
DEFAULT_HISTORY_DAYS = 30   # premier chargement par la production si la table est vide (le chargement massif fait le reste)

SOURCES = [   # Meteo.DataSource : (code, nom, fournisseur, licence, url)
    ("GEODAIR", "Geod'air - concentrations de polluants atmosphériques réglementés", "LCSQA / INERIS", "Licence Ouverte 2.0",
     "https://www.data.gouv.fr/datasets/donnees-temps-reel-de-mesure-des-concentrations-de-polluants-atmospheriques-reglementes-1"),
    ("ATMOFRANCE", "Indice ATMO quotidien par commune", "Atmo France (AASQA)", "Licence Ouverte 2.0",
     "https://www.data.gouv.fr/datasets/indice-de-la-qualite-de-lair-quotidien-par-commune-indice-atmo"),
    ("SPFODISSE", "SurSaUD - passages aux urgences et actes SOS Médecins (Odissé)", "Santé publique France", "Licence Ouverte 2.0",
     "https://odisse.santepubliquefrance.fr/"),
]

# Pathologies suivies : code -> (libellé, jeu de données Odissé départemental, respiratoire ?). Les trois colonnes de taux se découvrent par leur nom
# (taux_passages_*_sau, taux_hospit_*_sau, taux_actes_*_sos) : les jeux n'ont pas tous le même suffixe. GASTRO sert de pathologie témoin.
PATHOLOGIES = {
    "ASTHME": ("Asthme", "asthme-passages-aux-urgences-et-actes-sos-medecins-dep", True),
    "BRONCHITE": ("Bronchite aiguë", "bronchite-passages-aux-urgences-et-actes-sos-medecins-departement", True),
    "PNEUMOPATHIE": ("Pneumopathie aiguë", "pneumopathie-passages-aux-urgences-et-actes-sos-medecins-departement", True),
    "IRA": ("Infections respiratoires aiguës", "infections-respiratoires-aigues-ira-passages-aux-urgences-et-actes-sos-medecins-departement", True),
    "GRIPPE": ("Grippe et syndrome grippal", "grippe-passages-aux-urgences-et-actes-sos-medecins-departement", True),
    "COVID19": ("Covid-19", "covid-19-passages-aux-urgences-et-actes-sos-medecins-departement", True),
    "BRONCHIOLITE": ("Bronchiolite", "bronchiolite-passages-aux-urgences-et-actes-sos-medecins-departement", True),
    "ALLERGIE": ("Allergie", "allergie-passages-aux-urgences-et-actes-sos-medecins-dep", False),
    "ORL": ("Pathologies ORL", "pathologies-orl-passages-aux-urgences-et-actes-sos-medecins-departement", False),
    "GASTRO": ("Gastro-entérite aiguë (témoin)", "gastro-enterite-aigue-passages-aux-urgences-et-actes-sos-medecins-departement", False),
}


class _Log:
    """Journal minimal (print) quand on n'est pas dans une production ; IRISLog fournit les mêmes méthodes."""
    @staticmethod
    def Info(msg): print(f"[info] {msg}", flush=True)
    @staticmethod
    def Warning(msg): print(f"[avertissement] {msg}", flush=True)
    @staticmethod
    def Error(msg): print(f"[erreur] {msg}", flush=True)


LOG = _Log


# ----------------------------------------------------------------------------------------------------------------------
# Utilitaires
# ----------------------------------------------------------------------------------------------------------------------
def is_ok(status):
    """Un statut IRIS réussi vaut 1."""
    return status == 1 or status == "1"


def sync_call(host, target, request):
    """SendRequestSync renvoie (statut, réponse), ou le statut seul quand il n'y a pas de réponse."""
    result = host.SendRequestSync(target, request)
    if isinstance(result, tuple):
        response = result[1] if len(result) > 1 else None
        return result[0], (None if isinstance(response, (int, str, type(None))) else response)
    return result, None


def http_get(url, timeout=120, retries=3, params=None):
    """GET avec quelques essais (attente croissante) ; renvoie le corps en octets. Une erreur HTTP 404 n'est pas rejouée."""
    if params:
        url = f"{url}?{urllib.parse.urlencode(params)}"
    last_error = None
    for attempt in range(retries + 1):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return response.read()
        except urllib.error.HTTPError as e:
            if e.code == 404:
                raise FileNotFoundError(f"404 sur {url}") from e
            last_error = f"HTTP {e.code} sur {url}"
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last_error = f"{type(e).__name__} sur {url} : {e}"
        time.sleep(2 * (attempt + 1))
    raise RuntimeError(last_error)


def week_start(day: date) -> date:
    """Lundi de la semaine de ``day`` (les données SPF sont datées par leur lundi)."""
    return day - timedelta(days=day.weekday())


def horolog(day: date) -> int:
    """Date au format $HOROLOG (jours depuis le 31/12/1840), attendue par ``Sante.Cross.RefreshWeeks``."""
    return (day - date(1840, 12, 31)).days


def parse_day(text) -> date:
    return text if isinstance(text, date) else datetime.strptime(str(text)[:10], "%Y-%m-%d").date()


def days_between(first: date, last: date) -> List[date]:
    return [first + timedelta(days=i) for i in range((last - first).days + 1)]


def number(value):
    """'' -> NULL côté SQL (None n'est pas accepté par iris.sql) ; accepte la virgule décimale."""
    if value is None:
        return ""
    value = str(value).strip().replace(",", ".")
    if value in ("", "nan", "NaN"):
        return ""
    try:
        return float(value)
    except ValueError:
        return ""


def archive_bytes(archive_dir, name, content, now=None):
    """Conserve tel quel (gzip) ce qui a été téléchargé : ``<archive_dir>/<AAAA-MM-JJ>/<name>_<HHMMSS>.gz``. None si désactivé (dossier vide)."""
    if not archive_dir:
        return None
    now = now or datetime.now()
    folder = os.path.join(archive_dir, now.strftime("%Y-%m-%d"))
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, f"{name}_{now.strftime('%H%M%S')}.gz")
    temporary = path + ".part"                  # écriture atomique : jamais de fichier tronqué
    with gzip.open(temporary, "wb") as fh:
        fh.write(content)
    os.replace(temporary, path)
    return path


# ----------------------------------------------------------------------------------------------------------------------
# Accès SQL (IRIS)
# ----------------------------------------------------------------------------------------------------------------------
def _sql():
    import iris  # pyright: ignore[reportMissingImports]
    return iris


def scalar(query, *params):
    rows = list(_sql().sql.exec(query, *params))
    return rows[0][0] if rows and rows[0][0] is not None else None


def delete(query, *params):
    """DELETE tolérant : « aucune ligne » (SQLCODE 100) est un résultat normal, pas une erreur (iris.sql la lève)."""
    try:
        _sql().sql.exec(query, *params)
    except Exception as e:
        if getattr(e, "sqlcode", None) != 100:
            raise


def insert_objects(method, rows, size=3000):
    """Enregistre des lignes par lots avec ``Sante.Loader.<method>`` (objets %Save, pas d'INSERT SQL : voir Sante.Loader sur l'audit des instructions SQL)."""
    loader = _sql().cls("Sante.Loader")
    total = 0
    for i in range(0, len(rows), size):
        total += int(getattr(loader, method)(json.dumps(rows[i:i + size])))
    return total


def last_loaded(table, column) -> Optional[date]:
    """Dernière date chargée d'une table (ex. ``Air.DailyMeasure``, ``MeasureDate``), ou None si la table est vide."""
    value = scalar(f"SELECT TO_CHAR(MAX({column}), 'YYYY-MM-DD') FROM {table}")
    return parse_day(value) if value else None


def require_model():
    """Vérifie que les classes du modèle sont compilées dans le namespace courant."""
    iris = _sql()
    names = ("Air.Pollutant", "Air.Station", "Air.DailyMeasure", "Air.AtmoDaily", "Epi.Pathology", "Epi.WeeklyActivity",
             "Sante.AirEpiWeek", "Sante.Cross", "Sante.Loader")
    missing = [n for n in names if not iris.cls("%Dictionary.CompiledClass")._ExistsId(n)]
    if missing:
        raise RuntimeError("Classes du modèle absentes : " + ", ".join(missing) + ". Les charger avec scripts/load-classes.sh (src/Air, src/Epi, src/Sante).")


_seeded = False


def seed_references():
    """Sources de données et pathologies (idempotent)."""
    global _seeded
    if _seeded:
        return
    iris = _sql()
    for code, name, provider, licence, url in SOURCES:
        if not scalar("SELECT 1 FROM Meteo.DataSource WHERE SourceCode = ?", code):
            iris.sql.exec("INSERT INTO Meteo.DataSource (SourceCode, Name, Provider, License, Url) VALUES (?, ?, ?, ?, ?)", code, name, provider, licence, url)
    for code, (name, dataset, respiratory) in PATHOLOGIES.items():
        if not scalar("SELECT 1 FROM Epi.Pathology WHERE PathologyCode = ?", code):
            iris.sql.exec("INSERT INTO Epi.Pathology (PathologyCode, Name, DatasetId, Respiratory, Source) VALUES (?, ?, ?, ?, 'SPFODISSE')",
                          code, name, dataset, 1 if respiratory else 0)
    _seeded = True


def known_departments() -> set:
    return {r[0] for r in _sql().sql.exec("SELECT DepartmentCode FROM Meteo.Department")}


def refresh_cross(first: Optional[date], last: Optional[date], sync=True, log=LOG):
    """Reconstruit ``Sante.AirEpiWeek`` pour les semaines de ``first`` à ``last`` (None : toutes) et synchronise le cube."""
    iris = _sql()
    a = horolog(week_start(first)) if first else ""
    b = horolog(week_start(last)) if last else ""
    status = iris.cls("Sante.Cross").RefreshWeeks(a, b, 1 if sync else 0)
    if not is_ok(status):
        log.Warning(f"Sante.Cross.RefreshWeeks : {status}")
    return status


# ----------------------------------------------------------------------------------------------------------------------
# Geod'air : concentrations de polluants (stations)
# ----------------------------------------------------------------------------------------------------------------------
_UNITS = {"µg-m3": "µg/m3", "µg/m3": "µg/m3", "mg-m3": "mg/m3", "mg/m3": "mg/m3"}


def geodair_url(day: date) -> str:
    return f"{GEODAIR_BASE}/{day.year}/FR_E2_{day:%Y-%m-%d}.csv"


def geodair_parse(content: bytes):
    """Agrège un fichier Geod'air (moyennes horaires validées, séparateur « ; », UTF-8 avec BOM) en valeurs journalières.

    Seules les heures qui portent une valeur sont retenues (validité 1, 4 ; les heures invalides n'ont pas de valeur). Quand plusieurs séries
    existent pour un même site, polluant et heure (analyseurs redondants, ``discriminant``), on prend leur moyenne.
    Renvoie (lignes, stations, unités) avec
      lignes   : [[site, polluant, 'AAAA-MM-JJ', moyenne, maximum, heures valides], ...]
      stations : {site: [nom, organisme, code zas, zas, implantation, influence]}
      unités   : {polluant: unité}"""
    reader = csv.DictReader(io.StringIO(content.decode("utf-8-sig")), delimiter=";")
    hourly: Dict[tuple, List[float]] = {}
    stations, units = {}, {}
    for r in reader:
        site, pol, start = r.get("code site"), r.get("Polluant"), r.get("Date de début")
        if not site or not pol or not start:
            continue
        if site not in stations:
            stations[site] = [r.get("nom site", ""), r.get("Organisme", ""), r.get("code zas", ""), r.get("Zas", ""),
                              r.get("type d'implantation", ""), r.get("type d'influence", "")]
        units.setdefault(pol, _UNITS.get(r.get("unité de mesure", ""), r.get("unité de mesure", "")))
        value = number(r.get("valeur"))
        if value == "":
            continue
        hourly.setdefault((site, pol, start[:10].replace("/", "-"), start[11:13]), []).append(value)
    per_day: Dict[tuple, List[float]] = {}
    for (site, pol, day, _hour), values in hourly.items():
        per_day.setdefault((site, pol, day), []).append(sum(values) / len(values))
    rows = [[site, pol, day, round(sum(v) / len(v), 2), round(max(v), 2), len(v)] for (site, pol, day), v in sorted(per_day.items())]
    return rows, stations, units


def geodair_fetch(day: date, timeout=180):
    """Télécharge et agrège le fichier d'un jour. Renvoie (contenu brut, lignes, stations, unités) ; lève FileNotFoundError si le fichier n'est pas publié."""
    content = http_get(geodair_url(day), timeout=timeout)
    rows, stations, units = geodair_parse(content)
    return content, rows, stations, units


# --- stations : coordonnées (métadonnées INSPIRE de Geod'air) puis département (geo.api.gouv.fr) ---------------------
def _station_metadata_url():
    """Dernière version du « Dataset D » (métadonnées des stations, XML) : son nom change à chaque millésime, on le lit dans l'API data.gouv.fr."""
    try:
        dataset = json.loads(http_get(GEODAIR_DATASET_API, timeout=60))
        candidates = [r for r in dataset["resources"] if r.get("format") == "xml" and str(r.get("title", "")).startswith("Dataset D")]
        if candidates:
            return max(candidates, key=lambda r: r.get("last_modified", ""))["url"]
    except Exception as e:
        LOG.Warning(f"Métadonnées des stations : URL introuvable via data.gouv.fr ({e})")
    return None


def load_station_coordinates(cache_dir="/data/air/ref", max_age_days=60, log=LOG) -> Dict[str, tuple]:
    """{code site: (latitude, longitude, commune)} depuis le XML INSPIRE de Geod'air (~40 Mo), mis en cache dans ``cache_dir`` (rafraîchi après ``max_age_days``)."""
    cache = os.path.join(cache_dir, "stations_coordinates.json") if cache_dir else None
    if cache and os.path.exists(cache) and time.time() - os.path.getmtime(cache) < max_age_days * 86400:
        with open(cache, encoding="utf-8") as fh:
            return {k: tuple(v) for k, v in json.load(fh).items()}
    url = _station_metadata_url()
    if not url:
        return {}
    log.Info(f"Téléchargement des métadonnées des stations : {url}")
    content = http_get(url, timeout=300)
    coordinates = {}
    for _event, element in ET.iterparse(io.BytesIO(content), events=("end",)):
        if element.tag.endswith("}AQD_Station"):
            code = commune = pos = None
            for child in element.iter():
                if child.tag.endswith("}natlStationCode"):
                    code = (child.text or "").strip()
                elif child.tag.endswith("}municipality"):
                    commune = (child.text or "").strip()
                elif child.tag.endswith("}pos") and pos is None:
                    pos = (child.text or "").split()
            if code and pos and len(pos) >= 2:
                coordinates[code] = (float(pos[0]), float(pos[1]), commune or "")
            element.clear()
    if cache:
        os.makedirs(cache_dir, exist_ok=True)
        with open(cache + ".part", "w", encoding="utf-8") as fh:
            json.dump(coordinates, fh)
        os.replace(cache + ".part", cache)
    log.Info(f"Métadonnées des stations : {len(coordinates)} stations")
    return coordinates


def department_of_point(lat, lon) -> Optional[str]:
    """Code du département de la commune qui contient le point (geo.api.gouv.fr), ou None (point en mer, hors commune)."""
    try:
        answer = json.loads(http_get(f"{GEO_API}/communes", timeout=30, retries=2,
                                     params={"lat": lat, "lon": lon, "fields": "codeDepartement", "limit": 1}))
        return answer[0]["codeDepartement"] if answer else None
    except Exception:
        return None


def ensure_stations(stations: Dict[str, list], units: Dict[str, str], log=LOG, cache_dir="/data/air/ref"):
    """Crée les polluants et stations absents ; complète coordonnées et département des stations qui en manquent.
    Renvoie (nouveaux polluants, nouvelles stations, stations complétées)."""
    iris = _sql()
    known_p = {r[0] for r in iris.sql.exec("SELECT PollutantCode FROM Air.Pollutant")}
    new_p = 0
    for pol, unit in units.items():
        if pol not in known_p:
            iris.sql.exec("INSERT INTO Air.Pollutant (PollutantCode, Name, Unit) VALUES (?, ?, ?)", pol, pol, unit)
            new_p += 1
    known_s = {r[0] for r in iris.sql.exec("SELECT SiteCode FROM Air.Station")}
    new_s = 0
    for site, (name, org, zcode, zname, area, influence) in stations.items():
        if site not in known_s:
            iris.sql.exec("INSERT INTO Air.Station (SiteCode, Name, Organisation, ZoneCode, ZoneName, AreaType, InfluenceType, Source) "
                          "VALUES (?, ?, ?, ?, ?, ?, ?, 'GEODAIR')", site, name, org, zcode, zname, area, influence)
            new_s += 1
    completed = 0
    todo = [r[0] for r in iris.sql.exec("SELECT SiteCode FROM Air.Station WHERE Department IS NULL AND Latitude IS NULL")]
    if todo:
        departments = known_departments()
        try:
            coordinates = load_station_coordinates(cache_dir, log=log)
        except Exception as e:
            log.Warning(f"Coordonnées des stations indisponibles ({e}) : {len(todo)} stations restent sans département")
            return new_p, new_s, 0
        located = [site for site in todo if site in coordinates]
        # un appel HTTP par station : en parallèle (les écritures SQL restent dans ce thread)
        with ThreadPoolExecutor(max_workers=8) as pool:
            found = list(pool.map(lambda site: department_of_point(coordinates[site][0], coordinates[site][1]), located))
        for site, dep in zip(located, found):
            lat, lon, commune = coordinates[site]
            iris.sql.exec("UPDATE Air.Station SET Latitude = ?, Longitude = ?, Municipality = ?, Department = ? WHERE SiteCode = ?",
                          lat, lon, commune, dep if dep in departments else "", site)
            completed += 1
    return new_p, new_s, completed


def store_geodair(day: date, rows: list, stations: dict, units: dict, log=LOG, refresh=True):
    """Remplace dans une transaction les valeurs journalières du jour ``day`` ; renvoie (lignes insérées, nouvelles stations)."""
    iris = _sql()
    require_model()
    seed_references()
    _, new_stations, _ = ensure_stations(stations, units, log)
    monday = week_start(day).isoformat()
    iris.tstart()
    try:
        delete("DELETE FROM Air.DailyMeasure WHERE MeasureDate = TO_DATE(?, 'YYYY-MM-DD')", day.isoformat())
        insert_objects("InsertMeasures", [[site, pol, d, monday, avg, mx, hours] for site, pol, d, avg, mx, hours in rows])
        iris.tcommit()
    except Exception:
        iris.trollback()
        raise
    if refresh:
        refresh_cross(day, day, True, log)
    return len(rows), new_stations


# ----------------------------------------------------------------------------------------------------------------------
# Indice ATMO (Atmo France)
# ----------------------------------------------------------------------------------------------------------------------
ATMO_PROPERTIES = "code_zone,code_qual,code_no2,code_o3,code_pm10,code_pm25,code_so2,date_ech,date_dif,type_zone"


def atmo_request(day: date) -> dict:
    return {"service": "WFS", "version": "2.0.0", "request": "GetFeature", "TypeNames": "ind:ind_atmo", "outputformat": "csv",
            "propertyName": ATMO_PROPERTIES, "cql_filter": f"date_ech='{day:%Y-%m-%d}'"}


def department_of_commune(code: str) -> str:
    """Département d'un code INSEE de commune : 2 premiers caractères (dont 2A / 2B), 3 pour l'outre-mer (97x)."""
    return code[:3] if code.startswith("97") else code[:2]


def atmo_parse(content: bytes, day: date):
    """Agrège l'indice ATMO des communes d'un jour par département.

    Les zones EPCI (code SIREN de 9 chiffres) sont ignorées ; quand une commune apparaît plusieurs fois (republications), on garde la plus récente
    (``date_dif``). Un indice n'est retenu que dans 1..6 (0 : non calculé). Renvoie
      [[dép., 'AAAA-MM-JJ', communes, indice moyen, indice max, communes dégradées, % dégradées, NO2, O3, PM10, PM2.5, SO2], ...]"""
    latest: Dict[str, dict] = {}
    for r in csv.DictReader(io.StringIO(content.decode("utf-8-sig"))):
        code = (r.get("code_zone") or "").strip()
        if len(code) != 5 or (r.get("type_zone") or "").lower() != "commune":
            continue
        if code not in latest or (r.get("date_dif") or "") > (latest[code].get("date_dif") or ""):
            latest[code] = r
    groups: Dict[str, List[dict]] = {}
    for code, r in latest.items():
        groups.setdefault(department_of_commune(code), []).append(r)

    def valid(values):
        return [v for v in (int(x) for x in values if (x or "").strip().isdigit()) if 1 <= v <= 6]

    def mean(values):
        return round(sum(values) / len(values), 2) if values else ""

    rows = []
    for dep, communes in sorted(groups.items()):
        quals = valid(r.get("code_qual") for r in communes)
        if not quals:
            continue
        degraded = sum(1 for q in quals if q >= 3)
        rows.append([dep, day.isoformat(), len(quals), mean(quals), max(quals), degraded, round(100.0 * degraded / len(quals), 1),
                     mean(valid(r.get("code_no2") for r in communes)), mean(valid(r.get("code_o3") for r in communes)),
                     mean(valid(r.get("code_pm10") for r in communes)), mean(valid(r.get("code_pm25") for r in communes)),
                     mean(valid(r.get("code_so2") for r in communes))])
    return rows


def atmo_fetch(day: date, timeout=180):
    """Télécharge et agrège l'indice ATMO d'un jour. Renvoie (contenu brut, lignes par département)."""
    content = http_get(ATMO_WFS, timeout=timeout, params=atmo_request(day))
    if content.lstrip().startswith(b"<"):                       # le WFS répond en XML quand il refuse la requête
        raise RuntimeError(f"Atmo France WFS : {content[:300].decode('utf-8', 'replace')}")
    return content, atmo_parse(content, day)


def store_atmo(day: date, rows: list, log=LOG, refresh=True):
    """Remplace dans une transaction l'indice ATMO du jour ; ignore les départements absents de Meteo.Department. Renvoie (insérées, ignorées)."""
    iris = _sql()
    require_model()
    seed_references()
    departments = known_departments()
    monday = week_start(day).isoformat()
    inserted = skipped = 0
    iris.tstart()
    try:
        delete("DELETE FROM Air.AtmoDaily WHERE AtmoDate = TO_DATE(?, 'YYYY-MM-DD')", day.isoformat())
        kept = []
        for dep, d, n, avg, mx, deg, pct, no2, o3, pm10, pm25, so2 in rows:
            if dep in departments:
                kept.append([dep, d, monday, n, avg, mx, deg, pct, no2, o3, pm10, pm25, so2])
            elif dep not in NOT_A_DEPARTMENT:
                skipped += 1
        inserted = insert_objects("InsertAtmo", kept)
        iris.tcommit()
    except Exception:
        iris.trollback()
        raise
    if skipped:
        log.Warning(f"ATMO {day} : {skipped} départements inconnus de Meteo.Department ignorés")
    if refresh:
        refresh_cross(day, day, True, log)
    return inserted, skipped


# ----------------------------------------------------------------------------------------------------------------------
# Santé publique France (Odissé) : urgences et SOS Médecins
# ----------------------------------------------------------------------------------------------------------------------
def odisse_fetch(pathology: str, since: Optional[date] = None, timeout=300):
    """Exporte le jeu départemental d'une pathologie (CSV), éventuellement depuis la semaine ``since`` (incluse).

    Renvoie (contenu brut, lignes) ; ligne : [dép., 'AAAA-MM-JJ' (lundi), semaine publiée, classe d'âge, taux urgences, taux hospitalisations, taux SOS]."""
    dataset = PATHOLOGIES[pathology][1]
    params = {"delimiter": ";", "timezone": "UTC"}
    if since:
        params["where"] = f"date_complet >= date'{since:%Y-%m-%d}'"
    content = http_get(f"{ODISSE_API}/{dataset}/exports/csv", timeout=timeout, params=params)
    return content, odisse_parse(content)


def odisse_parse(content: bytes):
    reader = csv.DictReader(io.StringIO(content.decode("utf-8-sig")), delimiter=";")
    fields = reader.fieldnames or []
    pick = lambda pattern: next((f for f in fields if re.fullmatch(pattern, f)), None)   # noqa: E731
    er, adm, sos = pick(r"taux_passages_.*_sau"), pick(r"taux_hospit_.*_sau"), pick(r"taux_actes_.*_sos")
    if not (er and adm and sos and "dep" in fields and "date_complet" in fields):
        raise RuntimeError(f"Colonnes Odissé inattendues : {fields}")
    return [[r["dep"], r["date_complet"][:10], r.get("semaine", ""), r.get("sursaud_cl_age_gene", ""),
             number(r[er]), number(r[adm]), number(r[sos])] for r in reader if r.get("dep") and r.get("date_complet")]


def store_odisse(pathology: str, rows: list, log=LOG, refresh=True):
    """Remplace dans une transaction les semaines de ``pathology`` couvertes par ``rows`` (depuis la plus ancienne). Renvoie (insérées, ignorées)."""
    iris = _sql()
    require_model()
    seed_references()
    if not rows:
        return 0, 0
    departments = known_departments()
    first = min(r[1] for r in rows)
    inserted = skipped = 0
    iris.tstart()
    try:
        delete("DELETE FROM Epi.WeeklyActivity WHERE Pathology = ? AND WeekStart >= TO_DATE(?, 'YYYY-MM-DD')", pathology, first)
        kept = [[pathology, dep, monday, week, age, er, adm, sos] for dep, monday, week, age, er, adm, sos in rows if dep in departments]
        skipped = len(rows) - len(kept)
        inserted = insert_objects("InsertWeekly", kept)
        iris.tcommit()
    except Exception:
        iris.trollback()
        raise
    if skipped:
        log.Warning(f"{pathology} : {skipped} lignes de départements inconnus de Meteo.Department ignorées")
    if refresh:
        refresh_cross(parse_day(first), None, True, log)
    return inserted, skipped


# ----------------------------------------------------------------------------------------------------------------------
# Collecte au fil de l'eau (adaptateurs de la production)
# ----------------------------------------------------------------------------------------------------------------------
def collect_geodair(archive_dir, history_days, max_days, send, log, today=None):
    """Un message par jour manquant, du dernier jour chargé (moins ``REVISION_DAYS``) à hier ; ``send(dict) -> statut``. Renvoie le nombre de jours transmis.
    Le jour en cours n'est pas chargé : son fichier est partiel."""
    today = today or date.today()
    last = last_loaded("Air.DailyMeasure", "MeasureDate")
    first = last - timedelta(days=REVISION_DAYS) if last else today - timedelta(days=int(history_days))
    first = max(first, GEODAIR_FIRST_DAY)
    sent = 0
    for day in days_between(first, today - timedelta(days=1))[:int(max_days)]:
        try:
            content, rows, stations, units = geodair_fetch(day)
        except FileNotFoundError:
            log.Info(f"Geod'air {day} : fichier pas encore publié")
            break
        except Exception as e:
            log.Error(f"Geod'air {day} : {e}")
            break                                       # on réessaiera au prochain passage, dans l'ordre
        try:
            archived = archive_bytes(archive_dir, f"geodair_{day:%Y-%m-%d}", content)
            if archived:
                log.Info(f"Geod'air {day} : fichier archivé dans {archived}")
        except Exception as e:                          # l'archivage ne doit jamais bloquer l'alimentation
            log.Warning(f"Geod'air {day} : archivage impossible : {e}")
        log.Info(f"Geod'air {day} : {len(rows)} valeurs journalières, {len(stations)} stations")
        if rows and is_ok(send({"day": day.isoformat(), "rows": rows, "stations": stations, "units": units})):
            sent += 1
    return sent


def collect_atmo(archive_dir, history_days, max_days, send, log, today=None):
    """Un message par jour manquant (du dernier jour chargé moins ``REVISION_DAYS`` à aujourd'hui) avec l'indice ATMO par département."""
    today = today or date.today()
    last = last_loaded("Air.AtmoDaily", "AtmoDate")
    first = last - timedelta(days=REVISION_DAYS) if last else today - timedelta(days=int(history_days))
    first = max(first, ATMO_FIRST_DAY)
    sent = 0
    for day in days_between(first, today)[:int(max_days)]:
        try:
            content, rows = atmo_fetch(day)
        except Exception as e:
            log.Error(f"ATMO {day} : {e}")
            break
        try:
            archived = archive_bytes(archive_dir, f"atmo_{day:%Y-%m-%d}", content)
            if archived:
                log.Info(f"ATMO {day} : réponse archivée dans {archived}")
        except Exception as e:
            log.Warning(f"ATMO {day} : archivage impossible : {e}")
        log.Info(f"ATMO {day} : {len(rows)} départements")
        if rows and is_ok(send({"day": day.isoformat(), "rows": rows})):
            sent += 1
    return sent


def collect_spf(pathologies, archive_dir, send, log, today=None):
    """Un message par pathologie : les semaines depuis la dernière chargée (moins ``REVISION_WEEKS``), tout l'historique si la table est vide."""
    sent = 0
    for code in [p.strip().upper() for p in str(pathologies).split(",") if p.strip()]:
        try:
            if code not in PATHOLOGIES:
                log.Warning(f"SPF : pathologie inconnue {code}")
                continue
            value = scalar("SELECT TO_CHAR(MAX(WeekStart), 'YYYY-MM-DD') FROM Epi.WeeklyActivity WHERE Pathology = ?", code)
            since = parse_day(value) - timedelta(weeks=REVISION_WEEKS) if value else None
            content, rows = odisse_fetch(code, since)
            try:
                archived = archive_bytes(archive_dir, f"spf_{code}", content)
                if archived:
                    log.Info(f"SPF {code} : réponse archivée dans {archived}")
            except Exception as e:
                log.Warning(f"SPF {code} : archivage impossible : {e}")
            log.Info(f"SPF {code} : {len(rows)} lignes depuis {since or 'le début'}")
            if rows and is_ok(send({"pathology": code, "rows": rows})):
                sent += 1
            time.sleep(1)                               # courtoisie envers l'API
        except Exception as e:                          # une pathologie en échec n'empêche pas les suivantes
            log.Error(f"SPF {code} : {e}")
    return sent
