import { HttpClient } from '@angular/common/http';
import { Component, computed, inject, signal } from '@angular/core';
import { Router } from '@angular/router';
import { firstValueFrom } from 'rxjs';
import { Membre, DeepSee, Detail, Grille, Niveau } from '../deepsee';
import { L, LOCALE } from '../i18n';
import { analyser, detecterCube, norm, Plan, preparer, RequeteBase } from '../nl';
import { ChartCmp } from './chart';
import { DetailPopup } from './detail-popup';
import { Retour } from '../retour';
import { vq } from './view';

const CLE = 'pharma_questions';
/** Questions proposées par défaut (chaque clic les pose). */
const DEFAUT = [
  "Chiffre d'affaires par région", 'Top 10 des laboratoires par chiffre d\'affaires', 'Évolution mensuelle du CA',
  'Boîtes vendues par canal', 'Top 5 des produits à Lyon', 'CA par agence', 'Ventes par classe thérapeutique en 2026',
  'Ventes d\'aujourd\'hui par heure', 'Valeur du stock par agence', 'Entrées de stock par mois', 'Sorties de stock par agence',
  'Quelle est l\'agence la plus performante ?', 'Compare les agences de Nantes et de Lyon',
];
const CHRONO = new Set(['Annee', 'Mois', 'Jour', 'Heure', 'HeureMinute']);
interface Entree { q: string; date: string; }
interface Reponse { plan: Plan; grille: Grille; }
/** Étape de drill-down : le membre cliqué (contexte) et le niveau affiché ensuite. */
type Etape = Membre & { axe: Niveau };

/** Interrogation en langage naturel (saisie ou voix) : la question est analysée en MDX puis exécutée par l'API REST DeepSee ; historique, questions proposées,
 *  et, comme dans les autres écrans de pilotage : drill-down / drill-out, lignes sources (DRILLTHROUGH), bascule graphique / table et ouverture dans l'Analyzer. */
