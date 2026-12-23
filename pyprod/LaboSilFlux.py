"""Flux de l'application SIL (biologie générale) : package IRIS ``LaboSilFlux``, production ``LaboSilFlux.LaboSilProduction`` dans le namespace LABOSIL.

Classes minces : toute la logique est dans pyprod/labo_sil_flow.py (et labo_hl7.py pour HL7 v2) ; les écritures dans Labo.SIL.Service (ObjectScript).

    DpiBS | PrescripteurBS | UrgencesBS  (HL7 ORM^O01, une instance de DemandeBS par source) ──▶ DemandeBP ──▶ DemandeStoreBO ─▶ Labo.SIL.Demande
    ChimieBS | HematoBS | ImmunoBS | SousTraitantBS  (HL7 ORU^R01, ResultatBS) ──▶ ResultatBP ──▶ ResultatStoreBO ─▶ Labo.SIL.Resultat
                                      └─ résultat critique ou sous-traitant ──async──▶ ValidationBP ──▶ « Validation biologique » (workflow) ──▶ ResultatStoreBO
    ActiviteBS (cadence)  ──▶ ActiviteBP ──▶ ActiviteBO ─▶ statuts des demandes (prélevée, reçue, en analyse, validée, rendue)
    ApiBS (appelé par LaboSil.API.REST)  ──▶ DemandeBP | ResultatBP | décisions de validation

Toute activité, simulée ou non, est un message de la production : visible dans le Visual Trace. Les étapes d'une demande sont émises dans la session
du message qui l'a créée (le parcours complet se lit dans une seule trace).
"""
import json
import time

import labo_hl7 as hl7
import labo_sil_flow as flow
from labo_sil_names import SOURCES_DEMANDE, TYPE_AUTOMATE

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

iris_package_name = "LaboSilFlux"

TARGET_SELECTOR = "Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}"


def wait_for_call_interval(adapter):
    try:
        adapter.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
    except Exception as e:
        IRISLog.Warning(f"CallInterval non appliqué : {e}")


# les colonnes numériques non renseignées ne doivent pas rester des références Python : valeurs par défaut explicites
def _defaut(cls, **defauts):
    def fabrique(**kw):
        d = dict(defauts)
        d.update(kw)
        return cls(**d)
    return fabrique


# ======================================================================================================================
# Messages
# ======================================================================================================================
class DemandeMsg(JsonSerialize):
    """Demande d'analyses reçue (issue d'un ORM^O01 ou de l'API)."""
    patient = Column(index=True)         # IPP
    prescripteur = Column()              # identifiant du médecin
    origine = Column()                   # CONSULTATION | HOSPITALISATION | URGENCES | VILLE
    priorite = Column()
    examens = None                       # liste de codes (LOINC)
    source = Column()                    # DPI | PRESCRIPTEUR | URGENCES | API
    origine_flux = Column()              # SIMULATION | API | HL7
    description = None                   # lisibilité de la trace
    hl7 = None                           # message d'origine


class DemandeResult(JsonSerialize):
    ok = Column(datatype="int")
    demande = Column(datatype="int")
    numero = Column()
    examens = Column(datatype="int")
    erreur = None


class ResultatMsg(JsonSerialize):
    """Résultat d'un examen (issu d'un ORU^R01 ou de l'API)."""
    numero = Column(index=True)          # numéro de la demande
    examen = Column()                    # code de l'examen
    valeur = Column(datatype="float")
    unite = None
    automate = Column()
    origine = Column()                   # AUTOMATE | SOUS_TRAITANT | MANUEL
    origine_flux = Column()
    description = None
    hl7 = None


class ResultatResult(JsonSerialize):
    ok = Column(datatype="int")
    resultat = Column(datatype="int")
    interpretation = Column()
    critique = Column(datatype="int")
    valide = Column(datatype="int")
    erreur = None
    description = None


class DecisionMsg(JsonSerialize):
    """Décision d'un biologiste sur un résultat en attente de validation."""
    resultat = Column(datatype="int", index=True)
    action = Column()                    # Valider | Refaire | Rejeter
    utilisateur = None


