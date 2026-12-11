"""Flux « qualité de l'air » et « épidémiologie » de la production TodoMeteo (package IRIS ``TodoSante``).

Classes minces : toute la logique (téléchargement, agrégation, archivage, enregistrement) est dans pyprod/sante_flow.py, partagée avec le
chargement massif des historiques (pyprod/sante_load.py, scripts/load-sante.sh). Ne pas y ajouter de logique.

    GeodairAdapter ─▶ GeodairBS ──sync──▶ GeodairBP ──sync──▶ GeodairStoreBO ─▶ Air.Station, Air.Pollutant, Air.DailyMeasure
    AtmoAdapter    ─▶ AtmoBS    ──sync──▶ AtmoBP    ──sync──▶ AtmoStoreBO    ─▶ Air.AtmoDaily
    SpfAdapter     ─▶ SpfBS     ──sync──▶ SpfBP     ──sync──▶ SpfStoreBO     ─▶ Epi.WeeklyActivity

Chaque opération termine par ``Sante.Cross.RefreshWeeks`` (dans sante_flow) : le croisement ``Sante.AirEpiWeek`` et le cube ``SanteAirEpi`` sont à jour
dès qu'une donnée arrive. Les éléments sont déclarés dans la production ``TodoMeteo.MeteoProduction`` (pyprod/TodoProduction.py) ; les noms sont dans
pyprod/meteo_names.py. Les cadences et fenêtres sont dans ``MeteoConfig`` (TodoProduction.py).
"""
from datetime import date

import sante_flow as flow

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

iris_package_name = "TodoSante"

TARGET_SELECTOR = "Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}"


# ======================================================================================================================
# 1. Geod'air : concentrations de polluants par station et par jour
# ======================================================================================================================
class GeodairBatch(JsonSerialize):
    """Valeurs journalières d'un jour (toutes les stations)."""
    day = Column(index=True)
    rows = None             # [[site, polluant, 'AAAA-MM-JJ', moyenne, maximum, heures valides], ...]
    stations = None         # {site: [nom, organisme, code zas, zas, implantation, influence]}
    units = None            # {polluant: unité}


class GeodairResult(JsonSerialize):
    day = Column()
    inserted = Column(datatype="int")
    new_stations = Column(datatype="int")


class GeodairAdapter(InboundAdapter):
    """Un message par jour manquant : du dernier jour chargé (moins 2 jours de révision) jusqu'à hier (voir sante_flow.collect_geodair)."""

    # valeurs littérales : pyprod lit les valeurs par défaut dans le source, sans évaluer de constante
    archive_dir: str = IRISProperty("/data/air/archive/geodair",
                                    description="Dossier d'archivage des fichiers téléchargés, en gzip (volume ./data) ; vide : pas d'archivage",
                                    settings="Geodair")
    history_days: int = IRISProperty(30, description="Profondeur du premier chargement (jours) si la table est vide ; l'historique complet se charge avec scripts/load-sante.sh",
                                     settings="Geodair")
    max_days: int = IRISProperty(15, description="Nombre maximal de jours transmis par passage (rattrapage progressif)", settings="Geodair")

    def _wait_for_call_interval(self):
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    def OnTask(self):
        try:
            flow.collect_geodair(self.archive_dir, self.history_days, self.max_days, self.business_host_process_input, IRISLog)
        except Exception as e:
            IRISLog.Error(f"GeodairAdapter.OnTask : {e}")
            return Status.ERROR(f"GeodairAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


class GeodairBS(BusinessService):
    ADAPTER = IRISParameter("TodoSante.GeodairAdapter")

    target_config_names = IRISProperty(description="Processus qui traite chaque jour de mesures (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            batch = GeodairBatch(day=input["day"], rows=input["rows"], stations=input["stations"], units=input["units"])
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), batch)
            return status
        except Exception as e:
            IRISLog.Error(f"GeodairBS.OnProcessInput : {e}")
            return Status.ERROR(f"GeodairBS.OnProcessInput : {e}")


