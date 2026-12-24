"""HL7 v2 de la microbiologie (module Python pur, testable seul) : OML^O21 (demande de culture), ORU^R01 d'identification et d'antibiogramme, ACK.

Séparateurs standard ``|^~\\&``, segments séparés par ``\\r``. OBR-2 porte le numéro de culture ; l'identification est un OBX « ORG », l'antibiogramme une suite d'OBX « ATB »
(OBX-3 = ATB^antibiotique^L, OBX-4 = classe, OBX-5 = CMI, OBX-8 = S, I ou R).
"""
import time
import uuid

SEG = "\r"
CLASSE_PV1 = {"HOSPITALISATION": "I", "CONSULTATION": "O", "URGENCES": "E", "VILLE": "R"}


def _horodatage():
    return time.strftime("%Y%m%d%H%M%S")


def _msh(emetteur, recepteur, type_msg):
    return f"MSH|^~\\&|{emetteur}|LABO|{recepteur}|LABO|{_horodatage()}||{type_msg}|{uuid.uuid4().hex[:12]}|P|2.5"


def _segments(texte):
    return [s.split("|") for s in texte.replace("\n", SEG).split(SEG) if s.strip()]


def construire_oml(emetteur, ipp, nom, prenom, prescripteur, origine, type_prelevement):
    """OML^O21 : demande de culture bactériologique ; SPM-4 = type de prélèvement."""
    return SEG.join([_msh(emetteur, "LABOMICRO", "OML^O21"),
                     f"PID|1||{ipp}^^^LABO||{nom}^{prenom}",
                     f"PV1|1|{CLASSE_PV1.get(origine, 'O')}|||||{prescripteur}^^^",
                     "ORC|NW",
                     "OBR|1|||CULT^Culture bactériologique^L",   # OML_O21 : le SPM suit l'OBR
                     f"SPM|1|||{type_prelevement}^{type_prelevement.capitalize()}^L"])


def lire_oml(texte):
    """-> {"emetteur", "patient", "prescripteur", "type"} ; ValueError si ce n'est pas un OML^O21 valide."""
    segs = _segments(texte)
    if not segs or segs[0][0] != "MSH" or not segs[0][8].startswith("OML^O21"):
        raise ValueError("message OML^O21 attendu")
    par = {}
    for s in segs:
        par.setdefault(s[0], s)
    if "PID" not in par or "SPM" not in par:
        raise ValueError("segments PID et SPM obligatoires")
    return {"emetteur": segs[0][2], "patient": par["PID"][3].split("^")[0],
            "prescripteur": (par.get("PV1", [""] * 8) + [""] * 8)[7].split("^")[0], "type": par["SPM"][4].split("^")[0]}


def construire_oru_identification(emetteur, numero, ipp, germe, automate):
    """ORU^R01 d'identification : germe, ou « NEGATIF » pour une culture stérile."""
    return SEG.join([_msh(emetteur, "LABOMICRO", "ORU^R01"), f"PID|1||{ipp}^^^LABO", f"OBR|1|{numero}||ORG^Identification^L",
                     f"OBX|1|ST|ORG^Organisme^L||{germe or 'NEGATIF'}||||||F|||{_horodatage()}||{automate}"])


def construire_oru_antibiogramme(emetteur, numero, ipp, lignes, automate):
    """ORU^R01 d'antibiogramme : ``lignes`` = liste de dicts {antibiotique, classe, cmi, interpretation}."""
    segs = [_msh(emetteur, "LABOMICRO", "ORU^R01"), f"PID|1||{ipp}^^^LABO", f"OBR|1|{numero}||ATB^Antibiogramme^L"]
    for i, l in enumerate(lignes, 1):
        segs.append(f"OBX|{i}|NM|ATB^{l['antibiotique']}^L|{l['classe']}|{l['cmi']}|mg/L||{l['interpretation']}|||F|||{_horodatage()}||{automate}")
    return SEG.join(segs)


def lire_oru(texte):
    """-> {"type": "identification"|"antibiogramme", "numero", "patient", "emetteur", "germe" | "lignes"} ; ValueError si invalide."""
    segs = _segments(texte)
    if not segs or segs[0][0] != "MSH" or not segs[0][8].startswith("ORU^R01"):
        raise ValueError("message ORU^R01 attendu")
    obr = next((s for s in segs if s[0] == "OBR"), None)
    obx = [s for s in segs if s[0] == "OBX"]
    pid = next((s for s in segs if s[0] == "PID"), None)
    if not obr or not obx:
        raise ValueError("segments OBR et OBX obligatoires")
    r = {"emetteur": segs[0][2], "numero": obr[2], "patient": pid[3].split("^")[0] if pid else "", "automate": (obx[0] + [""] * 17)[16]}
    if obr[4].startswith("ORG"):
        germe = obx[0][5]
        r.update(type="identification", germe="" if germe == "NEGATIF" else germe)
    elif obr[4].startswith("ATB"):
        r.update(type="antibiogramme", lignes=[{"antibiotique": o[3].split("^")[1], "classe": o[4], "cmi": float(o[5]), "interpretation": o[8]} for o in obx])
    else:
        raise ValueError("OBR-4 : ORG ou ATB attendu")
    return r


def ack(texte, ok=True, erreur=""):
    segs = _segments(texte)
    ident = segs[0][9] if segs and len(segs[0]) > 9 else ""
    return SEG.join([_msh("LABOMICRO", segs[0][2] if segs else "", "ACK"), f"MSA|{'AA' if ok else 'AE'}|{ident}|{erreur}"])
