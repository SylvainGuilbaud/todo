/** Interface bilingue FR / EN : la langue est lue une fois au chargement (localStorage, sinon langue du navigateur) ; le sélecteur recharge la page. */
export type Lang = 'fr' | 'en';
const KEY = 'admin-ui.lang';

function initial(): Lang {
  const s = localStorage.getItem(KEY);
  if (s === 'fr' || s === 'en') return s;
  return navigator.language.toLowerCase().startsWith('fr') ? 'fr' : 'en';
}
export const LANG: Lang = initial();
export const LOCALE = LANG === 'fr' ? 'fr-FR' : 'en-US';
export function setLang(l: Lang) { localStorage.setItem(KEY, l); location.reload(); }

const FR = {
  appName: 'TODO · Globales', overview: "Vue d'ensemble", explorer: 'Explorer', evolution: 'Évolution', mdx: 'MDX', logout: 'Déconnexion',
  mb: 'Mo', usedMb: 'Mo utilisés', allocMb: 'Mo alloués', globalsCount: 'globales', globalsWord: 'Globales',
  loading: 'Chargement…',
  // connexion
  login: 'Connexion', user: 'Utilisateur', password: 'Mot de passe', namespace: 'Namespace', signIn: 'Se connecter',
  badCreds: 'Identifiants refusés.', error: 'Erreur',
  // vue d'ensemble
  ovTitle: 'Taille des globales du namespace (toutes bases)',
  ovIntro: "Dernier cliché de la tâche quotidienne (cube AdminGlobalSize, API REST DeepSee). Cliquer sur une famille puis sur une classe pour descendre jusqu'aux globales.",
  allFamilies: 'Toutes les familles', byFamily: 'Par famille (Mo utilisés)', clickFamily: '— clic : classes de la famille',
  clickClass: '— clic : globales de la classe', top15Classes: '15 classes les plus volumineuses', classesOf: 'Classes de', familySummary: 'Synthèse par famille',
  top15Globals: '15 plus grosses globales', globalsOfClass: 'Globales de la classe',
  // explorer
  exTitle: 'Explorer : famille › classe › globale',
  exIntro: 'Cliquer sur une ligne pour déplier (requête MDX .Children sur le cube). Chaque ligne affiche le sous-total de ses globales.',
  snapshot: 'Cliché', latest: 'Dernier cliché', allSnapshots: 'Tous les clichés (cumul)', sizeRange: 'Tranche de taille (globales)', all: '(toutes)',
  search: 'Rechercher (lignes chargées)', searchPh: 'classe ou globale', expandAll: 'Tout déplier', collapseAll: 'Tout replier',
  treeHead: 'Famille › classe › globale',
  // évolution
  evTitle: "Évolution de l'espace utilisé", evIntro: 'Un cliché par jour (le plus récent), par famille. La courbe se remplit au fil des exécutions de midi.',
  evChart: 'Mo utilisés par jour et par famille', values: 'Valeurs',
  // mdx
  mdxTitle: 'Console MDX', mdxIntro: 'Exécute une requête MDX sur le cube AdminGlobalSize via', run: 'Exécuter', chart: 'Graphique',
  tableOnly: '(tableau seul)', columns: 'Colonnes', bars: 'Barres', pie: 'Secteurs', lines: 'Courbes', rowsWord: 'ligne(s)', executed: 'requête exécutée :',
  language: 'Langue',
  database: 'Base de données', allDatabases: 'Toutes les bases (vue transverse)', byDatabase: 'Par base de données', clickDatabase: '— clic : filtrer sur la base',
  lastCapture: 'Dernière capture', capture: 'Capture', latestOpt: 'Dernière capture', allCaptures: 'Toutes les captures (cumul)',
  evNote: 'Toutes les captures (le filtre Capture ne s\'applique pas à cet écran).',
};
const EN: typeof FR = {
  appName: 'TODO · Globals', overview: 'Overview', explorer: 'Explorer', evolution: 'Trend', mdx: 'MDX', logout: 'Log out',
  mb: 'MB', usedMb: 'Used MB', allocMb: 'Allocated MB', globalsCount: 'globals', globalsWord: 'Globals',
  loading: 'Loading…',
  login: 'Sign in', user: 'User', password: 'Password', namespace: 'Namespace', signIn: 'Sign in',
  badCreds: 'Invalid credentials.', error: 'Error',
  ovTitle: 'Globals size of the namespace (all databases)',
  ovIntro: 'Latest snapshot of the daily task (AdminGlobalSize cube, DeepSee REST API). Click a family, then a class, to drill down to its globals.',
  allFamilies: 'All families', byFamily: 'By family (used MB)', clickFamily: '— click: classes of the family',
  clickClass: '— click: globals of the class', top15Classes: '15 largest classes', classesOf: 'Classes of', familySummary: 'Summary by family',
  top15Globals: '15 largest globals', globalsOfClass: 'Globals of class',
  exTitle: 'Explorer: family › class › global',
  exIntro: 'Click a row to expand it (MDX .Children query on the cube). Each row shows the subtotal of its globals.',
  snapshot: 'Snapshot', latest: 'Latest snapshot', allSnapshots: 'All snapshots (cumulative)', sizeRange: 'Size range (globals)', all: '(all)',
  search: 'Search (loaded rows)', searchPh: 'class or global', expandAll: 'Expand all', collapseAll: 'Collapse all',
  treeHead: 'Family › class › global',
  evTitle: 'Used space over time', evIntro: 'One snapshot per day (the latest), by family. The chart fills up with each noon run.',
  evChart: 'Used MB per day and family', values: 'Values',
  mdxTitle: 'MDX console', mdxIntro: 'Runs an MDX query on the AdminGlobalSize cube through', run: 'Run', chart: 'Chart',
  tableOnly: '(table only)', columns: 'Columns', bars: 'Bars', pie: 'Pie', lines: 'Lines', rowsWord: 'row(s)', executed: 'executed query:',
  language: 'Language',
  database: 'Database', allDatabases: 'All databases (cross view)', byDatabase: 'By database', clickDatabase: '— click: filter on the database',
  lastCapture: 'Latest capture', capture: 'Capture', latestOpt: 'Latest capture', allCaptures: 'All captures (cumulative)',
  evNote: 'All captures (the Capture filter does not apply to this screen).',
};
export const T = LANG === 'fr' ? FR : EN;

