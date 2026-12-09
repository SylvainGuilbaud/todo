# Ajouter des métriques applicatives dans IRIS — pas à pas

*Guide fondé sur l'implémentation du projet : les métriques `todo_*` de [Meteo.Metrics](src/Meteo/Metrics.cls),
[Meteo.MetricsTask](src/Meteo/MetricsTask.cls) et [TodoSAM.Metrics](src/TodoSAM/Metrics.cls).*

## 1. Principe

IRIS expose ses métriques au format Prometheus sur `/api/monitor/metrics` (système, `iris_interop_*`…).
Pour y ajouter **vos propres mesures** (volumes de tables, fraîcheur des données, erreurs d'un flux…), on écrit une
**classe SAM** (*System Alerting and Monitoring*) qui étend `%SYS.Monitor.SAM.Abstract`, puis on l'enregistre.

Une contrainte structure toute la solution : l'API de métriques s'exécute **sans authentification** et n'a accès qu'à
`%SYS`. On n'élargit pas ses droits. On sépare donc le travail en trois pièces :

```text
 namespace TODO                     IRISTEMP                      %SYS
+---------------------------+      +-------------------------+   +-------------------+
| Meteo.MetricsTask         |      | ^IRIS.Temp.MeteoMetrics |   | TodoSAM.Metrics   |
|  (toutes les minutes)     | ---> |  ("m", nom[,"id=x;k=y"])| ->|  (classe SAM)     |
|  -> Meteo.Metrics.Refresh |écrit +-------------------------+lit+-------------------+
|     -> Collect (SQL)      |                                           |
+---------------------------+                                           v
                                                       /api/monitor/metrics (scrape 15 s)
                                                                        |
                                                                        v
                                                              Prometheus -> Grafana
```

| Pièce | Rôle | Fichier |
|---|---|---|
| **Collecte** | requêtes SQL dans le namespace applicatif, résultats rangés dans un tableau | [Meteo.Metrics](src/Meteo/Metrics.cls) (`Collect`) |
| **Planification** | rafraîchit la collecte toutes les minutes | [Meteo.MetricsTask](src/Meteo/MetricsTask.cls) |
| **Cache** | global temporaire `^IRIS.Temp.MeteoMetrics` (IRISTEMP : visible de tous les namespaces, non journalisée) | — |
| **Publication** | classe SAM, compilée dans `%SYS`, qui lit le cache et déclare les capteurs | [TodoSAM.Metrics](src/TodoSAM/Metrics.cls) |
| **Installation** | charge, enregistre, planifie (idempotent) | [Meteo.Metrics](src/Meteo/Metrics.cls) (`Install`), [scripts/bootstrap-iris.sh](scripts/bootstrap-iris.sh) (étape 8) |
| **Scrape** | Prometheus interroge IRIS toutes les 15 s | [monitoring/prometheus/prometheus.yml](monitoring/prometheus/prometheus.yml) |
| **Tableaux de bord** | JSON Grafana générés | [monitoring/grafana/gen_dashboards.py](monitoring/grafana/gen_dashboards.py) |

> Pourquoi ne pas calculer dans la classe SAM directement ? Elle tourne dans `%SYS`, qui ne voit pas vos tables, et chaque
> scrape (toutes les 15 s) paierait le coût des requêtes. Le cache rend la publication quasi instantanée.

## 2. Pré-requis

- Un IRIS avec l'API de métriques active (serveur web privé, port `52773` dans le réseau Docker du projet ;
  [docker-compose.yml](docker-compose.yml)).
- Prometheus qui scrape `iris:52773/api/monitor/metrics`
  ([monitoring/prometheus/prometheus.yml](monitoring/prometheus/prometheus.yml)).
- Les sources des classes montées dans le conteneur (`/src`), comme dans [docker-compose.yml](docker-compose.yml).

## 3. Étape 1 — Écrire la classe SAM (dans `%SYS`)

La classe étend `%SYS.Monitor.SAM.Abstract`, définit un `PRODUCT` (le **préfixe** des métriques) et implémente `GetSensors()`.
Voir [src/TodoSAM/Metrics.cls](src/TodoSAM/Metrics.cls) :

```objectscript
Class TodoSAM.Metrics Extends %SYS.Monitor.SAM.Abstract
{

Parameter PRODUCT = "todo";          // -> todo_<nom du capteur>

Method GetSensors() As %Status
{
    Set tName=""
    For {
        Set tName=$ORDER(^IRIS.Temp.MeteoMetrics("m",tName)) Quit:tName=""
        // capteur sans label
        If $DATA(^IRIS.Temp.MeteoMetrics("m",tName))#2 {
            Do ..SetSensor(tName,^IRIS.Temp.MeteoMetrics("m",tName))
        }
        // capteurs avec labels : sous-nœud "id=x;clé=y" -> {id="x",clé="y"}
        Set tL=""
        For {
            Set tL=$ORDER(^IRIS.Temp.MeteoMetrics("m",tName,tL),1,tVal) Quit:tL=""
            Kill tLabels
            Set tLabels("id")=$PIECE($PIECE(tL,";"),"=",2)
            For i=2:1:$LENGTH(tL,";") { Set tLabels($PIECE($PIECE(tL,";",i),"=",1))=$PIECE($PIECE(tL,";",i),"=",2) }
            Do ..SetSensorLabels(tName,tVal,.tLabels)
        }
    }
    Quit $$$OK
}

}
```

