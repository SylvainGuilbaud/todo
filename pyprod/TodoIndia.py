"""Flux « India » de la production TodoMeteo (package IRIS ``TodoIndia``) — FICHIER GÉNÉRÉ par scripts/new-country.py.

Classes minces : toute la logique (collecte, archivage, enregistrement) est dans pyprod/country_flow.py et les paramètres du pays
dans pyprod/countries.py (``COUNTRIES["IN"]``). Ne pas y ajouter de logique : la modifier dans country_flow.py profite à tous les pays.

    IndiaAdapter ──▶ IndiaBS ──sync──▶ IndiaBP ──sync──▶ IndiaStoreBO ──▶ Meteo.Station + Meteo.Observation

Les éléments sont déclarés dans la production ``TodoMeteo.MeteoProduction`` (pyprod/TodoProduction.py), qui parcourt ``COUNTRIES``.
"""
import country_flow as flow
from countries import COUNTRIES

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

SPEC = COUNTRIES["IN"]


class IndiaBatch(JsonSerialize):
    """Observations quotidiennes nouvelles d'une ville (India)."""
    city = Column(index=True)
    source_file = Column()
    rows = None             # [[station, nom, lat, lon, alt, date, PRECTOTCORR, T2M_MIN, T2M_MAX, T2M, WS2M], ...]


class IndiaResult(JsonSerialize):
    city = Column()
    inserted = Column(datatype="int")
    new_stations = Column(datatype="int")
    skipped = Column(datatype="int")


class IndiaAdapter(InboundAdapter):
    """Une requête par ville, depuis le lendemain de la dernière observation connue : un message par ville (voir country_flow.collect)."""

    # valeurs littérales : pyprod lit les valeurs par défaut dans le source, sans évaluer de constante (régénérées par new-country.py)
    cities: str = IRISProperty("DEL,BOM,CCU,BLR,MAA,HYD,AMD,PNQ,JAI,LKO,NAG,PAT",
                               description="Villes à charger (codes séparés par des virgules : voir pyprod/countries.py)", settings="India")
    api_url: str = IRISProperty("https://power.larc.nasa.gov/api/temporal/daily/point", description="API de la source de données", settings="India")
    archive_dir: str = IRISProperty("/data/india/archive",
                                    description="Dossier d'archivage des réponses téléchargées (volume ./data) ; vide : pas d'archivage",
                                    settings="India")
    history_days: int = IRISProperty(60, description="Profondeur du premier chargement (jours)", settings="India")

    def _wait_for_call_interval(self):
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    def OnTask(self):
        try:
            flow.collect(SPEC, self.cities, self.api_url, self.archive_dir, self.history_days,
                         self.business_host_process_input, IRISLog)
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
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), batch)
            return status
        except Exception as e:
            IRISLog.Error(f"IndiaBS.OnProcessInput : {e}")
            return Status.ERROR(f"IndiaBS.OnProcessInput : {e}")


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
        empty = IndiaResult(city=request.city, inserted=0, new_stations=0, skipped=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            if not flow.is_ok(status) or result is None:
                return status, empty
            return status, result
        except Exception as e:
            IRISLog.Error(f"IndiaBP.OnRequest ({request.city}) : {e}")
            return Status.ERROR(f"IndiaBP.OnRequest : {e}"), empty


class IndiaStoreBO(BusinessOperation):
    """Écrit les observations dans ``Meteo.Observation`` (et les stations nouvelles dans ``Meteo.Station``)."""

    MessageMap = {"TodoIndia.IndiaBatch": "store"}

    def store(self, request):
        city = request.city
        try:
            inserted, skipped, new_stations = flow.store_rows(SPEC, request.rows, IRISLog)
            IRISLog.Info(f"Observations India {city} : {inserted} insérées, {skipped} déjà présentes, {new_stations} nouvelles stations")
            return Status.OK(), IndiaResult(city=city, inserted=inserted, new_stations=new_stations, skipped=skipped)
        except Exception as e:
            IRISLog.Error(f"IndiaStoreBO.store ({city}) : {e}")
            return Status.ERROR(f"IndiaStoreBO.store : {e}"), None
