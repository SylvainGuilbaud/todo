# map-ui

Carte du monde interactive sur les cubes IRIS BI (`MeteoObservation`). Application indépendante de `analytics-ui` et **sans tableaux de bord ni portlets DeepSee** :
seuls les cubes sont utilisés, via `Info/FilterMembers` (listes de filtres) et `Data/MDXExecute` (requêtes MDX écrites par l'application).

```sh
npm install && npm start     # /api est relayé vers la web gateway (proxy.conf.json)
```

Fond de carte : `world-atlas` (Natural Earth 110m), copié dans `/geo/` au build ; projection `d3-geo`. Les pays du cube sont rattachés aux
entités de la carte par leur nom (alias pour « Korea, South » et « Türkiye » dans `map-page.ts`).

## Pages

- **Monde** (`/`) : un aplat par pays pour un critère (cube `MeteoObservation`), filtres Année / Mois / Source, classement, courbes du pays choisi.
- **France** (`/france`) : les villes sur le fond des départements métropolitains (`public/geo/departements.geojson`, simplifié, données Etalab / IGN, licence ouverte).
  Pour le jour choisi : points pleins = **observations** (`MeteoObservation`, niveau Ville), anneaux = **prévisions** (`MeteoTemperature`, origine `FORECAST`) ;
  listes en cascade **Région › Département › Ville** (hiérarchie lue dans les deux cubes ; la carte se cadre sur la sélection, les départements choisis sont surlignés, le classement suit) ;
  au clic (ou par la liste Ville), courbes observations / prévisions de la ville sur 40 jours, avec le tableau des valeurs dessous (jour le plus récent en premier).
  Le cadrage de la carte suit la sélection (ville > région / département > France entière) ; le bouton « Réinitialiser les filtres » (aussi sur la page Monde) supprime tous les filtres.
  Critères : températures (observations + prévisions), amplitude thermique (membre calculé MDX), précipitations et vent (observations seules : le cube de prévisions ne porte que des températures). Jours proposés : prévisions disponibles + 14 derniers jours d'observations.

## Mesures de coordonnées dans les cubes

Les villes sont positionnées grâce à deux mesures ajoutées aux cubes (`Latitude`, `Longitude`, moyenne de `City.Latitude/Longitude`) dans
`src/Meteo/Cube/Observation.cls` et `Temperature.cls`. **Sur une instance existante**, charger les classes (`scripts/load-classes.sh`) puis reconstruire
les cubes : `scripts/build-cubes.sh` (plusieurs minutes pour `MeteoObservation`). Un container neuf les construit au bootstrap. Les villes sont rattachées
entre cubes par leur nom.
