"""Flux « capitales » générique : météo quasi temps réel d'un ensemble de capitales (ex. pays de l'OCDE) via Open-Meteo.

Module Python ordinaire (aucune dépendance à intersystems_pyprod), comme ``country_flow.py`` dont il réutilise les utilitaires.
Un seul appel HTTP renvoie toutes les capitales ; pour chacune, le flux alimente DEUX tables :

* ``Meteo.Observation`` : un jour par ligne, calculé à partir des valeurs HORAIRES déjà écoulées (le jour en cours est donc mis à jour
  à chaque passage : min / max / moyenne / pluie / vent « à l'instant ») ;
* ``Meteo.Temperature`` : les mêmes jours observés (min / max / moyenne) avec ``Origin = 'OBSERVATION'`` et, sur la ligne du jour, la
  température courante (``CurrentTemp``) ; puis les jours À VENIR avec ``Origin = 'FORECAST'`` (jamais le même jour : pas de collision
  sur l'index unique RunAt / ville / jour). Les mesures restent donc distinctes des prévisions.

Référentiel : pays, région et département « pays » (code = code pays, car Meteo.City exige un département), ville, station virtuelle
``OPENMETEO_<pays>`` rattachée à la ville. Les valeurs sont celles d'un modèle (grille), pas d'une station : source ``OPENMETEO``.

Ajouter un ensemble (G20, UE...) = ajouter une ``CapitalSetSpec`` dans ``pyprod/capitals.py`` puis ``scripts/new-country.py <ENSEMBLE>``.
"""
from dataclasses import dataclass
from datetime import datetime
import json
import urllib.parse

from country_flow import http_get, num

OPEN_METEO_URL = "https://api.open-meteo.com/v1/forecast"


@dataclass
class CapitalSetSpec:
    key: str                    # clé de l'ensemble dans CAPITAL_SETS, ex. "OECD"
    name: str                   # libellé, ex. "OCDE"
    prefix: str                 # préfixe des classes IRIS, package « Todo<prefix> », ex. "Oecd"
    capitals: dict              # code pays ISO alpha-2 -> (capitale, pays, latitude, longitude[, code ville existant, département existant])
    call_interval: int = 3600   # une collecte par heure (l'API courante est rafraîchie toutes les 15 min)
    history_days: int = 2       # jours déjà écoulés relus à chaque passage (rattrape une interruption courte)
    forecast_days: int = 4      # aujourd'hui + 3 jours de prévision (Origin FORECAST pour les jours à venir)
    url: str = OPEN_METEO_URL
    source_code: str = "OPENMETEO"
    description: str = ""

    @property
    def package(self): return f"Todo{self.prefix}"
    @property
    def bs(self): return f"{self.package}.{self.prefix}BS"
    @property
    def bp(self): return f"{self.package}.{self.prefix}BP"
    @property
    def bo(self): return f"{self.package}.{self.prefix}StoreBO"
    @property
    def module_file(self): return f"Todo{self.prefix}.py"
    @property
    def default_codes(self): return ",".join(self.capitals)

    def city_code(self, iso):
        """Code ville : celui d'une ville déjà connue (ex. Paris 75056), sinon <pays>CAP."""
        entry = self.capitals[iso]
        return entry[4] if len(entry) > 4 else f"{iso}CAP"

    def department(self, iso):
        entry = self.capitals[iso]
        return entry[5] if len(entry) > 5 else iso

    def station_id(self, iso):
        return f"{self.source_code}_{iso}"


# ----------------------------------------------------------------------------------------------------------------------
# Collecte
# ----------------------------------------------------------------------------------------------------------------------
def daily_so_far(hourly, now_local):
    """Agrège les valeurs horaires déjà écoulées (heure locale <= ``now_local`` 'AAAA-MM-JJTHH:MM') par jour.
    Renvoie [[date, pluie mm, Tmin, Tmax, Tmoy, vent m/s], ...] (jours sans donnée ignorés)."""
    days = {}
    for t, temp, rain, wind in zip(hourly.get("time", []), hourly.get("temperature_2m", []),
                                   hourly.get("precipitation", []), hourly.get("wind_speed_10m", [])):
        if t > now_local or temp is None:
            continue
        days.setdefault(t[:10], []).append((temp, rain, wind))
    rows = []
    for day in sorted(days):
        values = days[day]
        temps = [v[0] for v in values]
        rains = [v[1] for v in values if v[1] is not None]
        winds = [v[2] for v in values if v[2] is not None]
        rows.append([day, round(sum(rains), 1) if rains else "", round(min(temps), 1), round(max(temps), 1),
                     round(sum(temps) / len(temps), 1), round(sum(winds) / len(winds), 1) if winds else ""])
    return rows


