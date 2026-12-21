"""Flux du distributeur pharmaceutique (namespace PHARMA) : toute la logique non propre à IRIS Interoperability est ici.

Module Python ordinaire (aucune dépendance à intersystems_pyprod), importé par les hôtes de pyprod/PharmaFlux.py. Il ne génère ni ne stocke rien lui-même :
les écritures passent par les classes ObjectScript ``Pharma.Service`` (commande, avancement, réception) et ``Pharma.Sim.Control`` (charge, compteurs), dont les
triggers mettent les cubes PharmaVentes et PharmaStocks à jour en temps réel.

    commandes   Portail | Mobile | EDI | Téléphone  -> CommandeBP -> CommandeStoreBO   -> Pharma.Commande + Pharma.LigneCommande (+ cube PharmaVentes)
    logistique  LogistiqueBS (cadence régulière)    -> LogistiqueBP -> LogistiqueBO     -> statuts Reçue > Préparée > Expédiée > Livrée (+ sorties de stock)
    stocks      ReceptionBS (stocks sous le seuil)  -> ReceptionBP  -> ReceptionStoreBO -> Pharma.MouvementStock (+ cube PharmaStocks)
"""
import json
import random
import time

POIDS_CACHE = {"at": 0.0, "urne": []}
POIDS_CACHE_SECONDES = 300      # liste des pharmacies relue toutes les 5 minutes


def _iris():
    import iris  # pyright: ignore[reportMissingImports]
    return iris


def charge():
    """Coefficient de charge global (``Pharma.Sim.Control.Configurer``)."""
    return float(_iris().cls("Pharma.Sim.Control").Charge())


def autoriser(type_="message"):
    """Garde-fou commun (``Pharma.Sim.Control:Autoriser``) : simulation active, au plus 1 message / 5 s, au plus 1 message de workflow / 15 min."""
    return bool(int(_iris().cls("Pharma.Sim.Control").Autoriser(type_)))


def produit_onereux():
    """Un produit onéreux au hasard (prix fabricant au-dessus du seuil) : sa commande en quantité déclenche une validation humaine."""
    ids = [int(r[0]) for r in _iris().sql.exec("SELECT TOP 20 ID FROM Pharma.Produit WHERE PrixFabricant >= ? ORDER BY PrixFabricant DESC", SEUIL_PRIX_ONEREUX)]
    return random.choice(ids) if ids else None


def composer_panier(pharmacie):
    """Panier aléatoire (simulation) tiré avant l'envoi du message : ``[{"produit", "nom", "quantite", "prixUnitaire"}, ...]``."""
    iris = _iris()
    return decrire(json.loads(str(iris.cls("Pharma.Service").ComposerPanier(int(pharmacie))._ToJSON())))


def decrire(lignes):
    """Complète chaque ligne ``{"produit", "quantite", ...}`` avec la description du produit, pour que la trace visuelle soit lisible (démo) :
    ``nom``, ``prixUnitaire`` (prix distributeur : prix fabricant + 8 %), ``dci``, ``forme``, ``laboratoire``, ``classe`` (ATC niveau 1), ``atc``,
    ``cip13``, ``froid``, ``generique`` et ``description`` (texte de synthèse). Les valeurs déjà présentes sont conservées."""
    iris = _iris()
    resultat = []
    for ligne in lignes or []:
        ref = next(iter(iris.sql.exec(
            "SELECT p.Nom, p.PrixFabricant, p.DCI, p.Forme, p.Laboratoire->Nom, p.ATC1Libelle, p.ATC, p.CIP13, p.Froid, p.Generique FROM Pharma.Produit p WHERE p.ID = ?",
            int(ligne["produit"]))), None)
        l = dict(ligne)
        l["produit"], l["quantite"] = int(ligne["produit"]), int(ligne["quantite"])
        if ref:
            nom, prix, dci, forme, labo, classe, atc, cip, froid, generique = ref
            l.setdefault("nom", nom)
            l.setdefault("prixUnitaire", round(float(prix) * 1.08, 2))
            l.update({"dci": dci or "", "forme": forme or "", "laboratoire": labo or "", "classe": classe or "", "atc": atc or "", "cip13": cip or "",
                      "froid": bool(int(froid or 0)), "generique": bool(int(generique or 0))})
            details = ", ".join(x for x in (dci, forme) if x)
            l["description"] = (f"{nom}" + (f" ({details})" if details else "") + (f", {labo}" if labo else "") + (f" · {classe}" if classe else "")
                                + (" · générique" if l["generique"] else "") + (" · chaîne du froid" if l["froid"] else "")
                                + (f" · CIP {cip}" if cip else ""))
        else:
            l.setdefault("nom", "?")
            l.setdefault("prixUnitaire", 0.0)
            l["description"] = f"Produit {l['produit']} (inconnu)"
        resultat.append(l)
    return resultat


