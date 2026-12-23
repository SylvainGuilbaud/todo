# Démonstration LABO — laboratoire de biologie médicale (générique)

Transposition de la démonstration PHARMA vers un **laboratoire de biologie médicale** : système d'information de laboratoire (SIL), microbiologie,
anatomie et cytologie pathologiques (pathologie numérique), génétique, biobanque. Le domaine reste **générique** : aucun éditeur ni produit n'est nommé,
les données sont entièrement synthétiques. PHARMA et TODO restent inchangés (déploiement en parallèle).

## Architecture : un espace de noms par application

| Espace de noms | Rôle | Package | Bases (données / code) |
|---|---|---|---|
| `LABOSIL` | Biologie générale : demandes, échantillons, résultats, automates, contrôle qualité | `Labo.SIL` | `LABOSIL_DATA` / `LABOSIL_CODE` |
| `LABOMICRO` | Microbiologie : cultures, antibiogrammes, alertes épidémiologiques | `Labo.Micro` | `LABOMICRO_DATA` / `LABOMICRO_CODE` |
| `LABOANAPATH` | Anatomie et cytologie pathologiques, pathologie numérique : dossiers, blocs, lames, comptes rendus | `Labo.Anapath` | `LABOANAPATH_DATA` / `LABOANAPATH_CODE` |
| `LABOGENET` | Génétique : analyses, variants, liens familiaux | `Labo.Genet` | `LABOGENET_DATA` / `LABOGENET_CODE` |
| `LABOBANK` | Biobanque : collections, conteneurs, consentements, échantillons, cessions | `Labo.Banque` | `LABOBANK_DATA` / `LABOBANK_CODE` |
| `LABO` | **Analytics** : réunit les applications (cubes DeepSee, Analyzer, requêtes inter-applications) | `Labo.BI` | `LABO_DATA` / `LABO_CODE` |


### Schéma 1 — espaces de noms, bases et mappings

```mermaid
flowchart TB
  subgraph APPS["Une application = un espace de noms (données + code propres)"]
    SIL["LABOSIL<br/>biologie générale<br/>Labo.SIL"]
    MIC["LABOMICRO<br/>microbiologie<br/>Labo.Micro"]
    ANA["LABOANAPATH<br/>anatomie et cytologie pathologiques<br/>Labo.Anapath"]
    GEN["LABOGENET<br/>génétique<br/>Labo.Genet"]
    BNK["LABOBANK<br/>biobanque<br/>Labo.Banque"]
  end
  BI["LABO — Analytics<br/>cubes DeepSee, Analyzer<br/>Labo.BI"]
  subgraph COMMON["Bases communes (partagées par mapping)"]
    RCODE[("LABO_COMMON_CODE<br/>Labo.Common + Labo.Ref<br/>code partagé")]
    RDATA[("LABO_REF_DATA<br/>patients, médecins, établissements,<br/>laboratoires, catalogue d'examens")]
  end
  SIL & MIC & ANA & GEN & BNK -. "package mapping<br/>Labo.Common, Labo.Ref" .-> RCODE
  SIL & MIC & ANA & GEN & BNK -. "global mapping<br/>^Eazf*, ^Labo.Ref*" .-> RDATA
  SIL --- SD[("LABOSIL_DATA / _CODE")]
  MIC --- MD[("LABOMICRO_DATA / _CODE")]
  ANA --- AD[("LABOANAPATH_DATA / _CODE")]
  GEN --- GD[("LABOGENET_DATA / _CODE")]
  BNK --- BD[("LABOBANK_DATA / _CODE")]
  BI == "mappe les packages et globales<br/>de toutes les applications" ==> SD & MD & AD & GD & BD
  BI -. "mêmes référentiels" .-> RDATA
  BI --- LD[("LABO_DATA / _CODE<br/>cubes, pivots")]
```

### Schéma 2 — modèle de données (référentiels communs et applications)

Les liens vers `Patient`, `Medecin`, `Etablissement`, `Laboratoire` et `Examen` sont des références d'objet vers les tables partagées (`Labo.Ref`). Les tables marquées *(col.)* sont en stockage colonne.

