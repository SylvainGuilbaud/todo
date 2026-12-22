import { DeepSee, Grille, Membre, Niveau } from './deepsee';

/** Interrogation en langage naturel (français) : analyse par règles, sans modèle de langage ni service externe.
 *  La question devient une requête MDX sur un cube (mesure, niveau d'axe, filtres sur des membres, « top N »), exécutée par l'API REST DeepSee. */

export type Cube = 'PharmaVentes' | 'PharmaStocks';
export interface Mesure { id: string; label: string; unite: string; }
export interface Plan { cube: Cube; mesure: Mesure; axe?: Niveau; filtres: Membre[]; comparaison?: Membre[]; top?: number; bas?: boolean; chrono: boolean; mdx: string; titre: string; notes: string[]; lecture: Lecture[]; }
/** Un élément de la question reconnu par l'analyseur : le mot lu, ce qu'il désigne dans le cube. */
export interface Lecture { role: string; texte: string; vers: string; /** requête MDX qui isole cet élément dans le cube */ requete?: string; /** requête de la base de connaissance où le mot a été trouvé */ source?: string; }
/** Requête adressée à la base de connaissance (cube) pour construire le dictionnaire de l'analyseur. */
export interface RequeteBase { titre: string; api: string; requete: string; nb?: number; }