@Component({
  selector: 'app-question',
  imports: [ChartCmp, DetailPopup],
  template: `
    <section class="panel">
      <form class="saisie" (submit)="$event.preventDefault(); poser()">
        <input type="text" [value]="texte()" (input)="texte.set($any($event.target).value)" [placeholder]="L('Posez une question : « top 5 des produits à Lyon », « CA par région en 2026 »…', 'Ask a question…')" autocomplete="off" />
        @if (voixDispo) { <button type="button" class="sec" [class.ecoute]="ecoute()" (click)="ecouter()" [title]="L('Poser la question à la voix', 'Ask by voice')">{{ ecoute() ? '⏹' : '🎤' }}</button> }
        <button type="submit" [disabled]="!texte().trim() || charge()">{{ L('Interroger', 'Ask') }}</button>
      </form>
      @if (ecoute()) { <p class="muted">🎙️ {{ L('Je vous écoute…', 'Listening…') }}</p> }
      <div class="puces"><span class="src">{{ L('Questions proposées', 'Suggested questions') }}</span>
        @for (q of defaut; track q) { <button class="puce" (click)="poserTexte(q)">{{ q }}</button> }</div>
    </section>

    @if (erreur()) { <p class="error">{{ erreur() }}</p> }
    @if (reponse(); as r) {
      <section class="panel">
        <header><h3>{{ r.plan.titre }}</h3>
          <span class="src">MDX · {{ r.plan.cube }}</span>
          <button class="sec mini" (click)="detailler()" [title]="L('Lignes sources de la sélection (DRILLTHROUGH)', 'Source rows of the selection (DRILLTHROUGH)')">🔎</button>
          @if (peutDescendre()) { <button class="sec mini" (click)="ouvrirDimensions()" [title]="L('Afficher par une autre dimension du cube (ou clic droit sur un élément)', 'Show by another cube dimension (or right-click an item)')">⤵</button> }
          @if (r.plan.axe) { <button class="sec mini" (click)="mode.set(mode() === 'graphique' ? 'table' : 'graphique')" [title]="mode() === 'graphique' ? L('Afficher le tableau de données', 'Show the data table') : L('Afficher le graphique', 'Show the chart')">{{ mode() === 'graphique' ? '▦' : '📊' }}</button> }
          <button class="sec mini" [class.actif]="sqlOuvert()" (click)="basculerSql()" [title]="L('Afficher comment la question a été comprise : requêtes sur la base de connaissance (cube), éléments reconnus, MDX final et SQL du moteur', 'Show the SQL statements run for this MDX query')">{{ L('Analyse', 'Analysis') }}</button>
          <button class="sec mini" (click)="analyzer()" title="Analyzer">↗</button>
        </header>
        @if (sqlOuvert()) {
          <div class="sql">
            <h4>1 · {{ L('Question analysée', 'Question analysed') }}</h4>
            <pre>{{ derniere }}</pre>
            <h4>2 · {{ L('Base de connaissance interrogée (cube ' + r.plan.cube + ')', 'Knowledge base queried (cube ' + r.plan.cube + ')') }}</h4>
            <p class="src">{{ L('Le dictionnaire de l’analyseur est construit une fois par cube (puis gardé en mémoire) avec ces appels à l’API DeepSee : niveaux du cube, puis les membres de chaque niveau de faible volume (régions, départements, agences, laboratoires, mois…).', 'The analyser dictionary is built once per cube (then kept in memory) with these DeepSee API calls: cube levels, then the members of each low-volume level.') }}</p>
            @for (b of base(); track $index) { <div class="sqlq"><b>{{ b.titre }}</b>@if (b.nb !== undefined) { <span class="src"> · {{ b.nb }} {{ L('éléments', 'items') }}</span> }<pre>{{ b.api }}{{ b.requete ? '\n' + b.requete : '' }}</pre></div> }
            <h4>3 · {{ L('Éléments reconnus dans la question', 'Items recognised in the question') }}</h4>
            <table class="lect"><tbody>@for (l of r.plan.lecture; track $index) { <tr><td><b>{{ l.role }}</b></td><td>« {{ l.texte }} »</td><td>→ <code>{{ l.vers }}</code>@if (l.source) { <div class="src">{{ L('trouvé dans', 'found in') }} : {{ l.source }}</div> }@if (l.requete) { <pre>{{ l.requete }}</pre> }</td></tr> }</tbody></table>
            @for (n of r.plan.notes; track $index) { <p class="src">• {{ n }}</p> }
            <h4>4 · {{ L('Requête MDX obtenue', 'Resulting MDX query') }}</h4>
            <pre>{{ mdxCourant() }}</pre>
            <h4>5 · {{ L('SQL exécuté par le moteur DeepSee', 'SQL run by the DeepSee engine') }}</h4>
            <p class="src">ℹ️ {{ L('Le moteur DeepSee calcule les agrégats par index bitmap sur la table de faits : seules les requêtes SQL ci-dessous sont émises (membres des dimensions, requête source des lignes). Les paramètres apparaissent sous la forme « ? ».', 'DeepSee computes aggregates with bitmap indices on the fact table: only the SQL statements below are issued. Parameters appear as “?”.') }}</p>
            @if (sqlCharge()) { <p class="muted">…</p> }
            @for (q of sql(); track $index) { <div class="sqlq"><b>{{ q.type }}</b><pre>{{ q.texte }}</pre></div> }
            @if (!sqlCharge() && !sql().length) { <p class="muted">{{ L('Aucune instruction SQL relevée.', 'No SQL statement captured.') }}</p> }
          </div>
        }
        @if (peutDescendre()) {
          <nav class="fil">
            @if (chemin().length) {
              <button class="sec mini" (click)="remonter(chemin().length - 1)">↑ {{ L('Remonter', 'Drill out') }}</button>
              <a (click)="remonter(0)">{{ L('Tout', 'All') }}</a>
              @for (e of chemin(); track $index; let i = $index) { @if (e.cle) { <span>›</span> <a (click)="remonter(i + 1)" [title]="e.niveau">{{ e.nom }}</a> } }
              <span>›</span> <b>{{ L('par', 'by') }} {{ axeCourant()?.caption }}</b>
            } @else { <small class="src">{{ L('Cliquez sur un élément pour le détailler (drill-down)', 'Click an item to drill down') }}</small> }
          </nav>
        }
        @if (!r.plan.axe) {
          <div class="kpi"><b>{{ nb(r.grille.lignes[0]?.valeurs?.[0] ?? 0) }}{{ r.plan.mesure.unite }}</b></div>
        } @else if (!grille()?.lignes?.length) { <p class="muted">{{ L('Aucune donnée pour cette question.', 'No data.') }}</p> }
        @else if (mode() === 'graphique') {
          <div class="chart"><app-chart [type]="chrono() ? 'line' : 'bar'" [labels]="libelles()" [datasets]="series()" [horizontal]="!chrono()"
            (pick)="plonger($event)" (menuContextuel)="plonger($event, true)" /></div>
        } @else {
          <div class="scroll"><table><thead><tr><th>{{ axeCourant()?.caption }}</th>@for (c of grille()!.colonnes; track $index) { <th class="n">{{ grille()!.colonnes.length > 1 ? c : r.plan.mesure.label }}</th> }</tr></thead>
            <tbody>@for (l of grille()!.lignes; track $index) { <tr [class.drillable]="peutDescendre()" (click)="plonger($index)" (contextmenu)="$event.preventDefault(); plonger($index, true)"><td>{{ l.libelle }}</td>@for (v of l.valeurs; track $index) { <td class="n">{{ nb(v) }}{{ r.plan.mesure.unite }}</td> }</tr> }</tbody></table></div>
        }
        @for (n of r.plan.notes; track n) { <p class="src">ℹ️ {{ n }}</p> }
        <details><summary class="src">{{ L('Requête MDX générée', 'Generated MDX') }}</summary><pre>{{ mdxCourant() }}</pre></details>
      </section>
    } @else if (charge()) { <p class="muted">…</p> }

    @if (detail(); as d) { <app-detail-popup [titre]="d.titre" [source]="reponse()!.plan.cube" [donnees]="d.donnees" [erreur]="d.erreur" (fermer)="detail.set(null)" /> }
    @if (menu(); as m) {
      <div class="fond" (click)="menu.set(null)"><section class="panel modale" (click)="$event.stopPropagation()">
        <header><h3>@if (m.membre) { {{ L('Détailler', 'Drill into') }} « {{ m.membre.nom }} » } @else { {{ L('Afficher par…', 'Show by…') }} }</h3>
          <button class="sec mini" (click)="menu.set(null)">✕</button></header>
        <p class="muted">{{ L('Choisissez la dimension du cube à afficher (le contexte déjà sélectionné est conservé) :', 'Choose the cube dimension to show:') }}</p>
        @if (m.membre) { <p><button class="sec" (click)="detailler(m.membre)">🔎 {{ L('Afficher les lignes sources', 'Show source rows') }}</button></p> }
        <div class="puces">@for (n of m.options; track n.dim + n.hier + n.niveau) { <button class="puce" (click)="descendre(n, m.membre)">{{ n.caption }}</button> }</div>
      </section></div>
    }

    <section class="panel">
      <header><h3>🕘 {{ L('Historique des questions', 'Question history') }}</h3>
        @if (histo().length) { <button class="sec mini" (click)="vider()">✕ {{ L('Tout effacer', 'Clear all') }}</button> }</header>
      @for (h of histo(); track h.q) {
        <div class="h"><a (click)="poserTexte(h.q)">{{ h.q }}</a><span class="src">{{ h.date }}</span><button class="sec mini" (click)="retirer(h.q)" [title]="L('Supprimer', 'Delete')">✕</button></div>
      } @empty { <p class="muted">{{ L('Aucune question posée pour l\\'instant.', 'No question asked yet.') }}</p> }
    </section>`,
  styles: `
    .panel { background: #fff; border-radius: 14px; padding: 1rem 1.2rem; box-shadow: 0 2px 10px #0b254514; margin-bottom: 1rem; }
    .saisie { display: flex; gap: .5rem; } .saisie input { flex: 1; font-size: 1.05rem; padding: .6rem .9rem; border: 1px solid #cfd8e6; border-radius: 10px; }
    button.ecoute { background: #e0556b; color: #fff; animation: pouls 1s infinite; } @keyframes pouls { 50% { opacity: .6; } }
    .puces { display: flex; flex-wrap: wrap; gap: .4rem; align-items: center; margin-top: .8rem; }
    .puce { background: #eaf1ff; color: #2f6fed; border: 0; border-radius: 999px; padding: .25rem .8rem; font-size: .85rem; cursor: pointer; } .puce:hover { background: #d8e6ff; }
    header { display: flex; align-items: baseline; gap: .6rem; } header h3 { margin: 0 0 .6rem; flex: 1; }
    .fil { display: flex; align-items: center; gap: .5rem; flex-wrap: wrap; margin-bottom: .5rem; } .fil a { cursor: pointer; color: #2f6fed; }
    .src { color: #8793a6; font-size: .75rem; font-weight: 600; } .chart { height: 24rem; } .scroll { max-height: 26rem; overflow: auto; }
    .kpi b { font-size: 2.2rem; color: #0b2545; font-variant-numeric: tabular-nums; }
    table { border-collapse: collapse; width: 100%; } th, td { padding: .3rem .6rem; border-bottom: 1px solid #eef2f8; text-align: left; } td.n, th.n { text-align: right; font-variant-numeric: tabular-nums; }
    tr.drillable { cursor: pointer; } tr.drillable:hover td { background: #f3f7ff; }
    .sql { background: #f6f8fc; border-radius: 10px; padding: .6rem .9rem; margin-bottom: .6rem; } .sqlq { margin: .4rem 0; } .sqlq b { font-size: .8rem; color: #2f6fed; } button.actif { background: #2f6fed; color: #fff; }
    h4 { margin: .9rem 0 .3rem; color: #0b2545; } table.lect { border-collapse: collapse; font-size: .85rem; } table.lect td { padding: .2rem .7rem .2rem 0; vertical-align: top; }
    pre { background: #f6f8fc; padding: .6rem; border-radius: 8px; white-space: pre-wrap; font-size: .8rem; }
    .fond { position: fixed; inset: 0; background: #0b254599; z-index: 100; display: flex; align-items: center; justify-content: center; padding: 1.5rem; } .modale { width: min(640px, 100%); margin: 0; }
    .h { display: flex; align-items: center; gap: .8rem; padding: .25rem 0; border-bottom: 1px solid #eef2f8; } .h a { flex: 1; cursor: pointer; color: #2f6fed; } button.mini { padding: .1rem .5rem; font-size: .8rem; }`,
})
export class Question {
  private readonly ds = inject(DeepSee);
  private readonly http = inject(HttpClient);
  private readonly router = inject(Router);
  private readonly retour = inject(Retour);
  protected derniere = '';
  base = signal<RequeteBase[]>([]);
  constructor() {
    // Retour depuis l'Analyzer (ou une autre page IRIS) : on repose la question, puis on rétablit le drill-down et l'affichage.
    const e = this.retour.consommer<{ q: string; chemin: Etape[]; mode: 'graphique' | 'table'; sql: boolean }>('question');
    if (e) this.poserTexte(e.q, () => { this.chemin.set(e.chemin ?? []); this.mode.set(e.mode ?? 'graphique'); this.sqlOuvert.set(!!e.sql); this.recharger(); if (!e.chemin?.length) this.chargerSql(); });
  }
  protected readonly L = L; protected readonly defaut = DEFAUT;
  texte = signal(''); charge = signal(false); erreur = signal(''); reponse = signal<Reponse | null>(null); mode = signal<'graphique' | 'table'>('graphique');
  ecoute = signal(false);
  histo = signal<Entree[]>(this.lire());
  private readonly SR = (window as unknown as { SpeechRecognition?: new () => any; webkitSpeechRecognition?: new () => any }).SpeechRecognition
    ?? (window as unknown as { webkitSpeechRecognition?: new () => any }).webkitSpeechRecognition;
  protected readonly voixDispo = !!this.SR;