```mermaid
erDiagram
  PATIENT ||--o{ DEMANDE : "est l'objet de"
  MEDECIN ||--o{ DEMANDE : prescrit
  ETABLISSEMENT ||--o{ MEDECIN : emploie
  ETABLISSEMENT ||--o{ LABORATOIRE : héberge
  LABORATOIRE ||--o{ DEMANDE : exécute
  DEMANDE ||--o{ ECHANTILLON : "génère (col.)"
  DEMANDE ||--o{ RESULTAT : "produit (col.)"
  EXAMEN ||--o{ RESULTAT : "catalogue LOINC"
  AUTOMATE ||--o{ RESULTAT : mesure
  AUTOMATE ||--o{ CONTROLE_QUALITE : "contrôlé (col.)"
  PATIENT ||--o{ CULTURE : "prélevé (col.)"
  CULTURE ||--o{ ANTIBIOGRAMME : "teste (col.)"
  CULTURE ||--o| ALERTE_EPI : déclenche
  PATIENT ||--o{ DOSSIER_ANAPATH : concerne
  DOSSIER_ANAPATH ||--o{ BLOC : contient
  BLOC ||--o{ LAME : "produit (col.)"
  DOSSIER_ANAPATH ||--o| COMPTE_RENDU : "conclut par"
  PATIENT ||--o{ ANALYSE_GENETIQUE : concerne
  ANALYSE_GENETIQUE ||--o{ VARIANT : "détecte (col.)"
  PATIENT ||--o{ LIEN_FAMILIAL : "index / apparenté"
  PATIENT ||--o{ CONSENTEMENT : donne
  COLLECTION ||--o{ ECHANTILLON_BIO : regroupe
  CONTENEUR ||--o{ ECHANTILLON_BIO : stocke
  PATIENT ||--o{ ECHANTILLON_BIO : "donneur (col.)"
  ECHANTILLON_BIO ||--o{ CESSION : "cédé par"
```

### Schéma 3 — du circuit biologique aux cubes

```mermaid
flowchart LR
  P["Prescription<br/>Demande"] --> T["Prélèvement<br/>Échantillon"]
  T --> R["Réception<br/>au laboratoire"]
  R --> A["Analyse<br/>Résultat + contrôle qualité"]
  A --> V["Validation<br/>biologique"]
  V --> D["Diffusion<br/>au prescripteur"]
  A -. "culture positive" .-> MI["Microbiologie<br/>Culture, antibiogramme, alerte"]
  A -. "pièce / biopsie" .-> AN["Anatomie pathologique<br/>Dossier, bloc, lame, compte rendu"]
  A -. "indication génétique" .-> GE["Génétique<br/>Analyse, variants"]
  T -. "consentement" .-> BB["Biobanque<br/>Échantillon stocké, cession"]
  subgraph CUBES["Espace LABO : cubes DeepSee"]
    C1["LaboDemandes"]
    C2["LaboEchantillons"]
    C3["LaboResultats"]
    C4["LaboMicrobiologie"]
    C5["LaboAnapath"]
    C6["LaboGenetique"]
    C7["LaboBiobanque"]
  end
  P --> C1
  T --> C2
  A --> C3
  MI --> C4
  AN --> C5
  GE --> C6
  BB --> C7
```

### Schéma 4 — déploiement

```mermaid
flowchart LR
  CPF["iris-merge.cpf<br/>ressources, bases, espaces de noms,<br/>mappings, rôle, utilisateurs"] --> I["Instance IRIS for Health<br/>(démarrage ou iris merge)"]
  I --> B1["scripts/bootstrap-labo.sh<br/>classes + référentiels + jeux de données"]
  B1 --> B2["scripts/bootstrap-labo-bi.sh<br/>classes Labo.BI + construction des cubes"]
  B2 --> API["API REST DeepSee<br/>/api/deepsee/v3/LABO/..."]
  B2 --> AZ["Analyzer / Architect<br/>/csp/healthshare/labo/"]
```

