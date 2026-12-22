# Démonstration PHARMA : distributeur pharmaceutique

Namespace IRIS **PHARMA** : une démonstration pour des distributeurs pharmaceutiques, qui montre les quatre technologies d'IRIS agissant comme un seul produit.
Toutes les données sont **fictives** (laboratoires, pharmacies, prix, volumes) ; seules les molécules et les codes ATC sont réels.

| Technologie | Dans la démo |
|---|---|
| **Stockage multi-modèle** | tables relationnelles (référentiels, commandes, stock courant) ; **stockage colonne** pour les tables de faits `Pharma.LigneCommande` et `Pharma.MouvementStock` (agrégats rapides) |
| **Analytics** | cubes `PharmaVentes` et `PharmaStocks`, mis à jour **en temps réel** par triggers (`Pharma.CubeSync`) ; Analyzer, listings, 22 pivots et 3 tableaux de bord DSW (`src/Pharma/Analytics/`, générés par `scripts/gen_pharma_dashboards.py`, dossier BI `Pharma`) : `http://localhost:8480/dsw/index.html#/PHARMA/Pharma/Ventes.dashboard` |
| **Interopérabilité** | production pyprod `PharmaFlux.PharmaProduction` : commandes par 4 canaux, logistique, réceptions fournisseurs, validation humaine ; un processus **BPL** graphique à deux niveaux |
| **Applications** | API REST `/pharma/api` (OpenAPI, Swagger UI) ; `POST /commandes` déclenche un flux d'interopérabilité |

## Schémas

### Architecture
![Architecture](docs/pharma/architecture.png)

