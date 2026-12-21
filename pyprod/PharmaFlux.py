"""Flux du distributeur pharmaceutique (package IRIS ``PharmaFlux``, production ``PharmaFlux.PharmaProduction`` dans le namespace PHARMA).

Classes minces : toute la logique est dans pyprod/pharma_flow.py. Ne pas y ajouter de logique.

    PortailBS | MobileBS | EdiBS | TelephoneBS   (une instance de CommandeBS par canal, CommandeAdapter)
        ──sync──▶ CommandeBP ──sync──▶ CommandeStoreBO ─▶ Pharma.Commande, Pharma.LigneCommande   (cube PharmaVentes)
    LogistiqueBS (LogistiqueAdapter) ──▶ LogistiqueBP ──▶ LogistiqueBO ─▶ statuts des commandes + sorties de stock
    ReceptionBS  (ReceptionAdapter)  ──▶ ReceptionBP  ──▶ ReceptionStoreBO ─▶ Pharma.MouvementStock, Pharma.StockCourant   (cube PharmaStocks)

Chaque écriture met les cubes à jour en temps réel (triggers, Pharma.CubeSync). Les éléments sont déclarés dans pyprod/PharmaProduction.py ;
cadences et tailles de pools sont dans ``PharmaConfig``. Charge globale : ``Pharma.Sim.Control:Configurer`` (scripts/pharma-sim.sh).
"""
import json
import time

import pharma_flow as flow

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

iris_package_name = "PharmaFlux"

TARGET_SELECTOR = "Cible:selector?context={Ens.ContextSearch/ProductionItems?targets=1&productionName=@productionId}"


def wait_for_call_interval(adapter):
    """Après chaque passage, l'adaptateur attend CallInterval (sinon il repasserait aussitôt)."""
    try:
        adapter.iris_host_object.BusinessHost._WaitForNextCallInterval = 1
    except Exception as e:
        IRISLog.Warning(f"CallInterval non appliqué : {e}")


# ======================================================================================================================
# 1. Commandes des pharmacies, par canal
# ======================================================================================================================
class CommandeMsg(JsonSerialize):
    """Une commande reçue : la pharmacie et le canal ; le panier est composé à l'enregistrement (stock de l'agence)."""
    pharmacie = Column(datatype="int", index=True)
    canal = Column(index=True)
    motifs = None           # motifs de validation humaine (liste de textes) : renseigné seulement pour une commande complexe
    panier = Column()       # le même panier en JSON (texte) : propriété lisible par un processus BPL (qui ne lit pas les attributs sérialisés ci-dessous)
    pharmacie_nom = None    # lisibilité de la trace : nom de la pharmacie, montant HT estimé et lignes détaillées (produit, nom, quantité, prix) de la commande
    montant_estime = None
    description = None      # texte de synthèse des produits commandés (démo : lisible dans le Visual Trace sans ouvrir les lignes)
    demandeur = None        # localisation : par qui (pharmacie, ville, département, région) et pour qui (agence qui traite la commande)
    destinataire = None
    pharmacie_ville = None
    pharmacie_departement = None
    pharmacie_region = None
    groupement = None
    agence = None
    agence_region = None
    lignes = None           # panier explicite [{"produit": ID, "quantite": N}, ...] (commande passée par l'API) ; absent pour les commandes simulées


class CommandeResult(JsonSerialize):
    commande = Column(datatype="int")
    lignes = Column(datatype="int")