def enrichir(lignes):
    """Lignes d'une commande explicite (API) avec la description des produits (voir ``decrire``)."""
    return decrire(lignes)


def texte_commande(lignes):
    """Une ligne de texte par produit : « 4 × Nom (DCI, forme), Laboratoire · classe » (message CommandeMsg, trace visuelle)."""
    return " | ".join(f"{l['quantite']} × {l.get('description') or l.get('nom') or l['produit']}" for l in lignes or [])


def resume_commande(pharmacie, lignes):
    """(nom de la pharmacie, montant HT estimé) d'une commande, pour le message CommandeMsg."""
    iris = _iris()
    ph = next(iter(iris.sql.exec("SELECT Nom || ' (' || Ville || ')', RemiseNegociee FROM Pharma.Pharmacie WHERE ID = ?", int(pharmacie))), ["?", 0])
    remise = float(ph[1] or 0)
    montant = sum(int(l["quantite"]) * float(l.get("prixUnitaire", 0)) * (1 - remise / 100) for l in lignes or [])
    return ph[0], round(montant, 2)


def lieux_pharmacie(pharmacie):
    """Localisation d'une commande avant son enregistrement : qui commande (pharmacie, ville, département, région) et quelle agence la traitera (message CommandeMsg)."""
    iris = _iris()
    r = next(iter(iris.sql.exec(
        "SELECT p.Nom, p.Ville, p.Departement, p.Region, p.Groupement, e.Code, e.Nom, e.Region FROM Pharma.Pharmacie p LEFT JOIN Pharma.Entrepot e ON e.ID = p.Entrepot WHERE p.ID = ?",
        int(pharmacie))), None)
    if not r:
        return {}
    return {"pharmacie_ville": r[1], "pharmacie_departement": r[2], "pharmacie_region": r[3], "groupement": r[4],
            "agence": f"{r[6]} ({r[5]})" if r[5] else None, "agence_region": r[7],
            "demandeur": f"{r[0]} — {r[1]} ({r[2]}), {r[3]}", "destinataire": f"{r[6]} ({r[5]}), {r[7]}" if r[5] else None}


_ETAPES = {
    "Préparée": ("Préparation", "où", "pour"),
    "Expédiée": ("Expédition", "à partir de", "vers"),
    "Livrée": ("Livraison", "depuis", "à"),
}


def lieux_statut(commande, vers):
    """Localisation d'un changement d'état (message StatutMsg) : préparée (où ? pour qui ?), expédiée (de où ? vers où ?), livrée (depuis où ? où ?)."""
    iris = _iris()
    r = next(iter(iris.sql.exec(
        "SELECT c.Pharmacie->Nom, c.Pharmacie->Ville, c.Pharmacie->Departement, c.Pharmacie->Region, c.Entrepot->Code, c.Entrepot->Nom, c.Entrepot->Region, c.Canal "
        "FROM Pharma.Commande c WHERE c.ID = ?", int(commande))), None)
    if not r:
        return {}
    agence, ph = f"{r[5]} ({r[4]}), {r[6]}", f"{r[0]} — {r[1]} ({r[2]}), {r[3]}"
    etape = _ETAPES.get(vers, ("Étape", "de", "vers"))
    d = {"etape": etape[0], "pharmacie": f"{r[0]} ({r[1]})", "pharmacie_ville": r[1], "pharmacie_departement": r[2], "pharmacie_region": r[3],
         "agence": f"{r[5]} ({r[4]})", "agence_region": r[6], "canal": r[7]}
    if vers == "Préparée":
        d.update(lieu_depart=agence, lieu_arrivee=ph, description=f"Préparée à {agence}, pour {ph}")
    elif vers == "Expédiée":
        d.update(lieu_depart=agence, lieu_arrivee=ph, description=f"Expédiée à partir de {agence}, vers {ph}")
    elif vers == "Livrée":
        d.update(lieu_depart=agence, lieu_arrivee=ph, description=f"Livrée depuis {agence}, à {ph}")
    else:
        d.update(lieu_depart=agence, lieu_arrivee=ph, description=f"{vers} : agence {agence}, pharmacie {ph}")
    return d


def is_ok(status):
    """Un statut pyprod / IRIS est OK s'il vaut 1 (ou s'il se convertit en ``True``)."""
    try:
        return int(status) == 1
    except (TypeError, ValueError):
        return bool(status)


