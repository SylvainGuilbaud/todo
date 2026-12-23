"""Flux de l'application microbiologie : package IRIS ``LaboMicroFlux``, production ``LaboMicroFlux.LaboMicroProduction`` dans le namespace LABOMICRO.

Classes minces : toute la logique est dans pyprod/labo_micro_flow.py (et labo_micro_hl7.py pour HL7 v2) ; les écritures dans Labo.Micro.Service (ObjectScript).

    SoinsBS | UrgencesBS | SilBS  (HL7 OML^O21, une instance de PrelevementBS par source) ──▶ CultureBP ──▶ CultureStoreBO ─▶ Labo.Micro.Culture
    IdentificationBS (poste d'identification, ORU^R01 « ORG ») ──▶ IdentificationBP ──▶ IdentificationStoreBO ─▶ germe de la culture
    AntibiogrammeBS (automate, ORU^R01 « ATB ») ──▶ AntibiogrammeBP ──▶ AntibiogrammeStoreBO ─▶ Labo.Micro.Antibiogramme (+ alerte de résistance)
                                      └─ alerte de résistance ──async──▶ ValidationBP ──▶ « Validation microbiologiste » (workflow) ──▶ AntibiogrammeStoreBO
    ActiviteBS (cadence)  ──▶ ActiviteBP ──▶ ActiviteBO ─▶ états des cultures (en culture, validée, rendue)
    ApiBS (appelé par LaboMicro.API.REST)  ──▶ CultureBP | IdentificationBP | AntibiogrammeBP | décisions de validation

Toute activité, simulée ou non, est un message de la production : visible dans le Visual Trace. Les étapes d'une culture sont émises dans la session
du message qui l'a créée (le parcours complet se lit dans une seule trace).
"""
import json
import time

import labo_micro_hl7 as hl7
import labo_micro_flow as flow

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

iris_package_name = "LaboMicroFlux"

TARGET_SELECTOR = "Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}"


def wait_for_call_interval(adapter):
    try:
        adapter.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
    except Exception as e:
        IRISLog.Warning(f"CallInterval non appliqué : {e}")


# ======================================================================================================================
# Messages
# ======================================================================================================================
class PrelevementMsg(JsonSerialize):
    """Prélèvement à mettre en culture (issu d'un OML^O21 ou de l'API)."""
    patient = Column(index=True)         # IPP
    prescripteur = Column()              # identifiant du médecin
    type_prelevement = Column()          # URINE | SANG | EXPECTORATION | PLAIE | LCR | SELLES
    source = Column()                    # SOINS | URGENCES | SIL | API
    origine_flux = Column()              # SIMULATION | API | HL7
    description = None
    hl7 = None


class IdentificationMsg(JsonSerialize):
    """Identification du germe d'une culture (germe vide = culture négative)."""
    numero = Column(index=True)          # numéro de la culture
    germe = Column()
    automate = Column()
    origine_flux = Column()
    description = None
    hl7 = None


class AntibiogrammeMsg(JsonSerialize):
    """Antibiogramme d'une culture positive."""
    numero = Column(index=True)
    lignes = None                        # liste de {antibiotique, classe, cmi, interpretation}
    automate = Column()
    origine_flux = Column()
    description = None
    hl7 = None


class DecisionMsg(JsonSerialize):
    """Décision d'un microbiologiste sur une alerte de résistance."""
    alerte = Column(datatype="int", index=True)
    action = Column()                    # Valider | Refaire | Rejeter
    utilisateur = None


class StatutMsg(JsonSerialize):
    culture = Column(datatype="int", index=True)
    de = Column()
    vers = Column()
    description = None


class MicroResult(JsonSerialize):
    """Réponse commune des opérations d'écriture."""
    ok = Column(datatype="int")
    ident = Column(datatype="int")       # identifiant de la culture ou de l'alerte
    numero = Column()
    a_valider = Column(datatype="int")   # 1 : une alerte attend la décision d'un microbiologiste
    alerte = Column(datatype="int")
    avance = Column(datatype="int")
    statut = Column()
    description = None
    erreur = None


def _defaut(cls, **defauts):
    def fabrique(**kw):
        d = dict(defauts)
        d.update(kw)
        return cls(**d)
    return fabrique


resultat = _defaut(MicroResult, ok=0, ident=0, numero="", a_valider=0, alerte=0, avance=0, statut="", description="", erreur="")


