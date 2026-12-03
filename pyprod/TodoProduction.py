"""Définition de la production « TodoMeteo.MeteoProduction » (intersystems_pyprod) : éléments, cadences, fenêtres horaires et cibles.

Ce fichier ne contient AUCUNE classe d'hôte : les services, processus et opérations sont dans pyprod/TodoMeteo.py (flux températures
Open-Meteo et observations Météo-France) et pyprod/Todo<Pays>.py (un fichier généré par pays de pyprod/countries.py, logique dans
pyprod/country_flow.py). Une seule production pouvant tourner par namespace, tous les flux sont déclarés ici ; les noms d'éléments viennent de pyprod/meteo_names.py.

Pour changer un réglage : modifier ``MeteoConfig``, puis ``scripts/pyprod-load.sh`` et ``scripts/pyprod-director.sh update``.
Ordre de chargement (scripts/pyprod-load.sh) : fichiers pays, TodoMeteo.py, puis ce fichier (la production référence leurs classes).
"""
from meteo_names import BS_CITIES, BP_WEATHER, BO_GEOCODING, BO_FORECAST, BO_STORE, BS_MF, BP_OBS, BO_OBS
from countries import COUNTRIES
from capitals import CAPITAL_SETS

from intersystems_pyprod import (
    OperationItem,
    ProcessItem,
    Production,
    ServiceItem,
)

iris_package_name = "TodoMeteo"     # la production reste TodoMeteo.MeteoProduction