### Bases communes (partagées par package mapping et global mapping)

* `LABO_COMMON_CODE` : code partagé — packages `Labo.Common` (utilitaires, catalogue documentaire) et `Labo.Ref` (classes des référentiels).
* `LABO_REF_DATA` : données de référence partagées — patients, médecins, établissements (hôpitaux, cliniques, laboratoires de ville), laboratoires, catalogue d'examens (LOINC).

Tout est déclaré dans [iris-merge.cpf](iris-merge.cpf) (section « LABO ») : ressources `%DB_*`, bases, espaces de noms, `CreateMapPackage` / `CreateMapRoutine` / `CreateMapGlobal`,
rôles par profil et utilisateurs de démonstration (voir « Sécurité : rôles par profil » ci-dessous ; mot de passe identique à PHARMA).

**Mappings de globales** : IRIS nomme les globales des classes persistantes par « jeu d'extension » avec un préfixe haché *par package* (`Labo.Ref` → `^Eazf.*`,
`Labo.SIL` → `^RZkn.*`, `Labo.Micro` → `^CgAi.*`, `Labo.Anapath` → `^B54Q.*`, `Labo.Genet` → `^Nr2O.*`, `Labo.Banque` → `^Bx9W.*`). Ces préfixes sont déterministes ;
ce sont eux qui sont mappés (en plus des globales applicatives `^Labo.<Package>*`). L'espace `LABO` mappe les packages et globales de **toutes** les applications : les cubes
et requêtes peuvent donc joindre, par exemple, résultats d'analyses et référentiel patient.

## Sécurité : rôles par profil (moindre privilège)

Les accès sont filtrés par des rôles IRIS portant sur les **ressources de base de données** (`%DB_<base>` : `R` lecture, `RW` écriture) et sur les ressources DeepSee.
Chaque rôle applicatif écrit dans les données de **sa** seule application et lit les référentiels communs ; l'analytique lit tout et n'écrit que dans `LABO_DATA` (cubes et cache DeepSee).

| Rôle | Écriture | Lecture | Ressources DeepSee | Rôle hérité |
|---|---|---|---|---|
| `LaboLectureRef` | — | `LABO_REF_DATA`, `LABO_COMMON_CODE` | — | — |
| `LaboReferentiel` | `LABO_REF_DATA` | `LABO_COMMON_CODE` | — | `LaboLectureRef` |
| `LaboSIL` | `LABOSIL_DATA` | `LABOSIL_CODE` | — | `LaboLectureRef` |
| `LaboMicro` | `LABOMICRO_DATA` | `LABOMICRO_CODE` | — | `LaboLectureRef` |
| `LaboAnapath` | `LABOANAPATH_DATA` | `LABOANAPATH_CODE` | — | `LaboLectureRef` |
| `LaboGenet` | `LABOGENET_DATA` | `LABOGENET_CODE` | — | `LaboLectureRef` |
| `LaboBanque` | `LABOBANK_DATA` | `LABOBANK_CODE` | — | `LaboLectureRef` |
| `LaboAnalytics` | `LABO_DATA` | toutes les bases applicatives, `LABO_CODE` | Portal, Analyzer | `LaboLectureRef` |
| `LaboAnalyticsAuteur` | `LABO_CODE` | — | PortalEdit, AnalyzerEdit, ArchitectEdit | `LaboAnalytics` |
| `LaboToutesDonnees` | `LABO_DATA` (via `LaboAnalytics`) | toutes les bases applicatives, référentiels | Portal, Analyzer | `LaboAnalytics` |
| `LaboAdmin` | toutes les bases | — | tous les droits DeepSee, BPL, code | `%EnsRole_Operator` |