class CommandeAdapter(InboundAdapter):
    """Émet, à chaque passage, les commandes arrivées depuis le précédent à la cadence ``cmd_per_min`` (fois la charge globale)."""

    canal: str = IRISProperty("Portail", description="Canal de commande (Portail, Mobile, EDI, Téléphone)", settings="Commandes")
    cmd_per_min: int = IRISProperty(10, description="Commandes par minute, à charge 1 (Pharma.Sim.Control:Configurer)", settings="Commandes")

    _reste = 0.0
    _dernier = None

    def OnTask(self):
        try:
            now = time.monotonic()
            secondes = (now - self._dernier) if self._dernier else 0.0
            self._dernier = now
            n, self._reste = flow.nombre_a_emettre(self.cmd_per_min, secondes, self._reste)
            self._reste = min(self._reste, 1.0)
            for _ in range(n):
                if not flow.autoriser("message"):
                    break           # simulation arrêtée, ou pas plus d'un message toutes les 5 secondes
                pharmacie = flow.pharmacie_au_hasard()
                if pharmacie is not None:
                    self.business_host_process_input({"pharmacie": pharmacie, "canal": self.canal})
        except Exception as e:
            IRISLog.Error(f"CommandeAdapter.OnTask : {e}")
            return Status.ERROR(f"CommandeAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class CommandeBS(BusinessService):
    """Service d'entrée d'un canal de commande (une instance par canal dans la production)."""
    ADAPTER = IRISParameter("PharmaFlux.CommandeAdapter")

    target_config_names = IRISProperty(description="Processus qui traite chaque commande (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            lignes = input.get("lignes") or flow.composer_panier(input["pharmacie"])
            if not lignes:
                return Status.OK()          # aucun produit disponible dans l'agence : pas de commande
            nom, montant = flow.resume_commande(input["pharmacie"], lignes)
            message = CommandeMsg(pharmacie=input["pharmacie"], canal=input["canal"], lignes=lignes, panier=json.dumps(lignes, ensure_ascii=False), pharmacie_nom=nom, description=flow.texte_commande(lignes), montant_estime=montant, **flow.lieux_pharmacie(input["pharmacie"]))
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), message)
            return status
        except Exception as e:
            IRISLog.Error(f"CommandeBS.OnProcessInput : {e}")
            return Status.ERROR(f"CommandeBS.OnProcessInput : {e}")


