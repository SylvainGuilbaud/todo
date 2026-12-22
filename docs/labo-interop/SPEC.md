# LABO — Spécification des flux d'interopérabilité, de la simulation et des API (v1, à valider)

Statut : **spécification avant implémentation**. Rien de ce qui est décrit ici n'est encore codé. L'API est spécifiée dans [labo-api.openapi.json](labo-api.openapi.json) (générée par [gen_openapi.py](gen_openapi.py)) ; l'implémentation en reprendra le contenu dans le XData `Spec` de `Labo.API.REST`, d'où le Swagger UI la lira.

## 1. Principes

1. **Tout passe par les flux.** Aucune écriture dans les tables des applications en dehors d'un Business Operation : ni le simulateur, ni l'API REST, ni les amorces. Chaque activité (simulée ou réelle) est un message de production, donc visible dans le Visual Trace, avec une session par activité.
2. **Spec first.** L'OpenAPI et les messages ci-dessous précèdent le code ; les tests de recette (§8) en sont dérivés.
3. **Une production par application + une production LABO de liaison** : `LaboSil.Production` (namespace LABOSIL), `LaboMicro.Production` (LABOMICRO), `LaboAnapath.Production` (LABOANAPATH), `LaboGenet.Production` (LABOGENET), `LaboBanque.Production` (LABOBANK), `LaboHub.Production` (namespace LABO) et `LaboFhir.Production` (namespace LABOFHIR, entrepôt FHIR, §2.6). Chaque application est autonome (elle vit sans le hub) ; le hub relie les flux entre productions.
3b. **Trois technologies, chacune là où elle sert** : *pyprod* pour tous les hôtes (services, processus, opérations) ; *workflow natif IRIS* (`EnsLib.Workflow.Operation`) pour toute décision humaine ; *BPL* (processus graphiques) pour les flux complexes : double validation, ou flux entièrement automatiques avec appels synchrones vers plusieurs applications.
4. **Aucun nom d'éditeur ni de produit tiers** : automates, sous-traitants, DPI restent génériques.
5. **Rôles respectés** : les opérations s'exécutent avec les droits de la production (lecture/écriture sur toutes les applications) ; l'API, elle, lit avec les droits de l'utilisateur appelant (`LaboSIL`, `LaboMicro`, … + ROWLEVELSECURITY).

## 2. Productions

### 2.1 Une production par application (sources et cibles internes ou externes)
Chaîne type : `…BS` (service + adaptateur) → `…BP` (processus pyprod, ou BPL si complexe) → `…StoreBO` (opération qui écrit dans la base de l'application). Les opérations « sortantes » (`…OutBO`) émettent vers les cibles externes ou vers le hub.

| Production | Sources (services) | Cibles (opérations) | Écrit dans |
|---|---|---|---|
| `LaboSil.Production` | `DpiBS` (dossier patient, HL7 ORM/OML), `PrescripteurBS`, `UrgencesBS`, `AutomateBS` ×3 (chimie, hémato, immuno ; ORU/ASTM-like), `SousTraitantBS`, `ApiBS` | `DemandeStoreBO`, `ResultatStoreBO`, `Validation biologique` (workflow), `DpiOutBO` (résultats vers le DPI : ORU), `HubOutBO` (vers LABO), `AssuranceOutBO` (facturation externe) | `Labo.SIL.*` |
| `LaboMicro.Production` | `MicroBS` (échantillons reçus du SIL via le hub ou de services de soins), `ApiBS` | `MicroStoreBO`, `Validation microbiologiste` (workflow), `HubOutBO`, `EpidemioOutBO` (alertes germes à déclaration obligatoire vers une application externe de veille sanitaire) | `Labo.Micro.*` |
| `LaboAnapath.Production` | `AnapathBS`, `ApiBS` | `AnapathStoreBO`, `Validation pathologiste` (workflow), `HubOutBO`, `RegistreOutBO` (registre des cancers externe) | `Labo.Anapath.*` |
| `LaboGenet.Production` | `GenetBS` (séquenceur : fichiers de variants), `ApiBS` | `GenetStoreBO`, `Validation généticien` (workflow), `HubOutBO`, `CentreRefOutBO` (centre de référence externe) | `Labo.Genet.*` |
| `LaboBanque.Production` | `BanqueBS`, `ApiBS` | `BanqueStoreBO`, `Validation consentement` (workflow), `HubOutBO`, `RechercheOutBO` (projet de recherche externe) | `Labo.Banque.*` |

Chaque production d'application a aussi une opération `FhirOutBO` (émission, dans le format d'origine, des événements vers `LaboFhir.Production`) et son service `HubInBS` (réception depuis le hub). Une application peut donc recevoir **directement** d'une source externe sans passer par LABO, et émettre directement vers une cible externe.

