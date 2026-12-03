"""Flux « India » de la production TodoMeteo, écrit exclusivement avec intersystems_pyprod (package IRIS ``TodoIndia``).

Même schéma que le flux Météo-France (``MeteoFranceBS``), mais pour l'India, à partir d'une source ouverte mondiale :
l'API quotidienne **NASA POWER** (https://power.larc.nasa.gov, domaine public, sans clé) interrogée pour les grandes villes indiennes.

    IndiaAdapter ──▶ IndiaBS ──sync──▶ IndiaBP ──sync──▶ IndiaStoreBO ──▶ Meteo.Station + Meteo.Observation

* ``IndiaAdapter`` (InboundAdapter) : une requête NASA POWER par ville, depuis le lendemain de la dernière observation connue ;
  ne retient que les jours nouveaux (idempotent) et archive chaque réponse brute dans ``/data/india/archive`` (volume ./data).
* ``IndiaBS`` (BusinessService) : transforme chaque ville en message ``IndiaBatch``.
* ``IndiaBP`` (BusinessProcess) : transmet à l'opération d'enregistrement.
* ``IndiaStoreBO`` (BusinessOperation) : crée les stations manquantes (source NASAPOWER, pays IN) et insère dans ``Meteo.Observation``
  (précipitations, températures min / max / moyenne, vent).

Ce fichier ne définit PAS de production : une seule production peut tourner par namespace. Les éléments de ce flux sont déclarés dans la
production ``TodoMeteo.MeteoProduction`` (voir ``MeteoConfig`` dans pyprod/TodoProduction.py) ; leurs noms et réglages par défaut
sont répétés dans ``IndiaConfig`` ci-dessous, qui documente la configuration du flux.

Chargement dans IRIS : scripts/pyprod-load.sh (charge ce fichier avant TodoMeteo.py).
"""
import json
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta

import meteo_model   # schéma SQL partagé (pyprod/meteo_model.py)

from intersystems_pyprod import (
    BusinessOperation,
    BusinessProcess,
    BusinessService,
    Column,
    InboundAdapter,
    IRISLog,
    IRISParameter,
    IRISProperty,
    JsonSerialize,
    Status,
)

iris_package_name = "TodoIndia"

USER_AGENT = "todo-meteo-pyprod/1.0"


# ----------------------------------------------------------------------------------------------------------------------
# Configuration du flux (documentation et constantes ; la déclaration des éléments se fait dans TodoMeteo.MeteoConfig)
# ----------------------------------------------------------------------------------------------------------------------
class IndiaConfig:
    """Paramètres du flux India."""

    BS, BP, BO = "TodoIndia.IndiaBS", "TodoIndia.IndiaBP", "TodoIndia.IndiaStoreBO"
    SOURCE_CODE = "NASAPOWER"                                   # Meteo.DataSource
    API_URL = "https://power.larc.nasa.gov/api/temporal/daily/point"
    SCHEDULE = "START:*-*-*T08:00:00,STOP:*-*-*T08:30:00"        # une exécution par jour, fenêtre 08:00-08:30 (heure du container)
    HISTORY_DAYS = 60                                           # profondeur du premier chargement
    LAG_DAYS = 3                                                # NASA POWER publie avec 2 à 3 jours de retard

    # Grandes villes indiennes : code court -> (nom, latitude, longitude, altitude m)
    CITIES = {
        "DEL": ("Delhi", 28.6139, 77.2090, 216),
        "BOM": ("Mumbai", 19.0760, 72.8777, 14),
        "CCU": ("Kolkata", 22.5726, 88.3639, 9),
        "BLR": ("Bengaluru", 12.9716, 77.5946, 920),
        "MAA": ("Chennai", 13.0827, 80.2707, 6),
        "HYD": ("Hyderabad", 17.3850, 78.4867, 542),
        "AMD": ("Ahmedabad", 23.0225, 72.5714, 53),
        "PNQ": ("Pune", 18.5204, 73.8567, 560),
        "JAI": ("Jaipur", 26.9124, 75.7873, 431),
        "LKO": ("Lucknow", 26.8467, 80.9462, 123),
        "NAG": ("Nagpur", 21.1458, 79.0882, 310),
        "PAT": ("Patna", 25.5941, 85.1376, 53),
    }


