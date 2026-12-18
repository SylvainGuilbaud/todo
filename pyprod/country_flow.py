"""Flux « observations quotidiennes d'un pays » générique : tout ce qui n'est pas propre à IRIS est ici, une seule fois.

Module Python ordinaire (aucune dépendance à intersystems_pyprod) : il est importé par les fichiers pyprod de chaque pays
(``TodoIndia.py``, ...) qui ne contiennent plus que des classes minces (adaptateur, service, processus, opération) déléguant ici.

Ajouter un pays = ajouter une ``CountrySpec`` dans ``pyprod/countries.py`` puis lancer ``scripts/new-country.py <CODE>`` ;
la production (``TodoProduction.py``), les noms d'éléments (``meteo_names.py``) et le chargement (``scripts/pyprod-load.sh``)
se déduisent de ``COUNTRIES``. Une nouvelle source de données demande seulement une fonction ``fetch`` (voir ``nasa_power_fetch``).
"""
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass, field
from datetime import datetime, timedelta
from typing import Callable, Dict, Optional, Tuple

USER_AGENT = "todo-meteo-pyprod/1.0"
NASA_POWER_URL = "https://power.larc.nasa.gov/api/temporal/daily/point"
NASA_POWER_PARAMETERS = ("PRECTOTCORR", "T2M_MIN", "T2M_MAX", "T2M", "WS2M")   # précipitations, T min / max / moyenne, vent


# ----------------------------------------------------------------------------------------------------------------------
# Description d'un pays
# ----------------------------------------------------------------------------------------------------------------------
@dataclass
class CountrySpec:
    """Tout ce qui distingue un pays d'un autre ; le reste du code est commun."""
    code: str                       # code pays ISO 3166 alpha-2 (Meteo.Country), ex. "IN"
    name: str                       # nom du pays, ex. "India"
    prefix: str                     # préfixe des classes IRIS et du package « Todo<prefix> », ex. "India"
    cities: Dict[str, tuple]        # code court -> (nom, latitude, longitude, altitude m)
    fetch: Callable = None          # fetch(spec, code, start, end, api_url) -> (réponse brute en octets, lignes) ; défaut NASA POWER
    source_code: str = "NASAPOWER"  # Meteo.DataSource (doit exister dans meteo_model.DATA_SOURCES)
    source_label: str = "NASA POWER"
    api_url: str = NASA_POWER_URL
    schedule: str = "START:*-*-*T10:00:00,STOP:*-*-*T10:30:00"   # une exécution par jour (heure du container), même fenêtre pour tous les flux quotidiens
    call_interval: int = 3600       # > fenêtre : l'adaptateur ne repasse pas avant la fermeture
    history_days: int = 60          # profondeur du premier chargement
    lag_days: int = 3               # retard de publication de la source (information)
    description: str = ""

    # --- noms dérivés : une seule convention pour les classes IRIS et les éléments de production -----------------------
    @property
    def package(self): return f"Todo{self.prefix}"
    @property
    def bs(self): return f"{self.package}.{self.prefix}BS"
    @property
    def bp(self): return f"{self.package}.{self.prefix}BP"
    @property
    def bo(self): return f"{self.package}.{self.prefix}StoreBO"
    @property
    def adapter(self): return f"{self.package}.{self.prefix}Adapter"
    @property
    def batch(self): return f"{self.package}.{self.prefix}Batch"
    @property
    def archive_dir(self): return f"/data/{self.prefix.lower()}/archive"
    @property
    def module_file(self): return f"Todo{self.prefix}.py"
    @property
    def default_cities(self): return ",".join(self.cities)

    def station_id(self, city_code):
        """Station virtuelle d'une ville : <SOURCE>_<code> (point de grille de la source)."""
        return f"{self.source_code}_{city_code}"


# ----------------------------------------------------------------------------------------------------------------------
# Utilitaires hôtes IRIS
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


def num(value):
    """'' -> NULL côté SQL (None n'est pas accepté par iris.sql)."""
    value = (value or "").strip() if isinstance(value, str) else value
    return "" if value in ("", None) else float(value)