### 2.2 La production LABO (`LaboHub.Production`, namespace LABO) : liaison entre les flux
Rôle : router, corréler et orchestrer entre les productions des applications ; elle ne duplique pas les données (elle lit les référentiels et vues transverses via les mappings).

| Élément | Rôle |
|---|---|
| `…HubBS` ×5 (une par production source, protocole HTTP/REST interne ou `EnsLib` TCP selon le cas) | reçoit les messages sortants (`HubOutBO`) de chaque application |
| `RoutageBP` (pyprod) | règles de routage par type de message et application destinataire |
| **BPL `DemandeMultiApplications`** | flux automatique à appels **synchrones** : à la prescription d'un bilan complet, vérifie le patient et le consentement (Banque), crée la demande (SIL), crée l'échantillon (Micro) si prélèvement bactériologique, le dossier (Anapath) si pièce opératoire, l'analyse (Génétique) si examen moléculaire ; compensation (annulation) en cas d'échec d'un appel |
| **BPL `DoubleValidationCritique`** | double validation : biologiste puis, pour les valeurs critiques ou les résultats génétiques/anapath, second valideur (médecin responsable), par tâches workflow ; enregistrement dans l'application après les deux accords |
| `CorrelationBP` (pyprod) | rassemble les résultats des différentes applications d'un même patient/demande en un compte rendu de synthèse |
| `…HubOutBO` ×5 | émet vers les productions des applications (`HubInBS`) |
| `ExterneOutBO` | cibles externes communes (DPI, portail patient, assurance) ; `ExterneInBS` pour les sources externes qui visent plusieurs applications |
| `Validation direction` (workflow) | rôle du second niveau |

