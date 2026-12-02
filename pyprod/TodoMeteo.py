"""Production d'interopérabilité « TodoMeteo », écrite exclusivement avec intersystems_pyprod.

Flux : récupère les températures des 100 plus grandes villes de France (par population) avec Open-Meteo
et les enregistre dans le modèle SQL ``Meteo`` : référentiel ``Meteo.City`` + faits ``Meteo.Temperature``
(tables SQL ordinaires, hors messages du flux ; classes dans ``src/Meteo/``).

    CityBS ──async──▶ CityWeatherBP ──sync──▶ GeocodingBO   (geocoding-api.open-meteo.com/v1/search)
    (adaptateur            │            ├─sync─▶ ForecastBO    (api.open-meteo.com/v1/forecast)
     CityListAdapter)      │            └─sync─▶ TemperatureStoreBO ──▶ Meteo.City + Meteo.Temperature

* ``CityListAdapter`` (InboundAdapter) : liste les communes par population (geo.api.gouv.fr, open data)
  et en émet une par ville, à chaque ``CallInterval``.
* ``CityBS`` (BusinessService) : transforme chaque ville en message ``CityRequest``.
* ``CityWeatherBP`` (BusinessProcess) : orchestre géocodage -> prévisions -> enregistrement.
* ``GeocodingBO`` / ``ForecastBO`` (BusinessOperation) : appels HTTP via ``OpenMeteoAdapter`` (OutboundAdapter).
* ``TemperatureStoreBO`` (BusinessOperation) : écrit les lignes dans ``Meteo.Temperature``.

Second flux, quotidien : ``MeteoFranceAdapter`` -> ``MeteoFranceBS`` -> ``ObservationBP`` -> ``ObservationStoreBO``
(observations Météo-France -> ``Meteo.Observation``, en complément des fichiers chargés au départ).

Chargement dans IRIS : scripts/pyprod-load.sh
"""
import json
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone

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
    OperationItem,
    OutboundAdapter,
    ProcessItem,
    Production,
    ServiceItem,
    Status,
)

iris_package_name = "TodoMeteo"

USER_AGENT = "todo-meteo-pyprod/1.0"

# Noms des éléments de la production : source unique pour les cibles des hôtes ET pour les connexions affichées par le portail
BS_CITIES, BP_WEATHER = "TodoMeteo.CityBS", "TodoMeteo.CityWeatherBP"
BO_GEOCODING, BO_FORECAST, BO_STORE = "TodoMeteo.GeocodingBO", "TodoMeteo.ForecastBO", "TodoMeteo.TemperatureStoreBO"
# Second flux : observations quotidiennes Météo-France -> Meteo.Observation
BS_MF, BP_OBS, BO_OBS = "TodoMeteo.MeteoFranceBS", "TodoMeteo.ObservationBP", "TodoMeteo.ObservationStoreBO"
MF_BASE_URL = "https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/QUOT"

# Métropole + outre-mer : le géocodeur Open-Meteo leur attribue des codes pays distincts
FRENCH_COUNTRY_CODES = {"FR", "GP", "MQ", "GF", "RE", "YT", "PM", "BL", "MF", "WF", "PF", "NC", "TF"}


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


class QuotaExceeded(RuntimeError):
    """Limite d'appels d'Open-Meteo atteinte (HTTP 429) : inutile d'insister avant ``wait_seconds``."""

    def __init__(self, message, wait_seconds):
        super().__init__(message)
        self.wait_seconds = wait_seconds


# Disjoncteur partagé entre tous les process de la production : tant qu'il est ouvert, aucun appel à Open-Meteo.
QUOTA_GLOBAL = "^TodoMeteo.Quota"


def quota_blocked_until():
    """Instant (epoch UTC) jusqu'auquel Open-Meteo est considéré comme saturé ; 0 si les appels sont permis."""
    import iris
    value = iris.gref(QUOTA_GLOBAL).get(["blockedUntil"])
    try:
        return float(value) if value not in (None, "") and float(value) > time.time() else 0.0
    except (TypeError, ValueError):
        return 0.0


def block_quota(wait_seconds, reason):
    import iris
    until = time.time() + wait_seconds
    gref = iris.gref(QUOTA_GLOBAL)
    gref["blockedUntil"] = str(until)
    gref["reason"] = reason[:200]
    return until


def _rate_limit_wait(body):
    """Délai avant de réessayer, selon le message d'Open-Meteo (minute / heure / jour), et son type."""
    text = body.lower()
    now = datetime.now(timezone.utc)
    if "daily" in text:
        tomorrow = now.replace(hour=0, minute=0, second=0, microsecond=0).timestamp() + 86400
        return tomorrow - now.timestamp() + 120, "daily"          # remise à zéro à minuit UTC
    if "hourly" in text:
        next_hour = now.replace(minute=0, second=0, microsecond=0).timestamp() + 3600
        return next_hour - now.timestamp() + 60, "hourly"
    return 65.0, "minutely"


