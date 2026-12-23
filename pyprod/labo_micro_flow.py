"""Logique des flux de la microbiologie (namespace LABOMICRO) : module Python ordinaire (aucune dépendance à intersystems_pyprod), importé par LaboMicroFlux.py.

Toutes les écritures passent par la classe ObjectScript ``Labo.Micro.Service`` ; la simulation (qui fabrique les messages HL7 des sources) est ici.
Soins / urgences / SIL -> OML^O21 ; poste d'identification et automate d'antibiogramme -> ORU^R01 ; ActiviteBS -> statuts.
"""
import json
import random
import time

import labo_micro_hl7 as hl7

_cache = {"at": 0.0, "patients": [], "medecins": []}
CACHE_SECONDES = 300

# germe : (famille, % de souches résistantes aux bêta-lactamines) — mêmes valeurs que le jeu de données initial (Labo.Micro.Seed)
GERMES = {"Escherichia coli": 18, "Klebsiella pneumoniae": 25, "Proteus mirabilis": 12, "Enterobacter cloacae": 30, "Staphylococcus aureus": 20, "Streptococcus pneumoniae": 10,
          "Enterococcus faecalis": 8, "Pseudomonas aeruginosa": 28, "Acinetobacter baumannii": 35, "Candida albicans": 5}
ANTIBIOTIQUES = [("Amoxicilline", "BETALACTAMINE"), ("Amoxicilline-acide clavulanique", "BETALACTAMINE"), ("Ceftriaxone", "BETALACTAMINE"), ("Ciprofloxacine", "FLUOROQUINOLONE"),
                 ("Gentamicine", "AMINOSIDE"), ("Imipénème", "CARBAPENEME"), ("Vancomycine", "GLYCOPEPTIDE"), ("Cotrimoxazole", "AUTRE")]
TYPES = ["URINE", "URINE", "URINE", "URINE", "SANG", "SANG", "EXPECTORATION", "PLAIE", "PLAIE", "SELLES", "LCR"]
POSITIF = {"URINE": 30, "SANG": 12, "LCR": 4, "SELLES": 15}   # % de cultures positives (45 par défaut)


def _iris():
    import iris  # pyright: ignore[reportMissingImports]
    return iris


def sim():
    return _iris().cls("Labo.Common.Sim")


def autoriser(type_="message"):
    return bool(int(sim().Autoriser(type_, "MICRO")))


def charge():
    return float(sim().Charge())


def actif():
    return bool(int(sim().Actif()))


def service(methode, *args):
    """Appelle ``Labo.Micro.Service`` et décode la réponse JSON."""
    brut = getattr(_iris().cls("Labo.Micro.Service"), methode)(*args)
    return json.loads(str(brut))


def sync_call(host, target, request):
    result = host.SendRequestSync(target, request)
    if isinstance(result, tuple):
        response = result[1] if len(result) > 1 else None
        return result[0], (None if isinstance(response, (int, str, type(None))) else response)
    return result, None


def nombre_a_emettre(par_minute, secondes, reste):
    attendu = par_minute * charge() * secondes / 60.0 + reste
    n = int(attendu)
    return n, attendu - n


def _referentiels():
    now = time.monotonic()
    if not _cache["patients"] or now - _cache["at"] > CACHE_SECONDES:
        iris = _iris()
        _cache["patients"] = [(r[0], r[1], r[2]) for r in iris.sql.exec("SELECT TOP 500 IPP, Nom, Prenom FROM Labo_Ref.Patient ORDER BY ID DESC")]
        _cache["medecins"] = [r[0] for r in iris.sql.exec("SELECT TOP 300 Identifiant FROM Labo_Ref.Medecin WHERE Specialite NOT IN ('Biologie médicale','Anatomopathologie','Génétique médicale')")]
        _cache["at"] = now
    return _cache


