"""Production « LaboMicroFlux.LaboMicroProduction » (intersystems_pyprod, namespace LABOMICRO) : application microbiologie.

Services, processus et opérations sont dans pyprod/LaboMicroFlux.py ; les noms dans pyprod/labo_micro_names.py.
Changer un réglage : modifier ``LaboMicroConfig`` puis ``scripts/labo-load.sh micro``.
"""
from labo_micro_names import (BS_SOINS, BS_URGENCES, BS_SIL, BS_IDENTIFICATION, BS_ANTIBIOGRAMME, BS_ACTIVITE, BS_API, BP_CULTURE, BO_CULTURE, BP_IDENTIFICATION, BO_IDENTIFICATION,
                              BP_ANTIBIOGRAMME, BO_ANTIBIOGRAMME, BP_ACTIVITE, BO_ACTIVITE, BP_VALIDATION, WORKFLOW_VALIDATION)

from intersystems_pyprod import OperationItem, ProcessItem, Production, ServiceItem

iris_package_name = "LaboMicroFlux"


class LaboMicroConfig:
    DESCRIPTION = "Application microbiologie : prélèvements HL7 (soins, urgences, SIL), identification et antibiogramme (poste d'identification, automate), validation microbiologique des alertes de résistance (workflow), avancement des cultures -> tables Labo.Micro.*"
    ACTOR_POOL_SIZE = 2
    # cadences à charge 1 ; tous services confondus au plus UN message toutes les 5 s (Labo.Common.Sim:Autoriser)
    PRELEVEMENTS = {BS_SOINS: (2.0, "SOINS", ""), BS_URGENCES: (1.0, "URGENCES", "URGENCES"), BS_SIL: (1.5, "SIL", "")}
    ADAPTER_INTERVALLE_SECONDS = 5
    ACTIVITE_INTERVALLE_SECONDS = 10

    @classmethod
    def services(cls):
        s = [ServiceItem(nom, "LaboMicroFlux.PrelevementBS", host_settings={"TargetConfigNames": BP_CULTURE},
                         adapter_settings={"CallInterval": cls.ADAPTER_INTERVALLE_SECONDS, "par_minute": pm, "emetteur": emetteur, "origine": origine},
                         comment=f"Prélèvements reçus de la source {emetteur} (HL7 OML^O21) -> Labo.Micro.Culture")
             for nom, (pm, emetteur, origine) in cls.PRELEVEMENTS.items()]
        s += [ServiceItem(BS_IDENTIFICATION, "LaboMicroFlux.AutomateBS", host_settings={"TargetConfigNames": BP_IDENTIFICATION},
                          adapter_settings={"CallInterval": cls.ADAPTER_INTERVALLE_SECONDS, "par_minute": 3.0, "etape": "identification", "automate": "MALDI-TOF"},
                          comment="Poste d'identification (spectrométrie de masse) : germe de chaque culture en cours (HL7 ORU^R01)"),
              ServiceItem(BS_ANTIBIOGRAMME, "LaboMicroFlux.AutomateBS", host_settings={"TargetConfigNames": BP_ANTIBIOGRAMME},
                          adapter_settings={"CallInterval": cls.ADAPTER_INTERVALLE_SECONDS, "par_minute": 3.0, "etape": "antibiogramme", "automate": "ANTIBIOGRAMME-AUTO"},
                          comment="Automate d'antibiogramme : sensibilité aux antibiotiques des germes identifiés (HL7 ORU^R01)"),
              ServiceItem(BS_ACTIVITE, "LaboMicroFlux.ActiviteBS", host_settings={"TargetConfigNames": BP_ACTIVITE},
                          adapter_settings={"CallInterval": cls.ACTIVITE_INTERVALLE_SECONDS},
                          comment="Avancement des cultures : en culture, validée, rendue (dans la session de chaque culture)"),
              # sans adaptateur : appelé par l'API REST (LaboMicro.API.REST) ; pool 0 = exécuté dans le process de l'appelant
              ServiceItem(BS_API, "LaboMicroFlux.ApiBS", host_settings={"TargetConfigNames": f"{BP_CULTURE},{BP_IDENTIFICATION},{BP_ANTIBIOGRAMME}"}, pool_size=0,
                          comment="Point d'entrée de l'API REST de la microbiologie : une écriture passée par l'API suit le même flux que les sources")]
        return s

    @classmethod
    def processes(cls):
        return [
            ProcessItem(BP_CULTURE, "LaboMicroFlux.RelaisBP", host_settings={"store_target": BO_CULTURE, "TargetConfigNames": BO_CULTURE}, pool_size=0),
            ProcessItem(BP_IDENTIFICATION, "LaboMicroFlux.RelaisBP", host_settings={"store_target": BO_IDENTIFICATION, "TargetConfigNames": BO_IDENTIFICATION}, pool_size=0),
            ProcessItem(BP_ANTIBIOGRAMME, "LaboMicroFlux.RelaisBP",
                        host_settings={"store_target": BO_ANTIBIOGRAMME, "validation_target": BP_VALIDATION, "TargetConfigNames": f"{BO_ANTIBIOGRAMME},{BP_VALIDATION}"}, pool_size=0),
            ProcessItem(BP_VALIDATION, "LaboMicroFlux.ValidationBP",
                        host_settings={"workflow_target": WORKFLOW_VALIDATION, "store_target": BO_ANTIBIOGRAMME, "TargetConfigNames": f"{WORKFLOW_VALIDATION},{BO_ANTIBIOGRAMME}"},
                        pool_size=1, comment="Alertes de résistance : tâche de workflow pour un microbiologiste, puis enregistrement de sa décision"),
            ProcessItem(BP_ACTIVITE, "LaboMicroFlux.RelaisBP", host_settings={"store_target": BO_ACTIVITE, "TargetConfigNames": BO_ACTIVITE}, pool_size=0),
        ]

    @classmethod
    def operations(cls):
        return [
            OperationItem(BO_CULTURE, "LaboMicroFlux.CultureStoreBO", pool_size=2, host_settings={"FailureTimeout": 0}, comment="Écrit dans Labo.Micro.Culture"),
            OperationItem(BO_IDENTIFICATION, "LaboMicroFlux.IdentificationStoreBO", pool_size=2, host_settings={"FailureTimeout": 0}, comment="Enregistre le germe de la culture"),
            OperationItem(BO_ANTIBIOGRAMME, "LaboMicroFlux.AntibiogrammeStoreBO", pool_size=2, host_settings={"FailureTimeout": 0},
                          comment="Écrit dans Labo.Micro.Antibiogramme et AlerteEpi ; applique les décisions de validation"),
            OperationItem(WORKFLOW_VALIDATION, "EnsLib.Workflow.Operation", pool_size=1, host_settings={"AutoCreateRole": 1},
                          comment="Tâches de validation microbiologique : le nom de l'élément est le rôle de workflow ; liste de travail par l'API (GET /validations)"),
            OperationItem(BO_ACTIVITE, "LaboMicroFlux.ActiviteBO", pool_size=1, host_settings={"FailureTimeout": 0}, comment="Fait avancer les états des cultures"),
        ]


class LaboMicroProduction(Production):
    description = LaboMicroConfig.DESCRIPTION
    actor_pool_size = LaboMicroConfig.ACTOR_POOL_SIZE

    services = LaboMicroConfig.services()
    processes = LaboMicroConfig.processes()
    operations = LaboMicroConfig.operations()
