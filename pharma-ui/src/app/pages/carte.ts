import { NgTemplateOutlet } from '@angular/common';
import { HttpClient } from '@angular/common/http';
import { Component, OnDestroy, OnInit, computed, effect, inject, output, signal, untracked } from '@angular/core';
import { Router } from '@angular/router';
import { firstValueFrom, forkJoin } from 'rxjs';
import { vq } from './view';
import { geoConicConformal, geoPath } from 'd3-geo';
import type { Feature, FeatureCollection } from 'geojson';
import { Retour } from '../retour';
import { DetailPopup } from './detail-popup';
import { DeepSee, Detail, Grille, Membre, Niveau } from '../deepsee';
import { L, LOCALE } from '../i18n';

const W = 640, H = 640;
type Mesure = 'CA' | 'Quantite';
const MESURES: { id: Mesure; label: string; unite: string }[] = [
  { id: 'CA', label: L("Chiffre d'affaires HT", 'Net revenue'), unite: ' €' },
  { id: 'Quantite', label: L('Boîtes vendues', 'Boxes sold'), unite: '' },
];
/** Coordonnées (longitude, latitude) des agences, repérées par un mot de leur nom (« Agence de Lyon »...). */
const AGENCES: { cle: string; code: string; region: string; lonlat: [number, number] }[] = [
  { cle: 'lyon', code: 'LYO', region: 'Auvergne-Rhone-Alpes', lonlat: [4.83, 45.76] }, { cle: 'lille', code: 'LIL', region: 'Hauts-de-France', lonlat: [3.06, 50.63] },
  { cle: 'bordeaux', code: 'BDX', region: 'Nouvelle-Aquitaine', lonlat: [-0.58, 44.84] }, { cle: 'marseille', code: 'MRS', region: "Provence-Alpes-Cote d'Azur", lonlat: [5.37, 43.3] },
  { cle: 'vry', code: 'EVR', region: 'Ile-de-France', lonlat: [2.43, 48.63] },
  { cle: 'rouen', code: 'ROU', region: 'Normandie', lonlat: [1.1, 49.44] }, { cle: 'nantes', code: 'NTE', region: 'Pays de la Loire', lonlat: [-1.55, 47.22] },
  { cle: 'strasbourg', code: 'STR', region: 'Grand Est', lonlat: [7.75, 48.57] }, { cle: 'toulouse', code: 'TLS', region: 'Occitanie', lonlat: [1.44, 43.6] },
  { cle: 'nice', code: 'NCE', region: "Provence-Alpes-Cote d'Azur", lonlat: [7.27, 43.7] }, { cle: 'rennes', code: 'RNS', region: 'Bretagne', lonlat: [-1.68, 48.11] },
  { cle: 'montpellier', code: 'MPL', region: 'Occitanie', lonlat: [3.88, 43.61] },
  { cle: 'tours', code: 'TRS', region: 'Centre-Val de Loire', lonlat: [0.69, 47.39] }, { cle: 'dijon', code: 'DJN', region: 'Bourgogne-Franche-Comte', lonlat: [5.04, 47.32] },
  { cle: 'amiens', code: 'AMN', region: 'Hauts-de-France', lonlat: [2.3, 49.89] }, { cle: 'clermont', code: 'CFD', region: 'Auvergne-Rhone-Alpes', lonlat: [3.09, 45.78] },
  { cle: 'reims', code: 'RMS', region: 'Grand Est', lonlat: [4.03, 49.26] }, { cle: 'ajaccio', code: 'AJA', region: 'Corse', lonlat: [8.74, 41.92] },
];
const norm = (s: string) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();
const mix = (a: number[], b: number[], t: number) => a.map((x, i) => Math.round(x + (b[i] - x) * t));