# ======================================================================================================================
# 1. Prélèvements : services de soins, urgences, SIL (HL7 OML^O21)
# ======================================================================================================================
class PrelevementAdapter(InboundAdapter):
    """Émet des OML^O21 simulés à la cadence ``par_minute`` (fois la charge globale)."""
    par_minute: float = IRISProperty(2.0, description="Prélèvements par minute à charge 1", settings="Prélèvements")
    origine: str = IRISProperty("", description="Origine imposée (URGENCES) ; vide = tirée au hasard", settings="Prélèvements")
    emetteur: str = IRISProperty("SOINS", description="Application émettrice (MSH-3)", settings="Prélèvements")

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
                texte = flow.prelevement_simule(self.emetteur, self.origine or None)
                if texte:
                    self.business_host_process_input({"hl7": texte, "source": self.emetteur})
        except Exception as e:
            IRISLog.Error(f"PrelevementAdapter.OnTask : {e}")
            return Status.ERROR(f"PrelevementAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class PrelevementBS(BusinessService):
    """Service d'entrée des prélèvements (une instance par source). Lit le OML^O21 et le transmet à CultureBP."""
    ADAPTER = IRISParameter("LaboMicroFlux.PrelevementAdapter")
    target_config_names = IRISProperty(description="Processus de traitement des prélèvements", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            d = hl7.lire_oml(input["hl7"])
            source = input.get("source") or d["emetteur"]
            msg = PrelevementMsg(patient=d["patient"], prescripteur=d["prescripteur"], type_prelevement=d["type"], source=source, origine_flux="SIMULATION",
                                 hl7=input["hl7"].replace("\r", "\n"), description=f"Prélèvement {d['type']} de {source} : patient {d['patient']}")
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), msg)
            return status
        except Exception as e:
            IRISLog.Error(f"PrelevementBS.OnProcessInput : {e}")
            return Status.ERROR(f"PrelevementBS.OnProcessInput : {e}")


