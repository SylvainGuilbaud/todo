"""Définition de la production « PharmaFlux.PharmaProduction » (intersystems_pyprod, namespace PHARMA) : éléments, cadences et cibles.

Ce fichier ne contient AUCUNE classe d'hôte : les services, processus et opérations sont dans pyprod/PharmaFlux.py (logique dans pyprod/pharma_flow.py) ;
les noms viennent de pyprod/pharma_names.py. Une production par namespace : PHARMA a la sienne, indépendante de TodoMeteo.MeteoProduction.

Pour changer un réglage : modifier ``PharmaConfig``, puis ``scripts/pharma-load.sh``. À chaud : ``scripts/pharma-sim.sh`` (charge, pause, reprise).
"""
from pharma_names import (CANAUX, BS_CANAL, BP_COMMANDE, BO_COMMANDE, BS_LOGISTIQUE, BP_LOGISTIQUE, BO_LOGISTIQUE,
                          BS_RECEPTION, BP_RECEPTION, BO_RECEPTION, BS_API, BS_WORKFLOW_SIM, BP_VALIDATION, WORKFLOW_VALIDATION, BP_VALIDATION_BPL, WORKFLOW_DIRECTION)

from intersystems_pyprod import (
    OperationItem,
    ProcessItem,
    Production,
    ServiceItem,
)

iris_package_name = "PharmaFlux"


