"""Noms des éléments de la production PHARMA (``PharmaFlux.PharmaProduction``, namespace PHARMA) : source unique partagée par les hôtes
(pyprod/PharmaFlux.py) et la définition de la production (pyprod/PharmaProduction.py). Module ordinaire, sans dépendance à intersystems_pyprod."""

# Canaux de commande : un service d'entrée par canal (le nom du canal est celui du cube PharmaVentes, dimension « Canal de commande »)
CANAUX = ["Portail", "Mobile", "EDI", "Téléphone"]
BS_CANAL = {"Portail": "PharmaFlux.PortailBS", "Mobile": "PharmaFlux.MobileBS", "EDI": "PharmaFlux.EdiBS", "Téléphone": "PharmaFlux.TelephoneBS"}
BP_COMMANDE, BO_COMMANDE = "PharmaFlux.CommandeBP", "PharmaFlux.CommandeStoreBO"           # commande -> Pharma.Commande, Pharma.LigneCommande
BS_LOGISTIQUE, BP_LOGISTIQUE, BO_LOGISTIQUE = "PharmaFlux.LogistiqueBS", "PharmaFlux.LogistiqueBP", "PharmaFlux.LogistiqueBO"   # préparation, expédition, livraison
BS_RECEPTION, BP_RECEPTION, BO_RECEPTION = "PharmaFlux.ReceptionBS", "PharmaFlux.ReceptionBP", "PharmaFlux.ReceptionStoreBO"   # réceptions fournisseurs -> stocks
BS_API = "PharmaFlux.ApiBS"                                                                  # point d'entrée des API REST (Pharma.API.REST) : sans adaptateur
BP_VALIDATION = "PharmaFlux.ValidationBP"                                                    # commandes complexes : validation humaine avant enregistrement
WORKFLOW_VALIDATION = "Validation commandes"                                                 # EnsLib.Workflow.Operation : le nom de l'élément est le rôle de workflow
BP_VALIDATION_BPL = "Pharma.BPL.ValidationDeuxNiveaux"                                         # processus BPL (graphique) : validation à deux niveaux, classe ObjectScript src/Pharma/BPL
WORKFLOW_DIRECTION = "Direction commerciale"                                                   # second rôle de workflow, utilisé par le processus BPL

BS_WORKFLOW_SIM = "PharmaFlux.WorkflowSimBS"
