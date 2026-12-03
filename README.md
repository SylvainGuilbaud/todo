# todo — IRIS Community + Web Gateway nginx

Environnement de travail IRIS (namespace `TODO`) avec Interoperability et Analytics, une web gateway nginx,
des notebooks Python (Embedded Python) et une production d'interopérabilité écrite avec `intersystems_pyprod`.

## Vue d'ensemble : des sources ouvertes aux tableaux de bord en temps réel

![Synthèse : sources, flux d'interopérabilité, tables, cubes temps réel, tableaux de bord](docs/architecture-synthese.svg)

*Diagramme généré par `python3 scripts/gen_architecture_synthese_svg.py`.*

Le même chemin en détail (flux, tables, mécanisme temps réel, chargement initial) :

![Architecture détaillée : origine des données, flux d'alimentation, cubes temps réel, tableaux de bord](docs/architecture.svg)

*Diagramme généré par `python3 scripts/gen_architecture_svg.py`.*

- **Origine des données** : deux sources ouvertes alimentent la base en continu — **Open-Meteo** (prévisions des 100 plus grandes villes de France)
  et **Météo-France** (observations quotidiennes par station, data.gouv.fr). L'historique (CSV Météo-France, NOAA GHCN-Daily, NASA GISTEMP) et les
  référentiels administratifs (geo.api.gouv.fr) sont chargés une seule fois par le notebook `todo-load-meteo`.
- **Flux d'interopérabilité au fil de l'eau** : la production `TodoMeteo` (écrite avec `intersystems_pyprod`) contient deux flux. Les **températures**
  sont collectées **toutes les heures**, les **observations** **chaque jour à 07:00** ; chacun écrit directement dans les tables `Meteo.*` (hors messages).
- **Temps réel** : à chaque INSERT, UPDATE ou DELETE sur `Meteo.Temperature` et `Meteo.Observation`, un trigger met à jour **le fait correspondant du cube**
  (`Meteo.CubeSync`). Aucune synchronisation planifiée, aucune reconstruction : une donnée écrite par un flux est visible dans les cubes, donc dans les
  tableaux de bord, immédiatement. Le notebook `todo-cubes-temps-reel` en fait la démonstration.
- **Consommation** : les cubes `MeteoTemperature` et `MeteoObservation` alimentent les tableaux de bord IRIS BI (Analyseur, portail utilisateur) et DSW
  (comparaison de pays, carte du monde, comparaison de villes de France, prévisions).

## Démarrage

```sh
./up.sh          # corrige les droits du volume (une fois), puis docker compose up -d
```

| Service | Adresse |
|---|---|
| Portail de gestion (HTTP / HTTPS auto-signé) | http://localhost:8480/csp/sys/UtilHome.csp · https://localhost:8443/csp/sys/UtilHome.csp |
| Superserveur IRIS | `localhost:41972` |
| JupyterLab (kernels dans le container) | http://localhost:8889/lab?token=todo |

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
| `todo-cubes-temps-reel` | JupyterLab du container | prouve la mise à jour en temps réel des cubes : insère des données aberrantes sur Paris, les constate dans les cubes (graphiques), puis les supprime et vérifie le retour à la normale |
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

## Production `TodoMeteo` (`pyprod/TodoMeteo.py`)

Écrite exclusivement avec `intersystems_pyprod`. Deux flux :

| Flux | Chaîne | Cadence | Destination |
|---|---|---|---|
| **Températures** (Open-Meteo) | `CityListAdapter` → `CityBS` → `CityWeatherBP` → `GeocodingBO` / `ForecastBO` / `TemperatureStoreBO` | toutes les heures | `Meteo.City`, `Meteo.Temperature` (`FORECAST`) |
| **Observations** (Météo-France) | `MeteoFranceAdapter` → `MeteoFranceBS` → `ObservationBP` → `ObservationStoreBO` | chaque jour à 07:00 (fenêtre 07:00-07:30, heure du container) | `Meteo.Observation`, `Meteo.Station`, `Meteo.City` |

- Le flux quotidien télécharge le fichier « latest » de chaque département (data.gouv.fr), ne retient que les observations absentes de
  `Meteo.Observation` et les insère ; les nouveaux postes créent leur station et leur ville. Il est idempotent et rattrape les jours manqués.
- Les départements suivis sont le paramètre `Departments` de l'adaptateur (par défaut `75,13,69,33,59,67`, comme les fichiers chargés au départ).
- Les liens BS → BP → BO s'affichent dans la page « Production Configuration » : `scripts/pyprod-load.sh` ajoute à chaque hôte
  la méthode `OnGetConnections` (`src/Todo/Prod/Connections.cls`), absente des classes générées par pyprod.
- Open-Meteo (offre gratuite) limite les appels par jour. Une collecte consomme environ 100 appels de prévision (le géocodage n'est fait
  qu'une fois par ville : les coordonnées sont conservées dans `Meteo.City`). Quand une limite est atteinte (HTTP 429), un disjoncteur
  suspend les appels jusqu'à la remise à zéro (minuit UTC pour la limite journalière) ; les collectes sont ignorées entre-temps.

```sh
scripts/pyprod-load.sh                  # génère et compile les classes dans TODO (+ liens du portail)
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


## Autres fichiers

- `test.http` : appels REST de validation (extension REST Client).
- `.vscode/settings.json` : connexion de l'extension ObjectScript au serveur `todo`.
- `src/Todo/Kernel/Exec.cls` : exécution de code Python dans IRIS pour `%%iris_py`.
- `src/Meteo/CubeSync.cls` : mise à jour temps réel des cubes (appelée par les triggers de `Meteo.Observation` et `Meteo.Temperature`).
- `scripts/patch-dsw-worldmap.py` : correctif de l'addon `worldMap` de DSW (appelé par `scripts/install-dsw.sh`).
