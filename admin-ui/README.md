# admin-ui

Application Angular sur le cube **AdminGlobalSize** (`src/Admin/Cube/GlobalSize.cls` : taille exacte des globales de TODO_DATA, un cliché par jour à midi par
`Admin.GlobalSizeTask`). Comme `map-ui`, elle n'utilise que l'API REST DeepSee `%DeepSee.REST.v3` (`/api/deepsee/v3/{namespace}/...`), sans tableau de bord DSW :
`Info/Cubes` (ouverture de session), `Info/FilterMembers` (liste des tranches de taille) et `Data/MDXExecute` (toutes les requêtes MDX sont écrites par l'application,
voir `src/app/deepsee/queries.ts`). Authentification HTTP Basic (compte IRIS), conservée dans `sessionStorage`.

```sh
npm install && npm start                # http://localhost:4200, /api relayé vers la web gateway (proxy.conf.json)
docker compose up -d --build admin-ui   # http://localhost:4202 (nginx, /api relayé vers la web gateway)
```

## Pages

- **Vue d'ensemble** (`/`) : totaux du dernier cliché, répartition par famille, 15 classes et 15 globales les plus volumineuses, synthèse par famille.
- **Explorer** (`/explorer`) : arbre **famille › classe › globale** ; chaque ouverture exécute un `.Children` MDX (drilldown) sur la hiérarchie `Famille > Owner > GlobalName` ; chaque ligne affiche le sous-total de ses globales. Filtres : cliché (dernier / cumul), tranche de taille ; recherche sur les lignes chargées.
- **Évolution** (`/evolution`) : Mo utilisés par jour et par famille (un cliché par jour ; la courbe se remplit au fil des exécutions quotidiennes).
- **MDX** (`/mdx`) : console libre sur le cube (exemple : sous-total d'une classe puis ses globales), tableau et graphique du résultat.
