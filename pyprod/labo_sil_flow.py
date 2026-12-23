"""Logique des flux SIL (namespace LABOSIL) : module Python ordinaire (aucune dépendance à intersystems_pyprod), importé par LaboSilFlux.py.

Toutes les écritures passent par la classe ObjectScript ``Labo.SIL.Service`` ; la simulation (qui fabrique les messages HL7 des sources) est ici.
Chaque activité simulée est un message de production : DPI / prescripteurs / urgences -> ORM^O01, automates / sous-traitant -> ORU^R01, ActiviteBS -> statuts.
"""
import json
import random
import time

import labo_hl7 as hl7

_cache = {"at": 0.0, "patients": [], "medecins": [], "examens": []}
CACHE_SECONDES = 300


def _iris():
    import iris  # pyright: ignore[reportMissingImports]
    return iris


def sim():
    return _iris().cls("Labo.Common.Sim")


def autoriser(type_="message"):
    return bool(int(sim().Autoriser(type_, "SIL")))


def charge():
    return float(sim().Charge())


def actif():
    return bool(int(sim().Actif()))


def inc(nom, n=1):
    sim().Inc("SIL", nom, n)


def service(methode, *args):
    """Appelle ``Labo.SIL.Service`` et décode la réponse JSON."""
    brut = getattr(_iris().cls("Labo.SIL.Service"), methode)(*args)
    return json.loads(str(brut))


def message_hl7(texte, doctype):
    """Message ``EnsLib.HL7.Message`` (segments lisibles dans la Visual Trace) à partir du texte HL7 v2 ; ``doctype`` ex. ``2.5:ORM_O01``."""
    iris = _iris()
    msg = iris.cls("EnsLib.HL7.Message").ImportFromString(texte.replace("\n", "\r"), iris.ref(1))
    msg.DocType = doctype
    return msg


def texte_hl7(msg):
    """Texte HL7 v2 (segments séparés par \\r) d'un ``EnsLib.HL7.Message``."""
    return str(msg.RawContent)


def sync_call(host, target, request, description=""):
    result = host.SendRequestSync(target, request, description=description)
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
        _cache["examens"] = [(r[0], r[1]) for r in iris.sql.exec("SELECT Code, Libelle FROM Labo_Ref.Examen WHERE Discipline IN ('HEMATOLOGIE','BIOCHIMIE','HORMONOLOGIE','IMMUNOLOGIE','COAGULATION')")]
        _cache["at"] = now
    return _cache


def demande_simulee(emetteur, origine_forcee=None):
    """Message HL7 ORM^O01 d'une demande tirée au hasard : un patient, un prescripteur, 1 à 4 examens du SIL."""
    ref = _referentiels()
    if not ref["patients"] or not ref["medecins"] or not ref["examens"]:
        return None
    ipp, nom, prenom = random.choice(ref["patients"])
    origine = origine_forcee or random.choice(["CONSULTATION", "HOSPITALISATION", "HOSPITALISATION", "VILLE"])
    priorite = random.choice(["URGENT", "STAT"]) if origine == "URGENCES" else ("URGENT" if random.random() < 0.15 else "ROUTINE")
    examens = random.sample(ref["examens"], random.randint(1, 4))
    return hl7.construire_orm(emetteur, ipp, nom, prenom, random.choice(ref["medecins"]), origine, priorite, examens)


def resultat_simule(attendu, automate, emetteur):
    """Message HL7 ORU^R01 pour un examen attendu : valeur le plus souvent normale, parfois hors normes, rarement critique."""
    lo, hi = float(attendu["min"]), float(attendu["max"])
    w = hi - lo
    r = random.randint(0, 999)
    if w == 0:
        val = 0.0
    elif r < 80:
        val = lo - w * 0.1 * (random.randint(1, 10) / 3)
    elif r < 180:
        val = hi + w * 0.1 * (random.randint(1, 10) / 3)
    elif r < 190:
        val = lo - w * 0.6
    elif r < 200:
        val = hi + w * 0.6
    else:
        val = lo + w * random.random()
    val = round(max(val, 0.0), 3)
    return hl7.construire_oru(emetteur, attendu["numero"], "", attendu["examen"], attendu["libelle"], val, attendu["unite"] or "", lo, hi, automate)


def automate_au_hasard(type_):
    rs = [r[0] for r in _iris().sql.exec("SELECT Code FROM Labo_SIL.Automate WHERE Type = ? AND Statut = 'EN_SERVICE'", type_)]
    return random.choice(rs) if rs else ""


def resultat_api(correlation, resultat):
    """Résultat d'un appel d'API, lu par LaboSil.API.REST après le retour synchrone du service : ^Labo.SIL.Api("Resultat", correlation)."""
    _iris().gref("^Labo.SIL.Api")["Resultat", correlation] = json.dumps(resultat)



def creer_tache(resultat):
    """Tâche de workflow (EnsLib.Workflow.TaskRequest) décrivant le résultat à valider ; le détail JSON est lu par GET /validations de l'API SIL."""
    iris = _iris()
    r = next(iter(iris.sql.exec(
        "SELECT r.Demande->Numero, r.Examen->Code, r.Examen->Libelle, r.Valeur, r.Examen->Unite, r.Examen->ValeurMin, r.Examen->ValeurMax, r.Interpretation, "
        "r.Demande->Patient->IPP, r.Demande->Patient->Nom, r.Demande->Patient->Prenom FROM Labo_SIL.Resultat r WHERE r.ID = ?", int(resultat))), None)
    tache = iris.cls("EnsLib.Workflow.TaskRequest")._New()
    if not r:
        tache._Title = tache._Subject = f"Résultat {resultat} à valider"
    else:
        numero, code, libelle, valeur, unite, vmin, vmax, interp, ipp, nom, prenom = r
        tache._Title = f"Résultat à valider - {libelle}"
        tache._Subject = f"{libelle} = {valeur} {unite or ''} (normes {vmin}–{vmax}) : {'CRITIQUE' if interp in ('CB', 'CH') else 'sous-traitant'} — demande {numero}, patient {nom} {prenom}"
        tache._Message = json.dumps({"resultat": int(resultat), "demande": numero, "examen": code, "libelle": libelle, "valeur": float(valeur), "unite": unite, "min": float(vmin),
                                     "max": float(vmax), "interpretation": interp, "patient": {"ipp": ipp, "nom": nom, "prenom": prenom}}, ensure_ascii=False)
    tache._Actions = "Valider,Refaire,Rejeter"
    tache._Priority = 1
    return tache