/** Libellés renvoyés par le cube (en français) affichés dans la langue choisie. Les clés des membres restent celles du cube. */
const DATA_EN: Record<string, string> = {
  'Autres': 'Other', 'Sans classe': 'No class', 'Partagée (plusieurs classes)': 'Shared (several classes)', 'Interopérabilité (Ens, messages de flux)': 'Interoperability (Ens, message bodies)',
  'Nombre de globales': 'Number of globals', 'Mo utilisés': 'Used MB', 'Mo alloués': 'Allocated MB', 'Plus grosse globale (Mo)': 'Largest global (MB)',
  'Historique': 'History', 'Dernier cliché': 'Latest snapshot',
};
const MOIS_EN = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const DATE = new Intl.DateTimeFormat(LOCALE, { day: 'numeric', month: 'short', year: 'numeric' });

export function dataLabel(name: string) {
  const m = /^([A-Z][a-z]{2}) (\d{1,2}) (\d{4})$/.exec(name);    // dates DeepSee « Dec 18 2026 »
  const mi = m ? MOIS_EN.indexOf(m[1]) : -1;
  if (m && mi >= 0) return DATE.format(new Date(+m[3], mi, +m[2]));
  return LANG === 'en' ? (DATA_EN[name] ?? name) : name;
}

/** Nombre au format de la langue (« 2 829,2 » / « 2,829.2 »), avec les décimales du format DeepSee de la cellule (« #,###.# »). */
export function formatNumber(v: number, deepSeeFormat?: string) {
  const decimals = (deepSeeFormat?.split('.')[1] ?? '').replace(/[^#0]/g, '').length;
  return new Intl.NumberFormat(LOCALE, { minimumFractionDigits: decimals, maximumFractionDigits: decimals }).format(v);
}