def fetch_capitals(spec, codes, url=None, timeout=60):
    """Un appel Open-Meteo pour toutes les capitales demandées ; renvoie (réponse brute, [enregistrement par capitale])."""
    codes = [c for c in codes if c in spec.capitals]
    query = urllib.parse.urlencode({
        "latitude": ",".join(str(spec.capitals[c][2]) for c in codes),
        "longitude": ",".join(str(spec.capitals[c][3]) for c in codes),
        "current": "temperature_2m", "hourly": "temperature_2m,precipitation,wind_speed_10m",
        "daily": "temperature_2m_max,temperature_2m_min", "wind_speed_unit": "ms", "timezone": "auto",
        "past_days": spec.history_days, "forecast_days": spec.forecast_days})
    content = http_get(f"{url or spec.url}?{query}", timeout)
    data = json.loads(content)
    data = data if isinstance(data, list) else [data]       # une seule capitale : objet, sinon liste
    run_at = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    records = []
    for iso, place in zip(codes, data):
        current = place.get("current") or {}
        daily = place.get("daily") or {}
        now_local = current.get("time") or ""
        today = now_local[:10]
        future = [(d, hi, lo) for d, hi, lo in zip(daily.get("time") or [], daily.get("temperature_2m_max") or [],
                                                   daily.get("temperature_2m_min") or []) if d > today and hi is not None and lo is not None]
        records.append({
            "country": iso, "run_at": run_at, "latitude": place.get("latitude"), "longitude": place.get("longitude"),
            "elevation": place.get("elevation"), "timezone": place.get("timezone"),
            "current_time": now_local, "current_temperature": current.get("temperature_2m"),
            "dates": [f[0] for f in future], "temperature_max": [f[1] for f in future], "temperature_min": [f[2] for f in future],
            "rows": daily_so_far(place.get("hourly") or {}, now_local) if now_local else []})
    return content, records


def collect(spec, codes, url, send, log):
    """Collecte toutes les capitales en un appel puis transmet une capitale à la fois via ``send(dict) -> statut``."""
    from country_flow import is_ok
    wanted = [c.strip() for c in str(codes).split(",") if c.strip()]
    unknown = [c for c in wanted if c not in spec.capitals]
    if unknown:
        log.Warning(f"{spec.prefix} : pays inconnus ignorés : {','.join(unknown)}")
    _, records = fetch_capitals(spec, wanted, url)
    sent = 0
    for record in records:
        try:
            if is_ok(send(record)):
                sent += 1
        except Exception as e:      # une capitale en échec n'empêche pas les suivantes
            log.Error(f"{spec.prefix} {record['country']} : {e}")
    log.Info(f"Flux {spec.prefix} terminé : {sent}/{len(records)} capitales transmises")
    return sent