def http_get_json(url, params, timeout=30, retries=3):
    """GET JSON avec quelques essais (erreurs 5xx et réseau : attente croissante).

    Un HTTP 429 (limite d'appels d'Open-Meteo par minute, heure ou jour) n'est **jamais** réessayé : il lève
    ``QuotaExceeded`` avec le délai à respecter. Insister aggraverait la saturation.
    """
    full_url = f"{url}?{urllib.parse.urlencode(params)}"
    request = urllib.request.Request(full_url, headers={"User-Agent": USER_AGENT, "Accept": "application/json"})
    last_error = None
    for attempt in range(1, retries + 1):
        try:
            with urllib.request.urlopen(request, timeout=timeout) as response:
                return json.load(response)
        except urllib.error.HTTPError as e:
            body = ""
            try:
                body = e.read().decode("utf-8", "replace")
            except Exception:
                pass
            if e.code == 429:
                wait, kind = _rate_limit_wait(body)
                raise QuotaExceeded(f"Limite {kind} atteinte sur {url} : {body[:120]}", wait)
            last_error = f"HTTP {e.code} sur {url}"
            if e.code < 500:
                break
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last_error = f"{type(e).__name__} sur {url} : {e}"
        time.sleep(2 * attempt)
    raise RuntimeError(last_error)


def meteofrance_file_urls(department, base_url=MF_BASE_URL):
    """Adresses candidates du fichier « latest » d'un département (la période du nom change avec l'année)."""
    year = datetime.now().year
    periods = [f"{year - 1}-{year}", f"{year}-{year + 1}", "2025-2026"]
    return [f"{base_url}/Q_{department}_latest-{p}_RR-T-Vent.csv.gz" for p in dict.fromkeys(periods)]


def fetch_meteofrance_rows(department, base_url=MF_BASE_URL, timeout=60):
    """Télécharge le fichier quotidien d'un département ; renvoie (nom du fichier, lignes [poste, nom, lat, lon, alt, date, RR, TN, TX, TM, FFM])."""
    import csv
    import gzip
    import io
    last_error = None
    for url in meteofrance_file_urls(department, base_url):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=timeout) as response:
                content = response.read()
        except urllib.error.HTTPError as e:
            last_error = f"HTTP {e.code} sur {url}"
            continue
        except (urllib.error.URLError, TimeoutError, OSError) as e:
            last_error = f"{type(e).__name__} sur {url} : {e}"
            continue
        rows = []
        with gzip.open(io.BytesIO(content), "rt", encoding="utf-8") as fh:
            for r in csv.DictReader(fh, delimiter=";"):
                values = [(r.get(k) or "").strip() for k in ("RR", "TN", "TX", "TM", "FFM")]
                if not any(values):
                    continue                     # ligne sans aucune mesure
                d = r["AAAAMMJJ"]
                rows.append([r["NUM_POSTE"], r["NOM_USUEL"], r["LAT"], r["LON"], r["ALTI"], f"{d[:4]}-{d[4:6]}-{d[6:]}"] + values)
        return url.rsplit("/", 1)[-1], rows
    raise RuntimeError(last_error or f"aucun fichier pour le département {department}")


# ----------------------------------------------------------------------------------------------------------------------
# Messages (persistés par le moteur de messages)
# ----------------------------------------------------------------------------------------------------------------------
class CityRequest(JsonSerialize):
    """Une ville à traiter (issue du classement par population)."""
    run_at = Column(index=True)             # identifiant de la collecte (heure locale), identique pour toutes les villes
    city_code = Column(index=True)          # code INSEE de la commune
    city_name = Column()
    department = Column()
    population = Column(datatype="int")
    latitude = None       # centre de la commune (geo.api.gouv.fr), repli si le géocodage échoue
    longitude = None


class GeocodeRequest(JsonSerialize):
    city_code = Column()
    city_name = Column()
    department = Column()
    population = Column(datatype="int")


class GeocodeResponse(JsonSerialize):
    found = Column(datatype="int")          # 1 si une commune a été trouvée
    matched_name = None
    latitude = None
    longitude = None
    elevation = None
    timezone = None


class ForecastRequest(JsonSerialize):
    latitude = None
    longitude = None
    timezone = None
    forecast_days = Column(datatype="int")


class ForecastResponse(JsonSerialize):
    current_time = None
    current_temperature = None
    elevation = None
    dates = None                            # champs non « Column » : conservés dans le JSON du message (None autorisé)
    temperature_max = None
    temperature_min = None


class TemperatureRecord(JsonSerialize):
    """Tout ce qu'il faut pour écrire une ville dans la table (une ligne par jour de prévision)."""
    run_at = Column(index=True)
    city_code = Column(index=True)
    city_name = Column()
    department = Column()
    population = Column(datatype="int")
    latitude = None
    longitude = None
    elevation = None
    timezone = None
    current_time = None
    current_temperature = None
    dates = None
    temperature_max = None
    temperature_min = None