# ----------------------------------------------------------------------------------------------------------------------
# Configuration de la production : paramètres et éléments, séparés de la classe Production proprement dite
# ----------------------------------------------------------------------------------------------------------------------
class MeteoConfig:
    """Toute la configuration de la production TodoMeteo (cadences, tailles de pools, cibles, fenêtre horaire, éléments).
    ``MeteoProduction`` ne fait que la référencer : pour changer un réglage, modifier uniquement cette classe, puis
    ``scripts/pyprod-load.sh`` et ``scripts/pyprod-director.sh update``."""

    DESCRIPTION = "Températures des 100 plus grandes villes de France (Open-Meteo) -> tables IRIS Meteo.City / Meteo.Temperature"
    ACTOR_POOL_SIZE = 2

    # Flux 1 : températures Open-Meteo -> Meteo.Temperature
    COLLECT_INTERVAL_SECONDS = 3600         # une collecte par heure
    TOP_CITIES = 100                        # 100 plus grandes villes de France (population)
    FORECAST_DAYS = 7

    # Flux 2 : observations Météo-France -> Meteo.Observation
    # Une fois par jour, dans la fenêtre 07:00-07:30 (heure du container) : une exécution, puis arrêt jusqu'au lendemain.
    # CallInterval > fenêtre : l'adaptateur ne repasse pas avant la fermeture. Les jours manqués sont rattrapés au passage suivant.
    MF_CALL_INTERVAL_SECONDS = 3600
    MF_DEPARTMENTS = "75,13,69,33,59,67,06,44"
    MF_SCHEDULE = "START:*-*-*T07:00:00,STOP:*-*-*T07:30:00"

    # Flux pays : un jeu BS / BP / BO par entrée de COUNTRIES (pyprod/countries.py) ; fenêtre horaire et villes propres à chaque pays
    COUNTRIES = COUNTRIES
    # Ensembles de capitales (pyprod/capitals.py) : un seul appel Open-Meteo par collecte, alimente Meteo.Observation ET Meteo.Temperature
    CAPITAL_SETS = CAPITAL_SETS

    @classmethod
    def services(cls):
        return [
            ServiceItem(
                "TodoMeteo.CityBS", "TodoMeteo.CityBS",
                host_settings={"TargetConfigNames": BP_WEATHER},
                adapter_settings={"CallInterval": cls.COLLECT_INTERVAL_SECONDS, "TopN": cls.TOP_CITIES},
                comment="Émet les 100 plus grandes villes (par population) à chaque collecte",
            ),
            ServiceItem(
                BS_MF, BS_MF,
                host_settings={"TargetConfigNames": BP_OBS},
                adapter_settings={"CallInterval": cls.MF_CALL_INTERVAL_SECONDS, "departments": cls.MF_DEPARTMENTS},
                schedule=cls.MF_SCHEDULE,
                comment="Observations quotidiennes Météo-France -> Meteo.Observation (complète les fichiers chargés au départ)",
            ),
        ] + [
            ServiceItem(
                c.bs, c.bs,
                host_settings={"TargetConfigNames": c.bp},
                adapter_settings={"CallInterval": c.call_interval, "cities": c.default_cities},
                schedule=c.schedule,
                comment=c.description or f"Observations quotidiennes {c.name} ({c.source_label}) -> Meteo.Observation",
            )
            for c in cls.COUNTRIES.values()
        ] + [
            ServiceItem(
                c.bs, c.bs,
                host_settings={"TargetConfigNames": c.bp},
                adapter_settings={"CallInterval": c.call_interval, "countries": c.default_codes},
                comment=c.description,
            )
            for c in cls.CAPITAL_SETS.values()
        ]

    @classmethod
    def processes(cls):
        return [
            ProcessItem(
                "TodoMeteo.CityWeatherBP", "TodoMeteo.CityWeatherBP",
                host_settings={"GeocodingTarget": BO_GEOCODING, "ForecastTarget": BO_FORECAST, "StoreTarget": BO_STORE,
                               "TargetConfigNames": ",".join([BO_GEOCODING, BO_FORECAST, BO_STORE]), "ForecastDays": cls.FORECAST_DAYS},
                pool_size=0,
            ),
            ProcessItem(
                BP_OBS, BP_OBS,
                host_settings={"StoreTarget": BO_OBS, "TargetConfigNames": BO_OBS},
                pool_size=0,
            ),
        ] + [
            ProcessItem(c.bp, c.bp, host_settings={"StoreTarget": c.bo, "TargetConfigNames": c.bo}, pool_size=0)
            for c in cls.COUNTRIES.values()
        ] + [
            ProcessItem(c.bp, c.bp, host_settings={"StoreTarget": c.bo, "TargetConfigNames": c.bo}, pool_size=0)
            for c in cls.CAPITAL_SETS.values()
        ]

    @classmethod
    def operations(cls):
        return [
            # FailureTimeout=0 : pas de rejeu automatique du message (http_get_json fait déjà ses essais, et un quota
            # quotidien épuisé ne se règle pas par des essais répétés)
            OperationItem("TodoMeteo.GeocodingBO", "TodoMeteo.GeocodingBO", pool_size=1,
                          host_settings={"FailureTimeout": 0}),
            OperationItem("TodoMeteo.ForecastBO", "TodoMeteo.ForecastBO", pool_size=1,
                          host_settings={"FailureTimeout": 0}),
            OperationItem("TodoMeteo.TemperatureStoreBO", "TodoMeteo.TemperatureStoreBO", pool_size=1,
                          comment="Écrit dans les tables SQL Meteo.City et Meteo.Temperature"),
            OperationItem(BO_OBS, BO_OBS, pool_size=1, comment="Écrit dans les tables SQL Meteo.Observation et Meteo.Station"),
        ] + [
            OperationItem(c.bo, c.bo, pool_size=1, comment=f"Écrit les observations {c.name} dans Meteo.Observation et Meteo.Station")
            for c in cls.COUNTRIES.values()
        ] + [
            OperationItem(c.bo, c.bo, pool_size=1, host_settings={"FailureTimeout": 0},
                          comment=f"Écrit les capitales {c.name} dans Meteo.Observation et Meteo.Temperature")
            for c in cls.CAPITAL_SETS.values()
        ]


# ----------------------------------------------------------------------------------------------------------------------
# Production
# ----------------------------------------------------------------------------------------------------------------------
class MeteoProduction(Production):
    description = MeteoConfig.DESCRIPTION
    actor_pool_size = MeteoConfig.ACTOR_POOL_SIZE

    services = MeteoConfig.services()
    processes = MeteoConfig.processes()
    operations = MeteoConfig.operations()