# ----------------------------------------------------------------------------------------------------------------------
# Enregistrement : Meteo.Observation + Meteo.Temperature
# ----------------------------------------------------------------------------------------------------------------------
def _ensure_reference(spec, iso, record):
    """Pays, région et département « pays » (sauf ville déjà connue), ville et station. Renvoie (code ville, station)."""
    import iris
    import meteo_model
    capital, country = spec.capitals[iso][0], spec.capitals[iso][1]
    city_code, department, station = spec.city_code(iso), spec.department(iso), spec.station_id(iso)
    meteo_model.ensure_country(iso, country)
    if not meteo_model.exists("Meteo.Region", "RegionCode", iso) and not meteo_model.exists("Meteo.Department", "DepartmentCode", department):
        iris.sql.exec("INSERT INTO Meteo.Region (RegionCode, Name, Country) VALUES (?, ?, ?)", iso, country, iso)
    if not meteo_model.exists("Meteo.Department", "DepartmentCode", department):
        iris.sql.exec("INSERT INTO Meteo.Department (DepartmentCode, Name, Region) VALUES (?, ?, ?)", department, country, iso)
    if not meteo_model.exists("Meteo.City", "CityCode", city_code):
        iris.sql.exec("INSERT INTO Meteo.City (CityCode, Name, Department, Latitude, Longitude, Elevation, Timezone) VALUES (?, ?, ?, ?, ?, ?, ?)",
                      city_code, capital, department, num(record["latitude"]), num(record["longitude"]),
                      num(record["elevation"]), record["timezone"] or "")
    if not meteo_model.exists("Meteo.Station", "StationId", station):
        iris.sql.exec("INSERT INTO Meteo.Station (StationId, Source, Name, Country, Department, Latitude, Longitude, Elevation, City) "
                      "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                      station, spec.source_code, f"{capital} (Open-Meteo)", iso, department,
                      num(record["latitude"]), num(record["longitude"]), num(record["elevation"]), city_code)
    return city_code, station


def store_capital(spec, record, log):
    """Écrit une capitale. Renvoie (observations insérées, mises à jour, lignes de température)."""
    import iris
    import meteo_model
    meteo_model.require_model()
    meteo_model.seed_data_sources()
    iso = record["country"]
    city_code, station = _ensure_reference(spec, iso, record)
    inserted = updated = 0
    for day, precip, tmin, tmax, tavg, wind in record["rows"] or []:
        values = (num(precip), num(tmin), num(tmax), num(tavg), num(wind))
        if list(iris.sql.exec("SELECT 1 FROM Meteo.Observation WHERE Station = ? AND ObsDate = TO_DATE(?, 'YYYY-MM-DD')", station, day)):
            iris.sql.exec("UPDATE Meteo.Observation SET PrecipMm = ?, TempMin = ?, TempMax = ?, TempAvg = ?, WindAvg = ? "
                          "WHERE Station = ? AND ObsDate = TO_DATE(?, 'YYYY-MM-DD')", *values, station, day)
            updated += 1
        else:
            iris.sql.exec("INSERT INTO Meteo.Observation (PrecipMm, TempMin, TempMax, TempAvg, WindAvg, Station, ObsDate) "
                          "VALUES (?, ?, ?, ?, ?, ?, TO_DATE(?, 'YYYY-MM-DD'))", *values, station, day)
            inserted += 1
    # Températures observées (Origin OBSERVATION) : idempotent par (RunAt, ville) ; la température courante est portée par la ligne du jour
    try:
        iris.sql.exec("DELETE FROM Meteo.Temperature WHERE RunAt = ? AND City = ?", record["run_at"], city_code)
    except Exception as e:
        if str(e):          # un DELETE qui ne supprime aucune ligne lève une SQLError sans message (SQLCODE 100)
            raise
    today = (record["current_time"] or "")[:10]
    rows = 0
    for day, _precip, t_min, t_max, _avg, _wind in record["rows"] or []:
        is_today = day == today
        iris.sql.exec("INSERT INTO Meteo.Temperature (RunAt, Origin, City, ForecastDate, TempMax, TempMin, TempMean, CurrentTemp, CurrentTime) "
                      "VALUES (?, 'OBSERVATION', ?, TO_DATE(?, 'YYYY-MM-DD'), ?, ?, ?, ?, ?)",
                      record["run_at"], city_code, day, num(t_max), num(t_min), round((t_max + t_min) / 2, 2),
                      num(record["current_temperature"]) if is_today else "", record["current_time"] if is_today else "")
        rows += 1
    for day, t_max, t_min in zip(record.get("dates") or [], record.get("temperature_max") or [], record.get("temperature_min") or []):
        iris.sql.exec("INSERT INTO Meteo.Temperature (RunAt, Origin, City, ForecastDate, TempMax, TempMin, TempMean) "
                      "VALUES (?, 'FORECAST', ?, TO_DATE(?, 'YYYY-MM-DD'), ?, ?, ?)",
                      record["run_at"], city_code, day, num(t_max), num(t_min), round((t_max + t_min) / 2, 2))
        rows += 1
    return inserted, updated, rows
