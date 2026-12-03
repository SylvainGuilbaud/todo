"""Flux « United States » de la production TodoMeteo (package IRIS ``TodoUsa``) — FICHIER GÉNÉRÉ par scripts/new-country.py.

Classes minces : toute la logique (collecte, archivage, enregistrement) est dans pyprod/country_flow.py et les paramètres du pays
dans pyprod/countries.py (``COUNTRIES["US"]``). Ne pas y ajouter de logique : la modifier dans country_flow.py profite à tous les pays.

    UsaAdapter ──▶ UsaBS ──sync──▶ UsaBP ──sync──▶ UsaStoreBO ──▶ Meteo.Station + Meteo.Observation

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

iris_package_name = "TodoUsa"

SPEC = COUNTRIES["US"]


class UsaBatch(JsonSerialize):
    """Observations quotidiennes nouvelles d'une ville (United States)."""
    city = Column(index=True)
    source_file = Column()
    rows = None             # [[station, nom, lat, lon, alt, date, PRECTOTCORR, T2M_MIN, T2M_MAX, T2M, WS2M], ...]


class UsaResult(JsonSerialize):
    city = Column()
    inserted = Column(datatype="int")
    new_stations = Column(datatype="int")
    skipped = Column(datatype="int")


class UsaAdapter(InboundAdapter):
    """Une requête par ville, depuis le lendemain de la dernière observation connue : un message par ville (voir country_flow.collect)."""

    # valeurs littérales : pyprod lit les valeurs par défaut dans le source, sans évaluer de constante (régénérées par new-country.py)
    cities: str = IRISProperty("NYC,LAX,CHI,HOU,PHX,SEA,DEN,MIA,ATL,ANC",
                               description="Villes à charger (codes séparés par des virgules : voir pyprod/countries.py)", settings="Usa")
    api_url: str = IRISProperty("https://power.larc.nasa.gov/api/temporal/daily/point", description="API de la source de données", settings="Usa")
    archive_dir: str = IRISProperty("/data/usa/archive",
                                    description="Dossier d'archivage des réponses téléchargées (volume ./data) ; vide : pas d'archivage",
                                    settings="Usa")
    history_days: int = IRISProperty(60, description="Profondeur du premier chargement (jours)", settings="Usa")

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
            IRISLog.Error(f"UsaAdapter.OnTask : {e}")
            return Status.ERROR(f"UsaAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


class UsaBS(BusinessService):
    ADAPTER = IRISParameter("TodoUsa.UsaAdapter")

    target_config_names = IRISProperty(
        description="Processus qui traite chaque lot d'observations (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnProcessInput(self, input):
        try:
            batch = UsaBatch(city=input["city"], source_file=input["source_file"], rows=input["rows"])
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), batch)
            return status
        except Exception as e:
            IRISLog.Error(f"UsaBS.OnProcessInput : {e}")
            return Status.ERROR(f"UsaBS.OnProcessInput : {e}")


class UsaBP(BusinessProcess):
    target_config_names = IRISProperty(
        description="Opération d'enregistrement des observations (le portail en trace le lien)",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )
    store_target = IRISProperty(
        description="Opération d'enregistrement dans Meteo.Observation",
        settings="Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}",
    )

    def OnRequest(self, request):
        empty = UsaResult(city=request.city, inserted=0, new_stations=0, skipped=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            if not flow.is_ok(status) or result is None:
                return status, empty
            return status, result
        except Exception as e:
            IRISLog.Error(f"UsaBP.OnRequest ({request.city}) : {e}")
            return Status.ERROR(f"UsaBP.OnRequest : {e}"), empty


class UsaStoreBO(BusinessOperation):
    """Écrit les observations dans ``Meteo.Observation`` (et les stations nouvelles dans ``Meteo.Station``)."""

    MessageMap = {"TodoUsa.UsaBatch": "store"}

    def store(self, request):
        city = request.city
        try:
            inserted, skipped, new_stations = flow.store_rows(SPEC, request.rows, IRISLog)
            IRISLog.Info(f"Observations Usa {city} : {inserted} insérées, {skipped} déjà présentes, {new_stations} nouvelles stations")
            return Status.OK(), UsaResult(city=city, inserted=inserted, new_stations=new_stations, skipped=skipped)
        except Exception as e:
            IRISLog.Error(f"UsaStoreBO.store ({city}) : {e}")
            return Status.ERROR(f"UsaStoreBO.store : {e}"), None