Points clés :

- `SetSensor(nom, valeur)` publie une métrique **sans label** ; `SetSensorLabels(nom, valeur, .labels)` une métrique **avec labels**.
- Cette classe est **générique** : elle publie tout ce qui se trouve dans le cache. **Elle n'a plus à être modifiée** quand
  vous ajoutez une mesure : seule la collecte (étape 2) change.
- Elle ne fait **aucune requête** : elle ne lit qu'une global temporaire, donc elle est rapide et ne dépend pas du namespace.

## 4. Étape 2 — Écrire la collecte (dans le namespace applicatif)

[Meteo.Metrics](src/Meteo/Metrics.cls) remplit un tableau `pM` puis le copie dans le cache.

**Convention de nommage du tableau :**

```objectscript
Set pM("nom_du_capteur")=valeur                                   // sans label
Set pM("nom_du_capteur","id=valeur")=valeur                       // un label « id »
Set pM("nom_du_capteur","id=valeur;status=autre")=valeur          // plusieurs labels (le premier se nomme toujours id)
```

**Un bloc `Try/Catch` par groupe de mesures** : une requête en échec n'empêche pas les autres et signale sa propre erreur
(`todo_metrics_errors`). Exemple tiré de [Meteo.Metrics](src/Meteo/Metrics.cls) :

```objectscript
Try {
    Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(*) n, MAX(ObsDate) d FROM Meteo.Observation")
    If tRS.%Next() {
        Set pM("observation_rows")=tRS.n
        Set pM("observation_last_date_timestamp_seconds")=(tRS.d-47117)*86400   // date -> secondes depuis 1970
    }
} Catch ex { Set pM("metrics_errors","id=observation")=1 }
```

### Exemple à ajouter : stations actives sur 7 jours

Dans `Collect`, avant la dernière ligne (`metrics_collect_timestamp_seconds`) :

```objectscript
// ---- données : stations ayant transmis une observation sur 7 jours
Try {
    Set tRS=##class(%SQL.Statement).%ExecDirect(,"SELECT COUNT(DISTINCT Station) n FROM Meteo.Observation WHERE ObsDate >= DATEADD(dd,-7,CURRENT_DATE)")
    If tRS.%Next() { Set pM("observation_active_stations_week")=tRS.n }
} Catch ex { Set pM("metrics_errors","id=active_stations")=1 }
```

La métrique publiée sera `todo_observation_active_stations_week`.

## 5. Étape 3 — Planifier le rafraîchissement

[Meteo.MetricsTask](src/Meteo/MetricsTask.cls) est une tâche du gestionnaire de tâches (`%SYS.Task.Definition`) qui
appelle `Meteo.Metrics.Refresh()`. `Refresh` mesure sa propre durée (`collect_seconds`), vide puis réécrit le cache :

```objectscript
ClassMethod Refresh()
{
    Kill tM
    Set tStart=$ZHOROLOG
    Do ..Collect(.tM)
    Set tM("collect_seconds")=$ZHOROLOG-tStart
    Kill ^IRIS.Temp.MeteoMetrics
    Merge ^IRIS.Temp.MeteoMetrics("m")=tM
}
```

`MetricsTask.Install()` crée (ou remplace) la tâche : toutes les minutes, utilisateur `_SYSTEM`, dans le namespace courant.

> Choisissez la période selon le coût des requêtes : toutes les minutes pour des `COUNT` indexés ; plus rarement pour des
> agrégats lourds. Le temps de collecte est lui-même une métrique (`todo_collect_seconds`) : surveillez-le.

## 6. Étape 4 — Installer et enregistrer

[Meteo.Metrics.Install](src/Meteo/Metrics.cls), appelée depuis [scripts/bootstrap-iris.sh](scripts/bootstrap-iris.sh) (étape 8),
fait tout, de façon idempotente, depuis le namespace `TODO` :

1. `Ens.Util.Statistics.EnableSAMForNamespace` : active les métriques d'interopérabilité (`iris_interop_*`) ;
2. `Meteo.MetricsTask.Install()` : crée la tâche planifiée ;
3. `Refresh()` : une première mesure immédiate ;
4. passe en `%SYS`, charge la classe SAM (`$SYSTEM.OBJ.Load("/src/TodoSAM/Metrics.cls","ck")`) ;
5. **`SYS.Monitor.SAM.Config.AddApplicationClass("TodoSAM.Metrics","%SYS")`** : c'est l'enregistrement qui fait publier la
   classe par l'API de métriques.

Pour l'exécuter à la main :

```bash
docker exec -it todo-iris iris session iris -U TODO
```

```objectscript
Do ##class(Meteo.Metrics).Install(1)    // 1 = recharge aussi la classe SAM (après modification)
```