class RelaisBP(BusinessProcess):
    """Processus d'écriture commun (une instance par étape) : appelle l'opération d'enregistrement ; si une alerte de résistance en résulte,
    déclenche la validation microbiologique (asynchrone, même session)."""
    store_target = IRISProperty(description="Opération d'enregistrement", settings=TARGET_SELECTOR)
    validation_target = IRISProperty(description="Processus de validation microbiologique (vide : aucune validation)", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Opération d'enregistrement puis validation (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        vide = resultat(ok=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            if result is not None and result.ok and result.a_valider and self.validation_target:
                self.SendRequestAsync(self.validation_target, DecisionMsg(alerte=result.alerte, action="", utilisateur=""), response_required=0,
                                      description="Alerte de résistance à confirmer par un microbiologiste")
            return (status, result if result is not None else vide)
        except Exception as e:
            IRISLog.Error(f"RelaisBP.OnRequest : {e}")
            return Status.ERROR(f"RelaisBP.OnRequest : {e}"), vide


class CultureStoreBO(BusinessOperation):
    """Crée la culture dans Labo.Micro.Culture (Labo.Micro.Service:CreerCulture)."""
    MessageMap = {"LaboMicroFlux.PrelevementMsg": "store"}

    def store(self, request):
        try:
            r = flow.service("CreerCulture", json.dumps({"patient": request.patient, "prescripteur": request.prescripteur, "type": request.type_prelevement,
                                                         "session": int(self.iris_host_object._SessionId or 0), "source": request.source, "origineFlux": request.origine_flux}))
            if not r.get("ok"):
                IRISLog.Warning(f"Prélèvement rejeté : {r.get('erreur')}")
                return Status.ERROR(f"Prélèvement rejeté : {r.get('erreur')}"), resultat(ok=0, erreur=r.get("erreur"))
            IRISLog.Info(f"Culture {r['numero']} : prélèvement {r['type']}")
            return Status.OK(), resultat(ok=1, ident=r["culture"], numero=r["numero"], description=f"Culture {r['numero']} ({r['type']})")
        except Exception as e:
            IRISLog.Error(f"CultureStoreBO.store : {e}")
            return Status.ERROR(f"CultureStoreBO.store : {e}"), None


# ======================================================================================================================
# 2. Identification et antibiogramme : poste d'identification et automate (HL7 ORU^R01)
# ======================================================================================================================
class AutomateAdapter(InboundAdapter):
    """Émet des ORU^R01 pour les cultures en attente de l'étape de l'instance : ``identification`` (cultures en cours) ou ``antibiogramme`` (germes identifiés)."""
    par_minute: float = IRISProperty(2.0, description="Résultats par minute à charge 1", settings="Résultats")
    etape: str = IRISProperty("identification", description="identification ou antibiogramme", settings="Résultats")
    automate: str = IRISProperty("MALDI-TOF", description="Instrument émetteur (OBX-17)", settings="Résultats")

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
                if self.etape == "identification":
                    attendus, fabrique = flow.service("CulturesAIdentifier", n), flow.identification_simulee
                else:
                    attendus, fabrique = flow.service("CulturesAAntibiogramme", n), flow.antibiogramme_simule
                for a in attendus:
                    if not flow.autoriser("message"):
                        break
                    self.business_host_process_input({"hl7": fabrique(a, self.automate, self.automate), "session": a["session"]})
        except Exception as e:
            IRISLog.Error(f"AutomateAdapter.OnTask : {e}")
            return Status.ERROR(f"AutomateAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class AutomateBS(BusinessService):
    """Service d'entrée des ORU^R01 (identification ou antibiogramme selon le message) : transmis au processus cible dans la session de la culture (trace complète du parcours)."""
    ADAPTER = IRISParameter("LaboMicroFlux.AutomateAdapter")
    target_config_names = IRISProperty(description="Processus de traitement des résultats de l'étape", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        host = self.iris_host_object
        try:
            r = hl7.lire_oru(input["hl7"])
            texte = input["hl7"].replace("\r", "\n")
            if r["type"] == "identification":
                msg = IdentificationMsg(numero=r["numero"], germe=r["germe"], automate=r["automate"], origine_flux="SIMULATION", hl7=texte,
                                        description=f"Culture {r['numero']} : {r['germe'] or 'négative'} ({r['automate']})")
            else:
                msg = AntibiogrammeMsg(numero=r["numero"], lignes=r["lignes"], automate=r["automate"], origine_flux="SIMULATION", hl7=texte,
                                       description=f"Antibiogramme de la culture {r['numero']} : {len(r['lignes'])} antibiotique(s) ({r['automate']})")
            host._SessionId = str(input.get("session") or "")
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), msg)
            return status
        except Exception as e:
            IRISLog.Error(f"AutomateBS.OnProcessInput : {e}")
            return Status.ERROR(f"AutomateBS.OnProcessInput : {e}")
        finally:
            host._SessionId = ""


class IdentificationStoreBO(BusinessOperation):
    """Enregistre le germe (Labo.Micro.Service:Identifier)."""
    MessageMap = {"LaboMicroFlux.IdentificationMsg": "store"}

    def store(self, request):
        try:
            r = flow.service("Identifier", json.dumps({"numero": request.numero, "germe": request.germe, "automate": request.automate}))
            if not r.get("ok"):
                IRISLog.Warning(f"Identification rejetée : {r.get('erreur')}")
                return Status.ERROR(f"Identification rejetée : {r.get('erreur')}"), resultat(ok=0, erreur=r.get("erreur"))
            texte = f"Culture {r['numero']} : {r['germe']} ({r['famille']})" if r["positive"] else f"Culture {r['numero']} : négative"
            return Status.OK(), resultat(ok=1, ident=r["culture"], numero=r["numero"], description=texte)
        except Exception as e:
            IRISLog.Error(f"IdentificationStoreBO.store : {e}")
            return Status.ERROR(f"IdentificationStoreBO.store : {e}"), None


class AntibiogrammeStoreBO(BusinessOperation):
    """Enregistre l'antibiogramme (Labo.Micro.Service:AjouterAntibiogramme) et applique les décisions de validation (DecisionAlerte)."""
    MessageMap = {"LaboMicroFlux.AntibiogrammeMsg": "store", "LaboMicroFlux.DecisionMsg": "decider"}

    def store(self, request):
        try:
            r = flow.service("AjouterAntibiogramme", json.dumps({"numero": request.numero, "lignes": request.lignes or []}))
            if not r.get("ok"):
                IRISLog.Warning(f"Antibiogramme rejeté : {r.get('erreur')}")
                return Status.ERROR(f"Antibiogramme rejeté : {r.get('erreur')}"), resultat(ok=0, erreur=r.get("erreur"))
            return Status.OK(), resultat(ok=1, ident=r["culture"], numero=r["numero"], a_valider=0 if r["valide"] else 1, alerte=r["alerte"], description=r["description"])
        except Exception as e:
            IRISLog.Error(f"AntibiogrammeStoreBO.store : {e}")
            return Status.ERROR(f"AntibiogrammeStoreBO.store : {e}"), None

    def decider(self, request):
        try:
            r = flow.service("DecisionAlerte", int(request.alerte), request.action, request.utilisateur or "")
            if not r.get("ok"):
                return Status.ERROR(f"Décision rejetée : {r.get('erreur')}"), resultat(ok=0, alerte=request.alerte, erreur=r.get("erreur"))
            return Status.OK(), resultat(ok=1, alerte=request.alerte, description=f"Décision : {request.action}")
        except Exception as e:
            IRISLog.Error(f"AntibiogrammeStoreBO.decider : {e}")
            return Status.ERROR(f"AntibiogrammeStoreBO.decider : {e}"), None


# ======================================================================================================================
# 3. Validation microbiologique : workflow IRIS (EnsLib.Workflow) pour les alertes de résistance
# ======================================================================================================================
class ValidationBP(BusinessProcess):
    """Processus à longue durée de vie : crée une tâche du rôle « Validation microbiologiste » et reste suspendu jusqu'à la décision (GET/POST /validations de l'API).
    La décision est ensuite enregistrée par AntibiogrammeStoreBO dans la même session."""
    workflow_target = IRISProperty(description="Opération de workflow (son nom est le rôle des valideurs)", settings=TARGET_SELECTOR)
    store_target = IRISProperty(description="Opération d'enregistrement des décisions", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Workflow puis enregistrement (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        try:
            tache = flow.creer_tache(request.alerte)
            status = self.SendRequestAsync(self.workflow_target, tache, response_required=1, completion_key="validation", description="Tâche de validation microbiologique")
            return status, resultat(ok=1, alerte=request.alerte)
        except Exception as e:
            IRISLog.Error(f"ValidationBP.OnRequest : {e}")
            return Status.ERROR(f"ValidationBP.OnRequest : {e}"), resultat(ok=0)

    def OnResponse(self, request, response, call_request, call_response, completion_key):
        try:
            action = str(call_response._Action) if call_response is not None else ""
            utilisateur = str(call_response._UserName) if call_response is not None else ""
            decision = {"Valider": "Valider", "Refaire": "Refaire"}.get(action, "Rejeter")
            status, _ = flow.sync_call(self, self.store_target, DecisionMsg(alerte=request.alerte, action=decision, utilisateur=utilisateur))
            IRISLog.Info(f"Alerte {request.alerte} : {decision} par {utilisateur or 'inconnu'}")
            return status
        except Exception as e:
            IRISLog.Error(f"ValidationBP.OnResponse : {e}")
            return Status.ERROR(f"ValidationBP.OnResponse : {e}")


# ======================================================================================================================
# 4. Activité : avancement des cultures (en culture, validée, rendue)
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
    """Fait avancer les cultures d'une étape, chacune dans la session de son message de création : sa trace se complète à chaque étape."""
    ADAPTER = IRISParameter("LaboMicroFlux.ActiviteAdapter")
    target_config_names = IRISProperty(description="Processus d'avancement", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        host = self.iris_host_object
        try:
            cible = self.target_config_names.split(",")[0].strip()
            for c in (flow.service("CulturesAAvancer", 3) if flow.actif() else []):
                if not flow.autoriser("message"):
                    break
                host._SessionId = str(c["session"]) if c["session"] else ""
                flow.sync_call(self, cible, StatutMsg(culture=c["culture"], de=c["de"], vers=""))
            return Status.OK()
        except Exception as e:
            IRISLog.Error(f"ActiviteBS.OnProcessInput : {e}")
            return Status.ERROR(f"ActiviteBS.OnProcessInput : {e}")
        finally:
            host._SessionId = ""


class ActiviteBO(BusinessOperation):
    MessageMap = {"LaboMicroFlux.StatutMsg": "avancer"}

    def avancer(self, request):
        try:
            r = flow.service("AvancerCulture", int(request.culture))
            if not r.get("ok"):
                return Status.ERROR(f"Avancement : {r.get('erreur')}"), None
            IRISLog.Info(f"Culture {r['numero']} : {r['de']} → {r['vers']}")
            return Status.OK(), resultat(ok=1, ident=r["culture"], numero=r["numero"], avance=r["avance"], statut=r["vers"], description=f"Culture {r['numero']} : {r['de']} → {r['vers']}")
        except Exception as e:
            IRISLog.Error(f"ActiviteBO.avancer : {e}")
            return Status.ERROR(f"ActiviteBO.avancer : {e}"), None


# ======================================================================================================================
# 5. API : point d'entrée de LaboMicro.API.REST (écritures)
# ======================================================================================================================
class ApiBS(BusinessService):
    """Service sans adaptateur, appelé en synchrone par l'API REST. Entrée : JSON ``{"correlation", "action": "culture"|"identification"|"antibiogramme"|"hl7", ...}`` ;
    le résultat est déposé par ``flow.resultat_api``. Une alerte de résistance part en validation microbiologique comme pour les automates."""
    target_config_names = IRISProperty(description="CultureBP, IdentificationBP, AntibiogrammeBP (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def _appeler(self, cible, msg, correlation, extra=None):
        status, res = flow.sync_call(self, cible, msg)
        out = {"ok": bool(res and res.ok), "ident": res.ident if res else 0, "numero": res.numero if res else "", "alerte": res.alerte if res else 0,
               "a_valider": res.a_valider if res else 0, "description": res.description if res else "", "erreur": res.erreur if res else "Échec du flux",
               "session": str(self.iris_host_object._SessionId)}
        out.update(extra or {})
        flow.resultat_api(correlation, out)
        return status

    def OnProcessInput(self, input):
        correlation = None
        try:
            d = json.loads(input if isinstance(input, str) else input._ToJSON())
            correlation = d["correlation"]
            cultures, identifications, antibiogrammes = [c.strip() for c in self.target_config_names.split(",")][:3]
            action = d["action"]
            if action == "culture":
                return self._appeler(cultures, PrelevementMsg(patient=d["patient"], prescripteur=d["prescripteur"], type_prelevement=d.get("type") or "URINE", source="API", origine_flux="API",
                                                              description=f"Prélèvement par l'API : patient {d['patient']}"), correlation)
            if action == "identification":
                return self._appeler(identifications, IdentificationMsg(numero=d["numero"], germe=d.get("germe", ""), automate=d.get("automate", ""), origine_flux="API",
                                                                        description=f"Identification par l'API : culture {d['numero']}"), correlation)
            if action == "antibiogramme":
                return self._appeler(antibiogrammes, AntibiogrammeMsg(numero=d["numero"], lignes=d["lignes"], automate=d.get("automate", ""), origine_flux="API",
                                                                      description=f"Antibiogramme par l'API : culture {d['numero']}"), correlation)
            if action == "hl7":
                texte = d["message"].replace("\\r", "\r").replace("\n", "\r")
                entete = texte.split("\r")[0]
                if "OML^O21" in entete:
                    r = hl7.lire_oml(texte)
                    msg, cible = PrelevementMsg(patient=r["patient"], prescripteur=r["prescripteur"], type_prelevement=r["type"], source=r["emetteur"], origine_flux="HL7",
                                                hl7=texte.replace("\r", "\n"), description=f"Prélèvement HL7 de {r['emetteur']} : patient {r['patient']}"), cultures
                else:
                    r = hl7.lire_oru(texte)
                    if r["type"] == "identification":
                        msg, cible = IdentificationMsg(numero=r["numero"], germe=r["germe"], automate=r["automate"], origine_flux="HL7", hl7=texte.replace("\r", "\n"),
                                                       description=f"Identification HL7 : culture {r['numero']}"), identifications
                    else:
                        msg, cible = AntibiogrammeMsg(numero=r["numero"], lignes=r["lignes"], automate=r["automate"], origine_flux="HL7", hl7=texte.replace("\r", "\n"),
                                                      description=f"Antibiogramme HL7 : culture {r['numero']}"), antibiogrammes
                status, res = flow.sync_call(self, cible, msg)
                ok = bool(res and res.ok)
                flow.resultat_api(correlation, {"ok": ok, "ident": res.ident if res else 0, "numero": res.numero if res else "", "a_valider": res.a_valider if res else 0,
                                                "erreur": res.erreur if res else "Échec du flux", "session": str(self.iris_host_object._SessionId), "ack": hl7.ack(texte, ok)})
                return status
            flow.resultat_api(correlation, {"ok": False, "erreur": f"action inconnue : {action}"})
            return Status.OK()
        except Exception as e:
            IRISLog.Error(f"ApiBS.OnProcessInput : {e}")
            if correlation:
                flow.resultat_api(correlation, {"ok": False, "erreur": str(e)})
            return Status.ERROR(f"ApiBS.OnProcessInput : {e}")