### 2.3 Messages (JSON, classes `LaboFlux.*Msg`, communes aux productions)
`DemandeMsg`, `ResultatMsg`, `EchantillonMsg`, `DossierMsg`, `AnalyseMsg`, `MouvementBanqueMsg`, `StatutMsg`, `SyntheseMsg`, réponses `…Result`. Chaque message porte `origine` ∈ {`SIMULATION`, `API`, `AUTOMATE`, `HL7`, `HUB`, `EXTERNE`}, `application` source et cible, `correlation` (identifiant métier commun d'un parcours inter-applications) et une `description` lisible. Les classes de messages sont dans un package partagé (`LaboFlux`, base commune LABO_COMMON_CODE) pour que le hub et les applications les comprennent.

### 2.4 Formats d'échange
- **HL7 v2** : `ORM^O01`/`OML^O21` (demande), `ORU^R01` (résultat), `ADT^A28` (patient). ACK renvoyé.
- **JSON** : API REST et échanges entre productions.
- **FHIR** : en sortie, vers l'entrepôt FHIR (§2.6) ; l'API FHIR du dépôt est aussi exposée en lecture.
- ASTM, DICOM, profils IHE : hors v1 (décrits dans le digital backbone comme cible) ; un service d'entrée de plus suffit à les accueillir.

### 2.5 Règles de traitement
- **Validation à un niveau (workflow)** : résultat critique ou de sous-traitant → tâche du rôle « Validation biologique » avant écriture. `Valider` → écriture ; `Refaire` → nouvelle demande de l'examen ; `Rejeter` → trace seule.
- **Double validation (BPL)** : voir `DoubleValidationCritique` ci-dessus ; seuils et rôles configurables.
- **Consentement** : `BanqueBP` rejette (statut `REJETE`, motif tracé) l'entrée d'un échantillon sans consentement valide.
- **Référentiels** : toute référence est contrôlée contre `Labo.Ref` ; rejet tracé sinon.
- **Cubes** mis à jour comme PHARMA.

### 2.6 Entrepôt FHIR alimenté par l'activité

Namespace **`LABOFHIR`** (base `LABO_FHIR_DATA`, déclarée dans `iris-merge.cpf` avec ressource, rôle `LaboFhir`) : dépôt FHIR (serveur FHIR d'IRIS for Health, version R4) exposé sur `/labo/fhir/r4`, et production **`LaboFhir.Production`** qui l'alimente. Aucune écriture manuelle dans le dépôt : **les ressources FHIR naissent uniquement de l'activité des applications**, via les flux.

Chaîne : chaque production d'application (et le hub) émet, après l'écriture réussie, un message `FhirEvtMsg` (qui transporte **le message dans son format d'origine**, sans conversion côté application) par `FhirOutBO` (service `…FhirInBS` dans LABOFHIR) → `FhirBP` (pyprod : **conversion en Python** du format d'origine vers FHIR, voir ci-dessous) → `FhirStoreBO` (opération vers le dépôt : `Bundle` de type *transaction*, `PUT` conditionnel par identifiant métier pour l'idempotence). Les échecs de transformation ou de validation sont tracés et rejoués (file d'erreurs). Le dépôt peut être reconstruit à vide par rejeu depuis les tables (`FhirRejeuBS`, service d'amorçage), qui émet les mêmes messages.

**Conversion en code Python** (module `pyprod/labo_fhir.py`, appelé par `FhirBP`, sans logique dans les classes d'hôte) : un convertisseur par format source, tous produisant des dictionnaires FHIR R4 validés avant envoi.

| Format source | Émetteurs | Convertisseur | Sortie |
|---|---|---|---|
| HL7 v2 `ADT^A28` | référentiels, DPI | `hl7_adt_vers_fhir` | `Patient` |
| HL7 v2 `ORM^O01` / `OML^O21` | DPI, prescripteurs, urgences | `hl7_orm_vers_fhir` | `ServiceRequest`, `Patient`/`Practitioner` référencés |
| HL7 v2 `ORU^R01` | automates, sous-traitants | `hl7_oru_vers_fhir` | `Observation`, `DiagnosticReport` |
| Message d'automate (trames type ASTM) | automates | `astm_vers_fhir` | `Observation` |
| JSON interne (`…Msg`) | API REST, hub, simulation | `msg_vers_fhir` (un par type : Demande, Resultat, Echantillon, Dossier, Analyse, MouvementBanque, Consentement) | ressources du tableau ci-dessous |
| Fichier de variants (VCF simplifié) | séquenceur (Génétique) | `vcf_vers_fhir` | `Observation` génomique (HGVS), `DiagnosticReport` |
| Rapport texte structuré (anapath) | AnapathBS | `compte_rendu_vers_fhir` | `DiagnosticReport` + `Observation` |

Règles de conversion :
- Fonctions **pures** (entrée = format source + contexte de référentiel, sortie = ressources), sans accès IRIS dans le cœur ; l'accès aux tables passe par une fine couche d'adaptation. Elles sont donc **testables hors IRIS** (tests unitaires `pytest` avec messages d'exemple, ajoutés à la recette).
- Bibliothèques : `hl7apy` ou analyse maison des segments pour HL7 v2, `fhir.resources` pour valider les ressources FHIR R4 ; ajoutées aux dépendances du venv IRIS (`/iris/venv`), versions figées.
- Tables de correspondance (sexe HL7→`administrative-gender`, statuts, unités→UCUM, germes→SNOMED, interprétation H/L/A→`ObservationInterpretation`) dans un module de données, tracées quand un code est inconnu (ressource produite avec `CodeableConcept.text`, jamais d'échec silencieux).
- Un message qui ne se convertit pas ou ne valide pas est mis en file d'erreur avec le format source, la cause et la corrélation ; rejouable depuis l'UI/API.
- Le message source et les ressources produites sont tous deux conservés dans la trace (corps du message de la production LABOFHIR) pour comparer avant/après.

| Source (application) | Événement | Ressources FHIR produites |
|---|---|---|
| Référentiels (Labo.Ref) | patient créé/modifié ; médecin ; établissement/laboratoire | `Patient` (sexe = `administrative-gender`, adresse), `Practitioner`, `Organization`, `Location` |
| SIL | demande | `ServiceRequest` (code LOINC, priorité urgence), `Encounter` si présent |
| SIL | résultat validé | `Observation` (valeur, unité UCUM, interprétation, plage de référence), `DiagnosticReport` (rapport de la demande) ; résultats critiques tagués |
| SIL | validation biologique | `Provenance` (valideur, décision), `Task` (tâche de validation) |
| Microbiologie | échantillon | `Specimen` ; culture → `Observation` (germe, SNOMED) ; antibiogramme → `Observation` par antibiotique (S/I/R) regroupées dans un `DiagnosticReport` |
| Anapath | dossier, blocs, lames, compte rendu | `Specimen` (bloc, lame), `DiagnosticReport` (conclusion), `Observation` |
| Génétique | analyse, variants | `Observation` (génomique : gène, variante HGVS), `DiagnosticReport` ; liens familiaux → `FamilyMemberHistory` |
| Biobanque | consentement, échantillon, mouvement | `Consent`, `Specimen` (conteneur, stockage), `BiologicallyDerivedProduct` |

Règles :
- Identifiants : `identifier` système `urn:labo:<application>` + id métier ; `meta.source` = application d'origine ; `meta.tag` `origine` (SIMULATION, API, AUTOMATE, HL7…) pour distinguer l'activité simulée.
- Contrôle d'accès : le dépôt contient toutes les applications, donc lecture réservée aux rôles `LaboToutesDonnees`, `LaboAdmin` et `LaboFhir` ; le filtrage par application (compartiments/`meta.source`) n'est **pas** garanti en v1 et le sera par la couche API (§4).
- Terminologies : codes LOINC (déjà dans le catalogue), UCUM, SNOMED pour les germes et organes (table de correspondance dans `Labo.Ref`, lacunes tracées).
- Ordre : les ressources référencées (Patient, Practitioner…) sont créées avant leur utilisation (Bundle transaction ordonné ; référence conditionnelle sinon).
- Hors v1 : `$everything` personnalisé, abonnements FHIR (`Subscription`), SMART on FHIR/OAuth, import FHIR entrant.

## 3. Simulation d'activités

Classe `Labo.Sim.Control` (calquée sur `Pharma.Sim.Control`), globals `^Labo.Sim`, **lue par toutes les productions** (base commune) ; chaque production simule ses propres sources :
- Interrupteur `Actif`, coefficient `Charge`, garde-fou `Autoriser()` : **au plus un message toutes les 5 s** tous services confondus ; workflow : un message par quart d'heure.
- Cadences à charge 1 (messages/minute) : DPI 3, Prescripteurs 2, Urgences 1, Automates 4 (chimie 2, hémato 1, immuno 1), Sous-traitants 1, Micro 1, Anapath 0,5, Génétique 0,3, Biobanque 0,5 → total sous le plafond de 12/min.
- **Les activités simulées couvrent le cycle complet** d'une demande : prescription → réception → résultats d'automate → validation → compte rendu ; micro : échantillon → culture → antibiogramme ; anapath : dossier → blocs → lames → compte rendu ; génétique : analyse → variants ; biobanque : entrée → sortie.
- Les services d'automates ne produisent un résultat que pour une demande existante et sans résultat (cohérence des données).
- Pilotage : `Labo.Sim.Control:Status/Demarrer/Arreter/Configurer`, `GET/POST /simulation`, script `scripts/labo-sim.sh`, bouton dans l'UI.
- Les activités simulées incluent des **parcours inter-applications** (bilan complet via la BPL du hub), des flux sortants vers des cibles externes simulées (trace seule) et des entrées externes directes dans une application.
- Traçabilité : le message de simulation porte `origine=SIMULATION` ; les étapes suivantes d'une même demande sont émises **dans la session du message initial** (comme la logistique PHARMA) pour que le Visual Trace montre tout le parcours.

## 4. API REST : une par application + une API LABO

| API | Web application | Namespace | Classe | Spécification |
|---|---|---|---|---|
| SIL | `/labo-sil/api` | LABOSIL | `LaboSil.API.REST` | [labo-sil.openapi.json](labo-sil.openapi.json) |
| Microbiologie | `/labo-micro/api` | LABOMICRO | `LaboMicro.API.REST` | [labo-micro.openapi.json](labo-micro.openapi.json) |
| Anatomopathologie | `/labo-anapath/api` | LABOANAPATH | `LaboAnapath.API.REST` | [labo-anapath.openapi.json](labo-anapath.openapi.json) |
| Génétique | `/labo-genet/api` | LABOGENET | `LaboGenet.API.REST` | [labo-genet.openapi.json](labo-genet.openapi.json) |
| Biobanque | `/labo-banque/api` | LABOBANK | `LaboBanque.API.REST` | [labo-banque.openapi.json](labo-banque.openapi.json) |
| LABO (hub) | `/labo/api` | LABO | `Labo.API.REST` | [labo-api.openapi.json](labo-api.openapi.json) (contrat global, 23 chemins) |
| FHIR | `/labo/fhir/r4` | LABOFHIR | serveur FHIR IRIS for Health | spécification générée par le serveur (`/labo/fhir/r4/metadata`, OpenAPI du dépôt) |

Le hub expose aussi `GET /fhir/{type}`, `GET /fhir/{type}/{id}` (lecture seule, relais du dépôt sous l'identité de l'appelant) et `GET /flux/fhir/{correlation}` (ressources produites par un parcours). Les `POST` des applications ne ciblent jamais le dépôt : il se remplit par les flux.

Principes :
- **L'UI d'une application n'appelle que l'API de son application.** Chaque API est autonome : elle fonctionne sans le hub.
- Chaque API contient les ressources de son application, les référentiels (`/referentiels/{type}`, lus via les mappings Labo.Ref), `/flux/*` (trace et messages récents de **sa** production), `/simulation` et `/supervision` de **sa** production, `/openapi`.
- L'API **LABO (hub)** porte ce qui est transverse : parcours multi-applications (BPL `DemandeMultiApplications`), `GET /flux/trace/{correlation}` sur plusieurs productions, analytique sur les cubes, recherche en langage naturel, vue de synthèse patient. Elle appelle les API des applications ou le hub, jamais les tables directement pour écrire.
- Les `POST` répondent **202** avec `Accuse` (`statut`, `session`, `correlation`, `trace`) : le message a été soumis au `ApiBS` de la production concernée (ou au hub) ; la session s'ouvre dans le Visual Trace.
- Les `GET` s'exécutent sous l'identité de l'appelant → mêmes filtres par rôle que le notebook ROWLEVELSECURITY.
- Erreurs : `{erreur, detail}`, codes 400/401/403/404. Écritures réservées aux rôles applicatifs.
- Les specs par application sont dérivées du contrat global par `gen_openapi.py` (une seule source) ; chaque classe REST en embarque la sienne dans son XData `Spec`.

### Accès au Swagger
- Swagger UI existant (`swagger-ui`, port 4203, lit la liste des API IRIS de tous les namespaces) : les **sept** API (six + FHIR) apparaissent dès que leurs web applications sont déclarées avec spécification (`/api/mgmnt/` les détecte). Les web applications sont créées par `iris-merge.cpf` (`CreateApplication`), pas à la main.
- Chaque UI d'application propose un lien « API » vers sa section dans `/swagger/` du `webgateway` (le Swagger UI du port 4203 reste disponible jusqu'à la consolidation).
- Lien direct depuis le README-LABO et depuis l'UI LABO.

## 5. Traçabilité de bout en bout

- Chaque activité = une session **par production** ; le message émis vers une autre production porte la `correlation` et l'identifiant de session d'origine, l'UI et `GET /flux/trace/{correlation}` reconstituent le parcours de bout en bout sur plusieurs productions.
-  `GET /flux/trace/{session}` et `GET /flux/messages-recents?application=…&origine=…` exposent la trace (table `Ens.MessageHeader`) à l'UI.
- L'UI affiche, pour toute ligne métier (demande, échantillon, dossier, analyse), le lien vers sa session (champ `Session` stocké à l'écriture par l'opération, comme `Pharma.Commande`).
- Les journaux de production (`Ens_Util.Log`) portent les motifs de rejet.

## 6. Sécurité et déploiement (CPF)

- `CreateApplication` pour les six API (`/labo-sil/api`… dans leur namespace, `/labo/api` dans LABO ; DispatchClass ci-dessus, AutheEnabled mot de passe, ressource `%DB_LABO_REF_DATA`).
- Entrepôt FHIR : `CreateResource/Database:LABO_FHIR_DATA`, `CreateNamespace:LABOFHIR` (interopérabilité + FHIR activés), rôle `LaboFhir`, application `/labo/fhir/r4` ; mise en place du dépôt (`HS.FHIRServer.ConsoleSetup` / installation) dans `scripts/bootstrap-labo-flux.sh`, après les productions d'application.
- Rôle workflow : utilisateurs `labo.biologiste` (et `labo.admin`) ajoutés à `%EnsRole_WorkflowUser`/rôle de workflow « Validation biologique ».
- Les `GRANT` SQL, aujourd'hui dans `bootstrap-labo.sh` (étape 2c), y restent ; à ajouter : droits de la production sur les classes de chaque package.
- Bootstrap : `scripts/bootstrap-labo-flux.sh` (pour chaque namespace : active l'interopérabilité, charge pyprod et la production, les BPL ; démarre les 7 productions : FHIR d'abord, puis applications, puis hub) appelé par `bootstrap-iris.sh` après `bootstrap-labo.sh` ; rechargement à chaud `scripts/labo-load.sh` ; simulation `scripts/labo-sim.sh`.

## 7. Interfaces et point d'entrée unique (LABO, PHARMA, TODO)

Une UI par application LABO, chacune ne passant que par l'API de son application, plus un portail LABO (API hub). **Un seul nginx pour tout le dépôt : le `webgateway` existant (nginx de la web gateway IRIS), sur le port déjà publié 8480 (HTTP) et 8443 (HTTPS)**. Il relaie déjà toutes les API et le portail IRIS vers IRIS ; il servira en plus les interfaces, **LABO, PHARMA et TODO compris**. Aucun nouveau service nginx, aucun nouveau port.

| Chemin (http://localhost:8480) | Contenu | API consommée (même origine) |
|---|---|---|
| `/` | page d'accueil : une carte par domaine (TODO, PHARMA, LABO) avec ses interfaces, son Swagger et le lien vers le portail IRIS (et vers la production de chaque namespace) | — |
| `/ui/labo/` | portail LABO : tableau de bord (cubes), **explorateur FHIR**, parcours multi-applications, recherche en langage naturel, simulation globale | `/labo/api` |
| `/ui/labo/sil/` | patients, demandes (création), résultats, **validation biologique**, flux | `/labo-sil/api` |
| `/ui/labo/micro/` | échantillons, cultures, antibiogrammes, alertes | `/labo-micro/api` |
| `/ui/labo/anapath/` | dossiers, blocs/lames, comptes rendus | `/labo-anapath/api` |
| `/ui/labo/genet/` | analyses, variants, liens familiaux | `/labo-genet/api` |
| `/ui/labo/banque/` | échantillons, consentements, mouvements | `/labo-banque/api` |
| `/ui/pharma/` | portail de workflow PHARMA (ex-port 4204) | `/pharma/api` |
| `/ui/todo/analytics/`, `/ui/todo/carte/`, `/ui/todo/admin/` | tableaux de bord DeepSee (ex-4200), carte du monde (ex-4201), taille des globales (ex-4202) | `/api` |
| `/swagger/` | Swagger UI de **toutes** les API IRIS (ex-4203) | `/api/mgmnt/` |
| `/csp/sys/` | **Portail de gestion IRIS (System Management Portal)** : production, Visual Trace, files d'attente, bases, sécurité ; lien direct vers la production de chaque namespace (`/csp/sys/…?$NAMESPACE=LABOSIL`, etc.) depuis l'accueil et chaque UI | relais web gateway |
| `/dsw/`, `/csp/`, `/api/atelier/` | Analyzer/Architect, autres pages `/csp`, API Atelier (VS Code) | relais web gateway |

Règle de nommage des chemins : **les interfaces vivent sous `/ui/…`, les API gardent leurs chemins IRIS** (`/pharma/api`, `/labo-*/api`, `/labo/fhir/r4`, `/api`, `/csp`, `/dsw`). Cela évite la collision actuelle entre l'UI et l'API PHARMA (`/pharma`).

Routage : `webgateway/iris-locations.conf` (déjà partagé par les serveurs HTTP et HTTPS) reçoit des `location /ui/<app>/ { alias /ui/<app>/; try_files $uri /ui/<app>/index.html; }` placées **avant** `location /` (qui reste le relais IRIS, `CSP On`). Le nginx de la web gateway est un nginx standard : service de fichiers statiques et `try_files` y fonctionnent ; à vérifier au premier essai (§9). Règles :
- `location /ui/<app>/` sert le build Angular de l'application, construit avec `--base-href /ui/<app>/` ; chaque application a son `try_files … index.html`.
- Le portail IRIS et le reste de `/csp/` sont relayés **à la racine, sans préfixe ni réécriture** (le portail génère des liens absolus `/csp/sys/…` qui cassent derrière un préfixe) ; les chemins d'API sont relayés tels quels : **même origine, donc pas de CORS** ; l'authentification IRIS (basic) passe inchangée.
- En-têtes communs : `Authorization` transmis, compression, mise en cache longue des fichiers hachés Angular, jamais de cache de `index.html` ni des API.
- Chaque UI LABO ne connaît que le chemin de son API ; un test (recette 7b) vérifie qu'elle n'appelle rien d'autre.

Choix techniques :
- LABO : une base Angular **multi-projets** (workspace `labo-ui/` : 1 projet par application + 1 portail, bibliothèque partagée pour connexion, listes, flux, simulation, FHIR) construite une seule fois ; un seul service de build.
- Mutualisation : un service `ui-build` (image de build Node, sans port, exécution unique) construit toutes les UI dans un volume `ui-dist` monté en lecture seule dans `webgateway` sur `/ui`. Les services `analytics-ui`, `map-ui`, `admin-ui`, `swagger-ui`, `pharma-ui` (nginx dédiés, ports 4200-4204) disparaissent de `docker-compose.yml` à la fin de la migration. Le Swagger UI statique est servi sous `/swagger/` de la même façon.
- Connexion par profil `labo.*` ; menu et accueil filtrés par rôle.
- Chaque UI : écran « Flux » (messages récents de sa production, ouverture de la trace), simulation de son application, lien vers sa section dans `/swagger/`.

Migration en deux temps (pour ne rien casser) :
1. **Étape LABO** : `ui-build` et les routes `/ui/labo/…`, `/swagger/` et l'accueil sont ajoutés au `webgateway` (8480) ; les ports 4200-4204 restent actifs inchangés.
2. **Étape de consolidation** (à valider séparément, elle modifie l'existant) : reconstruction des UI TODO et PHARMA avec leur nouveau `base-href`, ajout de leurs routes dans le `webgateway`, vérification (mêmes écrans, mêmes appels), puis retrait des anciens services et ports ; mise à jour des README, des liens du digital backbone et des notebooks qui citent ces ports.

## 8. Recette (dérivée de la spec)

1. Les 7 productions (5 applications, hub, FHIR) démarrées, tous les éléments verts ; `GET /supervision` les liste.
2. `POST /demandes` → 202 + session ; la session contient `DemandeBS → DemandeBP → DemandeStoreBO` ; la demande existe en SQL avec `origine=API`.
3. `POST /resultats` critique → tâche dans `GET /validations` ; `POST /validations/{id}` `Valider` → résultat écrit, même session.
4. Simulation active 2 min → ≥ 1 message/5 s maximum, nouvelles lignes dans les 5 applications, toutes rattachées à une session ; `Arreter` → plus aucun nouveau message.
5. Parcours inter-applications : `POST /demandes` d'un bilan complet → BPL du hub, appels synchrones vers SIL, Micro, Anapath, Génétique ; échec simulé d'un appel → compensation tracée ; `GET /flux/trace/{correlation}` montre les traces des productions concernées.
5b. Source externe directe : un message injecté dans `LaboMicro.Production` sans passer par LABO est écrit et tracé ; une cible externe reçoit l'alerte.
5c. Double validation : deux tâches successives (biologiste puis responsable) avant l'écriture.
5d. Message HL7 `ORU^R01` brut sur `/flux/messages` → ACK, résultat écrit.
6. Rôles : `labo.pathologiste` → 403/vide sur `/demandes`, données sur `/dossiers-anapath` ; `labo.toutesdonnees` voit tout.
7. Swagger UI (4203) liste les six API ; « Try it out » fonctionne avec les comptes de démo.
7a. Le portail IRIS s'ouvre par `/csp/sys/` sur le port 8480 du `webgateway`, avec authentification IRIS et accès à la production et au Visual Trace de chaque namespace LABO.
7a2. Après consolidation : toutes les interfaces TODO, PHARMA et LABO s'ouvrent depuis `/` avec le même comportement qu'avant ; aucun autre port que 8480/8443 n'est publié pour une interface.
7b. Une UI d'application n'émet que des appels vers son API (vérifié dans les journaux d'accès) ; arrêter le hub ne l'empêche pas de fonctionner.
8. FHIR : après une demande, un résultat et une validation, `GET /labo/fhir/r4/ServiceRequest`, `Observation`, `DiagnosticReport`, `Provenance` retournent les ressources liées au patient (`Patient/…`), avec `meta.source` et le tag d'origine ; la même activité rejouée ne crée aucun doublon ; une activité simulée est taguée `SIMULATION` ; le nombre de ressources `Observation` = nombre de résultats validés.
8b. Conversion : les tests `pytest` des convertisseurs (un message HL7 `ORU^R01`, une trame automate, un VCF, chaque `…Msg`) produisent des ressources valides au sens de `fhir.resources` ; un message mal formé aboutit en file d'erreur, pas dans le dépôt.
9. Entrée biobanque sans consentement → `REJETE` tracé.

## 9. Hypothèses prises sans validation (à confirmer ou corriger)

- Le dépôt FHIR est alimenté en asynchrone (une panne FHIR ne bloque pas les applications ; rattrapage par rejeu).
- Hub relié aux applications par appels HTTP/REST internes (`HubOutBO` → `HubBS`) ; une application reste utilisable sans le hub.
- Conversion FHIR 100 % Python (hl7apy ou analyse maison, `fhir.resources`) dans les hôtes pyprod ; pas de DTL ni de transformation ObjectScript.
- Dépôt FHIR R4 du serveur FHIR d'IRIS for Health (dans l'image `irishealth`), un seul dépôt pour toutes les applications.
- Sources et cibles externes **simulées** (traces, fichiers, endpoints factices) : aucune vraie application externe.
- HL7 v2 + JSON + FHIR (entrepôt, R4) en v1 ; ASTM/DICOM/IHE reportés.
- Cadences et plafond de 5 s identiques à PHARMA, plafond partagé par toutes les productions.
- Messages communs dans un package `LaboFlux` sur la base commune ; hôtes pyprod par application (`LaboSilFlux`, `LaboMicroFlux`, …, `LaboHubFlux`).
- Un seul nginx, le `webgateway` existant (port 8480), pour toutes les UI et API (LABO d'abord, PHARMA et TODO à la consolidation), routage par chemin, UI sous `/ui/…` ; une base Angular multi-projets pour LABO.
- Les API d'application restent utilisables sans le hub ; les parcours multi-applications exigent le hub.
- Le nginx de la web gateway InterSystems accepte `alias`/`try_files`/fichiers statiques devant `location /` (à vérifier dès le premier essai ; sinon, repli : un nginx `ui` interne sur le réseau compose, relayé par `proxy_pass` depuis `iris-locations.conf`, toujours sur 8480).
- Rien de ce qui touche TODO/PHARMA n'est modifié avant votre accord sur la consolidation.