class CommandeBP(BusinessProcess):
    store_target = IRISProperty(description="Opération d'enregistrement des commandes", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Opération d'enregistrement (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        vide = CommandeResult(commande=0, lignes=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            return (status, result if result is not None else vide)
        except Exception as e:
            IRISLog.Error(f"CommandeBP.OnRequest : {e}")
            return Status.ERROR(f"CommandeBP.OnRequest : {e}"), vide


class CommandeStoreBO(BusinessOperation):
    """Enregistre la commande dans ``Pharma.Commande`` / ``Pharma.LigneCommande`` ; le cube PharmaVentes est mis à jour par les triggers."""

    MessageMap = {"PharmaFlux.CommandeMsg": "store"}

    def store(self, request):
        try:
            commande, lignes = flow.creer_commande(request.pharmacie, request.canal, request.lignes or (json.loads(request.panier) if request.panier else None),
                                                    session=int(self.iris_host_object._SessionId))
            if commande is None:
                IRISLog.Warning(f"Commande {request.canal} de la pharmacie {request.pharmacie} : aucun produit disponible")
                return Status.OK(), CommandeResult(commande=0, lignes=0)
            return Status.OK(), CommandeResult(commande=commande, lignes=lignes)
        except Exception as e:
            IRISLog.Error(f"CommandeStoreBO.store : {e}")
            return Status.ERROR(f"CommandeStoreBO.store : {e}"), None


# ======================================================================================================================
# 2. Logistique : préparation, expédition (sortie de stock), livraison
# ======================================================================================================================
class LogistiqueTick(JsonSerialize):
    """Top de la logistique (conservé pour compatibilité) : fait avancer toutes les commandes dues en un seul message."""
    run = Column()


class StatutMsg(JsonSerialize):
    """Changement d'état d'une commande : envoyé dans la session de son message de commande initial, pour que le Visual Trace se complète à chaque étape."""
    commande = Column(datatype="int", index=True)
    de = Column()       # statut actuel
    vers = Column()     # statut visé
    # localisation (préparée : où / pour qui ; expédiée : à partir d'où / vers où ; livrée : depuis où / où), dans le corps JSON du message
    etape = None
    description = None
    lieu_depart = None
    lieu_arrivee = None
    agence = None
    agence_region = None
    pharmacie = None
    pharmacie_ville = None
    pharmacie_departement = None
    pharmacie_region = None
    canal = None


class LogistiqueResult(JsonSerialize):
    avances = Column(datatype="int")
    statut = Column()
    description = None      # localisation de l'étape franchie (voir StatutMsg)


class LogistiqueAdapter(InboundAdapter):
    def OnTask(self):
        try:
            if flow.actif():
                self.business_host_process_input({"run": time.strftime("%Y-%m-%d %H:%M:%S")})
        except Exception as e:
            IRISLog.Error(f"LogistiqueAdapter.OnTask : {e}")
            return Status.ERROR(f"LogistiqueAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class LogistiqueBS(BusinessService):
    ADAPTER = IRISParameter("PharmaFlux.LogistiqueAdapter")

    target_config_names = IRISProperty(description="Processus logistique (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            cible = self.target_config_names.split(",")[0].strip()
            host = self.iris_host_object
            for c in (flow.commandes_a_avancer() if flow.actif() else []):
                # le message part dans la session du message de commande initial (celle qui a créé la commande) : sa trace se complète d'un état à l'autre ;
                # sans session connue (historique), une nouvelle trace est ouverte
                host._SessionId = str(c["session"]) if c["session"] else ""
                flow.sync_call(self, cible, StatutMsg(commande=c["commande"], de=c["de"], vers=c["vers"], **flow.lieux_statut(c["commande"], c["vers"])))
            host._SessionId = ""
            return Status.OK()
        except Exception as e:
            IRISLog.Error(f"LogistiqueBS.OnProcessInput : {e}")
            return Status.ERROR(f"LogistiqueBS.OnProcessInput : {e}")


class LogistiqueBP(BusinessProcess):
    store_target = IRISProperty(description="Opération logistique", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Opération logistique (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        vide = LogistiqueResult(avances=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            return (status, result if result is not None else vide)
        except Exception as e:
            IRISLog.Error(f"LogistiqueBP.OnRequest : {e}")
            return Status.ERROR(f"LogistiqueBP.OnRequest : {e}"), vide


class LogistiqueBO(BusinessOperation):
    """Fait avancer les commandes (statuts, sorties de stock à l'expédition) : le cube PharmaVentes suit à chaque changement de statut."""

    MessageMap = {"PharmaFlux.LogistiqueTick": "avancer", "PharmaFlux.StatutMsg": "avancer_commande"}

    def avancer_commande(self, request):
        try:
            statut = flow.avancer_commande(request.commande)
            lieux = flow.lieux_statut(request.commande, statut)
            IRISLog.Info(f"Commande {request.commande} : {request.de} → {statut} · {lieux.get('description', '')}")
            return Status.OK(), LogistiqueResult(avances=1, statut=statut, description=lieux.get("description"))
        except Exception as e:
            IRISLog.Error(f"LogistiqueBO.avancer_commande : {e}")
            return Status.ERROR(f"LogistiqueBO.avancer_commande : {e}"), None

    def avancer(self, request):
        try:
            return Status.OK(), LogistiqueResult(avances=flow.avancer_commandes())
        except Exception as e:
            IRISLog.Error(f"LogistiqueBO.avancer : {e}")
            return Status.ERROR(f"LogistiqueBO.avancer : {e}"), None


# ======================================================================================================================
# 3. Stocks : réceptions fournisseurs quand un stock passe sous son seuil
# ======================================================================================================================
class ReceptionMsg(JsonSerialize):
    """Livraison d'un laboratoire attendue pour une référence et une agence."""
    produit = Column(datatype="int", index=True)
    entrepot = Column(datatype="int")
    quantite = Column(datatype="int")
    # lisibilité de la trace : pourquoi, quoi, où (attributs sérialisés dans le corps JSON du message, comme CommandeMsg)
    motif = None            # raison du réapprovisionnement (stock, seuil, cible)
    declencheur = None
    description = None      # synthèse : « 1177 × Produit (Laboratoire) → Agence »
    produit_nom = None
    dci = None
    cip13 = None
    forme = None
    laboratoire = None
    prix_fabricant = None
    chaine_du_froid = None
    valeur_estimee = None
    agence = None
    region = None
    stock_avant = None
    seuil = None
    cible = None


class ReceptionResult(JsonSerialize):
    mouvement = Column(datatype="int")
    resume = None           # « Mouvement n°… : +N boîtes (lot …), stock porté à … »
    quantite_recue = None
    lot = None
    peremption = None
    valeur = None
    date_heure = None
    stock_apres = None
    seuil = None
    cible = None
    sous_le_seuil = None


class ReceptionAdapter(InboundAdapter):
    """Détecte les stocks sous le seuil de réapprovisionnement et émet une livraison par référence (au plus ``max_par_passage``)."""

    max_par_passage: int = IRISProperty(5, description="Nombre maximal de références réapprovisionnées par passage", settings="Stocks")

    def OnTask(self):
        try:
            for produit, entrepot, quantite in flow.stocks_bas(self.max_par_passage):
                if not flow.autoriser("message"):
                    break
                self.business_host_process_input({"produit": produit, "entrepot": entrepot, "quantite": quantite})
        except Exception as e:
            IRISLog.Error(f"ReceptionAdapter.OnTask : {e}")
            return Status.ERROR(f"ReceptionAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class ReceptionBS(BusinessService):
    ADAPTER = IRISParameter("PharmaFlux.ReceptionAdapter")

    target_config_names = IRISProperty(description="Processus de réception (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            message = ReceptionMsg(produit=input["produit"], entrepot=input["entrepot"], quantite=input["quantite"],
                                   **flow.detail_reception(input["produit"], input["entrepot"], input["quantite"]))
            status, _ = flow.sync_call(self, self.target_config_names.split(",")[0].strip(), message)
            return status
        except Exception as e:
            IRISLog.Error(f"ReceptionBS.OnProcessInput : {e}")
            return Status.ERROR(f"ReceptionBS.OnProcessInput : {e}")


class ReceptionBP(BusinessProcess):
    store_target = IRISProperty(description="Opération d'enregistrement des réceptions", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Opération d'enregistrement (le portail en trace le lien)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        vide = ReceptionResult(mouvement=0)
        try:
            status, result = flow.sync_call(self, self.store_target, request)
            return (status, result if result is not None else vide)
        except Exception as e:
            IRISLog.Error(f"ReceptionBP.OnRequest : {e}")
            return Status.ERROR(f"ReceptionBP.OnRequest : {e}"), vide


class ReceptionStoreBO(BusinessOperation):
    """Enregistre la réception (lot, péremption) dans ``Pharma.MouvementStock`` et met le stock courant à jour ; le cube PharmaStocks suit."""

    MessageMap = {"PharmaFlux.ReceptionMsg": "store"}

    def store(self, request):
        try:
            mouvement = flow.receptionner(request.produit, request.entrepot, request.quantite, session=self.iris_host_object._SessionId)
            return Status.OK(), ReceptionResult(mouvement=mouvement, **flow.resultat_reception(mouvement))
        except Exception as e:
            IRISLog.Error(f"ReceptionStoreBO.store : {e}")
            return Status.ERROR(f"ReceptionStoreBO.store : {e}"), None


# ======================================================================================================================
# 4. API : point d'entrée des appels des portails (Pharma.API.REST) vers les flux
# ======================================================================================================================
class ApiBS(BusinessService):
    """Service sans adaptateur, appelé en synchrone par l'API REST (``Ens.Director.CreateBusinessService`` puis ``ProcessInput``). Deux chemins :

    * commande ordinaire : CommandeBP puis CommandeStoreBO en synchrone, comme celles des services de canal (la réponse porte l'identifiant de commande) ;
    * commande complexe (montant élevé, médicament onéreux, chaîne du froid, produit en tension) : envoyée en asynchrone à ValidationBP, qui crée une tâche de
      workflow pour un valideur et attend sa décision ; la réponse de l'API est immédiate (« En validation ») avec le numéro de session de la trace.

    Entrée : JSON ``{"correlation": ..., "action": "commande", "pharmacie": ID, "canal": ..., "lignes": [...]}`` ; le résultat est déposé par ``flow.resultat_api``."""

    target_config_names = IRISProperty(description="Processus de commande puis processus de validation (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        correlation = None
        try:
            demande = json.loads(input if isinstance(input, str) else input._ToJSON())
            correlation = demande["correlation"]
            if demande["action"] != "commande":
                flow.resultat_api(correlation, {"ok": False, "erreur": f"action inconnue : {demande['action']}"})
                return Status.OK()
            cibles = [c.strip() for c in self.target_config_names.split(",")]
            lignes = flow.enrichir(demande.get("lignes"))
            motifs, montant = flow.analyser_commande(demande["pharmacie"], lignes) if len(cibles) > 1 else ([], 0.0)
            circuit = demande.get("circuit")
            if circuit == "bpl" and len(cibles) > 2:
                # circuit forcé par l'appelant : même un panier sans motif passe par le processus BPL (démonstration)
                motifs = motifs or ["Circuit à deux niveaux demandé"]
            if motifs and len(cibles) > 2 and (circuit == "bpl" or (circuit != "pyprod" and montant > flow.SEUIL_DEUX_NIVEAUX)):
                # processus BPL (graphique) : pharmacien responsable puis direction commerciale
                status = self.SendRequestAsync(cibles[2], flow.creer_demande_bpl(demande["pharmacie"], demande["canal"], lignes, motifs, montant),
                                               description="Commande à valider (BPL, deux niveaux)")
                session = str(self.iris_host_object._SessionId)
                flow.resultat_api(correlation, {"ok": True, "enValidation": True, "motifs": motifs, "session": session, "circuit": "BPL", "niveaux": 2 if montant > flow.SEUIL_DEUX_NIVEAUX else 1, "montant": round(montant, 2)})
                return status
            if motifs:
                nom, estime = flow.resume_commande(demande["pharmacie"], lignes)
                message = CommandeMsg(pharmacie=demande["pharmacie"], canal=demande["canal"], lignes=lignes, panier=json.dumps(lignes, ensure_ascii=False), motifs=motifs, pharmacie_nom=nom, description=flow.texte_commande(lignes), montant_estime=estime)
                status = self.SendRequestAsync(cibles[1], message, description="Commande à valider (workflow)")
                session = str(self.iris_host_object._SessionId)
                flow.resultat_api(correlation, {"ok": True, "enValidation": True, "motifs": motifs, "session": session, "circuit": "pyprod", "niveaux": 1, "montant": round(montant, 2)})
                return status
            nom, estime = flow.resume_commande(demande["pharmacie"], lignes)
            message = CommandeMsg(pharmacie=demande["pharmacie"], canal=demande["canal"], lignes=lignes, panier=json.dumps(lignes, ensure_ascii=False), pharmacie_nom=nom, description=flow.texte_commande(lignes), montant_estime=estime)
            status, resultat = flow.sync_call(self, cibles[0], message)
            ok = flow.is_ok(status) and resultat is not None and resultat.commande
            flow.resultat_api(correlation, {"ok": bool(ok), "commande": resultat.commande if resultat else 0, "lignes": resultat.lignes if resultat else 0})
            return status
        except Exception as e:
            IRISLog.Error(f"ApiBS.OnProcessInput : {e}")
            if correlation:
                flow.resultat_api(correlation, {"ok": False, "erreur": str(e)})
            return Status.ERROR(f"ApiBS.OnProcessInput : {e}")


# ======================================================================================================================
# 4 bis. Simulateur de workflow : au plus une commande « complexe » par quart d'heure (garde-fou Pharma.Sim.Control:Autoriser("workflow"))
# ======================================================================================================================
class WorkflowSimAdapter(InboundAdapter):
    """Vérifie chaque minute si une commande complexe simulée peut partir (simulation active et dernier message de workflow vieux de 15 min)."""

    def OnTask(self):
        try:
            if flow.autoriser("workflow"):
                pharmacie, produit = flow.pharmacie_au_hasard(), flow.produit_onereux()
                if pharmacie is not None and produit is not None:
                    gros = flow.random.random() < 0.3
                    self.business_host_process_input({"pharmacie": pharmacie, "canal": "Portail", "lignes": [{"produit": produit, "quantite": 30 if gros else 3}], "bpl": gros})
        except Exception as e:
            IRISLog.Error(f"WorkflowSimAdapter.OnTask : {e}")
            return Status.ERROR(f"WorkflowSimAdapter.OnTask : {e}")
        finally:
            wait_for_call_interval(self)
        return Status.OK()


class WorkflowSimBS(BusinessService):
    """Commande complexe simulée : même chemin que l'API (ValidationBP en un niveau, ou processus BPL en deux niveaux). La tâche arrive dans la liste de travail des valideurs."""
    ADAPTER = IRISParameter("PharmaFlux.WorkflowSimAdapter")

    target_config_names = IRISProperty(description="Processus de commande, de validation puis BPL (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnProcessInput(self, input):
        try:
            cibles = [c.strip() for c in self.target_config_names.split(",")]
            pharmacie, canal, lignes = input["pharmacie"], input["canal"], flow.enrichir(input["lignes"])
            motifs, montant = flow.analyser_commande(pharmacie, lignes)
            if input.get("bpl") and len(cibles) > 2:
                motifs = motifs or ["Circuit à deux niveaux (simulation)"]
                status = self.SendRequestAsync(cibles[2], flow.creer_demande_bpl(pharmacie, canal, lignes, motifs, montant), description="Commande simulée à valider (BPL, deux niveaux)")
            elif motifs:
                nom, estime = flow.resume_commande(pharmacie, lignes)
                message = CommandeMsg(pharmacie=pharmacie, canal=canal, lignes=lignes, panier=json.dumps(lignes, ensure_ascii=False), motifs=motifs, pharmacie_nom=nom, description=flow.texte_commande(lignes), montant_estime=estime)
                status = self.SendRequestAsync(cibles[1], message, description="Commande simulée à valider (workflow)")
            else:
                return Status.OK()
            flow._iris().cls("Pharma.Sim.Control").Inc("Workflows")
            return status
        except Exception as e:
            IRISLog.Error(f"WorkflowSimBS.OnProcessInput : {e}")
            return Status.ERROR(f"WorkflowSimBS.OnProcessInput : {e}")


# ======================================================================================================================
# 5. Validation humaine : workflow IRIS (EnsLib.Workflow) pour les commandes complexes
# ======================================================================================================================
class ValidationBP(BusinessProcess):
    """Processus à longue durée de vie : crée une tâche de workflow (``EnsLib.Workflow.Operation``) et reste suspendu jusqu'à la décision d'un professionnel
    (écran de validation des UI, ``POST /validations/{id}``). La suite se lit dans la trace visuelle : tâche créée, réponse du valideur, puis, si la commande est validée,
    CommandeBP et CommandeStoreBO dans la même session."""

    workflow_target = IRISProperty(description="Opération de workflow (son nom est le rôle des valideurs)", settings=TARGET_SELECTOR)
    store_target = IRISProperty(description="Processus d'enregistrement des commandes validées", settings=TARGET_SELECTOR)
    target_config_names = IRISProperty(description="Workflow puis enregistrement (le portail en trace les liens)", settings=TARGET_SELECTOR)

    def OnRequest(self, request):
        try:
            tache = flow.creer_tache(self.workflow_target, request.pharmacie, request.canal, request.lignes, request.motifs or [])
            status = self.SendRequestAsync(self.workflow_target, tache, response_required=1, completion_key="validation", description="Tâche de validation")
            return status, CommandeResult(commande=0, lignes=0)
        except Exception as e:
            IRISLog.Error(f"ValidationBP.OnRequest : {e}")
            return Status.ERROR(f"ValidationBP.OnRequest : {e}"), CommandeResult(commande=0, lignes=0)

    def OnResponse(self, request, response, call_request, call_response, completion_key):
        try:
            action = str(call_response._Action) if call_response is not None else ""
            session = str(self.iris_host_object._SessionId)
            if action == "Valider":
                status, resultat = flow.sync_call(self, self.store_target, request)
                commande = resultat.commande if resultat is not None else 0
                flow.resultat_api("validation:" + session, {"decision": "Validée", "commande": commande})
                IRISLog.Info(f"Commande validée par {call_response._UserName} : commande {commande}")
                return status
            flow.resultat_api("validation:" + session, {"decision": "Refusée", "commentaire": str(call_response._Message) if call_response is not None else ""})
            IRISLog.Info(f"Commande refusée ({action or 'sans décision'})")
            return Status.OK()
        except Exception as e:
            IRISLog.Error(f"ValidationBP.OnResponse : {e}")
            return Status.ERROR(f"ValidationBP.OnResponse : {e}")