  // --- drill-down / drill-out sur la réponse
  private niveaux = signal<Niveau[]>([]);
  chemin = signal<Etape[]>([]);
  private vueDrill = signal<Grille | null>(null);
  menu = signal<{ membre?: Membre; options: Niveau[] } | null>(null);
  detail = signal<{ titre: string; donnees?: Detail; erreur?: string } | null>(null);

  /** Axe affiché : celui de la dernière étape de drill-down, sinon celui de la question. */
  axeCourant = computed(() => this.chemin().at(-1)?.axe ?? this.reponse()?.plan.axe);
  chrono = computed(() => CHRONO.has(this.axeCourant()?.niveau ?? ''));
  /** Le drill-down s'applique à une réponse à une seule série (pas à une comparaison en colonnes). */
  peutDescendre = computed(() => { const r = this.reponse(); return !!r?.plan.axe && r.grille.colonnes.length === 1; });
  /** Grille affichée : réponse initiale ou vue de drill-down ; lignes triées en décroissant sauf axe chronologique. */
  grille = computed<Grille | null>(() => {
    const g = this.chemin().length ? this.vueDrill() : this.reponse()?.grille ?? null;
    if (!g) return null;
    return this.chrono() || this.reponse()?.plan.top ? g : { ...g, lignes: [...g.lignes].sort((a, b) => (b.valeurs[0] ?? 0) - (a.valeurs[0] ?? 0)) };
  });
  libelles = computed(() => this.grille()?.lignes.map(l => l.libelle) ?? []);
  series = computed(() => { const r = this.reponse(), g = this.grille(); return r && g ? g.colonnes.map((c, i) => ({ label: g.colonnes.length > 1 ? c.replace(/^.*?\s*\/\s*/, '') || c : r.plan.mesure.label, data: g.lignes.map(l => l.valeurs[i] ?? 0) })) : []; });
  /** Contexte (filtres) de la réponse : filtres de la question puis membres cliqués. */
  private contexte = () => ([...(this.reponse()?.plan.filtres ?? []), ...this.chemin()] as Membre[]).filter(m => m.cle);   // l'étape « axe libre » (⤵) n'a pas de membre
  mdxCourant = computed(() => {
    const r = this.reponse(), e = this.chemin().at(-1); if (!r) return '';
    return e ? this.mdxVue(r.plan, e.axe) : r.plan.mdx;
  });
  private mdxVue(plan: Plan, axe: Niveau) {
    return `SELECT {[Measures].[${plan.mesure.id}]} ON 0, NON EMPTY [${axe.dim}].[${axe.hier}].[${axe.niveau}].Members ON 1 FROM [${plan.cube}]${DeepSee.contexte(this.contexte())}`;
  }
  nb(v: number) { return v.toLocaleString(LOCALE, { maximumFractionDigits: 2 }); }