def sync_call(host, target, request):
    """SendRequestSync renvoie (statut, réponse), ou le statut seul quand il n'y a pas de réponse."""
    result = host.SendRequestSync(target, request)
    if isinstance(result, tuple):
        response = result[1] if len(result) > 1 else None
        return result[0], (None if isinstance(response, (int, str, type(None))) else response)
    return result, None


def pharmacie_au_hasard():
    """Pharmacie tirée avec une probabilité proportionnelle à son poids (volume d'achat relatif)."""
    now = time.monotonic()
    if not POIDS_CACHE["urne"] or now - POIDS_CACHE["at"] > POIDS_CACHE_SECONDES:
        iris = _iris()
        urne = []
        for pid, poids in iris.sql.exec("SELECT ID, Poids FROM Pharma.Pharmacie"):
            urne.extend([int(pid)] * max(1, int(float(poids) * 10)))
        POIDS_CACHE.update(at=now, urne=urne)
    return random.choice(POIDS_CACHE["urne"]) if POIDS_CACHE["urne"] else None


def nombre_a_emettre(par_minute, secondes, reste):
    """Nombre entier de messages à émettre sur ``secondes`` à la cadence ``par_minute`` ; ``reste`` porte la partie fractionnaire d'un appel au suivant.
    Renvoie (n, nouveau reste)."""
    attendu = reste + par_minute * charge() * secondes / 60.0
    n = int(attendu)
    return n, attendu - n


# ----------------------------------------------------------------------------------------------------------------------
# Écritures (opérations)
# ----------------------------------------------------------------------------------------------------------------------
def creer_commande(pharmacie, canal, lignes=None, session=None):
    """Crée la commande et son panier (stock vérifié par pharmacie / agence) ; renvoie (ID de commande ou None, nombre de lignes).
    ``lignes`` : panier explicite ``[{"produit": ID, "quantite": N}, ...]`` (commande passée par l'API) ; sinon un panier est composé au hasard (simulation)."""
    iris = _iris()
    if lignes:
        commande = iris.cls("Pharma.Service").CreerCommandeLignes(int(pharmacie), canal, iris.cls("%Library.DynamicArray")._FromJSON(json.dumps(lignes)))
    else:
        commande = iris.cls("Pharma.Service").CreerCommande(int(pharmacie), "", canal, 0)
    if commande and session:
        iris.sql.exec("UPDATE Pharma.Commande SET Session = ? WHERE ID = ?", int(session), int(commande))   # lien vers la trace visuelle
    if not commande:
        return None, 0       # aucun produit disponible dans l'agence : rien n'est enregistré
    lignes = next(iter(iris.sql.exec("SELECT COUNT(*) FROM Pharma.LigneCommande WHERE Commande = ?", int(commande))))[0]
    iris.cls("Pharma.Sim.Control").Inc("Commandes")
    iris.cls("Pharma.Sim.Control").Inc("Commandes" + canal)
    return int(commande), int(lignes)


def actif():
    """Simulation active (``Pharma.Sim.Control:Actif``). Les changements d'état d'une commande existante ne sont pas plafonnés comme les nouveaux messages simulés."""
    return bool(int(_iris().cls("Pharma.Sim.Control").Actif()))


def commandes_a_avancer():
    """Commandes dont le délai de statut est écoulé : ``[{"commande", "de", "vers", "session"}, ...]`` (``Pharma.Sim.Control:CommandesAAvancer``)."""
    return json.loads(str(_iris().cls("Pharma.Sim.Control").CommandesAAvancer()._ToJSON()))


def avancer_commande(commande):
    """Fait avancer UNE commande d'un statut (sortie de stock à l'expédition) ; renvoie le nouveau statut. Le cube PharmaVentes suit (trigger)."""
    iris = _iris()
    statut = str(iris.cls("Pharma.Service").Avancer(int(commande)))
    iris.cls("Pharma.Sim.Control").Inc("Avances", 1)
    return statut


def avancer_commandes():
    """Fait avancer les commandes dont le délai de statut est écoulé ; renvoie leur nombre."""
    return int(_iris().cls("Pharma.Sim.Control").AvancerCommandes())


def stocks_bas(maximum):
    """Références sous le seuil de réapprovisionnement : liste de (produit, entrepôt, quantité manquante)."""
    iris = _iris()
    return [(int(p), int(e), int(q)) for p, e, q in iris.sql.exec(
        f"SELECT TOP {int(maximum)} Produit, Entrepot, Cible-Quantite FROM Pharma.StockCourant WHERE Quantite < Seuil ORDER BY Quantite")]