def is_ok(status):
    """Un statut IRIS réussi vaut 1."""
    return status == 1 or status == "1"


def sync_call(host, target, request):
    """SendRequestSync renvoie (statut, réponse), ou le statut seul quand il n'y a pas de réponse."""
    result = host.SendRequestSync(target, request)
    if isinstance(result, tuple):
        response = result[1] if len(result) > 1 else None
        return result[0], (response if isinstance(response, JsonSerialize) else None)
    return result, None


def station_id(code):
    """Identifiant de station d'une ville : NASAPOWER_<code> (virtuelle : point de grille de la source)."""
    return f"{IndiaConfig.SOURCE_CODE}_{code}"


def fetch_city_rows(code, start, end, api_url=IndiaConfig.API_URL, timeout=60, retries=2):
    """Interroge NASA POWER pour une ville entre deux dates (AAAAMMJJ) ; renvoie (réponse brute en octets, lignes).

    Lignes : [station, nom, lat, lon, alt, 'AAAA-MM-JJ', PRECTOTCORR, T2M_MIN, T2M_MAX, T2M, WS2M] ; les jours sans mesure
    (valeur -999) sont ignorés."""
    name, lat, lon, alt = IndiaConfig.CITIES[code]
    query = urllib.parse.urlencode({
        "parameters": "PRECTOTCORR,T2M_MIN,T2M_MAX,T2M,WS2M", "community": "AG", "latitude": lat, "longitude": lon,
        "start": start, "end": end, "format": "JSON"})
    url = f"{api_url}?{query}"
    last_error = None
    for attempt in range(retries + 1):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=timeout) as response:
                content = response.read()
            break
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last_error = f"{type(e).__name__} sur {url} : {e}"
            time.sleep(2 * (attempt + 1))
    else:
        raise RuntimeError(last_error)
    parameters = json.loads(content)["properties"]["parameter"]
    rows = []
    for day in sorted(parameters["T2M_MAX"]):
        values = [parameters[k].get(day, -999) for k in ("PRECTOTCORR", "T2M_MIN", "T2M_MAX", "T2M", "WS2M")]
        if all(v in (-999, -999.0, None) for v in values):
            continue                                    # jour pas encore publié
        values = ["" if v in (-999, -999.0, None) else v for v in values]
        rows.append([station_id(code), name, lat, lon, alt, f"{day[:4]}-{day[4:6]}-{day[6:]}"] + values)
    return content, rows


def archive_file(archive_dir, code, content, now=None):
    """Conserve tel quel la réponse téléchargée : ``<archive_dir>/<AAAA-MM-JJ>/NASAPOWER_<code>_<HHMMSS>.json`` (heure locale du container).
    Renvoie le chemin écrit, ou None si l'archivage est désactivé (dossier vide)."""
    import os
    if not archive_dir:
        return None
    now = now or datetime.now()
    folder = os.path.join(archive_dir, now.strftime("%Y-%m-%d"))
    os.makedirs(folder, exist_ok=True)
    path = os.path.join(folder, f"{station_id(code)}_{now.strftime('%H%M%S')}.json")
    temporary = path + ".part"                          # écriture atomique : jamais de fichier tronqué
    with open(temporary, "wb") as fh:
        fh.write(content)
    os.replace(temporary, path)
    return path


# ----------------------------------------------------------------------------------------------------------------------
# Messages
# ----------------------------------------------------------------------------------------------------------------------
class IndiaBatch(JsonSerialize):
    """Observations quotidiennes nouvelles d'une ville indienne (NASA POWER)."""
    city = Column(index=True)
    source_file = Column()
    rows = None             # [[station, nom, lat, lon, alt, date, PRECTOTCORR, T2M_MIN, T2M_MAX, T2M, WS2M], ...]