  /** Clic sur un élément : descend au niveau suivant de sa hiérarchie ; au niveau le plus fin (ou clic droit), propose les dimensions du cube. */
  plonger(i: number, toutes = false) {
    const r = this.reponse(), l = this.grille()?.lignes[i], tous = this.niveaux();
    if (!r || !this.peutDescendre() || !l?.cle || !l.niveau || !l.dim || !l.hier) return;
    const membre: Membre = { dim: l.dim, hier: l.hier, niveau: l.niveau, cle: l.cle, nom: l.libelle };
    const dejaFiltrees = new Set([...this.contexte().map(e => e.dim), l.dim]);
    const rang = tous.findIndex(n => n.dim === l.dim && n.hier === l.hier && n.niveau === l.niveau);
    const suivant = tous.find((n, k) => n.dim === l.dim && n.hier === l.hier && k > rang);
    if (suivant && !toutes) { this.descendre(suivant, membre); return; }
    const options = toutes ? tous.filter(n => n.dim === l.dim ? n.hier === l.hier && tous.indexOf(n) > rang : !dejaFiltrees.has(n.dim)) : tous.filter(n => !dejaFiltrees.has(n.dim));
    this.menu.set({ membre, options });
  }
  /** Bouton ⤵ : toutes les dimensions du cube pour réafficher la réponse (sans nouveau filtre). */
  ouvrirDimensions() {
    const dejaFiltrees = new Set(this.contexte().map(e => e.dim));
    this.menu.set({ options: this.niveaux().filter(n => !dejaFiltrees.has(n.dim)) });
  }
  descendre(n: Niveau, membre?: Membre) {
    this.menu.set(null);
    if (!membre) { this.chemin.update(c => [...c, { ...(c.at(-1) ?? { dim: '', hier: '', niveau: '', cle: '', nom: this.reponse()!.plan.titre }), axe: n }]); this.recharger(); return; }
    this.chemin.update(c => [...c, { ...membre, axe: n }]); this.recharger();
  }
  remonter(n: number) { this.chemin.set(this.chemin().slice(0, n)); this.recharger(); if (!n) this.chargerSql(); }
  private recharger() {
    const r = this.reponse(), e = this.chemin().at(-1); this.vueDrill.set(null);
    if (!r || !e) return;
    this.ds.vue(r.plan.cube, [r.plan.mesure.id], e.axe, this.contexte()).subscribe({ next: g => { this.vueDrill.set(g); this.chargerSql(); }, error: er => this.erreur.set(String(er?.message ?? er)) });
  }