def detail_reception(produit, entrepot, quantite):
    """Contexte lisible d'une réception pour le message ReceptionMsg (Visual Trace) : produit, laboratoire, agence, niveau de stock et motif du réapprovisionnement."""
    iris = _iris()
    p = next(iter(iris.sql.exec(
        "SELECT p.Nom, p.DCI, p.CIP13, p.Forme, p.Laboratoire->Nom, p.PrixFabricant, p.Froid FROM Pharma.Produit p WHERE p.ID = ?", int(produit))), None)
    e = next(iter(iris.sql.exec("SELECT Code, Nom, Region FROM Pharma.Entrepot WHERE ID = ?", int(entrepot))), None)
    s = next(iter(iris.sql.exec("SELECT Quantite, Seuil, Cible FROM Pharma.StockCourant WHERE Produit = ? AND Entrepot = ?", int(produit), int(entrepot))), None)
    d = {"motif": "Réapprovisionnement", "declencheur": "Stock sous le seuil de réapprovisionnement (surveillance automatique du stock courant)"}
    if p:
        d.update(produit_nom=p[0], dci=p[1], cip13=p[2], forme=p[3], laboratoire=p[4], prix_fabricant=float(p[5]), chaine_du_froid=bool(p[6]),
                 valeur_estimee=round(int(quantite) * float(p[5]), 2))
    if e:
        d.update(agence=f"{e[1]} ({e[0]})", region=e[2])
    if s:
        d.update(stock_avant=int(s[0]), seuil=int(s[1]), cible=int(s[2]))
        d["motif"] = f"Stock {int(s[0])} sous le seuil {int(s[1])} : commande de {int(quantite)} boîtes pour revenir à la cible {int(s[2])}"
    d["description"] = f"{int(quantite)} × {d.get('produit_nom', produit)} ({d.get('laboratoire', '?')}) → {d.get('agence', entrepot)}"
    return d


def resultat_reception(mouvement):
    """Ce que la réception a produit, pour le message ReceptionResult : lot, péremption, valeur et stock après le mouvement."""
    iris = _iris()
    m = next(iter(iris.sql.exec(
        "SELECT Produit, Entrepot, Quantite, Lot, TO_CHAR(Peremption, 'YYYY-MM-DD'), Valeur, DateHeure FROM Pharma.MouvementStock WHERE ID = ?", int(mouvement))), None)
    if not m:
        return {}
    s = next(iter(iris.sql.exec("SELECT Quantite, Seuil, Cible FROM Pharma.StockCourant WHERE Produit = ? AND Entrepot = ?", int(m[0]), int(m[1]))), None)
    d = {"quantite_recue": int(m[2]), "lot": m[3], "peremption": str(m[4]), "valeur": float(m[5] or 0), "date_heure": str(m[6])}
    if s:
        d.update(stock_apres=int(s[0]), seuil=int(s[1]), cible=int(s[2]), sous_le_seuil=int(s[0]) < int(s[1]))
        d["resume"] = f"Mouvement n°{int(mouvement)} : +{int(m[2])} boîtes (lot {m[3]}), stock porté à {int(s[0])} (seuil {int(s[1])}, cible {int(s[2])})"
    return d


def receptionner(produit, entrepot, quantite, session=None):
    """Réception d'une livraison fournisseur ; renvoie l'ID du mouvement de stock."""
    iris = _iris()
    mouvement = iris.cls("Pharma.Service").Receptionner(int(produit), int(entrepot), int(quantite), "", int(session or 0))   # session : lien vers la trace visuelle
    iris.cls("Pharma.Sim.Control").Inc("Receptions")
    return int(mouvement)


def resultat_api(correlation, resultat):
    """Dépose le résultat d'un appel de l'API (lu par Pharma.API.REST juste après le retour synchrone du service) : ^Pharma.Api("Resultat", correlation)."""
    _iris().gref("^Pharma.Api")["Resultat", correlation] = json.dumps(resultat)


# ----------------------------------------------------------------------------------------------------------------------
# Validation humaine des commandes complexes (workflow)
# ----------------------------------------------------------------------------------------------------------------------
SEUIL_MONTANT_HT = 3000         # au-delà, la commande passe par un valideur
SEUIL_PRIX_ONEREUX = 100        # prix fabricant à partir duquel un produit est « onéreux »
SEUIL_QTE_ONEREUX = 3
SEUIL_QTE_FROID = 10


SEUIL_DEUX_NIVEAUX = 10000     # au-delà, la commande suit le processus BPL à deux niveaux (pharmacien responsable puis direction commerciale)