| Utilisateur | Profil | Rôles | Espace de noms par défaut |
|---|---|---|---|
| `labo.technicien` | Technicien de laboratoire | `LaboSIL` | `LABOSIL` |
| `labo.biologiste` | Biologiste médical | `LaboSIL`, `LaboMicro`, `LaboAnalytics` | `LABOSIL` |
| `labo.pathologiste` | Pathologiste | `LaboAnapath`, `LaboAnalytics` | `LABOANAPATH` |
| `labo.genetien` | Généticien | `LaboGenet`, `LaboAnalytics` | `LABOGENET` |
| `labo.biobanque` | Responsable de biobanque | `LaboBanque`, `LaboAnalytics` | `LABOBANK` |
| `labo.referentiel` | Gestionnaire des référentiels | `LaboReferentiel` | `LABOSIL` |
| `labo.direction` | Direction (pilotage, lecture seule) | `LaboAnalytics` | `LABO` |
| `labo.analyste` | Analyste de données | `LaboAnalyticsAuteur` | `LABO` |
| `labo.toutesdonnees` | Accès à toutes les données de toutes les applications | `LaboToutesDonnees` | `LABO` |
| `labo.admin` | Administrateur | `LaboAdmin` | `LABO` |

```mermaid
flowchart LR
  subgraph U["Utilisateurs"]
    tech["labo.technicien"]; bio["labo.biologiste"]; path["labo.pathologiste"]; gen["labo.genetien"]
    bnk["labo.biobanque"]; refu["labo.referentiel"]; dir["labo.direction"]; ana["labo.analyste"]; adm["labo.admin"]; all["labo.toutesdonnees"]
  end
  subgraph R["Rôles"]
    rsil["LaboSIL"]; rmic["LaboMicro"]; rana["LaboAnapath"]; rgen["LaboGenet"]; rbnk["LaboBanque"]
    rref["LaboReferentiel"]; rlec["LaboLectureRef"]; ran["LaboAnalytics"]; raut["LaboAnalyticsAuteur"]; radm["LaboAdmin"]; rall["LaboToutesDonnees"]
  end
  tech --> rsil
  bio --> rsil & rmic & ran
  path --> rana & ran
  gen --> rgen & ran
  bnk --> rbnk & ran
  refu --> rref
  dir --> ran
  ana --> raut --> ran
  adm --> radm
  all --> rall --> ran
  rsil & rmic & rana & rgen & rbnk & rref & ran -. hérite .-> rlec
  rlec --> DR[("LABO_REF_DATA (lecture)")]
  rref ==> DR2[("LABO_REF_DATA (écriture)")]
  rsil ==> D1[("LABOSIL_DATA")]
  rmic ==> D2[("LABOMICRO_DATA")]
  rana ==> D3[("LABOANAPATH_DATA")]
  rgen ==> D4[("LABOGENET_DATA")]
  rbnk ==> D5[("LABOBANK_DATA")]
  ran ==> D6[("LABO_DATA (cubes, cache)")]
  ran -. lecture .-> D1 & D2 & D3 & D4 & D5
```

Vérification : `labo.direction`, `labo.analyste` et `labo.admin` interrogent les cubes de `LABO` par l'API REST DeepSee ; `labo.technicien`, sans rôle analytique, est refusé sur l'espace `LABO`.

### Filtrage par ligne (ROWLEVELSECURITY)

Les tables cliniques et nominatives portent `Parameter ROWLEVELSECURITY = 1` : IRIS stocke dans chaque ligne la liste des rôles autorisés (propriété générée `%READERLIST`), calculée à l'enregistrement par `%SecurityPolicy`, qui appelle `Labo.Common.Securite.Lecteurs(application)`. Une requête SQL ne renvoie que les lignes dont la liste contient un rôle ou le nom de l'utilisateur.

| Tables protégées | Rôles lecteurs |
|---|---|
| `Labo_Ref.Patient` (référentiel partagé) | `LaboSIL`, `LaboMicro`, `LaboAnapath`, `LaboGenet`, `LaboBanque`, `LaboReferentiel` + communs |
| `Labo_SIL.Demande` | `LaboSIL` + communs |
| `Labo_Anapath.Dossier`, `CompteRendu` | `LaboAnapath` + communs |
| `Labo_Genet.Analyse`, `LienFamilial` | `LaboGenet` + communs |
| `Labo_Banque.Consentement` | `LaboBanque` + communs |