  // --- requêtes SQL exécutées pour la requête MDX affichée
  sqlOuvert = signal(false); sqlCharge = signal(false); sql = signal<{ type: string; texte: string }[]>([]);
  basculerSql() { this.sqlOuvert.update(v => !v); if (this.sqlOuvert()) this.chargerSql(); }
  private chargerSql() {
    const r = this.reponse(); if (!r || !this.sqlOuvert()) return;
    const drill = `DRILLTHROUGH MAXROWS 10000 SELECT {[Measures].[${r.plan.cube === 'PharmaStocks' ? 'Entrees' : 'CA'}]} ON 0 FROM [${r.plan.cube}]${DeepSee.contexte(this.contexte())}`;
    this.sqlCharge.set(true); this.sql.set([]);
    this.http.post<{ sql: { type: string; texte: string }[] }>('/pharma/api/mdx-sql', { cube: r.plan.cube, mdx: this.mdxCourant(), drill }).subscribe({
      next: x => { this.sql.set(x.sql); this.sqlCharge.set(false); }, error: e => { this.sqlCharge.set(false); this.erreur.set(String(e?.error?.summary ?? e?.message ?? e)); } });
  }

  /** Lignes sources (DRILLTHROUGH) du contexte courant. */
  detailler(extra?: Membre) {
    const r = this.reponse(); if (!r) return;
    const ctx = [...this.contexte(), ...(extra ? [extra] : [])];
    this.menu.set(null);
    this.detail.set({ titre: `${r.plan.titre}${this.chemin().length ? ' › ' + this.chemin().map(e => e.nom).join(' › ') : ''}${extra ? ' › ' + extra.nom : ''}` });
    this.ds.detail(r.plan.cube, ctx).subscribe({ next: d => this.detail.update(x => x && { ...x, donnees: d }), error: e => this.detail.update(x => x && { ...x, erreur: String(e?.message ?? e) }) });
  }

