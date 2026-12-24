"""HL7 v2 minimal pour les flux LABO (module Python pur, sans dépendance IRIS ni pyprod : testable seul).

Messages pris en charge : ORM^O01 (demande d'analyses), ORU^R01 (résultat), ACK. Séparateurs standard ``|^~\\&``, segments séparés par ``\\r``.
"""
import time
import uuid

SEG = "\r"


def _horodatage():
    return time.strftime("%Y%m%d%H%M%S")


def _msh(emetteur, recepteur, type_msg):
    return f"MSH|^~\\&|{emetteur}|LABO|{recepteur}|LABO|{_horodatage()}||{type_msg}|{uuid.uuid4().hex[:12]}|P|2.5"


CLASSE_PV1 = {"HOSPITALISATION": "I", "CONSULTATION": "O", "URGENCES": "E", "VILLE": "R"}
ORIGINE_PV1 = {v: k for k, v in CLASSE_PV1.items()}
PRIORITE_OBR = {"ROUTINE": "R", "URGENT": "U", "STAT": "S"}
PRIORITE_INV = {v: k for k, v in PRIORITE_OBR.items()}


def construire_orm(emetteur, ipp, nom, prenom, prescripteur, origine, priorite, examens):
    """ORM^O01 : ``examens`` = liste de (code LOINC, libellé)."""
    segs = [_msh(emetteur, "LABOSIL", "ORM^O01"),
            f"PID|1||{ipp}^^^LABO||{nom}^{prenom}",
            f"PV1|1|{CLASSE_PV1.get(origine, 'O')}|||||{prescripteur}^^^"]
    for i, (code, libelle) in enumerate(examens, 1):   # ORM_O01 : un groupe ORC + OBR par examen
        segs.append("ORC|NW")
        segs.append(f"OBR|{i}|||{code}^{libelle}^LN|{PRIORITE_OBR.get(priorite, 'R')}")
    return SEG.join(segs)


def lire_orm(texte):
    """-> {"patient", "prescripteur", "origine", "priorite", "examens": [codes], "emetteur"} ; ValueError si ce n'est pas un ORM^O01 valide."""
    segs = [s.split("|") for s in texte.replace("\n", SEG).split(SEG) if s.strip()]
    if not segs or segs[0][0] != "MSH" or not segs[0][8].startswith("ORM^O01"):
        raise ValueError("message ORM^O01 attendu")
    par = {}
    obr = []
    for s in segs:
        if s[0] == "OBR":
            obr.append(s)
        else:
            par.setdefault(s[0], s)
    if "PID" not in par or not obr:
        raise ValueError("segments PID et OBR obligatoires")
    prescripteur = (par.get("PV1", [""] * 8) + [""] * 8)[7].split("^")[0]
    return {
        "emetteur": segs[0][2],
        "patient": par["PID"][3].split("^")[0],
        "prescripteur": prescripteur,
        "origine": ORIGINE_PV1.get(par.get("PV1", ["", "", "O"])[2], "CONSULTATION"),
        "priorite": PRIORITE_INV.get((obr[0] + [""] * 6)[4], "ROUTINE"),
        "examens": [o[4].split("^")[0] for o in obr],
    }


def construire_oru(emetteur, numero, ipp, code, libelle, valeur, unite, vmin, vmax, automate):
    """ORU^R01 d'un résultat : OBR-2 = numéro de demande (placer order number), OBX-3 = examen, OBX-5 = valeur."""
    drapeau = "L" if valeur < vmin else "H" if valeur > vmax else "N"
    segs = [_msh(emetteur, "LABOSIL", "ORU^R01"),
            f"PID|1||{ipp}^^^LABO",
            f"OBR|1|{numero}||{code}^{libelle}^LN",
            f"OBX|1|NM|{code}^{libelle}^LN||{valeur}|{unite}|{vmin}-{vmax}|{drapeau}|||F|||{_horodatage()}||{automate}"]
    return SEG.join(segs)


def lire_oru(texte):
    """-> {"numero", "patient", "examen", "valeur", "unite", "automate", "emetteur"} ; ValueError si invalide."""
    segs = [s.split("|") for s in texte.replace("\n", SEG).split(SEG) if s.strip()]
    if not segs or segs[0][0] != "MSH" or not segs[0][8].startswith("ORU^R01"):
        raise ValueError("message ORU^R01 attendu")
    obr = next((s for s in segs if s[0] == "OBR"), None)
    obx = next((s for s in segs if s[0] == "OBX"), None)
    pid = next((s for s in segs if s[0] == "PID"), None)
    if not obr or not obx:
        raise ValueError("segments OBR et OBX obligatoires")
    return {
        "emetteur": segs[0][2],
        "numero": obr[2],
        "patient": pid[3].split("^")[0] if pid else "",
        "examen": obx[3].split("^")[0],
        "valeur": float(obx[5]),
        "unite": obx[6] if len(obx) > 6 else "",
        "automate": obx[14] if len(obx) > 14 else "",
    }


def ack(texte, ok=True, erreur=""):
    """ACK d'un message reçu (AA si accepté, AE sinon)."""
    segs = [s.split("|") for s in texte.replace("\n", SEG).split(SEG) if s.strip()]
    ident = segs[0][9] if segs and len(segs[0]) > 9 else ""
    return SEG.join([_msh("LABOSIL", segs[0][2] if segs else "", "ACK"), f"MSA|{'AA' if ok else 'AE'}|{ident}|{erreur}"])
