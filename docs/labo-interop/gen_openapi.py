"""Génère labo-api.openapi.json (spécification OpenAPI 3.0 des API LABO) : la spec est la source ; REST.cls en reprend le contenu (XData Spec)."""
import json

def ok(desc, schema=None):
    r = {"description": desc}
    if schema: r["content"] = {"application/json": {"schema": schema}}
    return r
def ref(n): return {"$ref": f"#/components/schemas/{n}"}
def arr(n): return {"type": "array", "items": ref(n)}
ID = {"name": "id", "in": "path", "required": True, "schema": {"type": "string"}}
def q(n, d, t="string"): return {"name": n, "in": "query", "description": d, "schema": {"type": t}}
LIM = [q("limite", "Nombre maximal de lignes (défaut 50)", "integer"), q("debut", "Décalage", "integer")]
ERR = {"400": ok("Requête invalide", ref("Erreur")), "401": ok("Non authentifié"), "403": ok("Rôle insuffisant"), "404": ok("Introuvable", ref("Erreur"))}

def op(tag, summ, params=None, body=None, resp=None, code="200", sec=None):
    o = {"tags": [tag], "summary": summ, "responses": {code: resp or ok("OK"), **ERR}}
    if params: o["parameters"] = params
    if body: o["requestBody"] = {"required": True, "content": {"application/json": {"schema": body}}}
    return o