Les rôles **communs** sont `LaboToutesDonnees`, `LaboAdmin` et `%All` (administrateurs système : `%All` lit aussi toutes les lignes de `Labo.Ref`) : l'utilisateur `labo.toutesdonnees` lit toutes les lignes de toutes les applications. Les rôles analytiques (`LaboAnalytics`, donc `labo.direction`) lisent les agrégats des cubes mais pas les lignes nominatives (le détail « drill-through » vers les tables protégées est filtré).

Limite : IRIS ne filtre pas fiablement les tables en stockage **colonne** avec ROWLEVELSECURITY (lignes invisibles même pour leur propriétaire) ; les tables de faits colonne (`Resultat`, `Echantillon`, `Culture`, `Antibiogramme`, `Bloc`, `Lame`, `Variant`, `EchantillonBio`) restent donc protégées uniquement par les droits sur les bases (rôles par application). Pendant les chargements et la construction des cubes, la session prend le rôle `LaboToutesDonnees`.

### Notebook de démonstration

`notebooks/labo-rowlevelsecurity.ipynb` ouvre une connexion par profil (`iris.connect`, comptes `labo.*`), compte les lignes visibles de chaque table protégée, trace la carte « qui voit quoi » et le volume par profil, puis ramène les premières lignes (`head`) dans des DataFrames. Il distingue les trois niveaux : ressources de bases (erreur), privilèges SQL (erreur) et `ROWLEVELSECURITY` (0 ligne). Les privilèges SQL (`GRANT SELECT ON SCHEMA Labo_… TO <rôle>`) sont posés par l'étape 2c de `bootstrap-labo.sh` : sans eux, un profil connecté ne peut pas faire de `SELECT`, même avec les ressources de bases.

### Couverture géographique

Patients et établissements couvrent 4 marchés, rangées par pays : France (régions), pays frontaliers (Allemagne, Belgique, Espagne, Italie, Suisse), autres marchés européens (Chypre, Grèce, Islande, Pays-Bas, Portugal, Royaume-Uni) et marchés hors Europe (Afrique du Sud, Australie, Brésil, Canada, Chili, Chine, États-Unis, Hong Kong, Indonésie, Koweït, Malaisie, Maroc, Philippines, Singapour, Taïwan, Thaïlande). Les propriétés `Pays` et `Marche` alimentent la dimension « Pays du patient » (niveaux Marché → Pays) des cubes `LaboDemandes` et `LaboResultats`. Environ 60 % des patients résident en France.

### Référentiels géographiques et sexe HL7

`Labo.Ref.Patient` et `Labo.Ref.Etablissement` pointent vers `Labo.Ref.Ville` > `Region` > `Pays` > `Marche` (liens, plus de texte libre) ; médecins et laboratoires héritent du pays par leur établissement. Le sexe du patient est un type `Labo.Common.Sexe` (codes HL7 table 0001 : M, F, O, U, A, N ; équivalent FHIR `Patient.gender`), dont les libellés (DISPLAYLIST) sont traduits en français, anglais et espagnol par le dictionnaire de messages du domaine `LABO` (`src/Labo/Common/Labo-messages*.xml`, importés par `bootstrap-labo.sh`) selon la langue de la session. Environ 98 % des patients sont M ou F.

### Digital backbone

Présentations `docs/ai-digital-backbone/AI Digital Backbone - PHARMA|LABO.html` et leurs PDF (`make-pdf.sh`, Chrome headless, URL `?print` : une page par diapositive dans son état final).

## Stockage

* **Colonne** (`STORAGEDEFAULT = "columnar"`, sans index) pour les tables de faits volumineuses en ajout seul : `Labo.SIL.Echantillon`, `Resultat`, `ControleQualite`,
  `Labo.Micro.Culture`, `Antibiogramme`, `Labo.Anapath.Bloc`, `Lame`, `Labo.Genet.Variant`, `Labo.Banque.EchantillonBio` — moins d'espace disque et agrégats plus rapides.