# ----------------------------------------------------------------------------------------------------------------------
# Sources de données
# ----------------------------------------------------------------------------------------------------------------------
def http_get(url, timeout=60, retries=2):
    """GET avec quelques essais ; renvoie le corps en octets."""
    last_error = None
    for attempt in range(retries + 1):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return response.read()
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last_error = f"{type(e).__name__} sur {url} : {e}"
            time.sleep(2 * (attempt + 1))
    raise RuntimeError(last_error)


def nasa_power_fetch(spec, code, start, end, api_url=None, timeout=60, retries=2):
    """NASA POWER (domaine public, sans clé, couverture mondiale) pour une ville de ``spec.cities`` entre deux dates (AAAAMMJJ).

    Renvoie (réponse brute, lignes) ; ligne : [station, nom, lat, lon, alt, 'AAAA-MM-JJ', PRECTOTCORR, T2M_MIN, T2M_MAX, T2M, WS2M].
    Les jours sans mesure (-999) sont ignorés."""
    name, lat, lon, alt = spec.cities[code]
    query = urllib.parse.urlencode({
        "parameters": ",".join(NASA_POWER_PARAMETERS), "community": "AG", "latitude": lat, "longitude": lon,
        "start": start, "end": end, "format": "JSON"})
    content = http_get(f"{api_url or spec.api_url}?{query}", timeout, retries)
    parameters = json.loads(content)["properties"]["parameter"]
    rows = []
    for day in sorted(parameters["T2M_MAX"]):
        values = [parameters[k].get(day, -999) for k in NASA_POWER_PARAMETERS]
        if all(v in (-999, -999.0, None) for v in values):
            continue                                    # jour pas encore publié
        values = ["" if v in (-999, -999.0, None) else v for v in values]
        rows.append([spec.station_id(code), name, lat, lon, alt, f"{day[:4]}-{day[4:6]}-{day[6:]}"] + values)
    return content, rows


def fetch_city_rows(spec, code, start, end, api_url=None):
    """Point d'entrée unique : la fonction de la spec, sinon NASA POWER."""
    return (spec.fetch or nasa_power_fetch)(spec, code, start, end, api_url or spec.api_url)


def archive_file(spec, archive_dir, code, content, now=None):
    """Conserve tel quel la réponse téléchargée : ``<archive_dir>/<AAAA-MM-JJ>/<SOURCE>_<code>_<HHMMSS>.json``.
    Renvoie le chemin écrit, ou None si l'archivage est désactivé (dossier vide)."""
    if not archive_dir:
        return None
    now = now or datetime.now()
    folder = os.path.join(archive_dir, now.strftime("%Y-%m-%d"))
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, f"{spec.station_id(code)}_{now.strftime('%H%M%S')}.json")
    temporary = path + ".part"                          # écriture atomique : jamais de fichier tronqué
    with open(temporary, "wb") as fh:
        fh.write(content)
    os.replace(temporary, path)
    return path


def last_known_date(station):
    """Dernière date d'observation connue pour une station (AAAA-MM-JJ), ou None."""
    import iris
    rows = list(iris.sql.exec("SELECT TO_CHAR(MAX(ObsDate), 'YYYY-MM-DD') FROM Meteo.Observation WHERE Station = ?", station))
    return rows[0][0] if rows and rows[0][0] else None