### Cas d'usage
![Cas d'usage](docs/pharma/cas-usage.png)

### Circuits de traitement d'une commande
![Circuits de validation](docs/pharma/circuits-validation.png)

### Scénarios de démonstration
![Scénarios de démo](docs/pharma/scenarios-demo.png)

Les PNG sont générés par `python3 docs/pharma/generer_schemas.py` (matplotlib).

## Démarrage

Tout est déployé au démarrage du container (`scripts/bootstrap-iris.sh`, étape 10 : `scripts/bootstrap-pharma.sh`) : bases et namespace par `iris-merge.cpf`, puis classes, comptes, jeu de données
(24 mois, environ 45 s, seulement s'il est vide), cubes, flux pyprod et démarrage de la production. `PHARMA_SIM=0` : sans commandes simulées ; `PHARMA_RESEED=1` : régénère les données.
Rechargement à chaud des flux : `scripts/pharma-load.sh`.

## Données

12 laboratoires, 5 agences, 58 pharmacies, 231 produits, environ 25 000 commandes et 155 000 lignes sur 24 mois. Régénération : `Do ##class(Pharma.Seed).Run(24)`.

## Flux en temps réel (pyprod)

| Flux | Services (BS) → processus (BP) → opération (BO) | Écrit dans |
|---|---|---|
| Commandes | `PortailBS`, `MobileBS`, `EdiBS`, `TelephoneBS` → `CommandeBP` → `CommandeStoreBO` | `Pharma.Commande`, `Pharma.LigneCommande` (cube PharmaVentes) |
| Logistique | `LogistiqueBS` → `LogistiqueBP` → `LogistiqueBO` | statuts Reçue, Préparée, Expédiée, Livrée ; sorties de stock |
| Réceptions | `ReceptionBS` → `ReceptionBP` → `ReceptionStoreBO` | `Pharma.MouvementStock`, `Pharma.StockCourant` (cube PharmaStocks) |
| API | `ApiBS` (sans adaptateur) → `CommandeBP`, `ValidationBP` ou le BPL | selon la commande |

Charge : `Do ##class(Pharma.Sim.Control).Configurer(charge, vitesse)` (par exemple `(3,4)` : trois fois plus de commandes, logistique quatre fois plus rapide) ; `Do ##class(Pharma.Sim.Control).Status()`.
Les cadences par canal sont dans `PharmaConfig` (`pyprod/PharmaProduction.py`).

Le message `PharmaFlux.CommandeMsg` porte tout le détail de la commande dans la Visual Trace (onglet Contents) : pharmacie et nom, canal, montant HT estimé, lignes (produit, nom, quantité, prix unitaire) et, pour une commande à valider, les motifs. Les commandes simulées tirent leur panier avant l'envoi du message (`Pharma.Service:ComposerPanier`), et la réponse `CommandeResult` donne le numéro de commande.

## Validation humaine (workflow) et Visual Trace

Une commande passée par l'API qui déclenche une règle (montant supérieur à 3 000 € HT, médicament onéreux en quantité, chaîne du froid en quantité, produit en tension) n'est pas enregistrée tout de suite :
l'API répond **202 « En validation »** avec le numéro de session et le lien vers la trace. Deux circuits, au choix (`"circuit": "auto" | "pyprod" | "bpl"`) :

* **pyprod** : `ValidationBP` crée une tâche pour le rôle « Validation commandes » et reste suspendu jusqu'à la décision ;
* **BPL** (`Pharma.BPL.ValidationDeuxNiveaux`, à ouvrir dans le Business Process Designer) : pharmacien responsable, puis, au-delà de 10 000 € HT, direction commerciale (rôle « Direction commerciale »), puis enregistrement.

`auto` choisit le BPL au-delà de 10 000 € HT, sinon pyprod. Les valideurs utilisent l'API : `GET /validations` (leur liste de travail), `POST /validations/{id}` (`Valider` ou `Refuser`), ce qui permet d'intégrer l'écran de validation aux UI des professionnels.
La trace complète (tâche créée, réponse du valideur, enregistrement) se lit dans le **Visual Trace** : `/csp/healthshare/pharma/EnsPortal.VisualTrace.zen?SESSIONID=n`.

Comptes IRIS de démonstration (mot de passe `IRIS4Good/`, à changer hors démo). Ils sont créés dans `iris-merge.cpf` (rôle `PharmaValideur` + `CreateUser` avec `PasswordHash` PBKDF2-SHA512) ; `Pharma.Setup:Workflow` ajoute ensuite les privilèges SQL et les membres des rôles de workflow :
`pharmacien.resp`, `logistique.resp` (rôle « Validation commandes »), `direction.co` (rôles « Validation commandes » et « Direction commerciale »). `_SYSTEM` garde son mot de passe `SYS`.

## Portail de workflow (Angular, port 4204)

`http://localhost:4204` : connexion avec l'un des comptes de démo (mot de passe `IRIS4Good/`), liste de travail par utilisateur (tâches des rôles dont il est membre, actualisation toutes les 3 s), validation/refus, création de commandes (scénarios rapides simple / 1 niveau / 2 niveaux BPL), suivi des flux et lien vers le Visual Trace. Un sélecteur permet de changer d'utilisateur. La page « Scénarios de démo » déroule les 6 scénarios en un clic (mesure du temps réel, liens Analyzer, commandes simple / 1 niveau / BPL, validation « en tant que » pharmacien.resp puis direction.co, Swagger) avec lien vers le Visual Trace de chaque session. La liste de travail est aussi intégrée en bas de la page « Scénarios de démo ». La page « DeepSee » intègre les tableaux de bord DeepSee du dossier `Pharma` (DSW, namespace PHARMA). Sources : `pharma-ui/`, service `pharma-ui` du `docker-compose.yml` (`docker compose up -d --build pharma-ui`).

### Simulateur de messages aléatoires

Tous les services simulés (4 canaux de commande, logistique, réceptions, simulateur de workflow) passent par un garde-fou commun, `Pharma.Sim.Control:Autoriser` :
**au plus un message toutes les 5 secondes** (tous services confondus) et **au plus un message de workflow par quart d'heure** (commande complexe qui crée une tâche pour les valideurs ; une fois sur trois environ elle suit le BPL à 2 niveaux). Ces messages se retrouvent dans les Visual Trace et dans les cubes.
L'interrupteur « Simulateur » (menu latéral du portail Angular, ou `GET/POST /pharma/api/simulation` avec `{"actif": true|false}`, ou `Do ##class(Pharma.Sim.Control).Arreter()`) active/arrête la génération ; l'état est conservé (`^Pharma.Sim("Actif")`, actif par défaut).

### Tableaux de bord analytiques

**Drill-down et listing synchronisé** : un clic sur un graphique (barre, secteur, point) filtre tous les autres composants (graphiques et KPI) et fait descendre le graphique d'un niveau de la dimension du cube (ex. région › département › pharmacie, classe › molécule › produit, mois › jour, heure › minute, région › agence). Les sélections s'affichent en pastilles (retrait d'une pastille = remontée d'un niveau), et le bloc « Lignes des tables sources » en bas de page affiche les lignes du listing du cube (`Pharma.LigneCommande` ou `Pharma.MouvementStock`) correspondant exactement à la sélection. **Drill-out** : chaque graphique filtré affiche un fil d'Ariane (« Tout › Île-de-France › 78 ») avec un bouton ↑ pour remonter d'un niveau ; un clic sur « Tout » ou sur un niveau du fil remonte directement (les pastilles de sélection et un second clic sur l'élément sélectionné font de même). Les barres sont triées par valeur décroissante (sauf axes temporels). Les KPI « validations en attente » ouvrent la liste de travail. API : `GET /explorer` (mesures par niveau avec filtres MDX) et `GET /explorer-listing` (listing DRILLTHROUGH). Le listing d'une cellule de l'Analyzer est limité à 1000 lignes (celles de la sélection, les plus anciennes) : pour retrouver une commande récente, filtrer sur Heure de commande › Heure:minute (la page Scénarios donne l'heure à utiliser). La page « Suivi » liste les dernières commandes avec le lien vers le Visual Trace de leur création.

Page « Tableaux de bord » du portail : KPI et graphiques Chart.js rafraîchis toutes les 5 s, avec **un tableau de bord par profil** (affiché selon l'utilisateur connecté, les autres restent accessibles par les onglets) : `pharmacien.resp` (commandes en cours, produits les plus commandés, alertes de rupture, validations à traiter), `logistique.resp` (pipeline des commandes, entrées/sorties par agence, stocks à réapprovisionner, charge horaire), `direction.co` (CA par mois/région/canal/laboratoire, validations de direction) et une vue d'ensemble pour l'administrateur. Ils sont alimentés par des requêtes MDX nommées sur les cubes `PharmaVentes` et `PharmaStocks` (`GET /pharma/api/analytics/{kpi|mois|jours|classes|canaux|agences|laboratoires|regions|produits|heures|conservation|stocks-agences|stocks-types}`) ou des requêtes SQL opérationnelles (`statuts`, `stocks-bas`, `taches`).

## API et Swagger UI

* Swagger UI : <http://localhost:4203> (liste toutes les API REST de l'instance, lue dans `/api/mgmnt/`) ; l'API PHARMA y a une description OpenAPI 3 complète (`GET /pharma/api/openapi`).
* Lectures : `/catalogue`, `/pharmacies`, `/pharmacies/{id}/disponibilites`, `/tarifs`, `/commandes`, `/suggestions` (calculé sur la table colonne), `/commandes/{id}`, `/supervision`.
* Écritures : `POST /commandes` (flux d'interopérabilité), `POST /validations/{id}`.

Exemple (commande complexe, circuit BPL, puis décisions) :

```
curl -u 'pharmacien.resp:IRIS4Good/' -X POST -H 'Content-Type: application/json' http://localhost:4203/pharma/api/commandes \
     -d '{"pharmacie":4,"canal":"Portail","lignes":[{"produit":202,"quantite":30}]}'
curl -u 'pharmacien.resp:IRIS4Good/' http://localhost:4203/pharma/api/validations
curl -u 'pharmacien.resp:IRIS4Good/' -X POST -H 'Content-Type: application/json' -d '{"action":"Valider"}' http://localhost:4203/pharma/api/validations/ID
```

## Pas encore fait

ruptures prévisionnelles, recherche vectorielle en langage naturel (assistant), modèle document, portail Angular.