  /** Enregistre la réponse affichée comme pivot structuré (lignes, colonnes, mesure, filtres : lisible et modifiable dans l'Analyzer), puis l'ouvre. */
  async analyzer() {
    const r = this.reponse(); if (!r) return;
    const { plan } = r, e = this.chemin().at(-1), axe = e?.axe ?? plan.axe, cmp = plan.comparaison, chrono = this.chrono();
    const ens = (a: Niveau) => `[${a.dim}].[${a.hier}].[${a.niveau}].Members`;
    const membres = (c: Membre[]) => `{${c.map(DeepSee.membre).join(',')}}`;
    const memeNiveau = !!cmp && !!axe && cmp[0].dim === axe.dim && cmp[0].hier === axe.hier && cmp[0].niveau === axe.niveau;
    let lignes: { spec: string; tete?: number; ordre?: string } | undefined, colonnes: string | undefined;
    if (axe) {
      if (!e && memeNiveau) lignes = { spec: membres(cmp!), ordre: 'BDESC' };
      else if (chrono) { const n = axe.niveau === 'Jour' ? 30 : axe.niveau === 'HeureMinute' ? 60 : 0; lignes = { spec: n ? `TAIL(${ens(axe)},${n})` : ens(axe) }; }
      else lignes = { spec: ens(axe), ordre: plan.bas && !e ? 'BASC' : 'BDESC', ...(e ? {} : { tete: plan.top ?? 20 }) };
      if (!e && cmp && !memeNiveau) colonnes = membres(cmp);
    }
    const filtres = this.contexte().map(m => ({ spec: DeepSee.membre(m), key: `&[${m.cle}]`, text: m.nom }));
    try {
      const res = await firstValueFrom(this.http.post<{ pivot: string }>('/pharma/api/pivot-mdx', { cube: plan.cube, titre: plan.titre, mesure: `[Measures].[${plan.mesure.id}]`, mesureTexte: plan.mesure.label, lignes, colonnes, filtres }));
      this.retour.memoriser(`Pilotage › Question › ${this.derniere || plan.titre}`, {
        pilotage: { onglet: 'question', chemins: {}, modes: {}, fenetre: null, detail: null },
        question: { q: this.derniere || this.texte(), chemin: this.chemin(), mode: this.mode(), sql: this.sqlOuvert() } });
      this.router.navigate(['/view'], { queryParams: vq(`/csp/healthshare/pharma/_DeepSee.UI.Analyzer.zen?PIVOT=${res.pivot}.pivot&$NAMESPACE=PHARMA`, 'Analyzer · ' + plan.titre) });
    } catch (er) { this.erreur.set(String((er as Error)?.message ?? er)); }
  }