# ----------------------------------------------------------------------------------------------------------------------
# Collecte (adaptateur) : commune à tous les pays
# ----------------------------------------------------------------------------------------------------------------------
def collect(spec, cities, api_url, archive_dir, history_days, send, log):
    """Pour chaque ville, ne récupère que les jours absents de ``Meteo.Observation`` et les transmet via ``send(message_dict) -> statut``.
    Idempotent : relancer ne crée aucun doublon ; les jours manqués sont rattrapés au passage suivant.
    ``log`` : objet avec Info / Warning / Error (IRISLog). Renvoie le nombre d'observations transmises."""
    total_new = 0
    today = datetime.now()
    end = today.strftime("%Y%m%d")
    for code in [c.strip() for c in str(cities).split(",") if c.strip()]:
        try:
            if code not in spec.cities:
                log.Warning(f"{spec.prefix} : ville inconnue {code}")
                continue
            last = last_known_date(spec.station_id(code))
            first = (datetime.strptime(last, "%Y-%m-%d") + timedelta(days=1)) if last else today - timedelta(days=int(history_days))
            if first.date() > today.date():
                continue
            content, rows = fetch_city_rows(spec, code, first.strftime("%Y%m%d"), end, api_url)
            try:
                archived = archive_file(spec, archive_dir, code, content)
                if archived:
                    log.Info(f"{spec.prefix} {code} : réponse archivée dans {archived}")
            except Exception as e:      # l'archivage ne doit jamais bloquer l'alimentation de Meteo.Observation
                log.Warning(f"{spec.prefix} {code} : archivage impossible : {e}")
            log.Info(f"{spec.prefix} {code} : {len(rows)} jours publiés depuis {first:%Y-%m-%d}")
            if not rows:
                continue
            status = send({"city": code, "source_file": f"{spec.source_label} {code} {first:%Y%m%d}-{end}", "rows": rows})
            if is_ok(status):
                total_new += len(rows)
            time.sleep(1)               # courtoisie envers l'API
        except Exception as e:          # une ville en échec n'empêche pas les suivantes
            log.Error(f"{spec.prefix}Adapter {code} : {e}")
    log.Info(f"Flux {spec.prefix} terminé : {total_new} observations transmises")
    return total_new


# ----------------------------------------------------------------------------------------------------------------------
# Enregistrement (opération) : commun à tous les pays
# ----------------------------------------------------------------------------------------------------------------------
def store_rows(spec, rows, log):
    """Crée les stations manquantes (pays et source de la spec) et insère les observations nouvelles.
    Renvoie (insérées, déjà présentes, nouvelles stations)."""
    import iris
    import meteo_model          # schéma SQL partagé (pyprod/meteo_model.py)
    import meteo_columnar       # copie à stockage colonne (pyprod/meteo_columnar.py)
    meteo_model.require_model()
    meteo_model.seed_data_sources()
    country_code = meteo_model.resolve_country(spec.code, spec.name)    # Meteo.Country est codé en FIPS : on résout par le nom
    inserted = skipped = new_stations = 0
    insert_station = iris.sql.prepare(
        "INSERT INTO Meteo.Station (StationId, Source, Name, Country, Latitude, Longitude, Elevation, City) VALUES (?, ?, ?, ?, ?, ?, ?, ?)")
    insert_observation = iris.sql.prepare(
        "INSERT INTO Meteo.Observation (Station, ObsDate, PrecipMm, TempMin, TempMax, TempAvg, WindAvg) "
        "VALUES (?, TO_DATE(?, 'YYYY-MM-DD'), ?, ?, ?, ?, ?)")
    for station, name, lat, lon, alt, date, precip, tmin, tmax, tavg, wind in rows or []:
        if not meteo_model.exists("Meteo.Station", "StationId", station):
            # Toute station a une ville : région / département « pays » (code du flux) puis ville de la grille
            meteo_model.ensure_area(spec.code, spec.code, spec.name, country_code)
            city = station.split("_", 1)[-1]
            meteo_model.ensure_city(city, name, spec.code, num(lat), num(lon), num(alt))
            insert_station.execute(station, spec.source_code, f"{name} ({spec.source_label})", country_code, num(lat), num(lon), num(alt), city)
            new_stations += 1
        if list(iris.sql.exec("SELECT 1 FROM Meteo.Observation WHERE Station = ? AND ObsDate = TO_DATE(?, 'YYYY-MM-DD')", station, date)):
            skipped += 1
            continue
        insert_observation.execute(station, date, num(precip), num(tmin), num(tmax), num(tavg), num(wind))
        meteo_columnar.sync_observation(station, date)      # jumeau à stockage colonne
        inserted += 1
    return inserted, skipped, new_stations