paths = {
 "/referentiels/{type}": {"get": op("Référentiels", "Liste d'un référentiel (examens, medecins, etablissements, laboratoires, pays, regions, villes, marches)",
        [{"name": "type", "in": "path", "required": True, "schema": {"type": "string", "enum": ["examens","medecins","etablissements","laboratoires","marches","pays","regions","villes"]}}, q("q", "Recherche texte")] + LIM)},
 "/patients": {"get": op("SIL", "Patients (filtré par rôle)", [q("q", "Nom, prénom ou identifiant")] + LIM, resp=ok("Patients", arr("Patient")))},
 "/patients/{id}": {"get": op("SIL", "Fiche patient avec adresse calculée", [ID], resp=ok("Patient", ref("Patient")))},
 "/demandes": {
   "get": op("SIL", "Demandes d'analyses", [q("patient", "Identifiant patient"), q("statut", "Statut"), q("urgence", "true : urgences seulement", "boolean")] + LIM, resp=ok("Demandes", arr("Demande"))),
   "post": op("SIL", "Nouvelle demande (prescription) : entre dans le flux DemandeBS → DemandeBP → DemandeStoreBO", body=ref("DemandeNouvelle"), resp=ok("Demande acceptée, trace disponible", ref("Accuse")), code="202")},
 "/demandes/{id}": {"get": op("SIL", "Demande, ses examens et ses résultats", [ID], resp=ok("Demande", ref("Demande")))},
 "/resultats": {
   "get": op("SIL", "Résultats", [q("demande", "Identifiant de demande"), q("critique", "true : valeurs critiques", "boolean")] + LIM, resp=ok("Résultats", arr("Resultat"))),
   "post": op("SIL", "Résultat d'un automate ou d'un sous-traitant (équivalent ORU^R01) : entre dans ResultatBS → ResultatBP → ResultatStoreBO", body=ref("ResultatNouveau"), resp=ok("Résultat accepté", ref("Accuse")), code="202")},
 "/validations": {"get": op("Validation biologique", "Liste de travail du biologiste (résultats critiques ou hors normes)", [q("terminee", "true : tâches closes", "boolean")] + LIM, resp=ok("Tâches", arr("Validation")))},
 "/validations/{id}": {"get": op("Validation biologique", "Détail d'une tâche", [ID], resp=ok("Tâche", ref("Validation"))),
                       "post": op("Validation biologique", "Décision : valider, refaire ou rejeter", [ID], body=ref("Decision"), resp=ok("Décision enregistrée", ref("Accuse")))},
 "/echantillons": {
   "get": op("Microbiologie", "Échantillons microbiologiques", [q("statut", "Statut")] + LIM, resp=ok("Échantillons", arr("Echantillon"))),
   "post": op("Microbiologie", "Réception d'un échantillon : MicroBS → MicroBP → MicroStoreBO (culture, antibiogramme)", body=ref("EchantillonNouveau"), resp=ok("Accepté", ref("Accuse")), code="202")},
 "/dossiers-anapath": {
   "get": op("Anatomopathologie", "Dossiers d'anatomopathologie (filtré par rôle)", LIM, resp=ok("Dossiers", arr("Dossier"))),
   "post": op("Anatomopathologie", "Nouveau dossier : AnapathBS → AnapathBP → AnapathStoreBO", body=ref("DossierNouveau"), resp=ok("Accepté", ref("Accuse")), code="202")},
 "/analyses-genetiques": {
   "get": op("Génétique", "Analyses génétiques (filtré par rôle)", LIM, resp=ok("Analyses", arr("Analyse"))),
   "post": op("Génétique", "Nouvelle analyse et variants : GenetBS → GenetBP → GenetStoreBO", body=ref("AnalyseNouvelle"), resp=ok("Accepté", ref("Accuse")), code="202")},
 "/biobanque/echantillons": {
   "get": op("Biobanque", "Échantillons biologiques conservés", LIM, resp=ok("Échantillons", arr("EchantillonBio"))),
   "post": op("Biobanque", "Entrée ou sortie d'un échantillon (consentement vérifié) : BanqueBS → BanqueBP → BanqueStoreBO", body=ref("MouvementBiobanque"), resp=ok("Accepté", ref("Accuse")), code="202")},
 "/flux/messages": {"post": op("Interopérabilité", "Message HL7 v2 brut (ORM^O01, OML^O21, ORU^R01, ADT^A28) : HL7BS → routage vers le flux concerné", body={"type": "object", "properties": {"message": {"type": "string", "description": "Segments séparés par \\r"}}, "required": ["message"]}, resp=ok("ACK", ref("Accuse")), code="202")},
 "/flux/trace/{session}": {"get": op("Interopérabilité", "Trace d'une session (messages de bout en bout, équivalent du Visual Trace)", [{"name": "session", "in": "path", "required": True, "schema": {"type": "integer"}}], resp=ok("Messages de la session", arr("TraceMessage")))},
 "/flux/messages-recents": {"get": op("Interopérabilité", "Derniers messages de la production, par application", [q("application", "SIL, MICRO, ANAPATH, GENET, BANQUE"), q("origine", "SIMULATION ou API ou AUTOMATE")] + LIM, resp=ok("Messages", arr("TraceMessage")))},
 "/simulation": {"get": op("Simulation", "État du simulateur et compteurs par application", resp=ok("État", ref("Simulation"))),
                 "post": op("Simulation", "Démarrer, arrêter, régler la charge", body=ref("SimulationCommande"), resp=ok("État", ref("Simulation")))},
 "/supervision": {"get": op("Interopérabilité", "État de la production, files d'attente, volumes des dernières 24 h par application", resp=ok("Supervision"))},
 "/analytics/{cube}": {"get": op("Analytique", "Requête prédéfinie sur un cube (LaboResultats, LaboDemandes, LaboEchantillons, LaboMicrobiologie, LaboAnapath, LaboGenetique, LaboBiobanque)", [{"name": "cube", "in": "path", "required": True, "schema": {"type": "string"}}, q("lignes", "Niveau en lignes (ex. [PatientPays].[H1].[Pays])"), q("mesure", "Mesure")], resp=ok("Tableau croisé"))},
 "/recherche": {"get": op("Analytique", "Recherche en langage naturel (traduite en SQL/MDX, limitée aux tables autorisées au rôle)", [q("q", "Question en français, anglais ou espagnol")], resp=ok("Résultat"))},
 "/fhir/{type}": {"get": op("FHIR", "Ressources FHIR du dépôt (lecture seule, relais sous l'identité de l'appelant)", [{"name": "type", "in": "path", "required": True, "schema": {"type": "string", "enum": ["Patient","Practitioner","Organization","ServiceRequest","Specimen","Observation","DiagnosticReport","Provenance","Consent","FamilyMemberHistory","BiologicallyDerivedProduct"]}}, q("patient", "Référence Patient"), q("origine", "Tag d'origine (SIMULATION, API, AUTOMATE, HL7)")] + LIM, resp=ok("Bundle FHIR"))},
 "/fhir/{type}/{id}": {"get": op("FHIR", "Une ressource FHIR", [{"name": "type", "in": "path", "required": True, "schema": {"type": "string"}}, ID], resp=ok("Ressource FHIR"))},
 "/flux/fhir/{correlation}": {"get": op("FHIR", "Ressources FHIR produites par un parcours (corrélation)", [{"name": "correlation", "in": "path", "required": True, "schema": {"type": "string"}}], resp=ok("Bundle FHIR"))},
 "/openapi": {"get": op("Documentation", "Cette spécification", resp=ok("OpenAPI 3.0"))},
}
S = lambda **p: {"type": "object", "properties": p}
s, i, b, n = {"type": "string"}, {"type": "integer"}, {"type": "boolean"}, {"type": "number"}
dt = {"type": "string", "format": "date-time"}
schemas = {
 "Erreur": S(erreur=s, detail=s),
 "Accuse": S(statut={"type": "string", "enum": ["ACCEPTE", "EN_VALIDATION", "REJETE"]}, session=i, id=s, application=s, trace=s),
 "Adresse": S(ligne=s, complement=s, codePostal=s, ville=s, region=s, pays=s, marche=s, libelle=s),
 "Patient": S(id=s, nom=s, prenom=s, dateNaissance={"type": "string", "format": "date"}, sexe={"type": "string", "enum": ["M","F","O","U","A","N"]}, adresse=ref("Adresse"), nomVille=s),
 "Demande": S(id=s, patient=s, prescripteur=s, laboratoire=s, date=dt, statut=s, urgent=b, examens={"type": "array", "items": s}),
 "DemandeNouvelle": {"type": "object", "required": ["patient", "examens"], "properties": {"patient": s, "prescripteur": s, "laboratoire": s, "urgent": b, "examens": {"type": "array", "items": s, "description": "Codes LOINC du catalogue Labo.Ref.Examen"}}},
 "Resultat": S(id=s, demande=s, examen=s, valeur=n, unite=s, normal=b, critique=b, date=dt, statut=s),
 "ResultatNouveau": {"type": "object", "required": ["demande", "examen", "valeur"], "properties": {"demande": s, "examen": s, "valeur": n, "unite": s, "origine": {"type": "string", "enum": ["AUTOMATE", "SOUS_TRAITANT", "MANUEL"]}, "automate": s}},
 "Validation": S(id=s, resume=s, detail=s, role=s, priorite=i, terminee=b, decision=s, valideur=s, session=i, creee=dt),
 "Decision": {"type": "object", "required": ["action"], "properties": {"action": {"type": "string", "enum": ["Valider", "Refaire", "Rejeter"]}, "commentaire": s}},
 "Echantillon": S(id=s, demande=s, nature=s, statut=s, recuLe=dt, germes={"type": "array", "items": s}),
 "EchantillonNouveau": {"type": "object", "required": ["demande", "nature"], "properties": {"demande": s, "nature": s}},
 "Dossier": S(id=s, patient=s, organe=s, statut=s, date=dt),
 "DossierNouveau": {"type": "object", "required": ["patient", "organe"], "properties": {"patient": s, "organe": s, "blocs": i}},
 "Analyse": S(id=s, patient=s, gene=s, type=s, statut=s),
 "AnalyseNouvelle": {"type": "object", "required": ["patient", "gene"], "properties": {"patient": s, "gene": s, "type": s}},
 "EchantillonBio": S(id=s, patient=s, nature=s, site=s, congelateur=s, statut=s),
 "MouvementBiobanque": {"type": "object", "required": ["patient", "type"], "properties": {"patient": s, "type": {"type": "string", "enum": ["ENTREE", "SORTIE"]}, "nature": s, "echantillon": s}},
 "TraceMessage": S(id=i, session=i, source=s, cible=s, classe=s, statut=s, date=dt, resume=s),
 "Simulation": S(actif=b, charge=n, applications=S(sil=i, micro=i, anapath=i, genet=i, banque=i)),
 "SimulationCommande": S(actif=b, charge=n),
}
spec = {
 "openapi": "3.0.3",
 "info": {"title": "API LABO", "version": "1.0.0",
          "description": "Applications de laboratoire LABO (SIL, microbiologie, anatomopathologie, génétique, biobanque). Toute écriture passe par la production d'interopérabilité (Business Service → Process → Operation) : chaque réponse d'écriture renvoie la session à ouvrir dans le Visual Trace. Les lectures respectent les rôles IRIS (ROWLEVELSECURITY)."},
 "servers": [{"url": "/labo/api"}],
 "security": [{"basicAuth": []}],
 "tags": [{"name": t} for t in ["Référentiels","SIL","Validation biologique","Microbiologie","Anatomopathologie","Génétique","Biobanque","Interopérabilité","FHIR","Simulation","Analytique","Documentation"]],
 "paths": paths,
 "components": {"securitySchemes": {"basicAuth": {"type": "http", "scheme": "basic"}}, "schemas": schemas},
}
json.dump(spec, open("labo-api.openapi.json", "w"), ensure_ascii=False, indent=1)
print(len(paths), "chemins")