class IndiaResult(JsonSerialize):
    city = Column()
    inserted = Column(datatype="int")
    new_stations = Column(datatype="int")
    skipped = Column(datatype="int")


# ----------------------------------------------------------------------------------------------------------------------
# Adaptateur et service
# ----------------------------------------------------------------------------------------------------------------------
class IndiaAdapter(InboundAdapter):
    """Interroge NASA POWER pour chaque ville indienne et n'émet que les jours absents de ``Meteo.Observation`` : un message par ville.
    Idempotent : relancer le flux ne crée aucun doublon ; les jours manqués sont rattrapés au passage suivant."""

    cities: str = IRISProperty("DEL,BOM,CCU,BLR,MAA,HYD,AMD,PNQ,JAI,LKO,NAG,PAT",
                               description="Villes à charger (codes séparés par des virgules : voir IndiaConfig.CITIES)", settings="India")
    # valeurs littérales : pyprod lit les valeurs par défaut dans le source, sans évaluer de constante
    api_url: str = IRISProperty("https://power.larc.nasa.gov/api/temporal/daily/point",
                                description="API quotidienne NASA POWER (point)", settings="India")
    archive_dir: str = IRISProperty("/data/india/archive",
                                    description="Dossier d'archivage des réponses téléchargées (volume ./data) ; vide : pas d'archivage",
                                    settings="India")
    history_days: int = IRISProperty(60, description="Profondeur du premier chargement (jours)", settings="India")

    def _wait_for_call_interval(self):
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    @staticmethod
    def _last_known_date(station):
        """Dernière date d'observation connue pour une station (AAAA-MM-JJ), ou None."""
        import iris
        rows = list(iris.sql.exec("SELECT TO_CHAR(MAX(ObsDate), 'YYYY-MM-DD') FROM Meteo.Observation WHERE Station = ?", station))
        return rows[0][0] if rows and rows[0][0] else None

    def OnTask(self):
        try:
            total_new = 0
            today = datetime.now()
            end = today.strftime("%Y%m%d")
            for code in [c.strip() for c in str(self.cities).split(",") if c.strip()]:
                try:
                    if code not in IndiaConfig.CITIES:
                        IRISLog.Warning(f"India : ville inconnue {code}")
                        continue
                    last = self._last_known_date(station_id(code))
                    first = (datetime.strptime(last, "%Y-%m-%d") + timedelta(days=1)) if last else today - timedelta(days=int(self.history_days))
                    if first.date() > today.date():
                        continue
                    content, rows = fetch_city_rows(code, first.strftime("%Y%m%d"), end, self.api_url)
                    try:
                        archived = archive_file(self.archive_dir, code, content)
                        if archived:
                            IRISLog.Info(f"India {code} : réponse archivée dans {archived}")
                    except Exception as e:      # l'archivage ne doit jamais bloquer l'alimentation de Meteo.Observation
                        IRISLog.Warning(f"India {code} : archivage impossible : {e}")
                    IRISLog.Info(f"India {code} : {len(rows)} jours publiés depuis {first:%Y-%m-%d}")
                    if not rows:
                        continue
                    status = self.business_host_process_input({"city": code, "source_file": f"NASA POWER {code} {first:%Y%m%d}-{end}", "rows": rows})
                    if is_ok(status):
                        total_new += len(rows)
                    time.sleep(1)               # courtoisie envers l'API
                except Exception as e:          # une ville en échec n'empêche pas les suivantes
                    IRISLog.Error(f"IndiaAdapter {code} : {e}")
            IRISLog.Info(f"Flux India terminé : {total_new} observations transmises")
        except Exception as e:
            IRISLog.Error(f"IndiaAdapter.OnTask : {e}")
            return Status.ERROR(f"IndiaAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


class IndiaBS(BusinessService):
    ADAPTER = IRISParameter("TodoIndia.IndiaAdapter")

    target_config_names = IRISProperty(
        description="Processus qui traite chaque lot d'observations (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnProcessInput(self, input):
        try:
            batch = IndiaBatch(city=input["city"], source_file=input["source_file"], rows=input["rows"])
            status, _ = sync_call(self, self.target_config_names.split(",")[0].strip(), batch)
            return status
        except Exception as e:
            IRISLog.Error(f"IndiaBS.OnProcessInput : {e}")
            return Status.ERROR(f"IndiaBS.OnProcessInput : {e}")


# ----------------------------------------------------------------------------------------------------------------------
# Processus et opération d'enregistrement
# ----------------------------------------------------------------------------------------------------------------------
class IndiaBP(BusinessProcess):
    target_config_names = IRISProperty(
        description="Opération d'enregistrement des observations (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )
    store_target = IRISProperty(
        description="Opération d'enregistrement dans Meteo.Observation",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnRequest(self, request):
        try:
            status, result = sync_call(self, self.store_target, request)
            if not is_ok(status) or result is None:
                return status, IndiaResult(city=request.city, inserted=0, new_stations=0, skipped=0)
            return status, result
        except Exception as e:
            IRISLog.Error(f"IndiaBP.OnRequest ({request.city}) : {e}")
            return Status.ERROR(f"IndiaBP.OnRequest : {e}"), IndiaResult(city=request.city, inserted=0, new_stations=0, skipped=0)


class IndiaStoreBO(BusinessOperation):
    """Écrit les observations indiennes dans ``Meteo.Observation`` (et les stations nouvelles dans ``Meteo.Station``)."""

    MessageMap = {"TodoIndia.IndiaBatch": "store"}

    INSERT_STATION = """INSERT INTO Meteo.Station (StationId, Source, Name, Country, Latitude, Longitude, Elevation)
                        VALUES (?, 'NASAPOWER', ?, 'IN', ?, ?, ?)"""
    INSERT_OBSERVATION = """INSERT INTO Meteo.Observation (Station, ObsDate, PrecipMm, TempMin, TempMax, TempAvg, WindAvg)
                            VALUES (?, TO_DATE(?, 'YYYY-MM-DD'), ?, ?, ?, ?, ?)"""

    @staticmethod
    def _num(value):
        """'' -> NULL côté SQL (None n'est pas accepté par iris.sql)."""
        value = (value or "").strip() if isinstance(value, str) else value
        return "" if value in ("", None) else float(value)

    def store(self, request):
        import iris
        city = request.city
        try:
            meteo_model.require_model()
            meteo_model.seed_data_sources()
            meteo_model.ensure_country("IN", "India")
            inserted = skipped = new_stations = 0
            insert_station = iris.sql.prepare(self.INSERT_STATION)
            insert_observation = iris.sql.prepare(self.INSERT_OBSERVATION)
            for station, name, lat, lon, alt, date, precip, tmin, tmax, tavg, wind in request.rows or []:
                if not meteo_model.exists("Meteo.Station", "StationId", station):
                    insert_station.execute(station, f"{name} (NASA POWER)", self._num(lat), self._num(lon), self._num(alt))
                    new_stations += 1
                if list(iris.sql.exec("SELECT 1 FROM Meteo.Observation WHERE Station = ? AND ObsDate = TO_DATE(?, 'YYYY-MM-DD')", station, date)):
                    skipped += 1
                    continue
                insert_observation.execute(station, date, self._num(precip), self._num(tmin), self._num(tmax), self._num(tavg), self._num(wind))
                inserted += 1
            IRISLog.Info(f"Observations India {city} : {inserted} insérées, {skipped} déjà présentes, {new_stations} nouvelles stations")
            return Status.OK(), IndiaResult(city=city, inserted=inserted, new_stations=new_stations, skipped=skipped)
        except Exception as e:
            IRISLog.Error(f"IndiaStoreBO.store ({city}) : {e}")
            return Status.ERROR(f"IndiaStoreBO.store : {e}"), None