* **Ligne** (avec index) pour les référentiels et les en-têtes de workflow modifiés fréquemment : `Labo.Ref.*`, `Labo.SIL.Demande`, `Dossier`, `Analyse`, `Cession`...

## Documentation du modèle (recherche en langage naturel)

Chaque classe, propriété, valeur permise, cube, dimension, niveau et mesure porte une **description** en français avec ses synonymes métier
(« aussi appelé… »). `Labo.Common.Catalogue:Modele()` (JSON) et `ModeleTexte()` (texte) la restituent à partir du dictionnaire de classes.

## Déploiement

```sh
docker exec todo-iris sh /scripts/bootstrap-labo.sh      # classes + référentiels + jeux de données (idempotent ; LABO_RESEED à venir)
docker exec todo-iris sh /scripts/bootstrap-labo-bi.sh   # cubes DeepSee de l'espace LABO
```

Cubes (espace `LABO`) : `LaboResultats`, `LaboDemandes`, `LaboEchantillons`, `LaboMicrobiologie`, `LaboAnapath`, `LaboGenetique`, `LaboBiobanque`.

## Volumes générés (jeu de démonstration)

3 000 patients, 236 médecins, 61 établissements, 110 laboratoires, 35 examens ; SIL : 7 528 demandes, 15 469 échantillons, 21 186 résultats, 8 736 contrôles qualité ;
microbiologie : 3 677 cultures, 6 444 lignes d'antibiogramme, 181 alertes ; anapath : 2 711 dossiers, 12 611 lames ; génétique : 903 analyses, 662 variants ;
biobanque : 7 332 échantillons, 898 cessions. Génération reproductible (graines fixes).

## Reste à faire

Productions d'interopérabilité (flux HL7 v2 / FHIR R4 : prescriptions ORM, résultats ORU, profils IHE LAW/LTW/ILW), API REST, portail Angular, tableaux de bord,
pyprod et supervision — par étapes validées.

## Flux d'interopérabilité (en cours : SIL et microbiologie réalisés)

Spécification : [docs/labo-interop/SPEC.md](docs/labo-interop/SPEC.md) (une production par application + un hub LABO + un entrepôt FHIR ; pyprod, workflow natif et BPL ; API REST par application). **Réalisé à ce jour : les applications SIL et microbiologie** ; anatomopathologie, génétique, biobanque, hub et FHIR suivent le même modèle.