class StatutMsg(JsonSerialize):
    demande = Column(datatype="int", index=True)
    de = Column()
    vers = Column()
    numero = None
    description = None


class StatutResult(JsonSerialize):
    avance = Column(datatype="int")
    statut = Column()
    description = None


demande_result = _defaut(DemandeResult, ok=0, demande=0, numero="", examens=0, erreur="")
resultat_result = _defaut(ResultatResult, ok=0, resultat=0, interpretation="", critique=0, valide=0, erreur="", description="")
statut_result = _defaut(StatutResult, avance=0, statut="", description="")


# ======================================================================================================================
# 1. Demandes : DPI, prescripteurs, urgences (HL7 ORM^O01)
# ======================================================================================================================
class DemandeAdapter(InboundAdapter):
    """Émet des ORM^O01 simulés à la cadence ``par_minute`` (fois la charge globale)."""
    par_minute: float = IRISProperty(2.0, description="Demandes par minute à charge 1", settings="Demandes")
    origine: str = IRISProperty("", description="Origine imposée (URGENCES, VILLE) ; vide = tirée au hasard", settings="Demandes")
    emetteur: str = IRISProperty("DPI", description="Application émettrice (MSH-3)", settings="Demandes")

    _reste = 0.0
    _dernier = None

    def OnTask(self):
        try:
            now = time.monotonic()
            secondes = (now - self._dernier) if self._dernier else 0.0
            self._dernier = now
            n, self._reste = flow.nombre_a_emettre(float(self.par_minute), secondes, self._reste)
            self._reste = min(self._reste, 1.0)
            for _ in range(n):
                if not flow.autoriser("message"):
                    break
                texte = flow.demande_simulee(self.emetteur, self.origine or None)
                if texte:
                    self.business_host_process_input({"hl7": texte, "source": self.emetteur})
        except Exception as e:
            IRISLog.Error(f"DemandeAdapter.OnTask : {e}")
            return Status.ERROR(f"DemandeAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class DemandeBS(BusinessService):
    """Service d'entrée des demandes (une instance par source). Lit le ORM^O01 et le transmet à DemandeBP."""
    ADAPTER = IRISParameter("LaboSilFlux.DemandeAdapter")
    target_config_names = IRISProperty(description="Processus de traitement des demandes", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            d = hl7.lire_orm(input["hl7"])
            source = input.get("source") or d["emetteur"]
            # le message circule tel quel (EnsLib.HL7.Message, type 2.5:ORM_O01) : segments lisibles dans la Visual Trace
            msg = flow.message_hl7(input["hl7"], "2.5:ORM_O01")
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), msg,
                                       description=f"Demande {d['priorite']} de {source} : patient {d['patient']}, {len(d['examens'])} examen(s) ({d['origine']})")
            return status
        except Exception as e:
            IRISLog.Error(f"DemandeBS.OnProcessInput : {e}")
            return Status.ERROR(f"DemandeBS.OnProcessInput : {e}")


