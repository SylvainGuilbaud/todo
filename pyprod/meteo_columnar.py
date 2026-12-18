"""Jumeaux à stockage colonne de Meteo.Observation / Meteo.Temperature (Meteo.ObservationCol / Meteo.TemperatureCol).

Les tables « Col » démontrent l'intérêt du stockage orienté colonne (notebook todo-stockage-colonne.ipynb). Elles sont
alimentées par les mêmes business operations que les tables d'origine : après chaque écriture dans Meteo.Observation ou
Meteo.Temperature, l'opération appelle ``sync_observation`` / ``sync_temperature`` qui recopient la ligne (upsert) ;
``load_all`` fait le chargement initial (scripts/load-columnar.sh). La table d'origine reste la référence : la copie en est déduite.
"""
OBS_COLUMNS = "Station, ObsDate, PrecipMm, TempMin, TempMax, TempAvg, WindAvg, Created"
# Colonnes de Meteo.ObservationCol : celles de Meteo.Observation + ObsYear (année de ObsDate, calculée à l'écriture)
OBS_TARGET = "Station, ObsDate, ObsYear, PrecipMm, TempMin, TempMax, TempAvg, WindAvg, Created"
OBS_SELECT = "Station, ObsDate, YEAR(ObsDate), PrecipMm, TempMin, TempMax, TempAvg, WindAvg, Created"
TEMP_COLUMNS = "RunAt, Origin, City, ForecastDate, TempMax, TempMin, TempMean, CurrentTemp, CurrentTime, Created"
# Colonnes de Meteo.TemperatureCol : celles de Meteo.Temperature + ForecastYear (année de ForecastDate, calculée à l'écriture)
TEMP_TARGET = "RunAt, Origin, City, ForecastDate, ForecastYear, TempMax, TempMin, TempMean, CurrentTemp, CurrentTime, Created"
TEMP_SELECT = "RunAt, Origin, City, ForecastDate, YEAR(ForecastDate), TempMax, TempMin, TempMean, CurrentTemp, CurrentTime, Created"


def _delete(sql, *params):
    """DELETE tolérant : une suppression sans ligne lève une SQLError sans message (SQLCODE 100)."""
    import iris
    try:
        iris.sql.exec(sql, *params)
    except Exception as e:
        if str(e):
            raise


def sync_observation(station, day):
    """Upsert de l'observation (station, jour 'AAAA-MM-JJ') dans Meteo.ObservationCol, à partir de Meteo.Observation."""
    import iris
    _delete("DELETE FROM Meteo.ObservationCol WHERE Station = ? AND ObsDate = TO_DATE(?, 'YYYY-MM-DD')", station, day)
    iris.sql.exec(f"INSERT INTO Meteo.ObservationCol ({OBS_TARGET}) SELECT {OBS_SELECT} FROM Meteo.Observation "
                  "WHERE Station = ? AND ObsDate = TO_DATE(?, 'YYYY-MM-DD')", station, day)


def sync_temperature(run_at, city):
    """Remplace les lignes (collecte, ville) de Meteo.TemperatureCol par celles de Meteo.Temperature (idempotent)."""
    import iris
    _delete("DELETE FROM Meteo.TemperatureCol WHERE RunAt = ? AND City = ?", run_at, city)
    iris.sql.exec(f"INSERT INTO Meteo.TemperatureCol ({TEMP_TARGET}) SELECT {TEMP_SELECT} FROM Meteo.Temperature "
                  "WHERE RunAt = ? AND City = ?", run_at, city)


def load_all(reset=True):
    """Chargement initial : copie toutes les lignes de Meteo.Observation et Meteo.Temperature. Renvoie (observations, températures)."""
    import iris
    for source, target, columns, select in (("Meteo.Observation", "Meteo.ObservationCol", OBS_TARGET, OBS_SELECT),
                                            ("Meteo.Temperature", "Meteo.TemperatureCol", TEMP_TARGET, TEMP_SELECT)):
        if reset:
            iris.sql.exec(f"TRUNCATE TABLE {target}")
        iris.sql.exec(f"INSERT %NOCHECK %NOTRIGGER INTO {target} ({columns}) SELECT {select} FROM {source}")
    return tuple(list(iris.sql.exec(f"SELECT COUNT(*) FROM {t}"))[0][0] for t in ("Meteo.ObservationCol", "Meteo.TemperatureCol"))
