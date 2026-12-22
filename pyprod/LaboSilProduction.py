"""Production « LaboSilFlux.LaboSilProduction » (intersystems_pyprod, namespace LABOSIL) : application SIL (biologie générale).

Aucune classe d'hôte ici : services, processus et opérations sont dans pyprod/LaboSilFlux.py ; les noms dans pyprod/labo_sil_names.py.
Changer un réglage : modifier ``LaboSilConfig`` puis ``scripts/labo-load.sh sil``.
"""
from labo_sil_names import (BS_DPI, BS_PRESCRIPTEUR, BS_URGENCES, BS_CHIMIE, BS_HEMATO, BS_IMMUNO, BS_SOUSTRAITANT, BS_ACTIVITE, BS_API,
                            BP_DEMANDE, BO_DEMANDE, BP_RESULTAT, BO_RESULTAT, BP_ACTIVITE, BO_ACTIVITE, BP_VALIDATION, WORKFLOW_VALIDATION, TYPE_AUTOMATE)

from intersystems_pyprod import OperationItem, ProcessItem, Production, ServiceItem

iris_package_name = "LaboSilFlux"


class LaboSilConfig:
    DESCRIPTION = "Application SIL (biologie générale) : demandes HL7 (DPI, prescripteurs, urgences), résultats des automates et du sous-traitant, validation biologique (workflow), avancement des demandes -> tables Labo.SIL.*"
    ACTOR_POOL_SIZE = 2
    # cadences à charge 1 ; tous services confondus au plus UN message toutes les 5 s (Labo.Common.Sim:Autoriser)
    DEMANDES = {BS_DPI: (3.0, "DPI", ""), BS_PRESCRIPTEUR: (2.0, "PRESCRIPTEUR", "VILLE"), BS_URGENCES: (1.0, "URGENCES", "URGENCES")}
    RESULTATS = {BS_CHIMIE: (3.0, "AUTOMATE"), BS_HEMATO: (2.0, "AUTOMATE"), BS_IMMUNO: (1.0, "AUTOMATE"), BS_SOUSTRAITANT: (0.5, "SOUS_TRAITANT")}
    ADAPTER_INTERVALLE_SECONDS = 5
    ACTIVITE_INTERVALLE_SECONDS = 10

    @classmethod
    def services(cls):
        s = [ServiceItem(nom, "LaboSilFlux.DemandeBS", host_settings={"TargetConfigNames": BP_DEMANDE},
                         adapter_settings={"CallInterval": cls.ADAPTER_INTERVALLE_SECONDS, "par_minute": pm, "emetteur": emetteur, "origine": origine},
                         comment=f"Demandes d'analyses reçues de la source {emetteur} (HL7 ORM^O01) -> Labo.SIL.Demande")
             for nom, (pm, emetteur, origine) in cls.DEMANDES.items()]
        s += [ServiceItem(nom, "LaboSilFlux.ResultatBS", host_settings={"TargetConfigNames": BP_RESULTAT},
                          adapter_settings={"CallInterval": cls.ADAPTER_INTERVALLE_SECONDS, "par_minute": pm, "type_automate": TYPE_AUTOMATE[nom], "origine": origine},
                          comment=f"Résultats {'du sous-traitant' if origine == 'SOUS_TRAITANT' else 'des automates ' + TYPE_AUTOMATE[nom]} (HL7 ORU^R01) -> Labo.SIL.Resultat")
              for nom, (pm, origine) in cls.RESULTATS.items()]
        s += [ServiceItem(BS_ACTIVITE, BS_ACTIVITE, host_settings={"TargetConfigNames": BP_ACTIVITE},
                          adapter_settings={"CallInterval": cls.ACTIVITE_INTERVALLE_SECONDS},
                          comment="Avancement des demandes : prélevée, reçue, en analyse, validée, rendue (dans la session de chaque demande)"),
              # sans adaptateur : appelé par l'API REST (LaboSil.API.REST) ; pool 0 = exécuté dans le process de l'appelant
              ServiceItem(BS_API, BS_API, host_settings={"TargetConfigNames": f"{BP_DEMANDE},{BP_RESULTAT},{BP_VALIDATION}"}, pool_size=0,
                          comment="Point d'entrée de l'API REST du SIL : une demande ou un résultat passé par l'API suit le même flux que les sources")]
        return s

    @classmethod
    def processes(cls):
        return [
            ProcessItem(BP_DEMANDE, BP_DEMANDE, host_settings={"store_target": BO_DEMANDE, "TargetConfigNames": BO_DEMANDE}, pool_size=0),
            ProcessItem(BP_RESULTAT, BP_RESULTAT, host_settings={"store_target": BO_RESULTAT, "validation_target": BP_VALIDATION, "TargetConfigNames": f"{BO_RESULTAT},{BP_VALIDATION}"}, pool_size=0),
            ProcessItem(BP_VALIDATION, BP_VALIDATION, host_settings={"workflow_target": WORKFLOW_VALIDATION, "store_target": BO_RESULTAT, "TargetConfigNames": f"{WORKFLOW_VALIDATION},{BO_RESULTAT}"},
                        pool_size=1, comment="Résultats critiques ou de sous-traitants : tâche de workflow pour un biologiste, puis enregistrement de sa décision"),
            ProcessItem(BP_ACTIVITE, BP_ACTIVITE, host_settings={"store_target": BO_ACTIVITE, "TargetConfigNames": BO_ACTIVITE}, pool_size=0),
        ]

    @classmethod
    def operations(cls):
        return [
            OperationItem(BO_DEMANDE, BO_DEMANDE, pool_size=2, host_settings={"FailureTimeout": 0}, comment="Écrit dans Labo.SIL.Demande"),
            OperationItem(BO_RESULTAT, BO_RESULTAT, pool_size=2, host_settings={"FailureTimeout": 0}, comment="Écrit dans Labo.SIL.Resultat ; applique les décisions de validation"),
            OperationItem(WORKFLOW_VALIDATION, "EnsLib.Workflow.Operation", pool_size=1, host_settings={"AutoCreateRole": 1},
                          comment="Tâches de validation biologique : le nom de l'élément est le rôle de workflow ; liste de travail par l'API (GET /validations)"),
            OperationItem(BO_ACTIVITE, BO_ACTIVITE, pool_size=1, host_settings={"FailureTimeout": 0}, comment="Fait avancer les statuts des demandes"),
        ]


class LaboSilProduction(Production):
    description = LaboSilConfig.DESCRIPTION
    actor_pool_size = LaboSilConfig.ACTOR_POOL_SIZE

    services = LaboSilConfig.services()
    processes = LaboSilConfig.processes()
    operations = LaboSilConfig.operations()