class DemandeBP(BusinessProcess):
    store_target = IRISProperty(description="Opération d'enregistrement des demandes", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Opération d'enregistrement (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        vide = demande_result(ok=0, demande=0, examens=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            return (status, result if result is not None else vide)
        except Exception as e:
            IRISLog.Error(f"DemandeBP.OnRequest : {e}")
            return Status.ERROR(f"DemandeBP.OnRequest : {e}"), vide


class DemandeStoreBO(BusinessOperation):
    """Crée la demande dans Labo.SIL.Demande (Labo.SIL.Service:CreerDemande)."""
    MessageMap = {"LaboSilFlux.DemandeMsg": "store", "EnsLib.HL7.Message": "store_hl7"}

    def store_hl7(self, request):
        """Prescription reçue en HL7 v2 (ORM^O01) : lue segment par segment (PID, PV1, OBR) puis enregistrée comme une demande."""
        try:
            d = hl7.lire_orm(flow.texte_hl7(request))
            return self._creer(d["patient"], d["prescripteur"], d["origine"], d["priorite"], d["examens"], d["emetteur"], "HL7")
        except Exception as e:
            IRISLog.Error(f"DemandeStoreBO.store_hl7 : {e}")
            return Status.ERROR(f"DemandeStoreBO.store_hl7 : {e}"), demande_result(ok=0, erreur=str(e))

    def store(self, request):
        return self._creer(request.patient, request.prescripteur, request.origine, request.priorite, request.examens or [], request.source, request.origine_flux)

    def _creer(self, patient, prescripteur, origine, priorite, examens, source, origine_flux):
        try:
            r = flow.service("CreerDemande", json.dumps({
                "patient": patient, "prescripteur": prescripteur, "origine": origine, "priorite": priorite,
                "examens": examens, "session": int(self.iris_host_object._SessionId or 0), "source": source, "origineFlux": origine_flux}))
            if not r.get("ok"):
                IRISLog.Warning(f"Demande rejetée : {r.get('erreur')}")
                return Status.ERROR(f"Demande rejetée : {r.get('erreur')}"), demande_result(ok=0, demande=0, examens=0, erreur=r.get("erreur"))
            IRISLog.Info(f"Demande {r['numero']} : {r['examens']} examen(s), priorité {r['priorite']}")
            return Status.OK(), demande_result(ok=1, demande=r["demande"], numero=r["numero"], examens=r["examens"])
        except Exception as e:
            IRISLog.Error(f"DemandeStoreBO.store : {e}")
            return Status.ERROR(f"DemandeStoreBO.store : {e}"), None


# ======================================================================================================================
# 2. Résultats : automates et sous-traitant (HL7 ORU^R01)
# ======================================================================================================================
class ResultatAdapter(InboundAdapter):
    """Émet des ORU^R01 pour les examens attendus des demandes en analyse, du type d'automate de l'instance."""
    par_minute: float = IRISProperty(2.0, description="Résultats par minute à charge 1", settings="Résultats")
    type_automate: str = IRISProperty("BIOCHIMIE", description="Type d'automate (BIOCHIMIE, HEMATO, IMMUNO, COAGULATION)", settings="Résultats")
    origine: str = IRISProperty("AUTOMATE", description="AUTOMATE ou SOUS_TRAITANT", settings="Résultats")

    _reste = 0.0
    _dernier = None

    def OnTask(self):
        try:
            now = time.monotonic()
            secondes = (now - self._dernier) if self._dernier else 0.0
            self._dernier = now
            n, self._reste = flow.nombre_a_emettre(float(self.par_minute), secondes, self._reste)
            self._reste = min(self._reste, 1.0)
            if n:
                attendus = flow.service("ExamensAttendus", self.type_automate, n)
                for a in attendus:
                    if not flow.autoriser("message"):
                        break
                    automate = flow.automate_au_hasard(self.type_automate)
                    texte = flow.resultat_simule(a, automate, automate or "AUTOMATE")
                    self.business_host_process_input({"hl7": texte, "origine": self.origine, "session": a["session"]})
        except Exception as e:
            IRISLog.Error(f"ResultatAdapter.OnTask : {e}")
            return Status.ERROR(f"ResultatAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class ResultatBS(BusinessService):
    """Service d'entrée des résultats : lit le ORU^R01, le transmet à ResultatBP dans la session de la demande (trace complète du parcours)."""
    ADAPTER = IRISParameter("LaboSilFlux.ResultatAdapter")
    target_config_names = IRISProperty(description="Processus de traitement des résultats", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        host = self.iris_host_object
        try:
            r = hl7.lire_oru(input["hl7"])
            msg = ResultatMsg(numero=r["numero"], examen=r["examen"], valeur=r["valeur"], unite=r["unite"], automate=r["automate"], origine=input.get("origine", "AUTOMATE"),
                              origine_flux="SIMULATION", hl7=input["hl7"].replace("\r", "\n"),
                              description=f"Résultat {r['examen']} = {r['valeur']} {r['unite']} (demande {r['numero']}, {r['automate']})")
            host._SessionId = str(input.get("session") or "")
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), msg)
            return status
        except Exception as e:
            IRISLog.Error(f"ResultatBS.OnProcessInput : {e}")
            return Status.ERROR(f"ResultatBS.OnProcessInput : {e}")
        finally:
            host._SessionId = ""


class ResultatBP(BusinessProcess):
    """Enregistre le résultat ; s'il est critique ou vient d'un sous-traitant, déclenche la validation biologique (asynchrone, même session)."""
    store_target = IRISProperty(description="Opération d'enregistrement des résultats", settings=TARGET_SELECTOR)
    validation_target = IRISProperty(description="Processus de validation biologique", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Opération d'enregistrement puis validation (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        vide = resultat_result(ok=0, resultat=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            if result is not None and result.ok and not result.valide:
                self.SendRequestAsync(self.validation_target, DecisionMsg(resultat=result.resultat, action="", utilisateur=result.description or ""),
                                      response_required=0, description="Résultat à valider par un biologiste")
            return (status, result if result is not None else vide)
        except Exception as e:
            IRISLog.Error(f"ResultatBP.OnRequest : {e}")
            return Status.ERROR(f"ResultatBP.OnRequest : {e}"), vide


class ResultatStoreBO(BusinessOperation):
    """Écrit le résultat (Labo.SIL.Service:AjouterResultat) et applique les décisions de validation (DecisionResultat)."""
    MessageMap = {"LaboSilFlux.ResultatMsg": "store", "LaboSilFlux.DecisionMsg": "decider"}

    def store(self, request):
        try:
            r = flow.service("AjouterResultat", json.dumps({"numero": request.numero, "examen": request.examen, "valeur": request.valeur,
                                                            "automate": request.automate, "origine": request.origine}))
            if not r.get("ok"):
                IRISLog.Warning(f"Résultat rejeté : {r.get('erreur')}")
                return Status.ERROR(f"Résultat rejeté : {r.get('erreur')}"), resultat_result(ok=0, resultat=0, erreur=r.get("erreur"))
            texte = f"{r['code']} {r['examen']} = {r['valeur']} {r.get('unite', '')} (normes {r['min']}–{r['max']}) : {r['interpretation']}" + ("" if r["valide"] else " — à valider")
            return Status.OK(), resultat_result(ok=1, resultat=r["resultat"], interpretation=r["interpretation"], critique=r["critique"], valide=r["valide"], description=texte)
        except Exception as e:
            IRISLog.Error(f"ResultatStoreBO.store : {e}")
            return Status.ERROR(f"ResultatStoreBO.store : {e}"), None

    def decider(self, request):
        try:
            r = flow.service("DecisionResultat", int(request.resultat), request.action, request.utilisateur or "")
            if not r.get("ok"):
                return Status.ERROR(f"Décision rejetée : {r.get('erreur')}"), resultat_result(ok=0, resultat=request.resultat, erreur=r.get("erreur"))
            return Status.OK(), resultat_result(ok=1, resultat=request.resultat, valide=1 if request.action == "Valider" else 0, description=f"Décision : {request.action}")
        except Exception as e:
            IRISLog.Error(f"ResultatStoreBO.decider : {e}")
            return Status.ERROR(f"ResultatStoreBO.decider : {e}"), None


# ======================================================================================================================
# 3. Validation biologique : workflow IRIS (EnsLib.Workflow) pour les résultats critiques ou de sous-traitants
# ======================================================================================================================
class ValidationBP(BusinessProcess):
    """Processus à longue durée de vie : crée une tâche du rôle « Validation biologique » et reste suspendu jusqu'à la décision (GET/POST /validations de l'API SIL).
    La décision est ensuite enregistrée par ResultatStoreBO dans la même session."""
    workflow_target = IRISProperty(description="Opération de workflow (son nom est le rôle des valideurs)", settings=TARGET_SELECTOR)
    store_target = IRISProperty(description="Opération d'enregistrement des décisions", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Workflow puis enregistrement (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        try:
            tache = flow.creer_tache(request.resultat)
            status = self.SendRequestAsync(self.workflow_target, tache, response_required=1, completion_key="validation", description="Tâche de validation biologique")
            return status, resultat_result(ok=1, resultat=request.resultat)
        except Exception as e:
            IRISLog.Error(f"ValidationBP.OnRequest : {e}")
            return Status.ERROR(f"ValidationBP.OnRequest : {e}"), resultat_result(ok=0, resultat=0)

    def OnResponse(self, request, response, call_request, call_response, completion_key):
        try:
            action = str(call_response._Action) if call_response is not None else ""
            utilisateur = str(call_response._UserName) if call_response is not None else ""
            decision = {"Valider": "Valider", "Refaire": "Refaire"}.get(action, "Rejeter")
            status, _ = flow.sync_call(self, self.store_target, DecisionMsg(resultat=request.resultat, action=decision, utilisateur=utilisateur))
            IRISLog.Info(f"Résultat {request.resultat} : {decision} par {utilisateur or 'inconnu'}")
            return status
        except Exception as e:
            IRISLog.Error(f"ValidationBP.OnResponse : {e}")
            return Status.ERROR(f"ValidationBP.OnResponse : {e}")


# ======================================================================================================================
# 4. Activité : avancement des demandes (prélèvement, réception, analyse, validation, rendu)
# ======================================================================================================================
class ActiviteAdapter(InboundAdapter):
    def OnTask(self):
        try:
            if flow.actif():
                self.business_host_process_input({"run": time.strftime("%Y-%m-%d %H:%M:%S")})
        except Exception as e:
            IRISLog.Error(f"ActiviteAdapter.OnTask : {e}")
            return Status.ERROR(f"ActiviteAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class ActiviteBS(BusinessService):
    """Fait avancer les demandes d'une étape, chacune dans la session de son message de création : sa trace se complète à chaque étape."""
    ADAPTER = IRISParameter("LaboSilFlux.ActiviteAdapter")
    target_config_names = IRISProperty(description="Processus d'avancement", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        host = self.iris_host_object
        try:
            cible = self.target_config_names.split(",")[0].strip()
            for d in (flow.service("DemandesAAvancer", 3) if flow.actif() else []):
                if not flow.autoriser("message"):
                    break
                host._SessionId = str(d["session"]) if d["session"] else ""
                flow.sync_call(self, cible, StatutMsg(demande=d["demande"], de=d["de"], vers=""))
            return Status.OK()
        except Exception as e:
            IRISLog.Error(f"ActiviteBS.OnProcessInput : {e}")
            return Status.ERROR(f"ActiviteBS.OnProcessInput : {e}")
        finally:
            host._SessionId = ""


class ActiviteBP(BusinessProcess):
    store_target = IRISProperty(description="Opération d'avancement", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Opération d'avancement (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        vide = statut_result(avance=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            return (status, result if result is not None else vide)
        except Exception as e:
            IRISLog.Error(f"ActiviteBP.OnRequest : {e}")
            return Status.ERROR(f"ActiviteBP.OnRequest : {e}"), vide


class ActiviteBO(BusinessOperation):
    MessageMap = {"LaboSilFlux.StatutMsg": "avancer"}

    def avancer(self, request):
        try:
            r = flow.service("AvancerDemande", int(request.demande))
            if not r.get("ok"):
                return Status.ERROR(f"Avancement : {r.get('erreur')}"), None
            IRISLog.Info(f"Demande {r['numero']} : {r['de']} → {r['vers']}")
            return Status.OK(), statut_result(avance=r["avance"], statut=r["vers"], description=f"Demande {r['numero']} : {r['de']} → {r['vers']}")
        except Exception as e:
            IRISLog.Error(f"ActiviteBO.avancer : {e}")
            return Status.ERROR(f"ActiviteBO.avancer : {e}"), None


# ======================================================================================================================
# 5. API : point d'entrée de LaboSil.API.REST (écritures)
# ======================================================================================================================
class ApiBS(BusinessService):
    """Service sans adaptateur, appelé en synchrone par l'API REST. Entrée : JSON ``{"correlation", "action": "demande"|"resultat"|"decision", ...}`` ;
    le résultat est déposé par ``flow.resultat_api``. Un résultat critique part en validation biologique comme ceux des automates."""
    target_config_names = IRISProperty(description="DemandeBP, ResultatBP puis ValidationBP (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        correlation = None
        try:
            d = json.loads(input if isinstance(input, str) else input._ToJSON())
            correlation = d["correlation"]
            cibles = [c.strip() for c in self.target_config_names.split(",")]
            if d["action"] == "demande":
                msg = DemandeMsg(patient=d["patient"], prescripteur=d["prescripteur"], origine=d.get("origine") or "CONSULTATION", priorite=d.get("priorite") or "ROUTINE",
                                 examens=d["examens"], source="API", origine_flux="API",
                                 description=f"Demande par l'API : patient {d['patient']}, {len(d['examens'])} examen(s)")
                status, res = flow.sync_call(self, cibles[0], msg)
                flow.resultat_api(correlation, {"ok": bool(res and res.ok), "demande": res.demande if res else 0, "numero": res.numero if res else "",
                                                "examens": res.examens if res else 0, "erreur": res.erreur if res else "Échec du flux", "session": str(self.iris_host_object._SessionId)})
            elif d["action"] == "resultat":
                msg = ResultatMsg(numero=d["numero"], examen=d["examen"], valeur=float(d["valeur"]), unite=d.get("unite", ""), automate=d.get("automate", ""),
                                  origine=d.get("origine") or "MANUEL", origine_flux="API", description=f"Résultat par l'API : {d['examen']} = {d['valeur']} (demande {d['numero']})")
                status, res = flow.sync_call(self, cibles[1], msg)
                flow.resultat_api(correlation, {"ok": bool(res and res.ok), "resultat": res.resultat if res else 0, "interpretation": res.interpretation if res else "",
                                                "critique": res.critique if res else 0, "valide": res.valide if res else 0, "erreur": res.erreur if res else "Échec du flux",
                                                "session": str(self.iris_host_object._SessionId)})
            elif d["action"] == "hl7":
                texte = d["message"].replace("\\r", "\r").replace("\n", "\r")
                if "ORU^R01" in texte.split("\r")[0]:
                    r = hl7.lire_oru(texte)
                    msg = ResultatMsg(numero=r["numero"], examen=r["examen"], valeur=r["valeur"], unite=r["unite"], automate=r["automate"], origine="AUTOMATE", origine_flux="HL7",
                                      hl7=texte.replace("\r", "\n"), description=f"Résultat HL7 : {r['examen']} = {r['valeur']} (demande {r['numero']})")
                    status, res = flow.sync_call(self, cibles[1], msg)
                    flow.resultat_api(correlation, {"ok": bool(res and res.ok), "resultat": res.resultat if res else 0, "valide": res.valide if res else 0, "erreur": res.erreur if res else "Échec du flux",
                                                    "session": str(self.iris_host_object._SessionId), "ack": hl7.ack(texte, bool(res and res.ok))})
                else:
                    r = hl7.lire_orm(texte)
                    msg = flow.message_hl7(texte, "2.5:ORM_O01")
                    status, res = flow.sync_call(self, cibles[0], msg, description=f"Demande HL7 de {r['emetteur']} : patient {r['patient']}, {len(r['examens'])} examen(s)")
                    flow.resultat_api(correlation, {"ok": bool(res and res.ok), "demande": res.demande if res else 0, "numero": res.numero if res else "", "erreur": res.erreur if res else "Échec du flux",
                                                    "session": str(self.iris_host_object._SessionId), "ack": hl7.ack(texte, bool(res and res.ok))})
            else:
                flow.resultat_api(correlation, {"ok": False, "erreur": f"action inconnue : {d['action']}"})
                status = Status.OK()
            return status
        except Exception as e:
            IRISLog.Error(f"ApiBS.OnProcessInput : {e}")
            if correlation:
                flow.resultat_api(correlation, {"ok": False, "erreur": str(e)})
            return Status.ERROR(f"ApiBS.OnProcessInput : {e}")
