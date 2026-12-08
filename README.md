# todo — IRIS Community + Web Gateway nginx

*English version: [README-en.md](README-en.md).*

Environnement de travail IRIS (namespace `TODO`) avec Interoperability et Analytics, une web gateway nginx,
des notebooks Python (Embedded Python) et une production d'interopérabilité écrite avec `intersystems_pyprod`.

## Vue d'ensemble : des sources ouvertes aux tableaux de bord en temps réel

![Synthèse : sources, flux d'interopérabilité, tables, cubes temps réel, tableaux de bord](docs/architecture-synthese.svg)

*Diagramme généré par `python3 scripts/gen_architecture_synthese_svg.py`.*

Le même chemin en détail (flux, tables, mécanisme temps réel, chargement initial) :

![Architecture détaillée : origine des données, flux d'alimentation, cubes temps réel, tableaux de bord](docs/architecture.svg)

*Diagramme généré par `python3 scripts/gen_architecture_svg.py`.*

- **Origine des données** : trois sources ouvertes alimentent la base en continu — **Open-Meteo** (prévisions des 100 plus grandes villes de France),
  **Météo-France** (observations quotidiennes par station, data.gouv.fr) et **NASA POWER** (observations quotidiennes de 12 grandes villes indiennes). L'historique (CSV Météo-France, NOAA GHCN-Daily, NASA GISTEMP) et les
  référentiels administratifs (geo.api.gouv.fr) sont chargés une seule fois par le notebook `todo-load-meteo`.
- **Flux d'interopérabilité au fil de l'eau** : la production `TodoMeteo` (écrite avec `intersystems_pyprod`) contient trois flux. Les **températures**
  sont collectées **toutes les heures**, les **observations** **chaque jour** (France à 10:00, India et les autres pays à 10:00) ; chacun écrit directement dans les tables `Meteo.*` (hors messages).
- **Temps réel** : à chaque INSERT, UPDATE ou DELETE sur `Meteo.Temperature` et `Meteo.Observation`, un trigger met à jour **le fait correspondant du cube**
  (`Meteo.CubeSync`). Aucune synchronisation planifiée, aucune reconstruction : une donnée écrite par un flux est visible dans les cubes, donc dans les
  tableaux de bord, immédiatement. Le notebook `todo-cubes-temps-reel` en fait la démonstration.
- **Consommation** : les cubes `MeteoTemperature` et `MeteoObservation` alimentent les tableaux de bord IRIS BI (Analyseur, portail utilisateur) et DSW
  (comparaison de pays, carte du monde, comparaison de villes de France, prévisions).

## Démarrage

```sh
./up.sh          # corrige les droits du volume (une fois), puis docker compose up -d
```

**Redéploiement automatique.** Au démarrage d'un container neuf (volume vide compris), `iris-merge.cpf` crée bases, namespace, applications et
audit, puis `scripts/bootstrap-iris.sh` (lancé par `jupyter/start.sh`, journal `/iris/bootstrap.log`) charge tout le reste : classes et tables
Meteo (triggers, cubes, tests), flux pyprod et production (démarrage automatique), pivots et tableaux de bord, DSW + MDX2JSON, tâches planifiées
(tests unitaires, purge des messages d'interop > 30 jours), puis construit les cubes s'ils sont vides. Chaque étape est idempotente
(`BOOTSTRAP_FORCE=1` rejoue tout). Les **données** (observations, référentiels) ne sont pas dans le dépôt : voir `notebooks/` et `scripts/fetch_meteo.sh`.

| Service | Adresse |
|---|---|
| Portail de gestion (HTTP / HTTPS auto-signé) | http://localhost:8480/csp/sys/UtilHome.csp · https://localhost:8443/csp/sys/UtilHome.csp |
| Superserveur IRIS | `localhost:41972` |
| JupyterLab (kernels dans le container) | http://localhost:8889/lab?token=todo |
| Analytics UI (Angular, démo : tableaux de bord DeepSee via l'API REST) | http://localhost:4200 |
| Carte (Angular, cubes + MDX, sans tableaux de bord DeepSee) | http://localhost:4201 |
| Grafana · Prometheus · Loki (voir *Observabilité*) | http://localhost:43000 · http://localhost:49090 · http://localhost:43100 |

Identifiants par défaut : `_SYSTEM` / `SYS`. Les données sont dans le volume `iris-data` (monté sur `/iris`).

## Namespace TODO

Créé par [iris-merge.cpf](iris-merge.cpf) : bases `TODO_DATA` (globales, ressource `%DB_TODO_DATA`) et `TODO_CODE`
(routines et classes, ressource `%DB_TODO_CODE`), interopérabilité et analytics activées, service `%Service_CallIn` activé.

## Audit

[iris-merge.cpf](iris-merge.cpf) active, par des actions `ModifyEvent`, **les 73 événements d'audit système** (source `%System` : connexions, sécurité, configuration,
`%SQL` — instructions SQL dynamiques, embarquées et XDBC —, etc.). Appliqué au démarrage du container ; l'audit lui-même est activé par défaut dans l'image.
Consultation : portail de gestion → *Système* → *Gestion de la sécurité* → *Audit* → *Voir la base de données d'audit*, ou `SELECT * FROM %SYS.Audit`.

Attention : l'audit des instructions SQL consigne une ligne par requête, y compris les INSERT des flux et des chargements massifs : la base `IRISAUDIT`
(`/iris/data/mgr/irisaudit/`) grossit vite. Pour alléger, retirer de `iris-merge.cpf` les lignes `Type=%SQL` (ou passer `Enabled=0`) et désactiver les événements
sur une instance existante (Security.Events, ou portail → *Configuration des événements d'audit*) : le fichier de fusion n'est rejoué qu'au démarrage et seulement s'il a changé depuis la dernière fusion.

**Événements utilisateur d'audit** (source `TODO`, créés par `CreateEvent` dans [iris-merge.cpf](iris-merge.cpf)) : chaque INSERT, UPDATE et DELETE des tables du modèle est consigné
par un trigger qui appelle `Meteo.Audit` (`$SYSTEM.Security.Audit`).

| Type | Tables | Noms |
|---|---|---|
| `Referentiel` | `DataSource`, `Country`, `Region`, `Department`, `Station`, `City` | `Insert`, `Update`, `Delete` |
| `Mesure` | `Observation`, `Temperature` | `Insert`, `Update`, `Delete` |

Le détail de l'événement contient la table et l'identifiant de la ligne ; pour un `Update`, les seules propriétés modifiées (`TempMax: 99.9 -> 88.8`) ;
pour un `Insert`, les valeurs insérées. Les tables de messages d'interopérabilité (`Ens.MessageHeader`, `Ens.Request`, `Ens.Response`…) ne sont **pas** auditées
(déjà tracées par l'interopérabilité), ni `Meteo.GlobalAnomaly`. Les chargements massifs en `%NOTRIGGER` (notebook `todo-load-meteo`) n'émettent pas d'événement par ligne.

```sql
-- dans le namespace %SYS
SELECT UTCTimeStamp, EventType, Event, EventData FROM %SYS.Audit WHERE EventSource = 'TODO' ORDER BY UTCTimeStamp DESC
```

Sur un volume existant, `CreateEvent` n'est pas rejoué : les six événements ont été créés avec `Security.Events.Create` (portail → *Configuration des événements d'audit*).

## Notebooks (`notebooks/`)

| Notebook | Kernel | Contenu |
|---|---|---|
| `todo-python`, `todo-sql` | `.venv` (Python 3.12), connexion par le driver | accès client à IRIS |
| `todo-embedded-python` | `.venv`, code envoyé dans IRIS (`%%iris_py`) | comparatif SQLAlchemy / DB-API / client natif / Embedded |
| `todo-embedded-direct` | JupyterLab du container | `import iris` sans connexion |
| `todo-index-selectivity` | JupyterLab du container | sélectivité des propriétés et recommandation des index bitmap, temps de requêtes |
| `todo-analyse-performances` | JupyterLab du container | active les statistiques SQL et d'interopérabilité, puis identifie les responsables des pics (processus, requêtes SQL, tâches planifiées, flux) avec graphiques |
| `todo-cubes-temps-reel` | JupyterLab du container | prouve la mise à jour en temps réel des cubes : insère des données aberrantes sur Paris, les constate dans les cubes (graphiques), puis les supprime et vérifie le retour à la normale |
| `todo-tests-unitaires` | JupyterLab du container | joue un scénario de tests unitaires : provoque 9 types d'erreurs (structure et données), constate leur détection, puis restaure et vérifie le retour au vert |
| `todo-unittest-portail` | JupyterLab du container | lance le même scénario comme **vrai test %UnitTest** (`Meteo.Test.Scenario`) : résultats dans le portail %UnitTest d'IRIS et traces des erreurs détectées (tableau, graphique, journal d'un scénario) |
| `todo-donnees-graphiques` | JupyterLab du container (pandas + matplotlib) | graphiques des observations (par source, pays, saison, précipitations, vent, Paris au quotidien, India) et des températures (calendrier thermique, prévisions, prévu / observé) |
| `todo-load-meteo` | JupyterLab du container | charge les CSV météo de `data/` dans le modèle `Meteo` (référentiels + `Observation`) |

Kernel du container : *Existing Jupyter Server…* → `http://localhost:8889/?token=todo` (le venv du container contient JupyterLab, pandas et matplotlib).

## Données météo (`data/`, non versionné)

```sh
scripts/fetch_meteo.sh      # Météo-France (6 départements), NOAA GHCN-Daily (13 stations), NASA GISTEMP
```

## Modèle de données `Meteo` (`src/Meteo/`)

Les données statiques sont dans des **référentiels** ; les tables de **faits** ne répètent que la référence au référentiel et les mesures.
Le modèle est défini par des **classes persistantes** (`src/Meteo/*.cls`) dont les liens sont de vraies propriétés de type
référence : en SQL, la flèche `->` remplace les jointures.

![Modèle de données Meteo](docs/data-model.svg)

*Diagramme généré par `python3 scripts/gen_data_model_svg.py` (à relancer si les classes de `src/Meteo/` changent).*

```sql
SELECT Station->Name, Station->Country->Name, Station->Department->Region->Name, TempMax FROM Meteo.Observation
SELECT Station->City->Name, ObsDate, TempMax FROM Meteo.Observation      -- ville de la station (sa commune)
SELECT City->Name, City->Department->Region->Name, ForecastDate, TempMax FROM Meteo.Temperature
```

`Meteo.City` est alimentée de deux façons : par les **observations** (chaque poste Météo-France porte le code INSEE de sa commune
dans son identifiant : `meteo_model.load_cities_from_stations()`, appelé par le notebook de chargement) et par la
**production** (100 plus grandes villes). `Station->City` est la commune du poste, sinon la ville la plus proche à moins de 100 km.

`Meteo.Observation` et `Meteo.Temperature` portent une colonne `Created` (heure locale du container, `TZ=Europe/Paris`, à la milliseconde) : par défaut l'heure
d'insertion de la ligne (`InitialExpression = $ZDATETIME($NOW(),3,1,3)`), sans champ calculé. `$ZTIMESTAMP` n'est pas
utilisé : il donne toujours l'heure UTC. `RunAt` (identifiant d'une collecte) est lui aussi en heure locale ; seule la remise à zéro
du quota d'Open-Meteo reste en UTC (minuit UTC = 1 h à Paris en hiver). Les lignes déjà présentes lors de son ajout portent l'heure de la migration.

`Meteo.Temperature` contient deux origines (colonne `Origin`) : l'**historique** déduit des fichiers (`OBSERVATION`, moyenne des
postes Météo-France de chaque commune, chargé par le notebook `todo-load-meteo` via
`meteo_model.load_temperatures_from_observations()`) et les **prévisions** de la production (`FORECAST`).

```sh
scripts/load-classes.sh     # charge et compile src/Meteo (modèle) et src/Todo/Kernel
```

**Index bitmap** : `Observation` (`Station`, `ObsDate`) et `Temperature` (`Origin`, `City`, `ForecastDate`, `RunAt`) en ont, ainsi qu'un
index d'étendue pour `COUNT(*)`. Le choix des propriétés se justifie par leur sélectivité : le notebook
`todo-index-selectivity` conserve ces tests (statistiques `TUNE TABLE` recoupées avec un `COUNT(DISTINCT)` exact) ; à relancer
après un rechargement important des données.

`pyprod/meteo_model.py` regroupe les utilitaires partagés par le notebook `todo-load-meteo` et la production.

## Cubes Analytics (`src/Meteo/Cube/`)

Deux cubes pour construire des tableaux de bord dans IRIS Analytics :

| Cube | Source | Mesures principales | Dimensions |
|---|---|---|---|
| `MeteoObservation` | `Meteo.Observation` (6,4 M de lignes) | températures max / min / moyenne, records, précipitations (cumul et moyenne), vent | date (année > mois > jour), mois de l'année, géographie (pays > région > département > ville > station), source |
| `MeteoTemperature` | `Meteo.Temperature` (historique + prévisions) | températures max / min / moyenne, records, température à la collecte | origine (`OBSERVATION` / `FORECAST`), date, mois de l'année, collecte (jour, heure), géographie (pays > région > département > ville) |

```sh
scripts/build-cubes.sh               # construction complète des deux cubes (MeteoObservation : environ 2,5 min)
```

- Analyseur : http://localhost:8480/csp/todo/_DeepSee.UI.Analyzer.zen?CUBE=MeteoObservation.cube (ou `MeteoTemperature.cube`)
- Portail utilisateur (tableaux de bord) : http://localhost:8480/csp/todo/_DeepSee.UserPortal.Home.zen
- Les dimensions géographiques utilisent les références du modèle (`Station.Department.Region.Country.Name`).
- **Mise à jour en temps réel** : des triggers de `Meteo.Observation` et `Meteo.Temperature` (INSERT / UPDATE / DELETE) appellent `Meteo.CubeSync`, qui
  met à jour le fait du cube concerné (`%ProcessFact` / `%DeleteFact`) : les flux de la production alimentent les tableaux de bord sans synchronisation ni
  `DSTIME`. Une suppression purge aussi le cache des résultats (`%DeleteFact` ne le fait pas : sans cela, les requêtes déjà calculées garderaient la valeur
  supprimée). Une erreur du cube n'empêche pas l'écriture de la donnée (elle est consignée dans `^TodoMeteo.CubeSyncError`).
  Le notebook `todo-cubes-temps-reel` le démontre (données aberrantes sur Paris, constat dans les cubes, suppression, retour à la normale).
- Les chargements massifs (notebook `todo-load-meteo`) utilisent `%NOTRIGGER` : reconstruire ensuite les cubes avec `scripts/build-cubes.sh`.

## Tests unitaires du data model (`src/Meteo/Test/`)

Deux suites `%UnitTest` valident le modèle **toutes les heures** (tâche planifiée « Meteo - tests unitaires du data model ») et **à la demande** :

| Suite | Contrôles |
|---|---|
| `Meteo.Test.Structure` | classes compilées ; colonnes, types, longueurs et nullabilité ; clés primaires, d'unicité et étrangères ; chaque propriété de type référence protégée par une clé étrangère ; index (type) ; triggers (cubes temps réel, audit) ; cubes ; événements d'audit actifs ; chaque élément de la production a sa classe compilée (service, processus ou opération) |
| `Meteo.Test.Data` | aucune ligne orpheline ; clés naturelles = identifiants ; domaines de valeurs (températures, précipitations, vent, coordonnées, altitudes, population, dates) ; TempMin ≤ TempMax ; moyenne cohérente ; horodatages ; cubes = tables (nombre de faits) ; aucune erreur consignée par les triggers |

```sh
scripts/run-tests.sh [structure|data|scenario|all]   # à la demande ; code de sortie 1 si un test échoue
scripts/install-tests.sh                    # (ré)installe la tâche planifiée horaire (une seule fois sur un volume neuf)
```

Chaque exécution (≈ 3 s) est consignée dans `^TodoMeteo.TestRun` (JSON : assertions, échecs, détail) ; un échec de la tâche horaire écrit un avertissement dans `messages.log`.
Deux anomalies connues de la source NOAA (stations dont min > max, ex. USW00094728) sont tolérées explicitement (tolérance de 10 lignes), de même que quelques moyennes
de stations différentes dans `Meteo.Temperature`. Le notebook `todo-tests-unitaires` joue un scénario complet depuis Python : erreurs provoquées, détection, restauration.

**Scénario %UnitTest** : `Meteo.Test.Scenario` (`scripts/run-tests.sh scenario`, ≈ 20 s, jamais lancé par la tâche horaire) provoque 9 erreurs — structure : colonne ajoutée, type
modifié, clé étrangère supprimée, unicité supprimée, trigger supprimé ; données : valeurs aberrantes, référentiel invalide, ligne orpheline avec cube désynchronisé, erreur de synchro
consignée —, vérifie que les suites les détectent, restaure et vérifie le retour au vert. Chaque défaut détecté est tracé (`$$$LogMessage`), et **chaque exécution interne d'une suite est conservée dans le portail %UnitTest** sous un libellé explicite :
`SCENARIO A3 - erreur provoquée, suite structure (échecs attendus)` y apparaît **en échec (rouge)** avec les assertions qui ont détecté l'erreur, suivie de
`SCENARIO A3 - après restauration, suite structure (vert)` ; l'instance `SCENARIO complet` est verte quand toutes les détections ont eu lieu.
Le scénario refuse de démarrer si le data model n'est pas sain au départ. Le bouton *Delete* du portail purge les exécutions devenues inutiles.
Portail %UnitTest : http://localhost:8480/csp/sys/%25UnitTest.Portal.Home.cls?$NAMESPACE=TODO (le notebook `todo-unittest-portail` liste les exécutions et trace les défauts détectés).

## Production `TodoMeteo` (`pyprod/TodoMeteo.py`)

Écrite exclusivement avec `intersystems_pyprod`. Trois flux ; la **définition de la production** (éléments, cadences, fenêtres, cibles : classe `MeteoConfig` et `MeteoProduction`) est dans un fichier dédié, `pyprod/TodoProduction.py` ;
les classes d'hôtes sont dans `pyprod/TodoMeteo.py` (températures, observations Météo-France) et `pyprod/Todo<Pays>.py` (un fichier généré par pays, ex. `TodoIndia.py`, logique commune dans `pyprod/country_flow.py`, pays déclarés dans `pyprod/countries.py`) ; les noms d'éléments
communs sont dans `pyprod/meteo_names.py` :

| Flux | Chaîne | Cadence | Destination |
|---|---|---|---|
| **Températures** (Open-Meteo) | `CityListAdapter` → `CityBS` → `CityWeatherBP` → `GeocodingBO` / `ForecastBO` / `TemperatureStoreBO` | toutes les heures | `Meteo.City`, `Meteo.Temperature` (`FORECAST`) |
| **Observations** (Météo-France) | `MeteoFranceAdapter` → `MeteoFranceBS` → `ObservationBP` → `ObservationStoreBO` | chaque jour à 10:00 (fenêtre 10:00-10:30, heure du container) | `Meteo.Observation`, `Meteo.Station`, `Meteo.City` |
| **Observations India** (NASA POWER) | `IndiaAdapter` → `IndiaBS` → `IndiaBP` → `IndiaStoreBO` (`pyprod/TodoIndia.py`) | chaque jour à 10:00 (fenêtre 10:00-10:30) | `Meteo.Observation`, `Meteo.Station` (source `NASAPOWER`, pays `IN`) |

- Le flux quotidien télécharge le fichier « latest » de chaque département (data.gouv.fr), ne retient que les observations absentes de
  `Meteo.Observation` et les insère ; les nouveaux postes créent leur station et leur ville. Il est idempotent et rattrape les jours manqués.
- **Archivage** : chaque fichier Météo-France téléchargé est conservé tel quel dans `data/france/archive/<AAAA-MM-JJ>/<fichier>_<HHMMSS>.csv.gz`
  (paramètre `archive_dir` de l'adaptateur ; vide : pas d'archivage), de sorte que toutes les données sources insérées dans `Meteo.Observation` restent
  rejouables. Le dossier `./data` est monté en lecture-écriture dans le container (non versionné).
- **Flux India** : même schéma que le flux Météo-France, avec l'API quotidienne ouverte **NASA POWER** (domaine public, sans clé) pour 12 grandes villes indiennes
  (Delhi, Mumbai, Kolkata, Bengaluru, Chennai, Hyderabad, Ahmedabad, Pune, Jaipur, Lucknow, Nagpur, Patna ; paramètre `cities`). Pour chaque ville, une requête depuis
  le lendemain de la dernière observation connue (60 jours au premier chargement), uniquement les jours publiés (NASA publie avec 2 à 3 jours de retard) ;
  les stations sont virtuelles (`NASAPOWER_<code>`, point de grille de la source). Précipitations, températures min / max / moyenne et vent alimentent `Meteo.Observation` ;
  chaque réponse brute est archivée dans `data/india/archive/<AAAA-MM-JJ>/`. Une seule production pouvant tourner par namespace, les éléments du flux sont déclarés dans
  `TodoProduction.py` (production `TodoMeteo.MeteoProduction`), leurs classes sont dans les fichiers pays ; `scripts/pyprod-load.sh` charge les fichiers pays et `TodoMeteo.py` (hôtes d'abord, production en dernier).
  **Capitales** (`pyprod/capitals.py`, flux `TodoOecd`, 38 capitales OCDE, Open-Meteo, toutes les heures) : un appel pour toutes les capitales, qui alimente `Meteo.Observation` (jour en cours mis à jour) et `Meteo.Temperature` avec `Origin = OBSERVATION` (température courante sur la ligne du jour). Nouvel ensemble : `CapitalSetSpec` + `python3 scripts/new-country.py <CLÉ>`.
  **Ajouter un pays** : déclarer une `CountrySpec` dans `pyprod/countries.py`, lancer `python3 scripts/new-country.py <CODE>`, puis `scripts/pyprod-load.sh` et `scripts/pyprod-director.sh update`.
  Les réglages d'adaptateur y portent le nom IRIS de la propriété, en minuscules (`departments`, `cities`) : un nom inexact est ignoré, avec un avertissement au chargement.
- Les départements suivis sont le paramètre `departments` de l'adaptateur (par défaut `75,13,69,33,59,67,06,44` : les six départements des fichiers chargés au départ, plus les Alpes-Maritimes et la Loire-Atlantique).
- Les liens BS → BP → BO s'affichent dans la page « Production Configuration » : `scripts/pyprod-load.sh` ajoute à chaque hôte
  la méthode `OnGetConnections` (`src/Todo/Prod/Connections.cls`), absente des classes générées par pyprod.
- Open-Meteo (offre gratuite) limite les appels par jour. Une collecte consomme environ 100 appels de prévision (le géocodage n'est fait
  qu'une fois par ville : les coordonnées sont conservées dans `Meteo.City`). Quand une limite est atteinte (HTTP 429), un disjoncteur
  suspend les appels jusqu'à la remise à zéro (minuit UTC pour la limite journalière) ; les collectes sont ignorées entre-temps.

```sh
scripts/pyprod-load.sh                  # génère et compile les classes dans TODO (hôtes, puis production) + liens du portail
scripts/pyprod-generate.sh [fichier.py]  # même génération, expliquée pas à pas (classes Python lues, commande, .cls produits dans generated/, classes dans IRIS)
scripts/pyprod-director.sh start        # start | stop | restart | update | clean | status
```

Portail : http://localhost:8480/csp/todo/EnsPortal.ProductionConfig.zen

Dans la nouvelle interface (`/ui/interop/interop-editor/`), les liens BS → BP → BO sont renvoyés par l'API et s'affichent dans Safari et Chrome, mais **pas dans
Firefox** (erreur JavaScript de l'éditeur `can't access property "name", i is null`, non élucidée). La page « Production Configuration » classique les affiche partout.

## Tableaux de bord (IRIS BI / DSW)

```sh
scripts/install-dsw.sh                   # DSW (interface web) + API MDX2JSON, une seule fois
python3 scripts/gen_dashboards.py        # génère src/Meteo/Analytics/ (pivots et tableaux de bord)
scripts/load-dashboards.sh               # charge le dossier « Meteo » dans IRIS BI
```

| Tableau de bord | Cube | Contenu |
|---|---|---|
| `Meteo/Pays` | MeteoObservation | comparer les pays : températures (moyennes, records, cycle saisonnier, évolution annuelle), précipitations, synthèse |
| `Meteo/PaysCarte` | MeteoObservation | carte du monde (portlet DSW : **à ouvrir dans DSW**, le portail IRIS affiche « user-defined portlet ») |
| `Meteo/Villes` | MeteoTemperature | comparer les villes de France : historique des températures (les 10 plus peuplées par défaut, filtre Ville) |
| `Meteo/Previsions` | MeteoTemperature | prévisions Open-Meteo par ville |
| `Meteo/VillesObservations` | MeteoObservation | précipitations, vent et températures observées par ville |

- DSW : http://localhost:8480/dsw (redirigé vers `/dsw/index.html`). Connexion : login `_SYSTEM`, mot de passe `SYS`, namespace `TODO`,
  puis dossier `Meteo`.
- La carte du monde (`Meteo/PaysCarte`) utilise le portlet DSW `worldMap`. Les noms de pays doivent être ceux de la carte Highcharts
  (d'où « United States of America » dans `Meteo.Country`). Une liste « Critère » change la mesure affichée par la carte **et** par le tableau
  « Valeurs par pays » (un pivot à une seule colonne par critère, `Pays_Val_*`) : température max / min / moyenne, records, précipitations, vent.
  L'addon `worldMap` de DSW est corrigé à l'installation (`scripts/patch-dsw-worldmap.py`) pour lire les noms de pays dans les libellés de lignes
  (il exigeait des paires nom / valeur, d'où une colonne en double dans le tableau) et pour accepter une légende de couleurs avec valeurs négatives.
- Portail IRIS : http://localhost:8480/csp/todo/_DeepSee.UserPortal.Home.zen
- Application Angular `analytics-ui/` (API REST `%DeepSee.REST.v3`, en complément de DSW qui reste disponible sur /dsw) : démarrée avec la stack (service `analytics-ui` du compose) → http://localhost:4200 ; en développement : `cd analytics-ui && npm install && npm start` (voir [analytics-ui/README.md](analytics-ui/README.md)), conservée comme démonstration.
- Application `map-ui/` : cartes interactives — **Monde** (aplat par pays) et **France** (villes sur le fond des départements : observations ● et prévisions ◯ d'un jour choisi, historique de la ville au clic) — (zoom, classement, courbes du pays ou de la ville choisis). Elle n'utilise **ni tableaux de bord ni portlets DeepSee** : uniquement les cubes (`MeteoObservation`, `MeteoTemperature`), `Info/FilterMembers` et des requêtes MDX (`Data/MDXExecute`). Démarrée avec la stack → http://localhost:4201 ; en développement : `cd map-ui && npm install && npm start` (port 4200 ; `ng serve --port 4201` si `analytics-ui` tourne déjà).


## Observabilité (`monitoring/`)

Pile Prometheus + Loki + Grafana démarrée avec le reste (`./up.sh`) ; tout est provisionné, rien à configurer.

| Service | Adresse | Rôle |
|---|---|---|
| Grafana | http://localhost:43000 (`admin` / `admin`, lecture anonyme) | dossier « TODO » : 4 tableaux de bord |
| Prometheus | http://localhost:49090 | scrape de `iris:52773/api/monitor/metrics` toutes les 15 s |
| Loki | http://localhost:43100 | `messages.log`, collecté par Grafana Alloy (volume `iris-data` en lecture seule) |

Ports choisis hors de ceux déjà utilisés (ils sont liés à `127.0.0.1`).

**Métriques IRIS.**
- *Système* (`iris_*`) et *interopérabilité* (`iris_interop_*` : composants par statut, messages, erreurs, files, inactivité) : l'interopérabilité
  est activée dans le namespace TODO par `Ens.Util.Statistics.EnableSAMForNamespace` (appelée par `Meteo.Metrics.Install`, étape 8 de `bootstrap-iris.sh`).
- *Applicatives* (`todo_*`) : calculées chaque minute dans TODO par la tâche planifiée `Meteo.MetricsTask` → `Meteo.Metrics.Refresh`, consignées dans
  `^IRIS.Temp.MeteoMetrics` et publiées par `TodoSAM.Metrics` (`src/TodoSAM/`, compilée dans `%SYS`, enregistrée par `SYS.Monitor.SAM.Config.AddApplicationClass`).
  Cette indirection existe parce que l'API de métriques s'exécute sans authentification et ne voit que `%SYS` : on n'élargit pas ses droits.

| Métrique | Contenu |
|---|---|
| `todo_flow_messages_day{id,status}` | messages des 24 h glissantes par composant cible et statut (`Ens.MessageHeader`) |
| `todo_flow_last_message_timestamp_seconds{id}` | date du dernier message par composant |
| `todo_flow_log_events_hour{id,level}` | avertissements / erreurs du journal d'événements sur 1 h (`Ens_Util.Log`) |
| `todo_temperature_rows{id}`, `…_rows_written_day{id}` | lignes de `Meteo.Temperature` par origine (`FORECAST`, `OBSERVATION`), et écrites sur 24 h |
| `todo_temperature_last_run_timestamp_seconds{id}`, `…_last_date_timestamp_seconds{id}` | dernière collecte (`RunAt`) et dernier jour couvert (`ForecastDate`) |
| `todo_temperature_last_forecast_cities`, `…_rows`, `…_celsius{id}` | dernière collecte FORECAST : villes, lignes, température min / moyenne / max |
| `todo_observation_rows`, `todo_observation_last_date_timestamp_seconds` | volume et fraîcheur de `Meteo.Observation` |
| `todo_reference_rows{id}` | taille des référentiels (Country, Region, Department, City, Station, DataSource) |
| `todo_collect_seconds`, `todo_metrics_collect_timestamp_seconds`, `todo_metrics_errors{id}` | santé du calcul des métriques |

**Tableaux de bord** (générés par `python3 monitoring/grafana/gen_dashboards.py`, JSON versionnés dans `monitoring/grafana/dashboards/`) :
`IRIS – Système`, `IRIS – Flux d'interopérabilité`, `Météo – Tables Temperature et Observation`, `IRIS – Journaux (messages.log)`.

**Journaux.** `monitoring/alloy/config.alloy` assemble les messages multi-lignes de `messages.log`, lit l'horodatage (heure locale du container) et pose
les labels `level` (`info`, `warning`, `severe`, `fatal`) et `category` (`Utility.Event`, `Generic.Event`, `Database.*`…).

## Autres fichiers

- `test.http` : appels REST de validation (extension REST Client).
- `.vscode/settings.json` : connexion de l'extension ObjectScript au serveur `todo`.
- `src/Todo/Kernel/Exec.cls` : exécution de code Python dans IRIS pour `%%iris_py`.
- `src/Meteo/CubeSync.cls` : mise à jour temps réel des cubes (appelée par les triggers de `Meteo.Observation` et `Meteo.Temperature`).
- `scripts/run-tests.sh`, `scripts/install-tests.sh` : tests unitaires du data model (voir plus haut).
- `scripts/patch-dsw-worldmap.py` : correctif de l'addon `worldMap` de DSW (appelé par `scripts/install-dsw.sh`).