/** Texte normalisé : minuscules, sans accents, ponctuation → espaces, espaces simples (avec espace de garde au début et à la fin). */
export const norm = (s: string) => ' ' + s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().replace(/[’'`´\-_,;:.!?()«»"/]/g, ' ').replace(/\s+/g, ' ').trim() + ' ';

const MESURES: Record<Cube, { re: RegExp; m: Mesure }[]> = {
  PharmaVentes: [
    { re: / (boites?|quantites?|volumes?|unites?|vendu(?:e|es|s)?) /, m: { id: 'Quantite', label: 'Boîtes vendues', unite: '' } },
    { re: / (lignes?|commandes?) /, m: { id: 'Lignes', label: 'Lignes de commande', unite: '' } },
    { re: / remises? /, m: { id: 'Remise', label: 'Remise', unite: ' %' } },
    { re: / (ca|chiffres? d affaires?|ventes?|revenus?|montants?) /, m: { id: 'CA', label: 'CA HT', unite: ' €' } },
  ],
  PharmaStocks: [
    { re: / valeurs? /, m: { id: 'Valeur', label: 'Valeur du stock', unite: ' €' } },
    { re: / (entrees?|receptions?|entrants?|recus?) /, m: { id: 'Entrees', label: 'Entrées de stock', unite: '' } },
    { re: / (sorties?|expeditions?|sortants?|expedies?) /, m: { id: 'Sorties', label: 'Sorties de stock', unite: '' } },
    { re: / (stocks?|niveaux?|inventaires?) /, m: { id: 'StockNet', label: 'Stock net', unite: '' } },
  ],
};
const DEFAUT: Record<Cube, Mesure> = { PharmaVentes: MESURES.PharmaVentes[3].m, PharmaStocks: MESURES.PharmaStocks[3].m };

/** Mot de la question → niveau du cube (nom de niveau MDX). */
const AXES: [RegExp, string][] = [
  [/^(mois|mensuel\w*)$/, 'Mois'], [/^(annee|annees|an|ans|annuel\w*)$/, 'Annee'], [/^(jour|jours|quotidien\w*|journalier\w*)$/, 'Jour'],
  [/^(heure|heures|horaire)$/, 'Heure'], [/^(minute|minutes)$/, 'HeureMinute'],
  [/^(region|regions)$/, 'Region'], [/^(departement|departements)$/, 'Departement'], [/^(pharmacie|pharmacies|officine|officines)$/, 'Pharmacie'],
  [/^(produit|produits|medicament|medicaments|reference|references)$/, 'Produit'], [/^(molecule|molecules|dci)$/, 'Molecule'],
  [/^(classe|classes|atc|therapeutique|therapeutiques)$/, 'ATC1'], [/^(laboratoire|laboratoires|labo|labos|fabricant|fabricants)$/, 'Laboratoire'],
  [/^(agence|agences|entrepot|entrepots)$/, 'Entrepot'], [/^(canal|canaux)$/, 'Canal'], [/^(statut|statuts|etat|etats)$/, 'Statut'],
  [/^(groupement|groupements)$/, 'Groupement'], [/^(type|types|princeps|generique|generiques|mouvement|mouvements)$/, 'Type'],
  [/^(froid|conservation|conservations)$/, 'Froid'],
];
const CHRONO = new Set(['Annee', 'Mois', 'Jour', 'Heure', 'HeureMinute']);
const MOIS_EN = ['jan', 'feb', 'mar', 'apr', 'may', 'jun', 'jul', 'aug', 'sep', 'oct', 'nov', 'dec'];
const MOIS_FR = [['janvier', 'janv'], ['fevrier', 'fevr'], ['mars'], ['avril'], ['mai'], ['juin'], ['juillet', 'juil'], ['aout'], ['septembre', 'sept'], ['octobre'], ['novembre'], ['decembre']];
/** Niveaux à volume trop élevé pour être préchargés comme dictionnaire de membres. */
/** Villes des pharmacies et leur département : « Paris » désigne le département 75 (les pharmacies de la ville), pas l'agence d'Évry qui les approvisionne. */
const VILLE_DEPT: Record<string, string> = {
  Ajaccio: '2A', Amiens: '80', Annecy: '74', Arras: '62', Avignon: '84', Bastia: '2B', Besançon: '25', Blois: '41', Bordeaux: '33', Brest: '29', Caen: '14', 'Châlons-en-Champagne': '51',
  'Clermont-Ferrand': '63', Créteil: '94', Dijon: '21', Grenoble: '38', Lille: '59', Limoges: '87', Lyon: '69', Marseille: '13', Montpellier: '34', Nantes: '44', Nice: '06', Paris: '75', Pau: '64',
  Poitiers: '86', Reims: '51', Rennes: '35', Roubaix: '59', Rouen: '76', 'Saint-Étienne': '42', Strasbourg: '67', Toulon: '83', Toulouse: '31', Tours: '37', Versailles: '78', Évry: '91',
};
const NON_PRECHARGES = new Set(['Produit', 'Pharmacie', 'Jour', 'HeureMinute', 'Heure']);

interface Entree { m: Membre; noms: string[]; /** noms de villes : n'identifient une agence que si la question dit « agence » (sinon la ville désigne son département) */ villes: string[]; /** villes d'un département : actives seulement si la question ne parle pas d'agence */ villesDept: string[]; }
const dictionnaire = new Map<Cube, Entree[]>();
const niveauxCache = new Map<Cube, Niveau[]>();
const baseCache = new Map<Cube, RequeteBase[]>();

/** Charge (une fois par cube) les niveaux et les membres des niveaux de faible volume : ils servent à reconnaître les noms cités dans la question. */
export async function preparer(ds: DeepSee, cube: Cube): Promise<{ niveaux: Niveau[]; membres: Entree[]; base: RequeteBase[] }> {
  if (!niveauxCache.has(cube)) {
    const { firstValueFrom } = await import('rxjs');
    const niveaux = await firstValueFrom(ds.niveaux(cube));
    const mes = cube === 'PharmaStocks' ? 'Entrees' : 'CA';
    const entrees: Entree[] = [], base: RequeteBase[] = [{ titre: 'Dimensions et niveaux du cube', api: `GET /api/deepsee/v3/PHARMA/Info/Filters/${cube}`, requete: '', nb: niveaux.length }];
    await Promise.all(niveaux.filter(n => !NON_PRECHARGES.has(n.niveau)).map(async n => {
      try {
        const requete = `SELECT {[Measures].[${mes}]} ON 0, [${n.dim}].[${n.hier}].[${n.niveau}].Members ON 1 FROM [${cube}]`;
        const g: Grille = await firstValueFrom(ds.mdx(requete));
        base.push({ titre: `Membres : ${n.caption}`, api: `POST /api/deepsee/v3/PHARMA/Data/MDXExecute`, requete, nb: g.lignes.length });
        for (const l of g.lignes) {
          if (!l.cle) continue;
          const noms = [norm(l.libelle)], villes: string[] = [], villesDept: string[] = [];
          if (n.niveau === 'Entrepot') (cube === 'PharmaStocks' ? noms : villes).push(norm(l.libelle.replace(/^agence (de |d')?/i, '')));
          if (n.niveau === 'Departement') for (const [v, d] of Object.entries(VILLE_DEPT)) if (d === l.cle) villesDept.push(norm(v));
          if (n.niveau === 'Mois') {
            const mm = /^([A-Za-z]{3})-(\d{4})$/.exec(l.libelle), i = mm ? MOIS_EN.indexOf(mm[1].toLowerCase()) : -1;
            if (mm && i >= 0) MOIS_FR[i].forEach(f => noms.push(norm(`${f} ${mm[2]}`)));
          }
          entrees.push({ m: { dim: n.dim, hier: n.hier, niveau: n.niveau, cle: l.cle, nom: l.libelle }, noms, villes, villesDept });
        }
      } catch { /* niveau indisponible : ignoré */ }
    }));
    niveauxCache.set(cube, niveaux); dictionnaire.set(cube, entrees); baseCache.set(cube, base.sort((a, b) => a.titre.localeCompare(b.titre)));
  }
  return { niveaux: niveauxCache.get(cube)!, membres: dictionnaire.get(cube)!, base: baseCache.get(cube)! };
}

/** Choix du cube d'après le vocabulaire (stocks / mouvements / agences logistiques, sinon ventes). */
export function detecterCube(t: string): Cube {
  return / (stocks?|entrepots?|receptions?|mouvements?|inventaires?|peremptions?|entrees?|sorties?|expeditions?) /.test(t) ? 'PharmaStocks' : 'PharmaVentes';
}

/** Analyse la question ; ``null`` si rien n'est reconnu (ni mesure, ni axe, ni filtre). */
export function analyser(question: string, cube: Cube, niveaux: Niveau[], membres: Entree[]): Plan | null {
  const NOMBRES: Record<string, string> = { deux: '2', trois: '3', quatre: '4', cinq: '5', six: '6', sept: '7', huit: '8', neuf: '9', dix: '10', onze: '11', douze: '12', quinze: '15', vingt: '20', trente: '30', cinquante: '50' };
  const t = norm(question).replace(/(?<= )([a-z]+)(?= )/g, w => NOMBRES[w] ?? w), mots = t.trim().split(' ');
  const notes: string[] = [], lecture: Lecture[] = [];
  const reconnu = MESURES[cube].find(x => x.re.test(t));
  const mesure = reconnu?.m ?? DEFAUT[cube];
  lecture.push({ role: 'Mesure', texte: reconnu ? (reconnu.re.exec(t)?.[1] ?? reconnu.re.exec(t)?.[0] ?? '').trim() : '(aucun mot)', vers: `[Measures].[${mesure.id}] = ${mesure.label}${reconnu ? '' : ' (mesure par défaut du cube)'}`, requete: `SELECT {[Measures].[${mesure.id}]} ON 0 FROM [${cube}]`, source: 'Mesures du cube (vocabulaire de l’analyseur : boîtes, CA…)' });

  // « top N » / « N premiers »
  let top: number | undefined;
  const mt = / (?:top|meilleurs?|premiers?|plus gros|plus grands?) (\d{1,3}) /.exec(t) ?? / (\d{1,3}) (?:premiers?|meilleurs?|plus gros|plus grands?) /.exec(t) ?? / les (\d{1,2}) (?!ans?\b)/.exec(t);
  if (mt) top = +mt[1];
  if (!top && / (top|meilleur|meilleurs|premier|premiers) /.test(t)) top = 10;
  if (top) lecture.push({ role: 'Classement', texte: mt ? mt[0].trim() : 'top / meilleur', vers: `TOPCOUNT(…, ${top}, mesure)`, requete: `SELECT {[Measures].[${mesure.id}]} ON 0, NON EMPTY TOPCOUNT(<axe>.Members, ${top}, [Measures].[${mesure.id}]) ON 1 FROM [${cube}]` });

  // axe : le mot qui suit « par / selon / chaque », sinon « top N X », sinon un mot de niveau quelconque
  const motAxe = new Map<string, string>();
  const trouver = (w: string) => { const r = AXES.find(([re]) => re.test(w)); const n = r ? niveaux.find(x => x.niveau === r[1]) : undefined; if (n && !motAxe.has(n.niveau)) motAxe.set(n.niveau, w); return n; };
  let axe: Niveau | undefined;
  for (let i = 0; i < mots.length - 1 && !axe; i++) if (/^(par|selon|chaque)$/.test(mots[i])) axe = trouver(mots[i + 1]) ?? trouver(mots[i + 2] ?? '');
  if (!axe && top) { const i = mots.findIndex(w => /^\d+$/.test(w) && +w === top); axe = trouver(mots[i + 1] ?? '') ?? trouver(mots[i + 2] ?? ''); }
  if (!axe && / (evolution|tendance|courbe|historique) /.test(t)) axe = niveaux.find(n => n.niveau === 'Mois');
  if (!axe) for (const w of mots) { const n = trouver(w); if (n && /^(mensuel|quotidien|annuel|journalier|horaire)/.test(w)) { axe = n; break; } }

  // question de classement : « quelle est l'agence la plus performante », « quels sont les 3 produits les moins vendus »
  const mq = / quel(?:le)?s? (est|sont) (?:le |la |l |les )?(?:\d+ )?(\w+) /.exec(t);
  const sup = / (plus (performant\w*|fort\w*|gros\w*|grand\w*|eleve\w*|important\w*|vendu\w*|rentable\w*)|meilleur\w*|premier\w*|top) /.test(t);
  const inf = / (moins \w+|pire\w*|plus (faible\w*|petit\w*|bas\w*)|dernier\w*) /.test(t);
  const classement = !!mq && (sup || inf);
  if (mq && !axe) axe = trouver(mq[2]);
  if (!axe && (top || sup || inf)) for (const w of mots) { const n = trouver(w); if (n && !CHRONO.has(n.niveau)) { axe = n; break; } }
  if (classement && axe) { if (!mt) top = mq![1] === 'est' ? 1 : 5; }
  const bas = inf && !sup;

  // filtres : noms de membres cités (les plus longs d'abord ; un nom contenu dans un nom déjà retenu est ignoré)
  const retenus: { m: Membre; deb: number; fin: number }[] = [];
  const agence = / agences? /.test(t);
  const candidats = membres.flatMap(e => (agence ? [...e.noms, ...e.villes] : [...e.noms, ...e.villesDept]).filter(n => n.trim().length >= 2).map(n => ({ e, n }))).sort((a, b) => b.n.length - a.n.length);
  for (const { e, n } of candidats) {
    const deb = t.indexOf(n); if (deb < 0) continue;
    const fin = deb + n.length;
    if (retenus.some(r => deb < r.fin && fin > r.deb)) continue;
    if (axe && e.m.niveau === axe.niveau && e.m.dim === axe.dim && !/ (pour|de|en|a|au|dans) $/.test(t.slice(0, deb))) continue;
    retenus.push({ m: e.m, deb, fin });
  }
  retenus.sort((a, b) => a.deb - b.deb);
  const ordonnes = retenus.map(r => r.m);
  for (const r of retenus) lecture.push({ role: 'Membre cité', texte: t.slice(r.deb, r.fin).trim(), vers: `${DeepSee.membre(r.m)} (${r.m.nom})`, requete: `SELECT {[Measures].[${mesure.id}]} ON 0 FROM [${cube}]${DeepSee.contexte([r.m])}`, source: `Membres : ${niveaux.find(n => n.dim === r.m.dim && n.hier === r.m.hier && n.niveau === r.m.niveau)?.caption ?? r.m.niveau}` });
  // plusieurs membres d'un même niveau (« Lyon et Paris ») : comparaison ; les autres niveaux restent des filtres (un membre par niveau)
  const parNiveau = new Map<string, Membre[]>();
  for (const m of ordonnes) parNiveau.set(`${m.dim}.${m.hier}.${m.niveau}`, [...(parNiveau.get(`${m.dim}.${m.hier}.${m.niveau}`) ?? []), m]);
  const groupes = [...parNiveau.values()];
  const comparaison = groupes.find(g => g.length > 1 && (!axe || (g[0].dim === axe.dim && g[0].hier === axe.hier && g[0].niveau === axe.niveau))) ?? groupes.find(g => g.length > 1);
  const filtres = groupes.filter(g => g !== comparaison).map(g => g[0]);
  if (comparaison && !axe) axe = niveaux.find(n => n.dim === comparaison[0].dim && n.hier === comparaison[0].hier && n.niveau === comparaison[0].niveau);
  const annee = new Date().getFullYear();
  if (/ aujourd hui /.test(t) && niveaux.some(n => n.niveau === 'Jour')) filtres.push({ dim: 'Date', hier: 'H1', niveau: 'Jour', cle: 'NOW', nom: "Aujourd'hui" });
  else if (/ (cette annee|annee en cours) /.test(t)) { const e = membres.find(x => x.m.niveau === 'Annee' && x.m.nom === String(annee)); if (e) filtres.push(e.m); }

  if (axe) lecture.splice(1, 0, { role: 'Axe (par)', texte: motAxe.get(axe.niveau) ?? '(déduit)', vers: `[${axe.dim}].[${axe.hier}].[${axe.niveau}].Members = ${axe.caption}`, requete: `SELECT {[Measures].[${mesure.id}]} ON 0, NON EMPTY [${axe.dim}].[${axe.hier}].[${axe.niveau}].Members ON 1 FROM [${cube}]`, source: `Info/Filters/${cube} (niveaux du cube)` });
  if (/ aujourd hui /.test(t)) lecture.push({ role: 'Période', texte: "aujourd'hui", vers: '[Date].[H1].[Jour].&[NOW]', requete: `SELECT {[Measures].[${mesure.id}]} ON 0 FROM [${cube}] WHERE ([Date].[H1].[Jour].&[NOW])` });
  if (!reconnu && !axe && !filtres.length && !top && !comparaison) return null;

  // requête MDX
  const chrono = !!axe && CHRONO.has(axe.niveau) && !(classement && top);
  let mdx: string, titre = mesure.label;
  const m = `[Measures].[${mesure.id}]`;
  const memeNiveau = !!comparaison && !!axe && comparaison[0].dim === axe.dim && comparaison[0].hier === axe.hier && comparaison[0].niveau === axe.niveau;
  const ensembleCmp = comparaison ? `{${comparaison.map(DeepSee.membre).join(',')}}` : '';
  if (axe) {
    let ens = memeNiveau ? ensembleCmp : `[${axe.dim}].[${axe.hier}].[${axe.niveau}].Members`;
    if (memeNiveau) { ens = `ORDER(${ens},${m},BDESC)`; }
    else if (chrono) {
      const limite = axe.niveau === 'Jour' ? 30 : axe.niveau === 'HeureMinute' ? 60 : 0;
      if (limite) { ens = `TAIL(${ens},${limite})`; notes.push(`${limite} derniers éléments`); }
    } else {
      const n = top ?? 20; if (!top) notes.push('20 premiers éléments (« top 20 » par défaut)');
      ens = `${bas ? 'BOTTOMCOUNT' : 'TOPCOUNT'}(${ens},${n},${m})`;
    }
    const colonnes = comparaison && !memeNiveau ? `CROSSJOIN({${m}},${ensembleCmp})` : `{${m}}`;   // un membre comparé par colonne (une série par membre)
    mdx = `SELECT ${colonnes} ON 0, NON EMPTY ${ens} ON 1 FROM [${cube}]${DeepSee.contexte(filtres)}`;
    titre += ` par ${axe.caption.toLowerCase()}`;
  } else {
    mdx = `SELECT {${m}} ON 0 FROM [${cube}]${DeepSee.contexte(filtres)}`;
  }
  if (comparaison && !memeNiveau) titre += ' · ' + comparaison.map(f => f.nom).join(' vs ');
  if (filtres.length) titre += ' · ' + filtres.map(f => f.nom).join(', ');
  if (top && axe && !chrono) titre = `${bas ? 'Bas' : 'Top'} ${top} · ` + titre;
  if (!reconnu) notes.push(`Mesure non précisée : ${mesure.label} par défaut`);
  return { cube, mesure, axe, filtres, comparaison, top, bas, chrono, mdx, titre, notes, lecture };
}
