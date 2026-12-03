"""Flux « capitales OCDE » de la production TodoMeteo (package IRIS ``TodoOecd``) — FICHIER GÉNÉRÉ par scripts/new-country.py.

Classes minces : toute la logique est dans pyprod/capitals_flow.py et l'ensemble dans pyprod/capitals.py (``CAPITAL_SETS["OECD"]``).

    OecdAdapter ──▶ OecdBS ──sync──▶ OecdBP ──sync──▶ OecdStoreBO ──▶ Meteo.Observation + Meteo.Temperature (Origin OBSERVATION)
"""
import capitals_flow as flow
from capitals import CAPITAL_SETS
from country_flow import is_ok, sync_call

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

iris_package_name = "TodoOecd"

SPEC = CAPITAL_SETS["OECD"]


class OecdRecord(JsonSerialize):
    """Une capitale : référentiel, température courante et observations par jour (heures écoulées)."""
    country = Column(index=True)
    run_at = Column()
    latitude = None
    longitude = None
    elevation = None
    timezone = None
    current_time = None
    current_temperature = None
    dates = None            # jours à venir (prévisions)
    temperature_max = None
    temperature_min = None
    rows = None             # [[date, pluie mm, Tmin, Tmax, Tmoy, vent m/s], ...]


class OecdResult(JsonSerialize):
    country = Column()
    inserted = Column(datatype="int")
    updated = Column(datatype="int")
    temperatures = Column(datatype="int")


class OecdAdapter(InboundAdapter):
    """Un appel Open-Meteo pour toutes les capitales, puis un message par capitale (voir capitals_flow.collect)."""

    # valeurs littérales : pyprod lit les valeurs par défaut dans le source, sans évaluer de constante (régénérées par new-country.py)
    countries: str = IRISProperty("AU,AT,BE,CA,CL,CO,CR,CZ,DK,EE,FI,FR,DE,GR,HU,IS,IE,IL,IT,JP,KR,LV,LT,LU,MX,NL,NZ,NO,PL,PT,SK,SI,ES,SE,CH,TR,GB,US",
                                  description="Pays à collecter (codes ISO séparés par des virgules : voir pyprod/capitals.py)", settings="Oecd")
    api_url: str = IRISProperty("https://api.open-meteo.com/v1/forecast", description="API Open-Meteo (prévisions et valeurs courantes)", settings="Oecd")

    def _wait_for_call_interval(self):
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    def OnTask(self):
        try:
            flow.collect(SPEC, self.countries, self.api_url, self.business_host_process_input, IRISLog)
        except Exception as e:
            IRISLog.Error(f"OecdAdapter.OnTask : {e}")
            return Status.ERROR(f"OecdAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


class OecdBS(BusinessService):
    ADAPTER = IRISParameter("TodoOecd.OecdAdapter")

    target_config_names = IRISProperty(
        description="Processus qui traite chaque capitale (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnProcessInput(self, input):
        try:
            status, _ = sync_call(self, self.target_config_names.split(",")[0].strip(), OecdRecord(**input))
            return status
        except Exception as e:
            IRISLog.Error(f"OecdBS.OnProcessInput : {e}")
            return Status.ERROR(f"OecdBS.OnProcessInput : {e}")


class OecdBP(BusinessProcess):
    target_config_names = IRISProperty(
        description="Opération d'enregistrement (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )
    store_target = IRISProperty(
        description="Opération d'enregistrement dans Meteo.Observation et Meteo.Temperature",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnRequest(self, request):
        empty = OecdResult(country=request.country, inserted=0, updated=0, temperatures=0)
        try:
            status, result = sync_call(self, self.store_target, request)
            if not is_ok(status) or result is None:
                return status, empty
            return status, result
        except Exception as e:
            IRISLog.Error(f"OecdBP.OnRequest ({request.country}) : {e}")
            return Status.ERROR(f"OecdBP.OnRequest : {e}"), empty


class OecdStoreBO(BusinessOperation):
    """Écrit Meteo.Observation (jour en cours mis à jour) et Meteo.Temperature (courante + jours observés en OBSERVATION, jours à venir en FORECAST) pour une capitale."""

    MessageMap = {"TodoOecd.OecdRecord": "store"}

    def store(self, request):
        country = request.country
        try:
            inserted, updated, temperatures = flow.store_capital(SPEC, {
                "country": country, "run_at": request.run_at, "latitude": request.latitude, "longitude": request.longitude,
                "elevation": request.elevation, "timezone": request.timezone, "current_time": request.current_time,
                "current_temperature": request.current_temperature, "dates": request.dates or [],
                "temperature_max": request.temperature_max or [], "temperature_min": request.temperature_min or [],
                "rows": request.rows or []}, IRISLog)
            IRISLog.Info(f"Oecd {country} : {inserted} observations insérées, {updated} mises à jour, {temperatures} températures")
            return Status.OK(), OecdResult(country=country, inserted=inserted, updated=updated, temperatures=temperatures)
        except Exception as e:
            IRISLog.Error(f"OecdStoreBO.store ({country}) : {e}")
            return Status.ERROR(f"OecdStoreBO.store : {e}"), None