def analyser_commande(pharmacie, lignes):
    """Évalue une commande passée par l'API : renvoie (motifs de validation humaine, montant estimé en € HT).
    Règles : montant élevé, médicament onéreux en quantité, chaîne du froid en quantité importante, produit en tension dans l'agence."""
    if not lignes:
        return [], 0.0
    iris = _iris()
    remise = float(next(iter(iris.sql.exec("SELECT RemiseNegociee FROM Pharma.Pharmacie WHERE ID = ?", int(pharmacie))), [0])[0] or 0)
    agence = next(iter(iris.sql.exec("SELECT Entrepot FROM Pharma.Pharmacie WHERE ID = ?", int(pharmacie))), [None])[0]
    montant, onereux, froid, tension = 0.0, [], [], []
    for ligne in lignes:
        produit, quantite = int(ligne["produit"]), int(ligne["quantite"])
        ref = next(iter(iris.sql.exec("SELECT Nom, PrixFabricant, Froid FROM Pharma.Produit WHERE ID = ?", produit)), None)
        if ref is None:
            continue
        nom, prix, est_froid = ref[0], float(ref[1]), bool(ref[2])
        montant += quantite * prix * 1.08 * (1 - remise / 100)
        if prix >= SEUIL_PRIX_ONEREUX and quantite >= SEUIL_QTE_ONEREUX:
            onereux.append(nom)
        if est_froid and quantite > SEUIL_QTE_FROID:
            froid.append(nom)
        stock = next(iter(iris.sql.exec("SELECT Quantite, Seuil FROM Pharma.StockCourant WHERE Produit = ? AND Entrepot = ?", produit, agence)), None)
        if stock is not None and int(stock[0]) < int(stock[1]):
            tension.append(nom)
    motifs = []
    if montant > SEUIL_MONTANT_HT:
        motifs.append(f"Montant élevé : {montant:,.0f} € HT (seuil {SEUIL_MONTANT_HT} €)".replace(",", " "))
    if onereux:
        motifs.append("Médicament onéreux en quantité : " + ", ".join(onereux))
    if froid:
        motifs.append("Chaîne du froid, quantité importante : " + ", ".join(froid))
    if tension:
        motifs.append("Produit en tension dans l'agence (allocation à arbitrer) : " + ", ".join(tension))
    return motifs, montant


def detail_commande(pharmacie, canal, lignes, motifs):
    """Détail d'une commande à valider : (nom de la pharmacie, JSON affiché par les UI des professionnels, dans le message de la tâche de workflow)."""
    iris = _iris()
    nom = next(iter(iris.sql.exec("SELECT Nom || ' (' || Ville || ')' FROM Pharma.Pharmacie WHERE ID = ?", int(pharmacie))), ["?"])[0]
    detail = []
    for ligne in lignes:
        ref = next(iter(iris.sql.exec("SELECT Nom FROM Pharma.Produit WHERE ID = ?", int(ligne["produit"]))), ["?"])
        detail.append({"produit": int(ligne["produit"]), "nom": ref[0], "quantite": int(ligne["quantite"])})
    return nom, json.dumps({"pharmacie": int(pharmacie), "pharmacieNom": nom, "canal": canal, "motifs": motifs, "lignes": detail}, ensure_ascii=False)


def creer_demande_bpl(pharmacie, canal, lignes, motifs, montant):
    """Message d'entrée du processus BPL (Pharma.BPL.Demande), avec le même détail que les tâches du processus pyprod."""
    iris = _iris()
    nom, detail = detail_commande(pharmacie, canal, lignes, motifs)
    demande = iris.cls("Pharma.BPL.Demande")._New()
    demande.Pharmacie = int(pharmacie)
    demande.PharmacieNom = nom
    demande.Canal = canal
    demande.Montant = round(montant, 2)
    demande.Resume = f"Commande à valider - {nom} ({len(lignes)} ligne(s), canal {canal})"
    demande.Motifs = " ; ".join(motifs)
    demande.Detail = detail
    demande.PanierJSON = json.dumps(lignes)
    return demande


def creer_tache(role_cible, pharmacie, canal, lignes, motifs):
    """Tâche de workflow (EnsLib.Workflow.TaskRequest) décrivant la commande à valider. Le détail est en JSON dans le message : l'UI des professionnels le lit
    par l'API (GET /validations)."""
    iris = _iris()
    nom, detail = detail_commande(pharmacie, canal, lignes, motifs)
    tache = iris.cls("EnsLib.Workflow.TaskRequest")._New()
    tache._Title = f"Commande à valider - {nom}"
    tache._Subject = f"Commande à valider - {nom} ({len(lignes)} ligne(s), canal {canal})"
    tache._Message = detail
    tache._Actions = "Valider,Refuser"
    tache._Priority = 2
    return tache