class StoreResponse(JsonSerialize):
    rows = Column(datatype="int")


class CityResult(JsonSerialize):
    """Résultat renvoyé par le processus pour une ville."""
    city_name = Column()
    status = Column()                       # ok | not_found | error
    rows = Column(datatype="int")
    current_temperature = None


class ObservationBatch(JsonSerialize):
    """Observations quotidiennes nouvelles d'un département (flux Météo-France)."""
    department = Column(index=True)
    source_file = Column()
    rows = None             # [[poste, nom, lat, lon, alt, date, RR, TN, TX, TM, FFM], ...] conservé dans le JSON du message


class ObservationResult(JsonSerialize):
    department = Column()
    inserted = Column(datatype="int")
    new_stations = Column(datatype="int")
    skipped = Column(datatype="int")


# ----------------------------------------------------------------------------------------------------------------------
# Adaptateur entrant : classement des villes par population
# ----------------------------------------------------------------------------------------------------------------------
class CityListAdapter(InboundAdapter):
    """À chaque tâche (``CallInterval``), émet les ``top_n`` plus grandes communes de France par population."""

    top_n: int = IRISProperty(100, description="Nombre de villes à traiter (classées par population)", settings="Villes")
    cities_url: str = IRISProperty(
        "https://geo.api.gouv.fr/communes",
        description="API des communes (open data, population légale)",
        settings="Villes",
    )

    def __init__(self, iris_host_object):
        super().__init__(iris_host_object)
        self._cities = []
        self._loaded_at = 0.0

    def _load_cities(self):
        """Récupère et classe les communes ; le résultat est conservé 24 h."""
        if self._cities and time.time() - self._loaded_at < 24 * 3600:
            return
        communes = http_get_json(
            self.cities_url,
            {"fields": "nom,code,population,codeDepartement,centre", "format": "json"},
            timeout=60,
        )
        communes = [c for c in communes if c.get("population")]
        communes.sort(key=lambda c: -c["population"])
        self._cities = communes[: int(self.top_n)]
        self._loaded_at = time.time()
        IRISLog.Info(f"{len(self._cities)} villes classées par population (plus petite : "
                     f"{self._cities[-1]['nom']}, {self._cities[-1]['population']} hab.)")

    def _log_cities(self, run_at):
        """Écrit dans le journal de la production (Info) la liste JSON des villes remontées pour cette collecte."""
        cities = []
        for rank, commune in enumerate(self._cities, 1):
            longitude, latitude = (commune.get("centre") or {}).get("coordinates") or (None, None)
            cities.append({"rank": rank, "code": commune["code"], "name": commune["nom"],
                           "department": commune.get("codeDepartement", ""), "population": commune["population"],
                           "latitude": latitude, "longitude": longitude})
        IRISLog.Info("CityListAdapter " + json.dumps({"run_at": run_at, "count": len(cities), "cities": cities},
                                                     ensure_ascii=False, separators=(",", ":")))

    def _wait_for_call_interval(self):
        """Demande au service d'attendre ``CallInterval`` avant le prochain OnTask.

        Sans cela, un service qui a traité une entrée (``ProcessInput``) rappelle OnTask **immédiatement**, comme un
        adaptateur fichier qui enchaîne les fichiers présents : la collecte des 100 villes se répéterait en boucle.
        """
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1     # propriété %WaitForNextCallInterval
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    def OnTask(self):
        """Une collecte : les villes sont traitées **l'une après l'autre** (appel synchrone du service).

        Le rythme est donc celui d'une ville à la fois (environ 2 appels par seconde au plus), très en dessous des
        limites d'Open-Meteo. Aucune collecte n'est lancée tant que le disjoncteur de quota est ouvert, et la suivante
        n'a lieu qu'après ``CallInterval`` (une heure).
        """
        try:
            blocked = quota_blocked_until()
            if blocked:
                IRISLog.Warning("Collecte ignorée : Open-Meteo saturé jusqu'à "
                                f"{datetime.fromtimestamp(blocked, timezone.utc):%Y-%m-%d %H:%M} UTC")
                return Status.OK()
            self._load_cities()
            run_at = datetime.now().strftime("%Y-%m-%d %H:%M:%S")   # heure locale du container (TZ) ; une collecte = un RunAt
            self._log_cities(run_at)
            failures = 0
            for rank, commune in enumerate(self._cities, 1):
                if quota_blocked_until():
                    IRISLog.Warning(f"Collecte interrompue après {rank - 1} villes : limite d'appels Open-Meteo atteinte")
                    break
                coordinates = (commune.get("centre") or {}).get("coordinates") or [None, None]
                status = self.business_host_process_input({
                    "run_at": run_at,
                    "rank": rank,
                    "code": commune["code"],
                    "name": commune["nom"],
                    "department": commune.get("codeDepartement", ""),
                    "population": commune["population"],
                    "longitude": coordinates[0],
                    "latitude": coordinates[1],
                })
                if not is_ok(status):
                    failures += 1          # la ville est consignée dans le journal ; on passe à la suivante
            IRISLog.Info(f"Collecte {run_at} terminée : {len(self._cities) - failures} villes sur {len(self._cities)}")
        except Exception as e:
            IRISLog.Error(f"CityListAdapter.OnTask : {e}")
            return Status.ERROR(f"CityListAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


# ----------------------------------------------------------------------------------------------------------------------
# Service
# ----------------------------------------------------------------------------------------------------------------------
class CityBS(BusinessService):
    ADAPTER = IRISParameter("TodoMeteo.CityListAdapter")

    # Le portail (Production Configuration) trace les liens BS -> BP -> BO à partir du paramètre « TargetConfigNames »
    target_config_names = IRISProperty(
        description="Processus qui traite chaque ville (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnProcessInput(self, input):
        try:
            request = CityRequest(
                run_at=input["run_at"],
                city_code=input["code"],
                city_name=input["name"],
                department=input["department"],
                population=input["population"],
                latitude=input["latitude"],
                longitude=input["longitude"],
            )
            # Synchrone, une ville à la fois : le service n'est jamais réveillé par des réponses (un envoi asynchrone
            # renvoie une réponse au service, qui relance aussitôt une collecte : c'est une boucle qui s'emballe)
            status, _ = sync_call(self, self.target_config_names.split(",")[0].strip(), request)
            return status
        except Exception as e:
            IRISLog.Error(f"CityBS.OnProcessInput : {e}")
            return Status.ERROR(f"CityBS.OnProcessInput : {e}")


# ----------------------------------------------------------------------------------------------------------------------
# Processus : géocodage -> prévisions -> enregistrement
# ----------------------------------------------------------------------------------------------------------------------
class CityWeatherBP(BusinessProcess):
    # Liste des opérations appelées : sert au portail pour tracer les liens BP -> BO (les rôles sont ci-dessous)
    target_config_names = IRISProperty(
        description="Opérations appelées par le processus (le portail en trace les liens)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )
    geocoding_target = IRISProperty(
        "TodoMeteo.GeocodingBO",
        description="Opération de géocodage",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )
    forecast_target = IRISProperty(
        "TodoMeteo.ForecastBO",
        description="Opération de prévisions",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )
    store_target = IRISProperty(
        "TodoMeteo.TemperatureStoreBO",
        description="Opération d'enregistrement dans la table IRIS",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )
    forecast_days: int = IRISProperty(7, description="Nombre de jours de prévision enregistrés", settings="Prévisions")

    def OnRequest(self, request):
        name = request.city_name
        try:
            # 1. Géocodage (nom + département : lève les homonymies)
            status, geo = sync_call(self, self.geocoding_target, GeocodeRequest(
                city_code=request.city_code, city_name=name, department=request.department,
                population=request.population))
            if not is_ok(status):
                return status, CityResult(city_name=name, status="error", rows=0)

            if geo is not None and geo.found:
                latitude, longitude = geo.latitude, geo.longitude
                elevation, tz = geo.elevation, geo.timezone or "Europe/Paris"
            else:
                # Repli : centre de la commune fourni par geo.api.gouv.fr
                IRISLog.Warning(f"{name} : non trouvée par le géocodage Open-Meteo, coordonnées de la commune utilisées")
                latitude, longitude, elevation, tz = request.latitude, request.longitude, None, "Europe/Paris"

            # 2. Prévisions de température
            status, forecast = sync_call(self, self.forecast_target, ForecastRequest(
                latitude=latitude, longitude=longitude, timezone=tz, forecast_days=int(self.forecast_days)))
            if not is_ok(status) or forecast is None:
                return status, CityResult(city_name=name, status="error", rows=0)

            # 3. Enregistrement dans la table IRIS
            status, stored = sync_call(self, self.store_target, TemperatureRecord(
                run_at=request.run_at, city_code=request.city_code, city_name=name, department=request.department,
                population=request.population, latitude=latitude, longitude=longitude,
                elevation=elevation if elevation is not None else forecast.elevation, timezone=tz,
                current_time=forecast.current_time, current_temperature=forecast.current_temperature,
                dates=forecast.dates, temperature_max=forecast.temperature_max,
                temperature_min=forecast.temperature_min))
            if not is_ok(status):
                return status, CityResult(city_name=name, status="error", rows=0)
            return status, CityResult(city_name=name, status="ok", rows=stored.rows if stored is not None else 0,
                                      current_temperature=forecast.current_temperature)
        except Exception as e:
            IRISLog.Error(f"CityWeatherBP.OnRequest ({name}) : {e}")
            return Status.ERROR(f"CityWeatherBP.OnRequest ({name}) : {e}"), CityResult(city_name=name, status="error", rows=0)


# ----------------------------------------------------------------------------------------------------------------------
# Adaptateur sortant : HTTP JSON
# ----------------------------------------------------------------------------------------------------------------------
class OpenMeteoAdapter(OutboundAdapter):
    """Appels HTTP vers Open-Meteo, avec cadence minimale et disjoncteur de quota (voir ``quota_blocked_until``)."""

    timeout: int = IRISProperty(30, description="Délai maximal d'un appel HTTP, en secondes", settings="HTTP")
    min_interval_ms: int = IRISProperty(300, description="Délai minimal entre deux appels d'un même job (ms) : 300 ms "
                                        "= 200 appels par minute au plus, pour 600 autorisés", settings="HTTP")

    def __init__(self, iris_host_object):
        super().__init__(iris_host_object)
        self._last_call = 0.0

    def get_json(self, url="", params=None):
        try:
            blocked = quota_blocked_until()
            if blocked:
                return Status.ERROR("Open-Meteo saturé jusqu'à "
                                    f"{datetime.fromtimestamp(blocked, timezone.utc):%Y-%m-%d %H:%M} UTC : appel ignoré"), None
            pause = self._last_call + int(self.min_interval_ms) / 1000.0 - time.monotonic()
            if pause > 0:
                time.sleep(pause)
            self._last_call = time.monotonic()
            return Status.OK(), http_get_json(url, params or {}, timeout=int(self.timeout))
        except QuotaExceeded as e:
            until = block_quota(e.wait_seconds, str(e))
            IRISLog.Error(f"{e} - appels suspendus jusqu'à {datetime.fromtimestamp(until, timezone.utc):%Y-%m-%d %H:%M} UTC")
            return Status.ERROR(str(e)), None
        except Exception as e:
            IRISLog.Error(f"OpenMeteoAdapter.get_json : {e}")
            return Status.ERROR(str(e)), None


# ----------------------------------------------------------------------------------------------------------------------
# Opérations
# ----------------------------------------------------------------------------------------------------------------------
class GeocodingBO(BusinessOperation):
    """geocoding-api.open-meteo.com/v1/search : coordonnées d'une commune française."""

    ADAPTER = IRISParameter("TodoMeteo.OpenMeteoAdapter")
    MessageMap = {"TodoMeteo.GeocodeRequest": "geocode"}

    url: str = IRISProperty("https://geocoding-api.open-meteo.com/v1/search", description="Service de géocodage",
                            settings="Open-Meteo")

    @staticmethod
    def _score(result, department, population):
        """Plus le score est bas, meilleur est le candidat."""
        postcodes = result.get("postcodes") or []
        in_department = any(str(p).startswith(department[:2]) for p in postcodes) if department else False
        if department in ("2A", "2B"):
            in_department = any(str(p).startswith("20") for p in postcodes)
        gap = abs((result.get("population") or 0) - population)
        return (0 if in_department else 1, gap)

    @staticmethod
    def _known_city(city_code):
        """Coordonnées déjà enregistrées dans le référentiel Meteo.City : le géocodage d'une ville ne se fait qu'une fois."""
        import iris
        try:
            rows = list(iris.sql.exec(
                "SELECT Name, Latitude, Longitude, Elevation, Timezone FROM Meteo.City WHERE CityCode = ?", city_code))
        except Exception:               # modèle absent : on passe par l'API
            return None
        if rows and rows[0][1] not in (None, "") and rows[0][2] not in (None, ""):
            name, latitude, longitude, elevation, timezone = rows[0]
            return GeocodeResponse(found=1, matched_name=name, latitude=float(latitude), longitude=float(longitude),
                                   elevation=float(elevation) if elevation not in (None, "") else None,
                                   timezone=timezone or "Europe/Paris")
        return None

    def geocode(self, request):
        known = self._known_city(request.city_code) if request.city_code else None
        if known is not None:
            return Status.OK(), known
        status, data = self.ADAPTER.get_json(self.url, {
            "name": request.city_name, "count": 30, "language": "fr", "format": "json"})
        if not is_ok(status):
            return status, None
        results = [r for r in ((data or {}).get("results") or []) if r.get("country_code") in FRENCH_COUNTRY_CODES]
        if not results:
            return Status.OK(), GeocodeResponse(found=0)
        best = min(results, key=lambda r: self._score(r, request.department, request.population))
        return Status.OK(), GeocodeResponse(
            found=1, matched_name=best.get("name"), latitude=best["latitude"], longitude=best["longitude"],
            elevation=best.get("elevation"), timezone=best.get("timezone") or "Europe/Paris")


class ForecastBO(BusinessOperation):
    """api.open-meteo.com/v1/forecast : température courante et températures min/max quotidiennes."""

    ADAPTER = IRISParameter("TodoMeteo.OpenMeteoAdapter")
    MessageMap = {"TodoMeteo.ForecastRequest": "forecast"}

    url: str = IRISProperty("https://api.open-meteo.com/v1/forecast", description="Service de prévisions",
                            settings="Open-Meteo")

    def forecast(self, request):
        status, data = self.ADAPTER.get_json(self.url, {
            "latitude": request.latitude, "longitude": request.longitude,
            "current": "temperature_2m", "daily": "temperature_2m_max,temperature_2m_min",
            "timezone": request.timezone or "Europe/Paris", "forecast_days": request.forecast_days or 7})
        if not is_ok(status):
            return status, None
        current = data.get("current") or {}
        daily = data.get("daily") or {}
        return Status.OK(), ForecastResponse(
            current_time=current.get("time"), current_temperature=current.get("temperature_2m"),
            elevation=data.get("elevation"), dates=daily.get("time") or [],
            temperature_max=daily.get("temperature_2m_max") or [], temperature_min=daily.get("temperature_2m_min") or [])


class TemperatureStoreBO(BusinessOperation):
    """Écrit les températures dans le modèle SQL ``Meteo`` (en dehors des messages du flux).

    Les données statiques d'une ville (nom, département, population, coordonnées, altitude, fuseau) vont dans le
    référentiel ``Meteo.City`` ; ``Meteo.Temperature`` ne contient que la clé de la ville et les mesures.
    Le modèle est défini par les classes ``src/Meteo/*.cls`` ; ``Meteo.Temperature->City->Department->Region`` se
    parcourt en SQL avec la flèche ``->``. ``meteo_model.py`` : utilitaires partagés avec le notebook de chargement.
    """

    MessageMap = {"TodoMeteo.TemperatureRecord": "store"}

    INSERT = """
        INSERT INTO Meteo.Temperature (RunAt, Origin, City, ForecastDate, TempMax, TempMin, TempMean, CurrentTemp, CurrentTime)
        VALUES (?, 'FORECAST', ?, TO_DATE(?, 'YYYY-MM-DD'), ?, ?, ?, ?, ?)"""

    _model_ready = False

    @staticmethod
    def _n(value):
        """None -> '' : une chaîne vide devient NULL côté SQL (None n'est pas accepté par iris.sql)."""
        return "" if value is None else value

    def _ensure_model(self):
        """Vérifie les classes du modèle (une fois par process) et charge sources, régions et départements."""
        import iris
        if TemperatureStoreBO._model_ready:
            return
        meteo_model.require_model()
        meteo_model.seed_data_sources()
        if not list(iris.sql.exec("SELECT TOP 1 1 FROM Meteo.Department")):
            try:
                IRISLog.Info(f"{meteo_model.load_french_administrative_areas()} régions et départements chargés")
            except Exception as e:      # réseau indisponible : ensure_department() créera les départements utiles
                IRISLog.Warning(f"Régions et départements non chargés : {e}")
        TemperatureStoreBO._model_ready = True

    def _upsert_city(self, request):
        import iris
        meteo_model.ensure_department(request.department)
        values = (request.city_name, request.department, request.population, self._n(request.latitude),
                  self._n(request.longitude), self._n(request.elevation), self._n(request.timezone))
        if meteo_model.exists("Meteo.City", "CityCode", request.city_code):
            iris.sql.exec("""UPDATE Meteo.City SET Name = ?, Department = ?, Population = ?, Latitude = ?,
                             Longitude = ?, Elevation = ?, Timezone = ? WHERE CityCode = ?""", *values, request.city_code)
        else:
            iris.sql.exec("""INSERT INTO Meteo.City (Name, Department, Population, Latitude, Longitude, Elevation,
                             Timezone, CityCode) VALUES (?, ?, ?, ?, ?, ?, ?, ?)""", *values, request.city_code)
            # Nouvelle ville : les stations dont elle devient la plus proche (Station->City) sont mises à jour
            meteo_model.assign_station_cities()

    def store(self, request):
        import iris
        try:
            self._ensure_model()
            self._upsert_city(request)
            run_at = request.run_at
            today = (request.current_time or "")[:10]
            # Idempotent : un rejeu du même message (reprise sur erreur) ne duplique pas les lignes
            try:
                iris.sql.exec("DELETE FROM Meteo.Temperature WHERE RunAt = ? AND City = ?", run_at, request.city_code)
            except Exception as e:
                if str(e):          # un DELETE qui ne supprime aucune ligne lève une SQLError sans message (SQLCODE 100)
                    raise
            statement = iris.sql.prepare(self.INSERT)
            rows = 0
            for day, t_max, t_min in zip(request.dates or [], request.temperature_max or [],
                                         request.temperature_min or []):
                mean = round((t_max + t_min) / 2, 2) if t_max is not None and t_min is not None else None
                is_today = day == today
                statement.execute(
                    run_at, request.city_code, day, self._n(t_max), self._n(t_min), self._n(mean),
                    self._n(request.current_temperature) if is_today else "",
                    (request.current_time or "") if is_today else "")
                rows += 1
            return Status.OK(), StoreResponse(rows=rows)
        except Exception as e:
            IRISLog.Error(f"TemperatureStoreBO.store ({request.city_name}) : {e}")
            return Status.ERROR(f"TemperatureStoreBO.store : {e}"), None


# ----------------------------------------------------------------------------------------------------------------------
# Flux 2 : observations quotidiennes Météo-France -> Meteo.Observation (en complément du flux Open-Meteo -> Meteo.Temperature)
# ----------------------------------------------------------------------------------------------------------------------
class MeteoFranceAdapter(InboundAdapter):
    """Télécharge le fichier quotidien Météo-France de chaque département et n'émet que les observations absentes de
    ``Meteo.Observation`` : un message par département. Idempotent : relancer le flux ne crée aucun doublon."""

    departments: str = IRISProperty("75,13,69,33,59,67", description="Départements à charger (codes séparés par des virgules)",
                                    settings="MeteoFrance")
    # valeur littérale : pyprod lit les valeurs par défaut dans le source, sans évaluer de constante
    base_url: str = IRISProperty("https://meteofrance.s3.sbg.io.cloud.ovh.net/data/synchro_ftp/BASE/QUOT",
                                 description="Dossier des fichiers quotidiens Météo-France (data.gouv.fr)", settings="MeteoFrance")

    def _wait_for_call_interval(self):
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    @staticmethod
    def _known_keys(department):
        """Couples (poste, date) déjà dans Meteo.Observation pour les postes d'un département (clé unique : index préfixé)."""
        import iris
        known = set()
        rows = iris.sql.exec("SELECT Station, ObsDate FROM Meteo.Observation WHERE Station %STARTSWITH ? AND ObsDate >= TO_DATE('2025-01-01', 'YYYY-MM-DD')",
                             department)
        for station, obs_date in rows:
            known.add((station, int(obs_date)))
        return known

    @staticmethod
    def _horolog(iso_date):
        y, m, d = (int(x) for x in iso_date.split("-"))
        return (datetime(y, m, d) - datetime(1840, 12, 31)).days

    def OnTask(self):
        try:
            total_new = 0
            for department in [d.strip() for d in str(self.departments).split(",") if d.strip()]:
                try:
                    source_file, rows = fetch_meteofrance_rows(department, self.base_url)
                    known = self._known_keys(department)
                    new_rows = [r for r in rows if (r[0], self._horolog(r[5])) not in known]
                    IRISLog.Info(f"Météo-France {department} : {len(rows)} observations dans {source_file}, {len(new_rows)} nouvelles")
                    if not new_rows:
                        continue
                    status = self.business_host_process_input({"department": department, "source_file": source_file, "rows": new_rows})
                    if is_ok(status):
                        total_new += len(new_rows)
                except Exception as e:      # un département en échec n'empêche pas les suivants
                    IRISLog.Error(f"MeteoFranceAdapter {department} : {e}")
            IRISLog.Info(f"Flux Météo-France terminé : {total_new} nouvelles observations transmises")
        except Exception as e:
            IRISLog.Error(f"MeteoFranceAdapter.OnTask : {e}")
            return Status.ERROR(f"MeteoFranceAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


class MeteoFranceBS(BusinessService):
    ADAPTER = IRISParameter("TodoMeteo.MeteoFranceAdapter")

    target_config_names = IRISProperty(
        description="Processus qui traite chaque lot d'observations (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnProcessInput(self, input):
        try:
            batch = ObservationBatch(department=input["department"], source_file=input["source_file"], rows=input["rows"])
            status, _ = sync_call(self, self.target_config_names.split(",")[0].strip(), batch)
            return status
        except Exception as e:
            IRISLog.Error(f"MeteoFranceBS.OnProcessInput : {e}")
            return Status.ERROR(f"MeteoFranceBS.OnProcessInput : {e}")


class ObservationBP(BusinessProcess):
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
                return status, ObservationResult(department=request.department, inserted=0, new_stations=0, skipped=0)
            return status, result
        except Exception as e:
            IRISLog.Error(f"ObservationBP.OnRequest ({request.department}) : {e}")
            return Status.ERROR(f"ObservationBP.OnRequest : {e}"), ObservationResult(
                department=request.department, inserted=0, new_stations=0, skipped=0)


class ObservationStoreBO(BusinessOperation):
    """Écrit les observations dans ``Meteo.Observation`` (et les stations nouvelles dans ``Meteo.Station``)."""

    MessageMap = {"TodoMeteo.ObservationBatch": "store"}

    INSERT_STATION = """INSERT INTO Meteo.Station (StationId, Source, Name, Country, Department, Latitude, Longitude, Elevation)
                        VALUES (?, 'METEOFRANCE', ?, 'FR', ?, ?, ?, ?)"""
    INSERT_OBSERVATION = """INSERT INTO Meteo.Observation (Station, ObsDate, PrecipMm, TempMin, TempMax, TempAvg, WindAvg)
                            VALUES (?, TO_DATE(?, 'YYYY-MM-DD'), ?, ?, ?, ?, ?)"""

    @staticmethod
    def _num(value):
        """'' -> NULL côté SQL (None n'est pas accepté par iris.sql)."""
        value = (value or "").strip() if isinstance(value, str) else value
        return "" if value in ("", None) else float(value)

    def store(self, request):
        import iris
        department = request.department
        try:
            meteo_model.require_model()
            meteo_model.seed_data_sources()
            inserted = skipped = new_stations = 0
            insert_station = iris.sql.prepare(self.INSERT_STATION)
            insert_observation = iris.sql.prepare(self.INSERT_OBSERVATION)
            for station_id, name, lat, lon, alt, date, rr, tn, tx, tm, ffm in request.rows or []:
                if not meteo_model.exists("Meteo.Station", "StationId", station_id):
                    meteo_model.ensure_department(station_id[:2])
                    insert_station.execute(station_id, name, station_id[:2], self._num(lat), self._num(lon), self._num(alt))
                    new_stations += 1
                if list(iris.sql.exec("SELECT 1 FROM Meteo.Observation WHERE Station = ? AND ObsDate = TO_DATE(?, 'YYYY-MM-DD')", station_id, date)):
                    skipped += 1
                    continue
                insert_observation.execute(station_id, date, self._num(rr), self._num(tn), self._num(tx), self._num(tm), self._num(ffm))
                inserted += 1
            if new_stations:
                # Nouveaux postes : leur commune devient une ville, et chaque station est (re)rattachée à sa ville
                meteo_model.load_cities_from_stations()
                meteo_model.assign_station_cities()
            IRISLog.Info(f"Observations {department} : {inserted} insérées, {skipped} déjà présentes, {new_stations} nouvelles stations")
            return Status.OK(), ObservationResult(department=department, inserted=inserted, new_stations=new_stations, skipped=skipped)
        except Exception as e:
            IRISLog.Error(f"ObservationStoreBO.store ({department}) : {e}")
            return Status.ERROR(f"ObservationStoreBO.store : {e}"), None


# ----------------------------------------------------------------------------------------------------------------------
# Production
# ----------------------------------------------------------------------------------------------------------------------
class MeteoProduction(Production):
    description = "Températures des 100 plus grandes villes de France (Open-Meteo) -> tables IRIS Meteo.City / Meteo.Temperature"
    actor_pool_size = 2

    services = [
        ServiceItem(
            "TodoMeteo.CityBS", "TodoMeteo.CityBS",
            host_settings={"TargetConfigNames": BP_WEATHER},
            adapter_settings={"CallInterval": 3600, "TopN": 100},   # une collecte par heure
            comment="Émet les 100 plus grandes villes (par population) à chaque collecte",
        ),
        ServiceItem(
            BS_MF, BS_MF,
            host_settings={"TargetConfigNames": BP_OBS},
            # Une fois par jour, dans la fenêtre 07:00-07:30 (heure du container) : une exécution, puis arrêt jusqu'au lendemain.
            # CallInterval > fenêtre : l'adaptateur ne repasse pas avant la fermeture. Les jours manqués sont rattrapés au passage suivant.
            adapter_settings={"CallInterval": 3600, "Departments": "75,13,69,33,59,67"},
            schedule="START:*-*-*T07:00:00,STOP:*-*-*T07:30:00",
            comment="Observations quotidiennes Météo-France -> Meteo.Observation (complète les fichiers chargés au départ)",
        ),
    ]
    processes = [
        ProcessItem(
            "TodoMeteo.CityWeatherBP", "TodoMeteo.CityWeatherBP",
            host_settings={"GeocodingTarget": BO_GEOCODING, "ForecastTarget": BO_FORECAST, "StoreTarget": BO_STORE,
                           "TargetConfigNames": ",".join([BO_GEOCODING, BO_FORECAST, BO_STORE]), "ForecastDays": 7},
            pool_size=0,
        ),
        ProcessItem(
            BP_OBS, BP_OBS,
            host_settings={"StoreTarget": BO_OBS, "TargetConfigNames": BO_OBS},
            pool_size=0,
        ),
    ]
    operations = [
        # FailureTimeout=0 : pas de rejeu automatique du message (http_get_json fait déjà ses essais, et un quota
        # quotidien épuisé ne se règle pas par des essais répétés)
        OperationItem("TodoMeteo.GeocodingBO", "TodoMeteo.GeocodingBO", pool_size=1,
                      host_settings={"FailureTimeout": 0}),
        OperationItem("TodoMeteo.ForecastBO", "TodoMeteo.ForecastBO", pool_size=1,
                      host_settings={"FailureTimeout": 0}),
        OperationItem("TodoMeteo.TemperatureStoreBO", "TodoMeteo.TemperatureStoreBO", pool_size=1,
                      comment="Écrit dans les tables SQL Meteo.City et Meteo.Temperature"),
        OperationItem(BO_OBS, BO_OBS, pool_size=1, comment="Écrit dans les tables SQL Meteo.Observation et Meteo.Station"),
    ]