def prelevement_simule(emetteur, origine_forcee=None):
    """Message HL7 OML^O21 d'un prélèvement tiré au hasard : un patient, un prescripteur, un type de prélèvement."""
    ref = _referentiels()
    if not ref["patients"] or not ref["medecins"]:
        return None
    ipp, nom, prenom = random.choice(ref["patients"])
    origine = origine_forcee or random.choice(["CONSULTATION", "HOSPITALISATION", "HOSPITALISATION", "VILLE"])
    return hl7.construire_oml(emetteur, ipp, nom, prenom, random.choice(ref["medecins"]), origine, random.choice(TYPES))


def identification_simulee(attendu, automate, emetteur):
    """ORU^R01 d'identification pour une culture en cours : culture stérile ou germe (les urines donnent le plus souvent E. coli)."""
    type_ = attendu["type"]
    germe = ""
    if random.randint(1, 100) <= POSITIF.get(type_, 45):
        germe = "Escherichia coli" if type_ == "URINE" and random.random() < 0.6 else random.choice(list(GERMES))
    return hl7.construire_oru_identification(emetteur, attendu["numero"], "", germe, automate)


def antibiogramme_simule(attendu, automate, emetteur):
    """ORU^R01 d'antibiogramme : résistance aux bêta-lactamines selon le germe (probabilités du jeu de données initial)."""
    resiste = random.randint(1, 100) <= GERMES.get(attendu["germe"], 15)
    lignes = []
    for nom, classe in ANTIBIOTIQUES:
        if classe == "GLYCOPEPTIDE" and attendu["famille"] != "COCCI_GRAM_POSITIF":
            continue
        r = resiste if classe == "BETALACTAMINE" else (resiste and random.random() < 0.1) if classe == "CARBAPENEME" else random.random() < 0.12
        interp = "R" if r else ("I" if random.random() < 0.06 else "S")
        cmi = 16 + random.randint(0, 47) if interp == "R" else 4 + random.randint(0, 3) if interp == "I" else round(0.25 + random.randint(0, 19) / 10, 2)
        lignes.append({"antibiotique": nom, "classe": classe, "cmi": cmi, "interpretation": interp})
    return hl7.construire_oru_antibiogramme(emetteur, attendu["numero"], "", lignes, automate)


def resultat_api(correlation, resultat):
    """Résultat d'un appel d'API, lu par LaboMicro.API.REST après le retour synchrone du service : ^Labo.Micro.Api("Resultat", correlation)."""
    _iris().gref("^Labo.Micro.Api")["Resultat", correlation] = json.dumps(resultat)


def creer_tache(alerte):
    """Tâche de workflow (EnsLib.Workflow.TaskRequest) décrivant l'alerte de résistance à confirmer ; le détail JSON est lu par GET /validations de l'API."""
    iris = _iris()
    r = next(iter(iris.sql.exec(
        "SELECT a.Mecanisme, a.Niveau, a.Culture->Numero, a.Culture->Germe, a.Culture->TypePrelevement, a.Culture->Patient->IPP, a.Culture->Patient->Nom, a.Culture->Patient->Prenom, "
        "a.Etablissement->Nom FROM Labo_Micro.AlerteEpi a WHERE a.ID = ?", int(alerte))), None)
    tache = iris.cls("EnsLib.Workflow.TaskRequest")._New()
    if not r:
        tache._Title = tache._Subject = f"Alerte {alerte} à confirmer"
    else:
        meca, niveau, numero, germe, type_, ipp, nom, prenom, etab = r
        tache._Title = f"Alerte de résistance à confirmer - {meca}"
        tache._Subject = f"{germe} {meca} ({niveau}) : culture {numero} ({type_}), patient {nom} {prenom}"
        tache._Message = json.dumps({"alerte": int(alerte), "culture": numero, "germe": germe, "mecanisme": meca, "niveau": niveau, "typePrelevement": type_,
                                     "etablissement": etab, "patient": {"ipp": ipp, "nom": nom, "prenom": prenom}}, ensure_ascii=False)
    tache._Actions = "Valider,Refaire,Rejeter"
    tache._Priority = 1
    return tache