class GeodairBP(BusinessProcess):
    target_config_names = IRISProperty(description="Opération d'enregistrement des mesures (le portail en trace le lien)", settings=TARGET_SELECTOR)
    store_target = IRISProperty(description="Opération d'enregistrement dans Air.DailyMeasure", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        empty = GeodairResult(day=request.day, inserted=0, new_stations=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            if not flow.is_ok(status) or result is None:
                return status, empty
            return status, result
        except Exception as e:
            IRISLog.Error(f"GeodairBP.OnRequest ({request.day}) : {e}")
            return Status.ERROR(f"GeodairBP.OnRequest : {e}"), empty


class GeodairStoreBO(BusinessOperation):
    """Écrit les valeurs journalières dans ``Air.DailyMeasure`` (stations et polluants nouveaux dans ``Air.Station`` / ``Air.Pollutant``)."""

    MessageMap = {"TodoSante.GeodairBatch": "store"}

    def store(self, request):
        day = request.day
        try:
            inserted, new_stations = flow.store_geodair(date.fromisoformat(day), request.rows, request.stations, request.units, IRISLog)
            IRISLog.Info(f"Geod'air {day} : {inserted} valeurs journalières écrites, {new_stations} nouvelles stations")
            return Status.OK(), GeodairResult(day=day, inserted=inserted, new_stations=new_stations)
        except Exception as e:
            IRISLog.Error(f"GeodairStoreBO.store ({day}) : {e}")
            return Status.ERROR(f"GeodairStoreBO.store : {e}"), None


# ======================================================================================================================
# 2. Indice ATMO : un jour, tous les départements
# ======================================================================================================================
class AtmoBatch(JsonSerialize):
    """Indice ATMO d'un jour, agrégé par département."""
    day = Column(index=True)
    rows = None             # [[dép., 'AAAA-MM-JJ', communes, indice moyen, max, dégradées, % dégradées, NO2, O3, PM10, PM2.5, SO2], ...]


class AtmoResult(JsonSerialize):
    day = Column()
    inserted = Column(datatype="int")
    skipped = Column(datatype="int")


class AtmoAdapter(InboundAdapter):
    """Un message par jour manquant : du dernier jour chargé (moins 2 jours de révision) jusqu'à aujourd'hui (voir sante_flow.collect_atmo)."""

    archive_dir: str = IRISProperty("/data/air/archive/atmo",
                                    description="Dossier d'archivage des réponses téléchargées, en gzip (volume ./data) ; vide : pas d'archivage",
                                    settings="Atmo")
    history_days: int = IRISProperty(30, description="Profondeur du premier chargement (jours) si la table est vide ; l'historique complet se charge avec scripts/load-sante.sh",
                                     settings="Atmo")
    max_days: int = IRISProperty(15, description="Nombre maximal de jours transmis par passage (rattrapage progressif)", settings="Atmo")

    def _wait_for_call_interval(self):
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    def OnTask(self):
        try:
            flow.collect_atmo(self.archive_dir, self.history_days, self.max_days, self.business_host_process_input, IRISLog)
        except Exception as e:
            IRISLog.Error(f"AtmoAdapter.OnTask : {e}")
            return Status.ERROR(f"AtmoAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


class AtmoBS(BusinessService):
    ADAPTER = IRISParameter("TodoSante.AtmoAdapter")

    target_config_names = IRISProperty(description="Processus qui traite chaque jour d'indice ATMO (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            batch = AtmoBatch(day=input["day"], rows=input["rows"])
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), batch)
            return status
        except Exception as e:
            IRISLog.Error(f"AtmoBS.OnProcessInput : {e}")
            return Status.ERROR(f"AtmoBS.OnProcessInput : {e}")


class AtmoBP(BusinessProcess):
    target_config_names = IRISProperty(description="Opération d'enregistrement de l'indice ATMO (le portail en trace le lien)", settings=TARGET_SELECTOR)
    store_target = IRISProperty(description="Opération d'enregistrement dans Air.AtmoDaily", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        empty = AtmoResult(day=request.day, inserted=0, skipped=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            if not flow.is_ok(status) or result is None:
                return status, empty
            return status, result
        except Exception as e:
            IRISLog.Error(f"AtmoBP.OnRequest ({request.day}) : {e}")
            return Status.ERROR(f"AtmoBP.OnRequest : {e}"), empty


class AtmoStoreBO(BusinessOperation):
    """Écrit l'indice ATMO par département dans ``Air.AtmoDaily``."""

    MessageMap = {"TodoSante.AtmoBatch": "store"}

    def store(self, request):
        day = request.day
        try:
            inserted, skipped = flow.store_atmo(date.fromisoformat(day), request.rows, IRISLog)
            IRISLog.Info(f"ATMO {day} : {inserted} départements écrits, {skipped} ignorés")
            return Status.OK(), AtmoResult(day=day, inserted=inserted, skipped=skipped)
        except Exception as e:
            IRISLog.Error(f"AtmoStoreBO.store ({day}) : {e}")
            return Status.ERROR(f"AtmoStoreBO.store : {e}"), None


# ======================================================================================================================
# 3. Santé publique France : urgences et SOS Médecins par département et semaine
# ======================================================================================================================
class SpfBatch(JsonSerialize):
    """Semaines récentes d'une pathologie (tous départements et classes d'âge)."""
    pathology = Column(index=True)
    rows = None             # [[dép., 'AAAA-MM-JJ' (lundi), semaine, classe d'âge, taux urgences, taux hospitalisations, taux SOS], ...]


class SpfResult(JsonSerialize):
    pathology = Column()
    inserted = Column(datatype="int")
    skipped = Column(datatype="int")


class SpfAdapter(InboundAdapter):
    """Un message par pathologie : les semaines depuis la dernière chargée (moins 4 semaines de révision), tout l'historique si la table est vide."""

    # liste littérale (voir flow.PATHOLOGIES) : la production n'évalue pas de constante
    pathologies: str = IRISProperty("ASTHME,BRONCHITE,PNEUMOPATHIE,IRA,GRIPPE,COVID19,BRONCHIOLITE,ALLERGIE,ORL,GASTRO",
                                    description="Pathologies à suivre (codes séparés par des virgules : voir sante_flow.PATHOLOGIES)", settings="Spf")
    archive_dir: str = IRISProperty("/data/epi/archive",
                                    description="Dossier d'archivage des exports téléchargés, en gzip (volume ./data) ; vide : pas d'archivage",
                                    settings="Spf")

    def _wait_for_call_interval(self):
        try:
            self.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
        except Exception as e:
            IRISLog.Warning(f"CallInterval non appliqué : {e}")

    def OnTask(self):
        try:
            flow.collect_spf(self.pathologies, self.archive_dir, self.business_host_process_input, IRISLog)
        except Exception as e:
            IRISLog.Error(f"SpfAdapter.OnTask : {e}")
            return Status.ERROR(f"SpfAdapter.OnTask : {e}")
        finally:
            self._wait_for_call_interval()
        return Status.OK()


class SpfBS(BusinessService):
    ADAPTER = IRISParameter("TodoSante.SpfAdapter")

    target_config_names = IRISProperty(description="Processus qui traite chaque lot hebdomadaire (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            batch = SpfBatch(pathology=input["pathology"], rows=input["rows"])
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), batch)
            return status
        except Exception as e:
            IRISLog.Error(f"SpfBS.OnProcessInput : {e}")
            return Status.ERROR(f"SpfBS.OnProcessInput : {e}")


class SpfBP(BusinessProcess):
    target_config_names = IRISProperty(description="Opération d'enregistrement des données hebdomadaires (le portail en trace le lien)", settings=TARGET_SELECTOR)
    store_target = IRISProperty(description="Opération d'enregistrement dans Epi.WeeklyActivity", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        empty = SpfResult(pathology=request.pathology, inserted=0, skipped=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            if not flow.is_ok(status) or result is None:
                return status, empty
            return status, result
        except Exception as e:
            IRISLog.Error(f"SpfBP.OnRequest ({request.pathology}) : {e}")
            return Status.ERROR(f"SpfBP.OnRequest : {e}"), empty


class SpfStoreBO(BusinessOperation):
    """Écrit l'activité hebdomadaire dans ``Epi.WeeklyActivity``."""

    MessageMap = {"TodoSante.SpfBatch": "store"}

    def store(self, request):
        pathology = request.pathology
        try:
            inserted, skipped = flow.store_odisse(pathology, request.rows, IRISLog)
            IRISLog.Info(f"SPF {pathology} : {inserted} lignes écrites, {skipped} ignorées")
            return Status.OK(), SpfResult(pathology=pathology, inserted=inserted, skipped=skipped)
        except Exception as e:
            IRISLog.Error(f"SpfStoreBO.store ({pathology}) : {e}")
            return Status.ERROR(f"SpfStoreBO.store : {e}"), None