class PharmaConfig:
    """Toute la configuration de la production PHARMA (cadences, pools, éléments). ``PharmaProduction`` ne fait que la référencer."""

    DESCRIPTION = "Distributeur pharmaceutique : commandes des pharmacies (4 canaux), logistique et réceptions fournisseurs -> tables Pharma.*, cubes PharmaVentes et PharmaStocks en temps réel"
    ACTOR_POOL_SIZE = 2

    # Commandes par minute et par canal, à charge 1 (le portail et le mobile dominent) ; passage toutes les 2 secondes
    # Tous services confondus : au plus UN message toutes les 5 s (garde-fou Pharma.Sim.Control:Autoriser) et un message de workflow par quart d'heure ;
    # les cadences ci-dessous restent donc volontairement sous ce plafond (12 messages/min)
    COMMANDES_PAR_MINUTE = {"Portail": 3, "Mobile": 2, "EDI": 1, "Téléphone": 1}
    COMMANDES_INTERVALLE_SECONDS = 5
    LOGISTIQUE_INTERVALLE_SECONDS = 20
    RECEPTION_INTERVALLE_SECONDS = 30
    WORKFLOW_SIM_INTERVALLE_SECONDS = 60
    RECEPTION_MAX_PAR_PASSAGE = 5

    @classmethod
    def services(cls):
        return [
            ServiceItem(BS_CANAL[canal], "PharmaFlux.CommandeBS",
                        host_settings={"TargetConfigNames": BP_COMMANDE},
                        adapter_settings={"CallInterval": cls.COMMANDES_INTERVALLE_SECONDS, "canal": canal, "cmd_per_min": cls.COMMANDES_PAR_MINUTE[canal]},
                        comment=f"Commandes des pharmacies reçues par le canal {canal} -> Pharma.Commande")
            for canal in CANAUX
        ] + [
            ServiceItem(BS_LOGISTIQUE, BS_LOGISTIQUE, host_settings={"TargetConfigNames": BP_LOGISTIQUE},
                        adapter_settings={"CallInterval": cls.LOGISTIQUE_INTERVALLE_SECONDS},
                        comment="Préparation, expédition (sortie de stock) et livraison des commandes"),
            ServiceItem(BS_RECEPTION, BS_RECEPTION, host_settings={"TargetConfigNames": BP_RECEPTION},
                        adapter_settings={"CallInterval": cls.RECEPTION_INTERVALLE_SECONDS, "max_par_passage": cls.RECEPTION_MAX_PAR_PASSAGE},
                        comment="Réceptions des laboratoires pour les références sous leur seuil de réapprovisionnement"),
            ServiceItem(BS_WORKFLOW_SIM, BS_WORKFLOW_SIM,
                        host_settings={"TargetConfigNames": f"{BP_COMMANDE},{BP_VALIDATION},{BP_VALIDATION_BPL}"},
                        adapter_settings={"CallInterval": cls.WORKFLOW_SIM_INTERVALLE_SECONDS},
                        comment="Simulateur de workflow : au plus une commande complexe (validation humaine) par quart d'heure"),
            # sans adaptateur : appelé par l'API REST (Pharma.API.REST) ; pool 0 = exécuté dans le process de l'appelant
            ServiceItem(BS_API, BS_API, host_settings={"TargetConfigNames": f"{BP_COMMANDE},{BP_VALIDATION},{BP_VALIDATION_BPL}"}, pool_size=0,
                        comment="Point d'entrée des API des portails : une commande passée par le portail ou le mobile suit le même flux que les autres canaux"),
        ]

    @classmethod
    def processes(cls):
        return [
            ProcessItem(BP_COMMANDE, BP_COMMANDE, host_settings={"store_target": BO_COMMANDE, "TargetConfigNames": BO_COMMANDE}, pool_size=0),
            ProcessItem(BP_VALIDATION, BP_VALIDATION,
                        host_settings={"workflow_target": WORKFLOW_VALIDATION, "store_target": BP_COMMANDE, "TargetConfigNames": f"{WORKFLOW_VALIDATION},{BP_COMMANDE}"},
                        pool_size=1, comment="Commandes complexes : tâche de workflow pour un valideur, puis enregistrement si la commande est validée"),
            # Processus BPL (classe ObjectScript src/Pharma/BPL, dessiné dans le Business Process Designer) : même production, mêmes messages, deux niveaux de validation
            ProcessItem(BP_VALIDATION_BPL, BP_VALIDATION_BPL, pool_size=1,
                        comment="Commandes sensibles (BPL graphique) : pharmacien responsable, puis direction commerciale au-delà de 10 000 € HT, puis enregistrement par CommandeBP"),
            ProcessItem(BP_LOGISTIQUE, BP_LOGISTIQUE, host_settings={"store_target": BO_LOGISTIQUE, "TargetConfigNames": BO_LOGISTIQUE}, pool_size=0),
            ProcessItem(BP_RECEPTION, BP_RECEPTION, host_settings={"store_target": BO_RECEPTION, "TargetConfigNames": BO_RECEPTION}, pool_size=0),
        ]

    @classmethod
    def operations(cls):
        return [
            OperationItem(BO_COMMANDE, BO_COMMANDE, pool_size=2, host_settings={"FailureTimeout": 0},
                          comment="Écrit dans Pharma.Commande et Pharma.LigneCommande (cube PharmaVentes mis à jour par les triggers)"),
            OperationItem(WORKFLOW_VALIDATION, "EnsLib.Workflow.Operation", pool_size=1, host_settings={"AutoCreateRole": 1},
                          comment="Tâches de validation des commandes complexes : le nom de l'élément est le rôle de workflow ; la liste de travail se consulte par l'API (GET /validations)"),
            OperationItem(WORKFLOW_DIRECTION, "EnsLib.Workflow.Operation", pool_size=1, host_settings={"AutoCreateRole": 1},
                          comment="Seconde validation (direction commerciale) du processus BPL : le nom de l'élément est le rôle de workflow"),
            OperationItem(BO_LOGISTIQUE, BO_LOGISTIQUE, pool_size=1, host_settings={"FailureTimeout": 0},
                          comment="Fait avancer les statuts des commandes et enregistre les sorties de stock"),
            OperationItem(BO_RECEPTION, BO_RECEPTION, pool_size=1, host_settings={"FailureTimeout": 0},
                          comment="Écrit dans Pharma.MouvementStock et Pharma.StockCourant (cube PharmaStocks mis à jour par les triggers)"),
        ]


class PharmaProduction(Production):
    description = PharmaConfig.DESCRIPTION
    actor_pool_size = PharmaConfig.ACTOR_POOL_SIZE

    services = PharmaConfig.services()
    processes = PharmaConfig.processes()
    operations = PharmaConfig.operations()