  private lire(): Entree[] { try { return JSON.parse(localStorage.getItem(CLE) ?? '[]'); } catch { return []; } }
  private ecrire(h: Entree[]) { this.histo.set(h); localStorage.setItem(CLE, JSON.stringify(h)); }
  retirer(q: string) { this.ecrire(this.histo().filter(h => h.q !== q)); }
  vider() { this.ecrire([]); }
  private memoriser(q: string) {
    const date = new Date().toLocaleString(LOCALE, { dateStyle: 'short', timeStyle: 'short' });
    this.ecrire([{ q, date }, ...this.histo().filter(h => norm(h.q) !== norm(q))].slice(0, 30));
  }

  poserTexte(q: string, apres?: () => void) { this.texte.set(q); this.poser().then(() => apres?.()); }
  async poser() {
    const q = this.texte().trim(); if (!q) return;
    this.derniere = q;
    this.charge.set(true); this.erreur.set('');
    try {
      const cube = detecterCube(norm(q)), { niveaux, membres, base } = await preparer(this.ds, cube);
      this.base.set(base);
      const plan = analyser(q, cube, niveaux, membres);
      if (!plan) { this.reponse.set(null); this.erreur.set(L("Je n'ai pas compris la question : précisez une mesure (CA, boîtes, stock…), un axe (« par région ») ou un filtre (« à Lyon », « en 2026 »), ou choisissez une question proposée.", "I did not understand the question.")); return; }
      const grille = await firstValueFrom(this.ds.mdx(plan.mdx));
      this.niveaux.set(niveaux); this.chemin.set([]); this.vueDrill.set(null); this.menu.set(null);
      this.reponse.set({ plan, grille }); this.mode.set('graphique'); this.memoriser(q); this.chargerSql();
    } catch (e) { this.reponse.set(null); this.erreur.set(String((e as Error)?.message ?? e)); }
    finally { this.charge.set(false); }
  }

  /** Dictée : reconnaissance vocale du navigateur (fr-FR) ; la question reconnue est posée aussitôt. */
  ecouter() {
    if (!this.SR) return;
    if (this.ecoute()) { this.reco?.stop(); return; }
    const r = new this.SR(); this.reco = r;
    r.lang = 'fr-FR'; r.interimResults = false; r.maxAlternatives = 1;
    r.onresult = (e: any) => { this.texte.set(String(e.results[0][0].transcript)); this.poser(); };
    r.onerror = (e: any) => this.erreur.set(L(`Reconnaissance vocale indisponible (${e.error}).`, `Speech recognition unavailable (${e.error}).`));
    r.onend = () => this.ecoute.set(false);
    this.ecoute.set(true); r.start();
  }
  private reco: any;
}