| Élément | Où |
|---|---|
| Production `LaboSilFlux.LaboSilProduction` (namespace LABOSIL) | `pyprod/LaboSilFlux.py` (hôtes), `LaboSilProduction.py` (éléments et cadences), `labo_sil_flow.py` (logique), `labo_hl7.py` (HL7 v2 ORM/ORU/ACK), `labo_sil_names.py` |
| Écritures (seul point d'entrée) | `Labo.SIL.Service` (demandes, résultats, décisions, avancement) |
| Validation biologique (workflow natif) | rôle « Validation biologique », `LaboSil.Setup:Workflow`, rôle IRIS `LaboValidation` (compte `labo.biologiste`) |
| API REST `/labo-sil/api` + Swagger | `LaboSil.API.REST` (spec OpenAPI dans son XData `Spec`, source `docs/labo-interop/labo-sil.openapi.json`) ; visible dans le Swagger UI (port 4203) |
| Simulation | `Labo.Common.Sim` (globales `^Labo.Sim` partagées, au plus un message / 5 s) ; `GET/POST /labo-sil/api/simulation` |
| Déploiement | `scripts/bootstrap-labo-flux.sh` (dans le container), `scripts/labo-load.sh sil` (rechargement à chaud depuis l'hôte) |

Chaîne : `DpiBS | PrescripteurBS | UrgencesBS` (HL7 ORM^O01) → `DemandeBP` → `DemandeStoreBO` ; `ChimieBS | HematoBS | ImmunoBS | SousTraitantBS` (HL7 ORU^R01) → `ResultatBP` → `ResultatStoreBO` ; un résultat critique (CB/CH) ou de sous-traitant part en asynchrone vers `ValidationBP` (tâche de workflow, puis décision enregistrée dans la même session) ; `ActiviteBS` fait avancer les demandes (prélevée, reçue, en analyse, validée, rendue). **Toute activité, simulée ou venant de l'API, est un message de la production** (Visual Trace) ; les étapes d'une demande sont émises dans la session du message qui l'a créée.

```sh
docker exec todo-iris sh /scripts/bootstrap-labo-flux.sh        # classes, workflow, production (démarrage automatique)
curl -u labo.biologiste:IRIS4Good/ http://localhost:8480/labo-sil/api/supervision
curl -u labo.biologiste:IRIS4Good/ -X POST -H 'Content-Type: application/json' http://localhost:8480/labo-sil/api/demandes \
     -d '{"patient":"P00000084","prescripteur":"10000783981","examens":["15074-8"],"priorite":"URGENT"}'
```

### Microbiologie (namespace LABOMICRO)

| Élément | Où |
|---|---|
| Production `LaboMicroFlux.LaboMicroProduction` | `pyprod/LaboMicroFlux.py` (hôtes), `LaboMicroProduction.py` (éléments et cadences), `labo_micro_flow.py` (logique), `labo_micro_hl7.py` (HL7 v2 OML/ORU/ACK), `labo_micro_names.py` |
| Écritures (seul point d'entrée) | `Labo.Micro.Service` (cultures, identification, antibiogramme, décisions, avancement ; états dans `^Labo.Micro.Etat`, sans changer le stockage colonne des tables) |
| Validation microbiologique (workflow natif) | rôle « Validation microbiologiste », `LaboMicro.Setup:Workflow` (compte `labo.biologiste`) |
| API REST `/labo-micro/api` | `LaboMicro.API.REST` (OpenAPI dans son XData `Spec`, servi par `GET /openapi`) ; application web déclarée dans `iris-merge.cpf` et créée par `bootstrap-labo-flux.sh` |
| Déploiement | `scripts/bootstrap-labo-flux.sh` (SIL puis microbiologie), `scripts/labo-load.sh micro` (rechargement à chaud) |

Chaîne : `SoinsBS | UrgencesBS | SilBS` (HL7 OML^O21) → `CultureBP` → `CultureStoreBO` ; `IdentificationBS` (poste d'identification, ORU^R01) → `IdentificationBP` → `IdentificationStoreBO` ; `AntibiogrammeBS` (automate, ORU^R01) → `AntibiogrammeBP` → `AntibiogrammeStoreBO` ; une résistance aux bêta-lactamines crée une alerte épidémiologique et part en asynchrone vers `ValidationBP` (tâche de workflow : Valider, Refaire l'antibiogramme ou Rejeter) ; `ActiviteBS` fait avancer les cultures (en culture, validée, rendue). Circuit d'une culture : ENSEMENCEE, EN_CULTURE, IDENTIFIEE, ANTIBIOGRAMME, VALIDEE, RENDUE (les cultures du jeu initial sont réputées rendues). La simulation partage le garde-fou commun `Labo.Common.Sim` (un message toutes les 5 s pour toutes les productions).

```sh
curl -u labo.biologiste:IRIS4Good/ http://localhost:8480/labo-micro/api/supervision
curl -u labo.biologiste:IRIS4Good/ -X POST -H 'Content-Type: application/json' http://localhost:8480/labo-micro/api/cultures \
     -d '{"patient":"P00000084","prescripteur":"10000783981","type":"URINE"}'
```

### Interface web de pilotage (locale)

`labo-ui/` : page statique (nginx, sans build) qui envoie elle-même les identifiants (une API en authentification de base ne déclenche pas de fenêtre de connexion dans le navigateur). Elle affiche la production, la simulation, les demandes, les cultures, les alertes et les validations en attente avec leurs boutons de décision. Service `labo-ui` de `docker-compose.yml` : **http://localhost:4205** (comptes `labo.*`, mot de passe `IRIS4Good/`). Local uniquement : LABO n'est pas déployé sur EC2.