/** Carte de France des ventes par département et par agence : choroplèthe alimentée par des requêtes MDX sur le cube PharmaVentes (API REST DeepSee). */
@Component({
  selector: 'app-carte',
  imports: [NgTemplateOutlet, DetailPopup],
  template: `
    <div class="bar">
      @for (m of mesures; track m.id) { <button [class.sec]="mesure() !== m.id" (click)="mesure.set(m.id)">{{ m.label }}</button> }
      <span class="annees"><span class="src">{{ L('Années', 'Years') }}</span>
        <button [class.sec]="choixAnnees().length > 0" (click)="toutesAnnees()">{{ L('Toutes', 'All') }}</button>
        @for (a of annees(); track a) { <button [class.sec]="!choixAnnees().includes(a)" (click)="basculerAnnee(a, $event)" [title]="L('Clic : une seule année · Maj/Cmd/Ctrl + clic : ajouter ou retirer une année', 'Click: single year · Shift/Cmd/Ctrl + click: add or remove a year')">{{ a }}</button> }</span>
      <button class="sec mini" (click)="mdxOuvert.set(!mdxOuvert())" [title]="L('Afficher les requêtes MDX', 'Show the MDX queries')">MDX</button>
      <button class="sec mini" (click)="analyzer()" title="Analyzer">↗ Analyzer</button>
      <span class="src">MDX · PharmaVentes · {{ L('par département et par agence', 'by département and branch') }}</span>
    </div>
    @if (mdxOuvert()) {
      <section class="panel mdx">@for (q of requetes(); track q.titre) { <div><b>{{ q.titre }}</b><pre>{{ q.mdx }}</pre></div> }</section>
    }
    <div class="cols">
      <section class="panel map">
        @if (erreur()) { <p class="error">{{ erreur() }}</p> }
        <svg [attr.viewBox]="'0 0 ' + W + ' ' + H">
          <g class="zoom" [style.transform]="zoom().css">
            @for (d of departements(); track d.code) {
              <path [attr.d]="d.d" [attr.fill]="d.fill" [attr.stroke]="d.code === dept()?.code ? '#0b2545' : '#fff'" [attr.stroke-width]="(d.code === dept()?.code ? 2 : .6) / zoom().k"
                [style.opacity]="horsCible(d.code) ? .3 : 1" class="dep" (click)="choisir(d)"><title>{{ d.nom }} : {{ d.texte }}</title></path>
            }
            @for (a of agences(); track a.code) {
              <g class="dep" (click)="choisirAgence(a.region)"><circle [attr.cx]="a.x" [attr.cy]="a.y" [attr.r]="a.r / zoom().k" [attr.fill]="a.fill" fill-opacity=".9" stroke="#0b2545" [attr.stroke-width]="1.5 / zoom().k"><title>{{ a.nom }} : {{ a.texte }} — {{ L('cliquer pour zoomer sur la région', 'click to zoom on the region') }}</title></circle>
                <text [attr.x]="a.x" [attr.y]="a.y - (a.r + 4) / zoom().k" text-anchor="middle" class="ag" [style.font-size.px]="13 / zoom().k" [style.stroke-width.px]="3 / zoom().k">{{ a.code }}</text></g>
            }
          </g>
        </svg>
        <div class="leg"><span>{{ fmt(0) }}</span><i></i><span>{{ fmt(max()) }}</span></div>
        <div class="leg"><span>● {{ L('Agences', 'Branches') }} : {{ fmt(minAgence()) }}</span><i class="ag2"></i><span>{{ fmt(maxAgence()) }}</span></div>
        <p class="src">{{ L('Taille et couleur des cercles croissent avec la mesure, de la plus petite à la plus grande agence', 'Circle size and colour grow with the measure, from the smallest to the largest branch') }}</p>
      </section>
      <section class="panel">
        @if (dept(); as dp) {
          <nav class="fil"><button class="sec mini" (click)="remonter()">↑ {{ L('Remonter', 'Drill out') }}</button><a (click)="tout()">France</a>
            @if (region(); as rg) { <span>›</span><a (click)="dept.set(null)">{{ rg.nom }}</a> }<span>›</span><b>{{ dp.nom }} ({{ dp.code }})</b>
            <button class="mini" (click)="voirSelection()">🔎 {{ L('Lignes sources', 'Source rows') }}</button></nav>
          <ng-container *ngTemplateOutlet="axeTpl" />
        } @else if (region(); as rg) {
          <nav class="fil"><button class="sec mini" (click)="remonter()">↑ {{ L('Remonter', 'Drill out') }}</button><a (click)="tout()">France</a><span>›</span><b>{{ rg.nom }}</b>
            <button class="mini" (click)="voirSelection()">🔎 {{ L('Lignes sources', 'Source rows') }}</button></nav>
          <ng-container *ngTemplateOutlet="axeTpl" />
        } @else {
        <h3>{{ L('Régions', 'Regions') }}</h3>
        <table><tbody>@for (r of regionsTriees(); track r.nom) { <tr class="dep" (click)="choisirRegion(r.nom)"><td>{{ r.nom }}</td><td class="n">{{ fmt(r.v) }}</td></tr> }</tbody></table>
        <h3 style="margin-top:1rem">{{ L('Top 10 départements', 'Top 10 départements') }}</h3>
        <p class="src">{{ L('Cliquez sur un département pour le détailler', 'Click a département to drill down') }}</p>
        <table><tbody>@for (r of top(); track r.code) { <tr class="dep" (click)="choisir(r)"><td>{{ r.nom }} <span class="src">({{ r.code }})</span></td><td class="n">{{ r.texte }}</td></tr> }</tbody></table>
        }
        <h3 style="margin-top:1rem">{{ L('Agences (●)', 'Branches (●)') }}</h3>
        <table><tbody>@for (a of agencesTriees(); track a.code) { <tr class="dep" (click)="choisirAgence(a.region)" [title]="L('Zoomer sur la région', 'Zoom on the region')"><td>{{ a.nom }}</td><td class="n">{{ a.texte }}</td></tr> }</tbody></table>
      </section>
    </div>
    <ng-template #axeTpl>
      <label class="src">{{ L('Détailler par', 'Break down by') }}
        <select [value]="axe() ? axe()!.dim + '.' + axe()!.hier + '.' + axe()!.niveau : ''" (change)="choixAxe($any($event.target).value)">
          @for (n of optionsAxe(); track n.dim + n.hier + n.niveau) { <option [value]="n.dim + '.' + n.hier + '.' + n.niveau" [selected]="n === axe()">{{ n.caption }}</option> }</select></label>
      <table><tbody>@for (r of pharmacies(); track r.libelle) { <tr [class.dep]="axe()?.niveau === 'Departement'" (click)="axe()?.niveau === 'Departement' && choisirParNom(r.cle, r.libelle)"><td>{{ r.libelle }}</td><td class="n">{{ fmt(r.v) }}</td></tr> }
        @empty { <tr><td class="src">…</td></tr> }</tbody></table>
    </ng-template>
    @if (detail(); as d) { <app-detail-popup [titre]="d.titre" source="PharmaVentes" [donnees]="d.donnees" [erreur]="d.erreur" [pageInitiale]="pageDetail().page" [tailleInitiale]="pageDetail().taille" (fermer)="detail.set(null)" (lien)="lien.emit($event)" /> }`,
  styles: `
    .annees { display: inline-flex; align-items: center; gap: .3rem; margin: 0 .6rem; } .mdx pre { background: #f6f8fc; padding: .5rem; border-radius: 8px; white-space: pre-wrap; font-size: .8rem; margin: .2rem 0 .6rem; }
    .dep { cursor: pointer; } tr.dep:hover td { background: #f3f7ff; } path.dep:hover { opacity: .8; }
    .fil { display: flex; flex-wrap: wrap; align-items: center; gap: .4rem; margin-bottom: .6rem; font-size: .85rem; } .fil a { cursor: pointer; color: var(--blue); font-weight: 600; } button.mini { padding: .15rem .6rem; font-size: .8rem; }
    .fond { position: fixed; inset: 0; background: #0b254566; z-index: 50; display: grid; place-items: center; padding: 1.5rem; }
    .modale { width: min(1200px, 100%); max-height: 90vh; display: flex; flex-direction: column; } .sc { overflow: auto; } .modale th { position: sticky; top: 0; background: #fff; white-space: nowrap; } .modale td { white-space: nowrap; }
    .bar { display: flex; gap: .5rem; align-items: center; margin-bottom: 1rem; } .src { color: #8793a6; font-size: .75rem; font-weight: 600; }
    .cols { display: grid; grid-template-columns: minmax(0, 2fr) minmax(16rem, 1fr); gap: 1rem; } @media (max-width: 1000px) { .cols { grid-template-columns: 1fr; } }
    svg { width: 100%; max-height: 42rem; } .zoom { transition: transform .6s ease; transform-origin: 0 0; } path.dep { transition: opacity .4s; } .ag { font-size: 13px; font-weight: 700; fill: #0b2545; paint-order: stroke; stroke: #fff; stroke-width: 3px; }
    .leg { display: flex; align-items: center; gap: .6rem; font-size: .8rem; color: #5b6b82; } .leg i.ag2 { background: linear-gradient(90deg, rgb(254, 224, 130), rgb(190, 30, 20)); } .leg i { flex: 1; max-width: 16rem; height: .6rem; border-radius: 4px; background: linear-gradient(90deg, #e8f0fe, #1d4ed8); }
    table { width: 100%; border-collapse: collapse; font-size: .9rem; } td { padding: .3rem .4rem; border-bottom: 1px solid #eef2f8; } td.n { text-align: right; font-variant-numeric: tabular-nums; }`,
})
export class Carte implements OnInit, OnDestroy {
  private readonly http = inject(HttpClient);
  private readonly ds = inject(DeepSee);
  private readonly router = inject(Router);
  /** Années du cube et années retenues (aucune retenue = toutes) : appliquées en filtre MDX (%FILTER sur un ensemble de membres) à toutes les requêtes de la carte. */
  annees = signal<string[]>([]); choixAnnees = signal<string[]>([]); mdxOuvert = signal(false);
  private readonly filtreAnnees = computed(() => this.choixAnnees().length ? ` %FILTER {${this.choixAnnees().map(a => DeepSee.membre({ dim: 'Date', hier: 'H1', niveau: 'Annee', cle: a })).join(',')}}` : '');
  /** Clic simple : cette année seule (re-clic : toutes) ; avec Maj / Cmd / Ctrl : ajoute ou retire l'année de la sélection. */
  basculerAnnee(a: string, e?: MouseEvent) {
    const multi = !!(e && (e.shiftKey || e.metaKey || e.ctrlKey));
    this.choixAnnees.update(c => multi ? (c.includes(a) ? c.filter(x => x !== a) : [...c, a].sort()) : (c.length === 1 && c[0] === a ? [] : [a]));
    this.rafraichir();
  }
  toutesAnnees() { this.choixAnnees.set([]); this.rafraichir(); }
  private rafraichir() { this.charger(); this.chargerPharmacies(); }
  /** Requêtes MDX effectivement émises par la carte (départements, agences, détail de la sélection). */
  protected readonly requetes = computed(() => {
    const f = this.filtreAnnees(), q = (n: string) => `SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, NON EMPTY ${n}.Members ON 1 FROM [PharmaVentes]${f}`;
    const r = [{ titre: L('Départements (couleur de la carte)', 'Départements (map colour)'), mdx: q('[Pharmacie].[H1].[Departement]') }, { titre: L('Agences (cercles)', 'Branches (circles)'), mdx: q('[Entrepot].[H1].[Entrepot]') }];
    const c = this.contexte(), a = this.axe();
    if (c && a) r.push({ titre: L('Détail de la sélection', 'Selection breakdown'), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, NON EMPTY [${a.dim}].[${a.hier}].[${a.niveau}].Members ON 1 FROM [PharmaVentes]${DeepSee.contexte([c])}${f}` });
    if (c) r.push({ titre: L('Lignes sources', 'Source rows'), mdx: `DRILLTHROUGH MAXROWS 10000 SELECT {[Measures].[CA]} ON 0 FROM [PharmaVentes]${DeepSee.contexte([c])}${f}` });
    return r;
  });
  protected readonly L = L; protected readonly W = W; protected readonly H = H; protected readonly mesures = MESURES;
  mesure = signal<Mesure>('CA');
  erreur = signal('');
  private readonly geo = signal<FeatureCollection | null>(null);
  private readonly depts = signal<Grille | null>(null);
  private readonly ags = signal<Grille | null>(null);
  private timer?: ReturnType<typeof setInterval>;

  private readonly retour = inject(Retour);
  /** Émis avant l'ouverture d'une page IRIS depuis le pop-up : l'écran Pilotage mémorise alors son contexte (carte comprise). */
  lien = output<{ page: number; taille: number }>();
  pageDetail = signal({ page: 0, taille: 25 });
  libelleContexte() { return this.dept()?.nom ?? this.region()?.nom ?? ''; }
  /** État de la carte à mémoriser : mesure, région / département, axe de détail et pop-up ouvert (avec sa page). */
  etat(pop?: { page: number; taille: number }) {
    return { annees: this.choixAnnees(), mesure: this.mesure(), region: this.region(), dept: this.dept(), axe: this.axeChoisi(), detail: this.detail() ? { ...pop } : null };
  }

  ngOnInit() {
    const e = this.retour.consommer<{ annees?: string[]; mesure: Mesure; region: { nom: string } | null; dept: { code: string; nom: string } | null; axe: string; detail: { page?: number; taille?: number } | null }>('carte');
    if (e) {
      this.choixAnnees.set(e.annees ?? []); this.mesure.set(e.mesure); this.region.set(e.region); this.dept.set(e.dept); this.axeChoisi.set(e.axe ?? '');
      if (e.detail) { this.voirSelection(); this.pageDetail.set({ page: e.detail.page ?? 0, taille: e.detail.taille ?? 25 }); }
    }
    this.http.get<FeatureCollection>('geo/departements.geojson').subscribe(g => this.geo.set(g));
    this.ds.niveaux('PharmaVentes').subscribe(n => this.niveauxCube.set(n));
    this.ds.mdx('SELECT {[Measures].[CA]} ON 0, NON EMPTY [Date].[H1].[Annee].Members ON 1 FROM [PharmaVentes]').subscribe(g => this.annees.set(g.lignes.map(l => String(l.cle ?? l.libelle))));
    this.chargerRegions(); this.charger(); this.timer = setInterval(() => this.charger(), 10000);
  }
  ngOnDestroy() { clearInterval(this.timer); }

  private charger() {
    const q = (niveau: string) => `SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, NON EMPTY ${niveau}.Members ON 1 FROM [PharmaVentes]${this.filtreAnnees()}`;
    const ko = (e: unknown) => this.erreur.set(String((e as Error)?.message ?? e));
    if (!this.regions()) this.chargerRegions();   // nouvelle tentative tant que les régions ne sont pas chargées
    this.ds.mdx(q('[Pharmacie].[H1].[Departement]')).subscribe({ next: g => { this.depts.set(g); this.erreur.set(''); }, error: ko });
    this.ds.mdx(q('[Entrepot].[H1].[Entrepot]')).subscribe({ next: g => this.ags.set(g), error: ko });
  }


  private readonly proj = computed(() => { const g = this.geo(); return g ? geoConicConformal().parallels([44, 49]).rotate([-3, 0]).fitSize([W, H], g) : null; });
  private col(g: Grille | null) { return Math.max(0, (g?.colonnes ?? []).findIndex(c => (this.mesure() === 'CA' ? /CA/i : /bo[iî]tes/i).test(c))); }
  private valeurs(g: Grille | null) { const c = this.col(g); return new Map((g?.lignes ?? []).map(l => [l.libelle, l.valeurs[c] ?? 0])); }
  private readonly vDept = computed(() => this.valeurs(this.depts()));
  protected max = computed(() => Math.max(1, ...this.vDept().values()));
  fmt(v: number) { return v.toLocaleString(LOCALE, { maximumFractionDigits: 0 }) + (MESURES.find(m => m.id === this.mesure())?.unite ?? ''); }

  protected readonly departements = computed(() => {
    const g = this.geo(), p = this.proj(); if (!g || !p) return [];
    const path = geoPath(p), v = this.vDept(), max = this.max();
    return g.features.map(f => {
      const code = String(f.properties?.['code']), val = v.get(code);
      const t = val === undefined ? -1 : Math.sqrt(val / max), c = mix([232, 240, 254], [29, 78, 216], Math.max(0, t));
      return { code, nom: String(f.properties?.['nom']), d: path(f as Feature) ?? '', fill: t < 0 ? '#eef1f6' : `rgb(${c})`, texte: val === undefined ? L('aucune vente', 'no sales') : this.fmt(val) };
    });
  });
  protected readonly top = computed(() => this.departements().filter(d => this.vDept().has(d.code)).sort((a, b) => this.vDept().get(b.code)! - this.vDept().get(a.code)!).slice(0, 10));

  // ----- drill-down : département -> pharmacies -> lignes sources (DRILLTHROUGH)
  dept = signal<{ code: string; nom: string } | null>(null);
  detail = signal<{ titre: string; donnees?: Detail; erreur?: string } | null>(null);
  choisir(d: { code: string; nom: string }) {
    if (!this.vDept().has(d.code)) return;
    this.dept.set({ code: d.code, nom: d.nom });
    const rg = [...this.regionDepts().entries()].find(([, codes]) => codes.includes(d.code))?.[0];
    if (rg) this.region.set({ nom: rg });
  }

  // ----- région : zoom sur ses départements ; la région d'un département vient de la hiérarchie Pharmacie du cube (Région > Département)
  region = signal<{ nom: string } | null>(null);
  private readonly regions = signal<Grille | null>(null);
  private readonly regionDepts = signal<Map<string, string[]>>(new Map());
  choisirParNom(code: string, nom: string) { this.choisir({ code, nom }); }
  /** Clic sur une agence : zoom sur sa région (nom comparé sans accents aux régions du cube). */
  choisirAgence(region: string) {
    const nom = [...this.regionDepts().keys()].find(k => norm(k) === norm(region)) ?? this.regions()?.lignes.find(l => norm(l.libelle) === norm(region))?.libelle;
    if (nom) this.choisirRegion(nom);
  }
  choisirRegion(nom: string) { this.region.set({ nom }); this.dept.set(null); }
  private readonly maj = effect(() => { this.contexte(); this.axeChoisi(); untracked(() => { this.vueGrille.set(null); this.chargerPharmacies(); }); });
  /** Drill-out : département → région → France. */
  remonter() { if (this.dept()) this.dept.set(null); else this.region.set(null); }
  tout() { this.dept.set(null); this.region.set(null); }
  protected readonly regionsTriees = computed(() => { const g = this.regions(), c = this.col(g); return (g?.lignes ?? []).map(l => ({ nom: l.libelle, v: l.valeurs[c] ?? 0 })).sort((a, b) => b.v - a.v); });
  protected readonly deptsRegion = computed(() => {
    const codes = this.regionDepts().get(this.region()?.nom ?? '') ?? [];
    return this.departements().filter(d => codes.includes(d.code) && this.vDept().has(d.code)).sort((a, b) => this.vDept().get(b.code)! - this.vDept().get(a.code)!);
  });
  private chargerRegions() {
    const ko = (e: unknown) => this.erreur.set(String((e as Error)?.message ?? e));
    this.ds.mdx('SELECT {[Measures].[CA],[Measures].[Quantite]} ON 0, NON EMPTY [Pharmacie].[H1].[Region].Members ON 1 FROM [PharmaVentes]').subscribe({
      next: g => {
        this.regions.set(g);
        forkJoin(g.lignes.map(l => this.ds.vue('PharmaVentes', ['CA'], { dim: 'Pharmacie', hier: 'H1', niveau: 'Departement' }, [{ dim: 'Pharmacie', hier: 'H1', niveau: 'Region', cle: l.cle ?? l.libelle, nom: l.libelle }]))).subscribe({
          next: r => this.regionDepts.set(new Map(g.lignes.map((l, i) => [l.libelle, r[i].lignes.map(x => x.cle ?? x.libelle)]))), error: ko });
      }, error: ko });
  }
  /** Département hors de la sélection courante (région ou département) : estompé. */
  horsCible(code: string) {
    const d = this.dept(), r = this.region();
    if (d) return d.code !== code;
    return r ? !(this.regionDepts().get(r.nom) ?? []).includes(code) : false;
  }
  /** Zoom sur la sélection : transformation (échelle k, translation) qui cadre les départements de la région ou le département choisi. */
  protected readonly zoom = computed(() => {
    const g = this.geo(), p = this.proj(), d = this.dept(), r = this.region();
    const plein = { k: 1, css: 'translate(0px, 0px) scale(1)' };
    if (!g || !p || (!d && !r)) return plein;
    const codes = d ? [d.code] : (this.regionDepts().get(r!.nom) ?? []), path = geoPath(p);
    const b = g.features.filter(f => codes.includes(String(f.properties?.['code']))).map(f => path.bounds(f as Feature));
    if (!b.length) return plein;
    const x0 = Math.min(...b.map(x => x[0][0])), y0 = Math.min(...b.map(x => x[0][1])), x1 = Math.max(...b.map(x => x[1][0])), y1 = Math.max(...b.map(x => x[1][1]));
    const k = Math.min(8, 0.85 / Math.max((x1 - x0) / W, (y1 - y0) / H)), tx = W / 2 - k * (x0 + x1) / 2, ty = H / 2 - k * (y0 + y1) / 2;
    return { k, css: `translate(${tx}px, ${ty}px) scale(${k})` };
  });
  /** Contexte de la sélection : le département, sinon la région (membre de la hiérarchie Pharmacie du cube). */
  private readonly contexte = computed<Membre | null>(() => {
    const d = this.dept(), r = this.region();
    return d ? { dim: 'Pharmacie', hier: 'H1', niveau: 'Departement', cle: d.code, nom: d.nom } : r ? { dim: 'Pharmacie', hier: 'H1', niveau: 'Region', cle: r.nom, nom: r.nom } : null;
  });
  /** Dimensions du cube proposées pour détailler la sélection (hors dimension géographique, déjà filtrée), niveaux plus fins de la géographie compris. */
  private readonly niveauxCube = signal<Niveau[]>([]);
  protected readonly optionsAxe = computed(() => {
    const c = this.contexte(), tous = this.niveauxCube(); if (!c) return [];
    const rang = tous.findIndex(n => n.dim === c.dim && n.hier === c.hier && n.niveau === c.niveau);
    return tous.filter((n, k) => n.dim === c.dim ? n.hier === c.hier && k > rang : true);
  });
  /** Axe choisi (clé « dim.hier.niveau ») ; par défaut le niveau géographique suivant. */
  axeChoisi = signal('');
  protected readonly axe = computed(() => { const o = this.optionsAxe(); return o.find(n => `${n.dim}.${n.hier}.${n.niveau}` === this.axeChoisi()) ?? o[0] ?? null; });
  protected readonly vueGrille = signal<Grille | null>(null);
  private chargerPharmacies() {
    const c = this.contexte(), a = this.axe(); if (!c || !a) { this.vueGrille.set(null); return; }
    this.ds.vue('PharmaVentes', ['CA', 'Quantite'], a, [c], this.filtreAnnees()).subscribe({ next: g => this.vueGrille.set(g), error: e => this.erreur.set(String(e?.message ?? e)) });
  }
  choixAxe(cle: string) { this.axeChoisi.set(cle); this.vueGrille.set(null); this.chargerPharmacies(); }
  protected readonly pharmacies = computed(() => { const g = this.vueGrille(), c = this.col(g); return (g?.lignes ?? []).map(l => ({ libelle: l.libelle, cle: l.cle ?? l.libelle, v: l.valeurs[c] ?? 0 })).sort((a, b) => b.v - a.v); });
  /** Lignes sources (DRILLTHROUGH) de la sélection, à la demande. */
  voirSelection() {
    const c = this.contexte(); if (!c) return;
    this.pageDetail.set({ page: 0, taille: 25 });
    this.detail.set({ titre: `${this.dept()?.nom ?? this.region()?.nom}${this.choixAnnees().length ? ' · ' + this.choixAnnees().join(', ') : ''}` });
    this.ds.detail('PharmaVentes', [c], 10000, this.filtreAnnees()).subscribe({ next: d => this.detail.update(x => x && { ...x, donnees: d }), error: e => this.detail.update(x => x && { ...x, erreur: String(e?.message ?? e) }) });
  }
  /** Ouvre dans l'Analyzer la vue affichée (mesure, sélection géographique, axe de détail) sous forme de pivot structuré. */
  async analyzer() {
    const c = this.contexte(), a = this.axe(), m = MESURES.find(x => x.id === this.mesure())!;
    const n = a ?? { dim: 'Pharmacie', hier: 'H1', niveau: 'Region' };
    const titre = `${m.label} · ${c?.nom ?? 'France'} › ${a ? a.caption : 'Région'}`;
    const filtres = c ? [{ spec: DeepSee.membre(c), key: `&[${c.cle}]`, text: c.nom }] : [];
    const an = this.choixAnnees();
    if (an.length) filtres.push({ spec: `{${an.map(a => DeepSee.membre({ dim: 'Date', hier: 'H1', niveau: 'Annee', cle: a })).join(',')}}`, key: an.length > 1 ? `{${an.map(a => `&[${a}]`).join(',')}}` : `&[${an[0]}]`, text: an.join(', ') });
    try {
      const res = await firstValueFrom(this.http.post<{ pivot: string }>('/pharma/api/pivot-mdx', { cube: 'PharmaVentes', titre, mesure: `[Measures].[${m.id}]`, mesureTexte: m.label,
        lignes: { spec: `[${n.dim}].[${n.hier}].[${n.niveau}].Members`, ordre: 'BDESC' }, filtres }));
      this.lien.emit({ page: 0, taille: 25 });   // Pilotage mémorise la carte (sélection, axe) pour le retour
      this.router.navigate(['/view'], { queryParams: vq(`/csp/healthshare/pharma/_DeepSee.UI.Analyzer.zen?PIVOT=${res.pivot}.pivot&$NAMESPACE=PHARMA`, 'Analyzer · ' + titre) });
    } catch (e) { this.erreur.set(String((e as Error)?.message ?? e)); }
  }
  isNum(v: unknown) { return typeof v === 'number'; }
  nb(v: number) { return v.toLocaleString(LOCALE, { maximumFractionDigits: 2 }); }

  protected readonly agences = computed(() => {
    const p = this.proj(); if (!p) return [];
    const v = this.valeurs(this.ags()), max = Math.max(1, ...v.values()), min = Math.min(max, ...v.values());
    return (this.ags()?.lignes ?? []).flatMap(l => {
      const a = AGENCES.find(x => norm(l.libelle).includes(x.cle)), xy = a && p(a.lonlat); if (!a || !xy) return [];
      const val = v.get(l.libelle) ?? 0;
      const t = max > min ? (val - min) / (max - min) : 1;   // 0 = plus petite agence, 1 = plus grande : couleur (jaune → rouge) et taille
      return [{ code: a.code, region: a.region, nom: l.libelle, x: xy[0], y: xy[1], r: this.rayon(val, min, max), val, texte: this.fmt(val), fill: `rgb(${mix([254, 224, 130], [190, 30, 20], t)})` }];
    });
  });
  /** Rayon : la surface varie linéairement entre la plus petite agence (R_MIN) et la plus grande (R_MAX), pour que les écarts réels restent bien visibles. */
  private rayon(val: number, min: number, max: number) {
    const t = max > min ? (val - min) / (max - min) : 1, R_MIN = 7, R_MAX = 40;
    return Math.sqrt(R_MIN * R_MIN + (R_MAX * R_MAX - R_MIN * R_MIN) * t);
  }
  protected readonly minAgence = computed(() => Math.min(...this.agences().map(a => a.val), Infinity) || 0);
  protected readonly maxAgence = computed(() => Math.max(0, ...this.agences().map(a => a.val)));
  protected readonly agencesTriees = computed(() => [...this.agences()].sort((a, b) => b.val - a.val));
}