Ou relancer le script : `scripts/bootstrap-iris.sh` (`BOOTSTRAP_FORCE=1` pour tout recharger).

## 7. Étape 5 — Vérifier

**a) Dans IRIS**, le cache est rempli :

```objectscript
Do ##class(Meteo.Metrics).Refresh()
Zwrite ^IRIS.Temp.MeteoMetrics("m","observation_rows")
```

**b) Sur l'API de métriques**, les lignes `todo_*` apparaissent au format Prometheus :

```bash
docker exec todo-iris wget -qO- http://localhost:52773/api/monitor/metrics | grep '^todo_'
```

**c) Dans Prometheus** ([http://localhost:49090](http://localhost:49090)) :

```text
todo_temperature_rows
todo_observation_active_stations_week
```

**d) Dépannage rapide**

| Symptôme | Piste |
|---|---|
| Aucune ligne `todo_*` sur l'API | classe non enregistrée : relancer `Install(1)` ; vérifier qu'elle compile dans `%SYS` |
| La ligne existe mais ne bouge pas | la tâche planifiée est suspendue ou en erreur (Portail : *Système > Gestionnaire de tâches*) |
| Une métrique manque, les autres sont là | le bloc `Try` correspondant est en échec : voir `todo_metrics_errors{id="…"}` |
| `todo_collect_seconds` augmente | requêtes de collecte trop lourdes : les indexer ou espacer la tâche |
| Prometheus ne voit rien | cible `iris:52773` injoignable depuis le réseau Docker ([monitoring/prometheus/prometheus.yml](monitoring/prometheus/prometheus.yml)) |

## 8. Étape 6 — Visualiser dans Grafana

Les tableaux de bord sont générés par [monitoring/grafana/gen_dashboards.py](monitoring/grafana/gen_dashboards.py) ; les JSON
versionnés sont dans [monitoring/grafana/dashboards/](monitoring/grafana/dashboards/) et relus par Grafana toutes les 30 s.

1. Ajouter un panneau avec l'expression Prometheus dans le script (voir les fonctions `stat(...)` et `target(...)`) :

   ```python
   stat("Stations actives (7 j)", "todo_observation_active_stations_week", ...)
   ```

2. Régénérer : `python3 monitoring/grafana/gen_dashboards.py`.
3. Ouvrir [http://localhost:43000](http://localhost:43000) (dossier « TODO »).

Le tableau de bord [meteo-data.json](monitoring/grafana/dashboards/meteo-data.json) montre le résultat pour les tables
`Meteo.Temperature` et `Meteo.Observation`.

## 9. Bonnes pratiques

- **Nommage Prometheus** : `snake_case`, unité en suffixe (`_seconds`, `_celsius`, `_timestamp_seconds`), compteurs
  cumulés en `_total`. Le préfixe `todo_` vient de `Parameter PRODUCT`.
- **Labels à cardinalité maîtrisée** : un label par composant, origine, statut… jamais par identifiant de ligne ou de message.
- **Dates en secondes depuis 1970** : `(date $HOROLOG - 47117) * 86400` pour un jour ; voir la méthode `Epoch` de
  [Meteo.Metrics](src/Meteo/Metrics.cls) pour les horodatages (conversion UTC comprise).
- **Fraîcheur plutôt qu'état** : publier la date du dernier événement et calculer l'âge dans Grafana
  (`time() - todo_flow_last_message_timestamp_seconds`) évite qu'une métrique figée ait l'air saine.
- **Isoler les erreurs** : un `Try/Catch` par bloc, et un indicateur `metrics_errors{id}`.
- **Coût** : la collecte tourne toutes les minutes. Préférer des `COUNT` sur index bitmap, et mesurer `collect_seconds`.
- **Droits** : ne pas élargir ceux de l'API de métriques ; la global `^IRIS.Temp.*` (IRISTEMP) est le point de passage voulu.
- **Persistance** : la global IRISTEMP est vidée au redémarrage ; la tâche la repeuple dans la minute.

## 10. Référence

- Code du projet : [Meteo.Metrics](src/Meteo/Metrics.cls) · [Meteo.MetricsTask](src/Meteo/MetricsTask.cls) ·
  [TodoSAM.Metrics](src/TodoSAM/Metrics.cls) · [bootstrap-iris.sh](scripts/bootstrap-iris.sh)
- Liste des métriques `todo_*` du projet : section « Métriques IRIS » du [README](README.md)
- Documentation InterSystems : [Monitoring InterSystems IRIS via REST](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCM_rest#GCM_rest_metrics) (`/api/monitor/metrics`) ·
  classes [`%SYS.Monitor.SAM.Abstract`](https://docs.intersystems.com/irisforhealthlatest/csp/documatic/%25CSP.Documatic.cls?LIBRARY=%25SYS&PRIVATE=1&CLASSNAME=%25SYS.Monitor.SAM.Abstract) et
  [`SYS.Monitor.SAM.Config`](https://docs.intersystems.com/irisforhealthlatest/csp/documatic/%25CSP.Documatic.cls?LIBRARY=%25SYS&PRIVATE=1&CLASSNAME=SYS.Monitor.SAM.Config)
