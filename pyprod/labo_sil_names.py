"""Noms des éléments de la production SIL (``LaboSilFlux.LaboSilProduction``, namespace LABOSIL) : source unique pour les hôtes (LaboSilFlux.py) et la production (LaboSilProduction.py)."""
BS_DPI, BS_PRESCRIPTEUR, BS_URGENCES = "LaboSilFlux.DpiBS", "LaboSilFlux.PrescripteurBS", "LaboSilFlux.UrgencesBS"
SOURCES_DEMANDE = {BS_DPI: ("DPI", None), BS_PRESCRIPTEUR: ("PRESCRIPTEUR", "VILLE"), BS_URGENCES: ("URGENCES", "URGENCES")}
BS_CHIMIE, BS_HEMATO, BS_IMMUNO, BS_SOUSTRAITANT = "LaboSilFlux.ChimieBS", "LaboSilFlux.HematoBS", "LaboSilFlux.ImmunoBS", "LaboSilFlux.SousTraitantBS"
BS_ACTIVITE, BS_API = "LaboSilFlux.ActiviteBS", "LaboSilFlux.ApiBS"
BP_DEMANDE, BO_DEMANDE = "LaboSilFlux.DemandeBP", "LaboSilFlux.DemandeStoreBO"
BP_RESULTAT, BO_RESULTAT = "LaboSilFlux.ResultatBP", "LaboSilFlux.ResultatStoreBO"
BP_ACTIVITE, BO_ACTIVITE = "LaboSilFlux.ActiviteBP", "LaboSilFlux.ActiviteBO"
BP_VALIDATION = "LaboSilFlux.ValidationBP"
WORKFLOW_VALIDATION = "Validation biologique"        # EnsLib.Workflow.Operation : le nom de l'élément est le rôle de workflow
# type d'automate (Labo.SIL.Service:TypeAutomate) servi par chaque service de résultats ; le sous-traitant reprend tout type
TYPE_AUTOMATE = {BS_CHIMIE: "BIOCHIMIE", BS_HEMATO: "HEMATO", BS_IMMUNO: "IMMUNO", BS_SOUSTRAITANT: "COAGULATION"}
