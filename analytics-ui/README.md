# analytics-ui

Application Angular (standalone, signaux, Chart.js), en complément de DSW (qui reste disponible sur `/dsw`) : elle consomme l'API REST DeepSee
[`%DeepSee.REST.v3`](https://docs.intersystems.com/irislatest/csp/documatic/%25CSP.Documatic.cls?LIBRARY=ENSLIB&CLASSNAME=%25DeepSee.REST.v3)
(`/api/deepsee/v3/{namespace}/...`).

```sh
npm install
npm start          # http://localhost:4200 ; /api est relayé vers la web gateway (http://localhost:8480, voir proxy.conf.json)
```

Connexion : `_SYSTEM` / `SYS`, namespace `TODO` (HTTP Basic, identifiants gardés en `sessionStorage`).

| Appel | Usage |
|---|---|
| `GET Info/Cubes`, `Info/Dashboards` | validation de la connexion, liste des tableaux de bord |
| `GET Data/GetDashboard/{nom}.dashboard` | widgets, géométrie, contrôles de filtre |
| `GET Data/GetPivot/{nom}.pivot` | cube du pivot (pour lister les membres des filtres) |
| `GET Info/FilterMembers/{cube}/{spec}` | valeurs des listes de filtres |
| `POST Data/PivotExecute` `{PIVOT, FILTERS[]}` | données de chaque widget (`CellData` est une liste plate ligne par ligne, aplatie par `toGrid`) |
| `POST Data/MDXExecute` `{MDX}` | requête libre (`DeepSeeService.executeMdx`) |

Rendu : `columnChart`, `barChart`, `lineChart`, `lineChartMarkers`, `areaChart`, `pieChart`, `donutChart` → Chart.js ; `pivot` et
tout autre sous-type (p. ex. le portlet `worldMap` de `Meteo/PaysCarte`) → tableau. Les listes « Critère » (`chooseDataSource`) ne sont pas gérées.

L'API ne renvoie pas d'en-têtes CORS : en production, servir l'application (`npm run build` → `dist/analytics-ui/browser`) sur la même
origine que la web gateway, ou conserver le proxy.