# --- Une spécification par API : chaque application a la sienne ; l'API LABO (hub) agrège et orchestre ---
APIS = {
 "labo-sil":     ("API LABO · SIL", "/labo-sil/api", ["/patients", "/patients/{id}", "/demandes", "/demandes/{id}", "/resultats", "/validations", "/validations/{id}"], "LABOSIL"),
 "labo-micro":   ("API LABO · Microbiologie", "/labo-micro/api", ["/echantillons"], "LABOMICRO"),
 "labo-anapath": ("API LABO · Anatomopathologie", "/labo-anapath/api", ["/dossiers-anapath"], "LABOANAPATH"),
 "labo-genet":   ("API LABO · Génétique", "/labo-genet/api", ["/analyses-genetiques"], "LABOGENET"),
 "labo-banque":  ("API LABO · Biobanque", "/labo-banque/api", ["/biobanque/echantillons"], "LABOBANK"),
}
COMMUN = ["/referentiels/{type}", "/flux/messages", "/flux/trace/{session}", "/flux/messages-recents", "/simulation", "/supervision", "/openapi"]
import copy
for cle, (titre, base, chemins, ns) in APIS.items():
    sp = copy.deepcopy(spec)
    sp["info"]["title"] = titre
    sp["info"]["description"] = f"API de l'application (namespace {ns}) : consommée par son interface. Les écritures passent par ApiBS de la production de l'application ; lectures filtrées par rôle."
    sp["servers"] = [{"url": base}]
    sp["paths"] = {p: paths[p] for p in chemins + COMMUN}
    sp["paths"]["/supervision"] = copy.deepcopy(paths["/supervision"]); sp["paths"]["/supervision"]["get"]["summary"] = "État de la production de l'application"
    sp["paths"]["/simulation"] = copy.deepcopy(paths["/simulation"])
    sp["paths"]["/simulation"]["get"]["summary"] = "Simulation de cette application"
    json.dump(sp, open(f"{cle}.openapi.json", "w"), ensure_ascii=False, indent=1)
# API LABO (hub) : parcours multi-applications, analytique, recherche, vues transverses
hub = copy.deepcopy(spec)
hub["info"]["title"] = "API LABO · Hub"
hub["servers"] = [{"url": "/labo/api"}]
hub["info"]["description"] = "API transverse (namespace LABO) : parcours multi-applications (BPL du hub), trace par corrélation, analytique sur les cubes, recherche en langage naturel. Les accès à une application pour son propre usage passent par l'API de l'application."
json.dump(hub, open("labo-api.openapi.json", "w"), ensure_ascii=False, indent=1)
print("specs :", ", ".join(APIS), "+ hub")
