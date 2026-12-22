import { Component, HostListener, OnDestroy, OnInit, inject, signal, viewChild } from '@angular/core';
import { HttpClient } from '@angular/common/http';
import { Router, RouterLink } from '@angular/router';
import { Observable, catchError, firstValueFrom, of } from 'rxjs';
import { GATEWAY } from '../api';
import { DeepSee, Detail, Grille, Membre, Niveau } from '../deepsee';
import { L, LOCALE } from '../i18n';
import { ChartCmp } from './chart';
import { Retour } from '../retour';
import { Carte } from './carte';
import { Question } from './question';
import { DetailPopup } from './detail-popup';
import { vq } from './view';

type Onglet = 'ventes' | 'stocks' | 'jour' | 'carte' | 'question';
/** Un panneau : une requête DeepSee (pivot enregistré ou MDX sur un cube) affichée en graphique ou en tableau. */
interface Panneau {
  id: string; titre: string; type: 'bar' | 'line' | 'doughnut' | 'table'; large?: boolean; horizontal?: boolean; chrono?: boolean; recentPremier?: boolean; fenetre?: boolean; drill?: Drill; cols?: number[]; unite?: string;
  pivot?: string; filtres?: string[]; mdx?: string;
  /** Clic sur une ligne = lignes sources directement : cube, contexte fixe et niveau du membre de la ligne. */
  ligneSource?: { cube: 'PharmaVentes' | 'PharmaStocks'; contexte: Membre[]; dim: string; hier: string; niveau: string };
}
/** Drill-down d'un panneau : cube interrogé et mesures affichées ; les dimensions proposées viennent du cube (API Info/Filters). */
interface Drill { cube: 'PharmaVentes' | 'PharmaStocks'; mesures: string[]; }
/** Étape du chemin : le membre cliqué (contexte) et le niveau choisi ensuite pour l'axe. */
interface Etape extends Membre { axe: Niveau; }
interface Fenetre { pid: string; dim: string; hier: string; niveau: string; de: string; a: string; deLib: string; aLib: string; i0: number; i1: number; }
interface Kpi { id: string; label: string; mdx: string; col: number; unite?: string; dec?: number; }

const V = 'FROM [PharmaVentes]', S = 'FROM [PharmaStocks]';
const KPI_VENTES: Kpi[] = [
  { id: 'kca', label: L("Chiffre d'affaires HT", 'Net revenue'), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes],[Measures].[Remise]} ON 0 ${V}`, col: 0, unite: ' €' },
  { id: 'kbo', label: L('Boîtes vendues', 'Boxes sold'), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes],[Measures].[Remise]} ON 0 ${V}`, col: 1 },
  { id: 'kli', label: L('Lignes de commande', 'Order lines'), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes],[Measures].[Remise]} ON 0 ${V}`, col: 2 },
  { id: 'kre', label: L('Remise moyenne', 'Average discount'), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes],[Measures].[Remise]} ON 0 ${V}`, col: 3, unite: ' %', dec: 1 },
];
const KPI_STOCKS: Kpi[] = [
  { id: 'ksn', label: L('Stock net (boîtes)', 'Net stock (boxes)'), mdx: `SELECT {[Measures].[StockNet],[Measures].[Valeur],[Measures].[Entrees],[Measures].[Sorties]} ON 0 ${S}`, col: 0 },
  { id: 'ksv', label: L('Valeur du stock', 'Stock value'), mdx: `SELECT {[Measures].[StockNet],[Measures].[Valeur],[Measures].[Entrees],[Measures].[Sorties]} ON 0 ${S}`, col: 1, unite: ' €' },
  { id: 'kse', label: L('Entrées cumulées', 'Total inbound'), mdx: `SELECT {[Measures].[StockNet],[Measures].[Valeur],[Measures].[Entrees],[Measures].[Sorties]} ON 0 ${S}`, col: 2 },
  { id: 'kss', label: L('Sorties cumulées', 'Total outbound'), mdx: `SELECT {[Measures].[StockNet],[Measures].[Valeur],[Measures].[Entrees],[Measures].[Sorties]} ON 0 ${S}`, col: 3 },
];
const KPI_JOUR: Kpi[] = [
  { id: 'jca', label: L("CA HT d'aujourd'hui", "Today's revenue"), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes]} ON 0 ${V} %FILTER [Date].[H1].[Jour].&[NOW]`, col: 0, unite: ' €' },
  { id: 'jbo', label: L("Boîtes vendues aujourd'hui", 'Boxes sold today'), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes]} ON 0 ${V} %FILTER [Date].[H1].[Jour].&[NOW]`, col: 1 },
  { id: 'jli', label: L("Lignes de commande aujourd'hui", 'Order lines today'), mdx: `SELECT {[Measures].[CA],[Measures].[Quantite],[Measures].[Lignes]} ON 0 ${V} %FILTER [Date].[H1].[Jour].&[NOW]`, col: 2 },
];

const ONGLETS: Record<Onglet, { titre: string; kpis: Kpi[]; panneaux: Panneau[] }> = {
  carte: { titre: L('Carte', 'Map'), kpis: [], panneaux: [] },
  question: { titre: L('Question', 'Ask'), kpis: [], panneaux: [] },
  ventes: {
    titre: L('Ventes', 'Sales'), kpis: KPI_VENTES, panneaux: [
      { id: 'v1', titre: L('CA HT par mois (ensemble des données)', 'Revenue per month (all data)'), type: 'line', large: true, fenetre: true, mdx: 'SELECT {[Measures].[CA]} ON 0, NON EMPTY [Date].[H1].[Mois].Members ON 1 FROM [PharmaVentes]', cols: [0], drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'v2', titre: L('CA par canal', 'Revenue by channel'), type: 'doughnut', pivot: 'V_Canal', drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'v3', titre: L('CA par région', 'Revenue by region'), type: 'bar', horizontal: true, pivot: 'V_CA_Region', drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'v4', titre: L('Classes thérapeutiques (ATC niveau 1)', 'Therapeutic classes (ATC level 1)'), type: 'bar', horizontal: true, pivot: 'V_Classes_ATC', cols: [0], drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'v6', titre: L('10 laboratoires', 'Top 10 labs'), type: 'bar', horizontal: true, pivot: 'V_Top_Labos', drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'v5', titre: L('15 produits les plus vendus', 'Top 15 products'), type: 'table', large: true, pivot: 'V_Top_Produits', drill: { cube: 'PharmaVentes', mesures: ['CA', 'Quantite'] } },
      { id: 'v8', titre: L('Groupements de pharmacies', 'Pharmacy groups'), type: 'bar', pivot: 'V_Groupement', drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'v7', titre: L('15 pharmacies par CA', 'Top 15 pharmacies'), type: 'table', large: true, pivot: 'V_Top_Pharmacies', drill: { cube: 'PharmaVentes', mesures: ['CA', 'Quantite'] } },
      { id: 'v9', titre: L('Région × canal', 'Region × channel'), type: 'table', pivot: 'V_Region_Canal' },
    ],
  },
  stocks: {
    titre: L('Stocks', 'Stocks'), kpis: KPI_STOCKS, panneaux: [
      { id: 's1', titre: L('Entrées et sorties par mois', 'Inbound and outbound per month'), type: 'bar', large: true, chrono: true, pivot: 'S_Flux_Mois', drill: { cube: 'PharmaStocks', mesures: ['Entrees', 'Sorties'] } },
      { id: 's2', titre: L('Stock net par entrepôt (boîtes)', 'Net stock per warehouse (boxes)'), type: 'bar', pivot: 'S_Stock_Entrepot', drill: { cube: 'PharmaStocks', mesures: ['StockNet'] } },
      { id: 's3', titre: L('Valeur du stock par région (€)', 'Stock value per region (€)'), type: 'bar', horizontal: true, pivot: 'S_Stock_Region', drill: { cube: 'PharmaStocks', mesures: ['Valeur'] } },
      { id: 's4', titre: L('Chaîne du froid', 'Cold chain'), type: 'doughnut', pivot: 'S_Froid', cols: [1] },
      { id: 's5', titre: L('Mouvements par type', 'Movements by type'), type: 'bar', pivot: 'S_Type_Mouvement', drill: { cube: 'PharmaStocks', mesures: ['Entrees', 'Sorties'] } },
      { id: 's6', titre: L('15 produits les plus valorisés', 'Top 15 products by value'), type: 'table', large: true, pivot: 'S_Top_Produits', drill: { cube: 'PharmaStocks', mesures: ['StockNet', 'Valeur'] } },
      { id: 's7', titre: L('Valeur du stock par laboratoire (€)', 'Stock value by lab (€)'), type: 'bar', horizontal: true, pivot: 'S_Top_Labos', drill: { cube: 'PharmaStocks', mesures: ['Valeur'] } },
      { id: 's8', titre: L('Entrées / sorties, 30 derniers jours', 'Inbound / outbound, last 30 days'), type: 'line', large: true, fenetre: true, pivot: 'S_Evolution_Jour' },
    ],
  },
  jour: {
    titre: L("Aujourd'hui", 'Today'), kpis: KPI_JOUR, panneaux: [
      { id: 'j1', titre: L("Ventes d'aujourd'hui par heure:minute", "Today's sales per minute"), type: 'table', large: true, recentPremier: true, pivot: 'V_Commandes_Minute',
        ligneSource: { cube: 'PharmaVentes', contexte: [{ dim: 'Date', hier: 'H1', niveau: 'Jour', cle: 'NOW', nom: L("Aujourd'hui", 'Today') }], dim: 'Heure', hier: 'H1', niveau: 'HeureMinute' } },
      { id: 'j2', titre: L("Lignes de commande par heure (toutes dates)", 'Order lines per hour (all dates)'), type: 'bar', mdx: `SELECT {[Measures].[Lignes]} ON 0, [Heure].[H1].[Heure].Members ON 1 ${V}` },
      { id: 'j3', titre: L('Commandes par statut', 'Orders by status'), type: 'doughnut', pivot: 'V_Statut', cols: [0], drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'j4', titre: L('CA des 14 derniers jours', 'Revenue, last 14 days'), type: 'line', large: true, fenetre: true, mdx: `SELECT {[Measures].[CA]} ON 0, TAIL([Date].[H1].[Jour].Members,14) ON 1 ${V}` },
      { id: 'j5', titre: L('CA par agence', 'Revenue per branch'), type: 'bar', horizontal: true, pivot: 'V_Agence', cols: [0], drill: { cube: 'PharmaVentes', mesures: ['CA'] } },
      { id: 'j6', titre: L('Conservation (chaîne du froid)', 'Storage (cold chain)'), type: 'bar', pivot: 'V_Conservation', cols: [0] },
    ],
  },
};

/** Tableaux de bord de pilotage : toutes les données viennent de l'API REST DeepSee d'IRIS (/api/deepsee), par pivots enregistrés ou requêtes MDX sur les cubes. */
@Component({
  selector: 'app-pilotage',
  imports: [ChartCmp, RouterLink, Carte, DetailPopup, Question],
  template: `
    <h1>🧭 {{ L('Pilotage', 'Steering') }}</h1>
    <p class="muted">{{ L("Tableaux de bord alimentés par l'API REST DeepSee d'IRIS : pivots enregistrés et requêtes MDX sur les cubes PharmaVentes et PharmaStocks (actualisation toutes les 10 s).",
      'Dashboards fed by the IRIS DeepSee REST API: saved pivots and MDX queries on the PharmaVentes and PharmaStocks cubes (refreshed every 10 s).') }}</p>
    <div class="tabs">
      @for (o of onglets; track o) { <button [class.sec]="onglet() !== o" (click)="choisir(o)">{{ def[o].titre }}</button> }
    </div>
    @if (onglet() === 'carte') { <app-carte (lien)="memoriser($event)" /> }
    @if (onglet() === 'question') { <app-question /> }
    @if (fenetre(); as f) {
      <p class="fenetre">🕒 {{ L('Fenêtre temporelle', 'Time window') }} : <b>{{ f.deLib }} → {{ f.aLib }}</b> <span class="src">{{ L('appliquée aux autres panneaux et indicateurs', 'applied to the other panels and indicators') }}</span>
        <button class="sec mini" (click)="effacerFenetre()">✕ {{ L('Effacer', 'Clear') }}</button></p>
    }
    <div class="kpis">
      @for (k of def[onglet()].kpis; track k.id) { <div class="kpi"><span>{{ k.label }}</span><b>{{ kpi(k) }}</b><small class="src">MDX · {{ k.mdx.includes('PharmaStocks') ? 'PharmaStocks' : 'PharmaVentes' }}</small></div> }
    </div>
    @if (detail(); as d) { <app-detail-popup [titre]="d.titre" [source]="d.cube" [donnees]="d.donnees" [erreur]="d.erreur" [pageInitiale]="pageDetail().page" [tailleInitiale]="pageDetail().taille" (fermer)="detail.set(null)" (lien)="memoriser($event)" /> }
    @if (menu(); as m) {
      <div class="fond" (click)="menu.set(null)"><section class="panel modale menu" (click)="$event.stopPropagation()">
        <header><h3>@if (m.membre) { {{ L('Détailler', 'Drill into') }} « {{ m.membre.nom }} » <span class="src">({{ m.niveau }})</span> } @else { {{ L('Afficher', 'Show') }} « {{ m.p.titre }} » {{ L('par une autre dimension', 'by another dimension') }} }</h3><button class="sec mini" (click)="menu.set(null)">✕</button></header>
        <p class="muted">{{ L('Choisissez la dimension du cube à afficher (le contexte déjà sélectionné est conservé) :', 'Choose the cube dimension to show (the current context is kept):') }} ({{ m.p.drill!.cube }})</p>
        <div class="opts">@for (n of m.options; track n.dim + n.hier + n.niveau; let k = $index) { <button [class.sec]="k > 0" (click)="descendre(n)">{{ n.caption }}</button> }</div>
        @if (m.membre) { <p style="margin-top:1rem"><button class="sec" (click)="voirDetail(m.p, m.membre!)">🔎 {{ L('Afficher les lignes sources', 'Show source rows') }}</button></p> }
      </section></div>
    }
    <div class="grid">
      @for (p of def[onglet()].panneaux; track p.id) {
        <section class="panel" [class.large]="p.large" [class.plein]="agrandi() === p.id">
          <header><h3>{{ p.titre }}</h3>
            <span class="src">{{ chemin(p).length ? 'MDX · drill-down' : p.pivot ? 'Pivot · ' + p.pivot : 'MDX' }}</span>
            @if (p.drill) { <button class="sec mini dim" (click)="ouvrirDimensions(p)" [title]="L('Afficher par une autre dimension du cube (ou clic droit sur un élément)', 'Show by another cube dimension (or right-click an item)')">⤵</button> }
            <button class="sec mini" (click)="agrandir(p)" [title]="agrandi() === p.id ? L('Revenir à la taille initiale (Échap)', 'Back to normal size (Esc)') : L('Afficher en grand', 'Enlarge')">{{ agrandi() === p.id ? '⤡' : '⤢' }}</button>
            <button class="sec mini" (click)="basculer(p)" [title]="mode(p) === 'graphique' ? L('Afficher le tableau de données', 'Show the data table') : L('Afficher le graphique', 'Show the chart')">{{ mode(p) === 'graphique' ? '▦' : '📊' }}</button>
            <button class="sec mini" (click)="basculerApi(p)" [title]="L('Afficher les API REST consommées par ce composant', 'Show the REST APIs used by this component')">API</button>
            @if (p.drill && (chemin(p).length || axeLibre(p))) { <button class="sec mini" (click)="analyzerDrill(p)" title="Analyzer">↗</button> }
            @if (p.pivot && !chemin(p).length) { <a [routerLink]="['/view']" [queryParams]="vq(analyzer(p.pivot), 'Analyzer · ' + p.pivot)" title="Analyzer" (click)="memoriser()">↗</a> }</header>
          @if (p.drill) {
            <nav class="fil">
              @if (axeLibre(p); as al) { <b>{{ L('par', 'by') }} {{ al.caption }}</b> <a (click)="remonter(p, chemin(p).length)">↺ {{ L('Vue d\'origine', 'Original view') }}</a> }
              @if (chemin(p).length) {
                <button class="sec mini" (click)="remonter(p, chemin(p).length - 1)" [title]="L('Niveau supérieur', 'Drill out one level')">↑ {{ L('Remonter', 'Drill out') }}</button>
 <button class="mini" (click)="voirDetail(p)" [title]="L('Lignes sources de la sélection (DRILLTHROUGH)', 'Source rows of the selection (DRILLTHROUGH)')">🔎 {{ L('Détail', 'Detail') }}</button>
                <a (click)="remonter(p, 0)">{{ L('Tout', 'All') }}</a>
                @for (e of chemin(p); track $index; let i = $index) { <span>›</span> <a (click)="remonter(p, i + 1)" [title]="e.niveau">{{ e.nom }}</a> }
                @if (!axeLibre(p)) { <span>›</span> <b>{{ L('par', 'by') }} {{ chemin(p)[chemin(p).length - 1].axe.caption }}</b> }
              } @else { <small class="src">{{ L('Cliquez sur un élément pour le détailler (drill-down)', 'Click an item to drill down') }}{{ p.fenetre ? ' · ' + L('glissez sur le graphique pour choisir une fenêtre de temps', 'drag on the chart to select a time window') : '' }}</small> }
            </nav>
          }
          @if (apiOuvertes().has(p.id)) {
            <div class="api">
              @for (a of appels(p); track $index) { <div><b>{{ a.methode }}</b> <code>{{ a.url }}</code> <span class="src">{{ a.note }}</span>@if (a.corps) { <pre>{{ a.corps }}</pre> }</div> }
            </div>
          }
          @if (erreurs()[p.id]) { <p class="error">{{ erreurs()[p.id] }}</p> }
          @else if (!donnees()[p.id]) { <p class="muted">…</p> }
          @else if (mode(p) === 'table') {
            <div class="scroll"><table><thead><tr><th></th>@for (c of colonnes(p); track $index) { <th class="n">{{ c }}</th> }</tr></thead>
              <tbody>@for (l of lignes(p); track $index) { <tr [class.drillable]="!!p.drill || !!p.ligneSource" (click)="p.ligneSource ? ligneSource(p, $index) : plonger(p, $index)" (contextmenu)="$event.preventDefault(); plonger(p, $index, true)"><td>{{ l.libelle }}</td>@for (c of indices(p); track c) { <td class="n">{{ nb(l.valeurs[c]) }}</td> }</tr> }</tbody></table></div>
          } @else {
            <div class="chart"><app-chart [type]="typeGraphique(p)" [labels]="libelles(p)" [datasets]="series(p)" [horizontal]="!!p.horizontal || p.type === 'table'" (pick)="plonger(p, $event)" (menuContextuel)="plonger(p, $event, true)"
              [selectable]="!!p.fenetre && !chemin(p).length" [fenetre]="surbrillance(p)" (plage)="plage(p, $event)" /></div>
          }
        </section>
      }
    </div>`,
  styles: `
    .api { background: #f6f8fc; border-radius: 8px; padding: .5rem .7rem; margin-bottom: .6rem; font-size: .8rem; } .api pre { margin: .2rem 0 .5rem; white-space: pre-wrap; word-break: break-word; } .api b { color: #1d4ed8; }
    .fenetre { background: #eaf1ff; border-radius: 10px; padding: .5rem .9rem; margin: 0 0 1rem; display: flex; gap: .7rem; align-items: center; flex-wrap: wrap; }
    .tabs { display: flex; gap: .5rem; margin: .8rem 0; }
    .kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(13rem, 1fr)); gap: 1rem; margin-bottom: 1rem; }
    .kpi { background: #fff; border-radius: 14px; padding: 1rem 1.2rem; box-shadow: 0 2px 10px #0b254514; border-left: 5px solid var(--blue); display: grid; gap: .2rem; }
    .kpi span { color: #5b6b82; font-size: .8rem; font-weight: 600; text-transform: uppercase; letter-spacing: .04em; } .kpi b { font-size: 1.7rem; color: #0b2545; font-variant-numeric: tabular-nums; }
    .src { color: #8793a6; font-size: .72rem; font-weight: 600; }
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(24rem, 1fr)); gap: 1rem; }
    .panel.plein { position: fixed; inset: 1rem; z-index: 90; grid-column: auto; overflow: auto; box-shadow: 0 10px 40px #0b254599; display: flex; flex-direction: column; margin: 0; }
    .panel.plein .chart { height: auto; flex: 1; min-height: 20rem; } .panel.plein .scroll { max-height: none; flex: 1; }
    .panel.large { grid-column: span 2; } @media (max-width: 1100px) { .panel.large { grid-column: span 1; } }
    header { display: flex; align-items: baseline; gap: .6rem; } header h3 { margin: 0 0 .6rem; flex: 1; } header a { text-decoration: none; font-weight: 700; }
    .fil { display: flex; flex-wrap: wrap; align-items: center; gap: .4rem; margin: -.2rem 0 .5rem; font-size: .85rem; } .fil a { cursor: pointer; color: var(--blue); font-weight: 600; } .fil a.cur { color: #0b2545; cursor: default; }
    button.mini { padding: .15rem .6rem; font-size: .8rem; } tr.drillable { cursor: pointer; } tr.drillable:hover td { background: #f3f7ff; }
    .fond { position: fixed; inset: 0; background: #0b254566; z-index: 50; display: grid; place-items: center; padding: 1.5rem; }
    .modale { width: min(1200px, 100%); max-height: 90vh; display: flex; flex-direction: column; } .scroll.tall { max-height: none; flex: 1; overflow: auto; }
    .modale th { position: sticky; top: 0; background: #fff; white-space: nowrap; } .modale td { white-space: nowrap; }
    button.dim { padding: .1rem .6rem; font-size: .8rem; }
    .bascule { display: inline-flex; gap: 2px; } .bascule button { padding: .1rem .5rem; font-size: .85rem; }
    .modale.menu { width: min(640px, 100%); } .opts { display: flex; flex-wrap: wrap; gap: .5rem; }
    .chart { height: 17rem; } .scroll { max-height: 19rem; overflow: auto; }
    table { width: 100%; border-collapse: collapse; font-size: .88rem; } th, td { padding: .3rem .5rem; border-bottom: 1px solid #eef2f8; text-align: left; } th.n, td.n { text-align: right; font-variant-numeric: tabular-nums; }`,
})
export class Pilotage implements OnInit, OnDestroy {
  private readonly ds = inject(DeepSee);
  private readonly http = inject(HttpClient);
  private readonly router = inject(Router);
  protected readonly L = L; protected readonly vq = vq;
  protected readonly def = ONGLETS;
  protected readonly onglets: Onglet[] = ['ventes', 'stocks', 'jour', 'carte', 'question'];
  onglet = signal<Onglet>('ventes');
  donnees = signal<Record<string, Grille>>({});
  erreurs = signal<Record<string, string>>({});
  private timer?: ReturnType<typeof setInterval>;

  private readonly retour = inject(Retour);
  private readonly carte = viewChild(Carte);
  /** Page et taille de page du pop-up de détail (restaurées après un retour). */
  pageDetail = signal({ page: 0, taille: 25 });
  private detailCtx: { pid: string; extra?: Membre | Membre[] } | null = null;

  /** Mémorise l'écran (onglet, drill-down, bascules, pop-up de détail ouvert et sa page, carte) avant d'ouvrir une page IRIS. */
  memoriser(pop?: { page: number; taille: number }) {
    const c = this.carte(), d = this.onglet() === 'carte' ? null : this.detail();
    this.retour.memoriser(`Pilotage › ${ONGLETS[this.onglet()].titre}${c?.libelleContexte() ? ' › ' + c.libelleContexte() : ''}${d ? ' › ' + d.titre : ''}`, {
      pilotage: { onglet: this.onglet(), chemins: this.chemins(), modes: this.modes(), fenetre: this.fenetre(), detail: d && this.detailCtx ? { ...this.detailCtx, ...pop } : null },
      ...(c ? { carte: c.etat(pop) } : {}),
    });
  }

  ngOnInit() {
    this.retour.restaurerSiPrecedent('/pilotage');
    const e = this.retour.consommer<{ onglet: Onglet; chemins: Record<string, Etape[]>; modes: Record<string, 'graphique' | 'table'>; fenetre?: Fenetre | null; detail: { pid: string; extra?: Membre; page?: number; taille?: number } | null }>('pilotage');
    if (e) {
      this.onglet.set(e.onglet); this.chemins.set(e.chemins ?? {}); this.modes.set(e.modes ?? {}); this.fenetre.set(e.fenetre ?? null);
      const p = e.detail && Object.values(ONGLETS).flatMap(o => o.panneaux).find(x => x.id === e.detail!.pid);
      if (p) { this.voirDetail(p, e.detail!.extra); this.pageDetail.set({ page: e.detail!.page ?? 0, taille: e.detail!.taille ?? 25 }); }
    }
    for (const c of ['PharmaVentes', 'PharmaStocks']) this.ds.niveaux(c).subscribe(n => this.niv.update(m => ({ ...m, [c]: n })));
    this.charger(); this.timer = setInterval(() => this.charger(), 10000); }
  ngOnDestroy() { clearInterval(this.timer); }
  choisir(o: Onglet) { this.agrandi.set(null); this.onglet.set(o); this.charger(); }

  /** Chemin de drill-down de chaque panneau (vide = vue d'origine : pivot ou MDX du panneau). */
  chemins = signal<Record<string, Etape[]>>({});
  chemin(p: Panneau): Etape[] { return this.chemins()[p.id] ?? []; }
  /** Dimensions de chaque cube (Info/Filters) : fournissent les niveaux proposés au drill-down. */
  private readonly niv = signal<Record<string, Niveau[]>>({});
  /** Affichage de chaque panneau : graphique ou tableau de données. */
  modes = signal<Record<string, 'graphique' | 'table'>>({});
  mode(p: Panneau): 'graphique' | 'table' { return this.modes()[p.id] ?? (p.type === 'table' ? 'table' : 'graphique'); }
  basculer(p: Panneau) { this.modes.update(m => ({ ...m, [p.id]: this.mode(p) === 'table' ? 'graphique' : 'table' })); }
  typeGraphique(p: Panneau): 'bar' | 'line' | 'doughnut' { return p.type === 'table' ? 'bar' : p.type; }

  private charger() {
    const d = ONGLETS[this.onglet()];
    for (const k of d.kpis) this.lancer(k.id, this.ds.mdx(this.avecFenetre(k.mdx)));
    for (const p of d.panneaux) this.lancerPanneau(p);
  }
  private lancerPanneau(p: Panneau) {
    const c = this.chemin(p), dr = p.drill;
    const libre = this.axeLibre(p);
    if (dr && (c.length || libre)) this.lancer(p.id, this.ds.vue(dr.cube, dr.mesures, libre ?? c[c.length - 1].axe, c));
    else {
      const f = this.fenetre(), filtre = f && f.pid !== p.id ? [this.specFenetre(f)] : [];   // le graphique où la fenêtre est tracée reste complet
      this.lancer(p.id, p.pivot ? this.ds.pivot(p.pivot, [...(p.filtres ?? []), ...filtre]) : this.ds.mdx(f && f.pid !== p.id ? this.avecFenetre(p.mdx!) : p.mdx!));
    }
  }

  /** Fenêtre temporelle choisie à la souris sur un graphique : appliquée en filtre (plage de membres) aux autres panneaux et indicateurs. */
  fenetre = signal<Fenetre | null>(null);
  private specFenetre(f: Fenetre) { return `[${f.dim}].[${f.hier}].[${f.niveau}].&[${f.de}]:&[${f.a}]`; }
  private avecFenetre(mdx: string) { const f = this.fenetre(); return f && !mdx.includes('%FILTER') ? `${mdx} %FILTER ${this.specFenetre(f)}` : mdx; }
  plage(p: Panneau, r: { from: number; to: number }) {
    const l = this.lignes(p), a = l[r.from], b = l[r.to];
    if (!a?.cle || !b?.cle || !a.dim || !a.hier || !a.niveau || a.dim !== 'Date') return;
    this.fenetre.set({ pid: p.id, dim: a.dim, hier: a.hier, niveau: a.niveau, de: a.cle, a: b.cle, deLib: a.libelle, aLib: b.libelle, i0: r.from, i1: r.to });
    this.charger();
  }
  surbrillance(p: Panneau) { const f = this.fenetre(); return f && f.pid === p.id ? { from: f.i0, to: f.i1 } : null; }
  effacerFenetre() { this.fenetre.set(null); this.charger(); }
  /** Drill-down en cours : enregistre la vue affichée (axe, contexte, mesures) comme pivot structuré et l'ouvre dans l'Analyzer. */
  async analyzerDrill(p: Panneau) {
    const dr = p.drill; if (!dr) return;
    const c = this.chemin(p), ax = this.axeLibre(p) ?? c.at(-1)?.axe; if (!ax) return;
    const g = this.donnees()[p.id], par = new Map<string, Membre>(); for (const m of c) par.set(`${m.dim}.${m.hier}`, m);
    const filtres = [...par.values()].map(m => ({ spec: DeepSee.membre(m), key: `&[${m.cle}]`, text: m.nom }));
    const titre = `${p.titre}${c.length ? ' › ' + c.map(e => e.nom).join(' › ') : ''} › ${ax.caption}`;
    try {
      const res = await firstValueFrom(this.http.post<{ pivot: string }>('/pharma/api/pivot-mdx', { cube: dr.cube, titre, mesure: `[Measures].[${dr.mesures[0]}]`,
        mesures: dr.mesures.map((m, i) => ({ spec: `[Measures].[${m}]`, text: g?.colonnes[i] ?? m })), lignes: { spec: `[${ax.dim}].[${ax.hier}].[${ax.niveau}].Members` }, filtres }));
      this.memoriser();
      this.router.navigate(['/view'], { queryParams: vq(`${GATEWAY}/csp/healthshare/pharma/_DeepSee.UI.Analyzer.zen?PIVOT=${res.pivot}.pivot&$NAMESPACE=PHARMA`, 'Analyzer · ' + titre) });
    } catch (e) { this.erreurs.update(m => ({ ...m, [p.id]: String((e as Error)?.message ?? e) })); }
  }
  /** Panneaux dont la liste des API REST consommées est affichée. */
  apiOuvertes = signal<Set<string>>(new Set());
  basculerApi(p: Panneau) { this.apiOuvertes.update(s => { const n = new Set(s); n.has(p.id) ? n.delete(p.id) : n.add(p.id); return n; }); }
  /** API REST DeepSee consommées par un panneau : requête d'affichage (rafraîchie toutes les 10 s), dimensions du drill-down et lignes sources à la demande. */
  appels(p: Panneau): { methode: string; url: string; note: string; corps?: string }[] {
    const base = '/api/deepsee/v3/PHARMA', r: { methode: string; url: string; note: string; corps?: string }[] = [];
    const c = this.chemin(p), libre = this.axeLibre(p), dr = p.drill, f = this.fenetre();
    const json = (o: unknown) => JSON.stringify(o, null, 2);
    const fen = f && f.pid !== p.id;
    if (dr && (c.length || libre)) {
      const ax = libre ?? c[c.length - 1].axe;
      r.push({ methode: 'POST', url: `${base}/Data/MDXExecute`, note: L('vue drill-down (toutes les 10 s)', 'drill-down view (every 10 s)'), corps: json({ MDX: `SELECT {${dr.mesures.map(m => `[Measures].[${m}]`).join(',')}} ON 0, NON EMPTY [${ax.dim}].[${ax.hier}].[${ax.niveau}].Members ON 1 FROM [${dr.cube}]${DeepSee.contexte(c)}` }) });
    } else if (p.pivot) {
      r.push({ methode: 'POST', url: `${base}/Data/PivotExecute`, note: L('pivot enregistré (toutes les 10 s)', 'saved pivot (every 10 s)'), corps: json({ PIVOT: `Pharma/Pivots/${p.pivot}.pivot`, FILTERS: [...(p.filtres ?? []), ...(fen ? [this.specFenetre(f!)] : [])] }) });
    } else {
      r.push({ methode: 'POST', url: `${base}/Data/MDXExecute`, note: L('requête MDX (toutes les 10 s)', 'MDX query (every 10 s)'), corps: json({ MDX: fen ? this.avecFenetre(p.mdx!) : p.mdx }) });
    }
    if (dr) r.push({ methode: 'GET', url: `${base}/Info/Filters/${dr.cube}`, note: L('dimensions proposées au drill-down', 'dimensions offered for drill-down') });
    if (dr || p.ligneSource) {
      const cube = dr?.cube ?? p.ligneSource!.cube;
      r.push({ methode: 'POST', url: `${base}/Data/MDXDrillthrough`, note: L('lignes sources, à la demande (🔎 ou clic)', 'source rows, on demand (🔎 or click)'), corps: json({ MDX: `DRILLTHROUGH MAXROWS 10000 SELECT {[Measures].[${cube === 'PharmaStocks' ? 'Entrees' : 'CA'}]} ON 0 FROM [${cube}]${DeepSee.contexte([...(p.ligneSource?.contexte ?? []), ...c])}` }) });
    }
    return r;
  }
  private recharger(p: Panneau) { this.donnees.update(m => { const { [p.id]: _, ...r } = m; return r; }); this.lancerPanneau(p); }

  /** Dimension choisie librement pour un panneau (bouton ⤵) : remplace l'axe affiché, dans le contexte déjà filtré. */
  axesLibres = signal<Record<string, Niveau>>({});
  axeLibre(p: Panneau): Niveau | undefined { return this.axesLibres()[p.id]; }
  private effacerAxeLibre(p: Panneau) { this.axesLibres.update(m => { const { [p.id]: _, ...r } = m; return r; }); }
  menu = signal<{ p: Panneau; membre: Membre | null; options: Niveau[]; niveau: string } | null>(null);
  /** Bouton ⤵ : propose toutes les dimensions du cube (hors dimensions déjà filtrées) pour réafficher le panneau. */
  ouvrirDimensions(p: Panneau) {
    const dr = p.drill, tous = dr ? this.niv()[dr.cube] ?? [] : []; if (!dr) return;
    const filtrees = new Set(this.chemin(p).map(e => e.dim));
    this.menu.set({ p, membre: null, options: tous.filter(n => !filtrees.has(n.dim)), niveau: '' });
  }
  /** Clic sur un élément : propose les dimensions du cube pour le détailler (jamais les lignes sources d'emblée). */
  plonger(p: Panneau, i: number, toutes = false) {
    const dr = p.drill, l = this.lignes(p)[i], tous = dr ? this.niv()[dr.cube] ?? [] : [];
    if (!dr || !l?.cle || !l.niveau || !l.dim || !l.hier) return;
    const membre: Membre = { dim: l.dim, hier: l.hier, niveau: l.niveau, cle: l.cle, nom: l.libelle };
    const dejaFiltrees = new Set([...this.chemin(p).map(e => e.dim), l.dim]);
    const rang = tous.findIndex(n => n.dim === l.dim && n.hier === l.hier && n.niveau === l.niveau);
    // 1) hiérarchie de la dimension : on descend automatiquement au niveau suivant tant qu'il en existe un
    const suivant = tous.find((n, k) => n.dim === l.dim && n.hier === l.hier && k > rang);
    if (suivant && !toutes) { this.descendre(suivant, p, membre); return; }
    // 2) niveau le plus fin atteint : on propose les autres dimensions du cube (hors dimensions déjà filtrées)
    const options = toutes ? tous.filter(n => n.dim === l.dim ? n.hier === l.hier && tous.indexOf(n) > rang : !dejaFiltrees.has(n.dim)) : tous.filter(n => !dejaFiltrees.has(n.dim));   // clic droit : niveaux plus fins ET toutes les autres dimensions
    this.menu.set({ p, membre, options, niveau: tous[rang]?.caption ?? l.niveau });
  }
  /** Descend sur le niveau ``n`` dans le contexte du membre cliqué (choix du menu, ou niveau suivant de la hiérarchie). */
  descendre(n: Niveau, p?: Panneau, membre?: Membre) {
    const m = this.menu(), pp = p ?? m?.p, mm = membre ?? m?.membre; if (!pp) return;
    if (!mm) { this.axesLibres.update(a => ({ ...a, [pp.id]: n })); this.menu.set(null); this.recharger(pp); return; }   // bouton ⤵ : nouvel axe, même contexte
    this.effacerAxeLibre(pp);
    this.chemins.update(c => ({ ...c, [pp.id]: [...this.chemin(pp), { ...mm, axe: n }] }));
    this.menu.set(null); this.recharger(pp);
  }
  /** Drill-out : revient à n étapes du chemin (0 = vue d'origine). */
  remonter(p: Panneau, n: number) {
    this.effacerAxeLibre(p);
    this.chemins.update(m => ({ ...m, [p.id]: this.chemin(p).slice(0, n) }));
    this.recharger(p);
  }

  /** Panneau affiché en grand (plein écran) ; Échap ou le même bouton revient à la taille initiale. */
  agrandi = signal<string | null>(null);
  agrandir(p: Panneau) { this.agrandi.update(a => a === p.id ? null : p.id); }
  @HostListener('document:keydown.escape') echapAgrandi() { if (!this.detail() && !this.menu()) this.agrandi.set(null); }

  detail = signal<{ titre: string; cube: string; donnees?: Detail; erreur?: string } | null>(null);
  /** Détail à la demande : lignes sources du contexte (DRILLTHROUGH = requête SQL dans le contexte de la cellule MDX). */
  /** Clic sur une ligne d'un panneau « ligneSource » : lignes sources du contexte fixe + membre de la ligne. */
  ligneSource(p: Panneau, i: number) {
    const ls = p.ligneSource, l = this.lignes(p)[i]; if (!ls || !l) return;
    this.voirDetail(p, [...ls.contexte, { dim: ls.dim, hier: ls.hier, niveau: ls.niveau, cle: l.cle ?? l.libelle, nom: l.libelle }]);
  }
  voirDetail(p: Panneau, extra?: Membre | Membre[]) {
    const dr = p.drill ?? { cube: p.ligneSource!.cube }, filtres = [...this.chemin(p), ...(extra ? [extra].flat() : [])];
    this.menu.set(null); this.pageDetail.set({ page: 0, taille: 25 }); this.detailCtx = { pid: p.id, extra };
    this.detail.set({ titre: `${p.titre} › ${filtres.map(x => x.nom).join(' › ') || L('tout', 'all')}`, cube: dr.cube });
    this.ds.detail(dr.cube, filtres).subscribe({
      next: d => this.detail.update(x => x && { ...x, donnees: d }), error: er => this.detail.update(x => x && { ...x, erreur: String(er?.error?.Info?.Error?.ErrorMessage ?? er?.message ?? er) }) });
  }
  isNum(v: unknown) { return typeof v === 'number'; }
  sessionCol(cols: string[], j: number) { return /^session/i.test(cols[j] ?? ''); }
  trace(s: string | number) { return `${GATEWAY}/csp/healthshare/pharma/EnsPortal.VisualTrace.zen?SESSIONID=${s}&$NAMESPACE=PHARMA`; }
  private lancer(id: string, o: Observable<Grille>) {
    o.pipe(catchError(e => { this.erreurs.update(m => ({ ...m, [id]: String(e?.message ?? e) })); return of(null); }))
      .subscribe(g => { if (g) { this.donnees.update(m => ({ ...m, [id]: g })); this.erreurs.update(m => { const { [id]: _, ...r } = m; return r; }); } });
  }

  analyzer(pivot: string) { return `${GATEWAY}/csp/healthshare/pharma/_DeepSee.UI.Analyzer.zen?PIVOT=Pharma/Pivots/${pivot}.pivot&$NAMESPACE=PHARMA`; }
  nb(v: number | undefined) { return (v ?? 0).toLocaleString(LOCALE, { maximumFractionDigits: 2 }); }
  kpi(k: Kpi) { const v = this.donnees()[k.id]?.lignes[0]?.valeurs[k.col]; return v === undefined ? '…' : v.toLocaleString(LOCALE, { minimumFractionDigits: k.dec ?? 0, maximumFractionDigits: k.dec ?? 0 }) + (k.unite ?? ''); }
  indices(p: Panneau) { const g = this.donnees()[p.id]; return (this.chemin(p).length ? undefined : p.cols) ?? g?.colonnes.map((_, i) => i) ?? []; }
  colonnes(p: Panneau) { const g = this.donnees()[p.id]; return this.indices(p).map(i => g?.colonnes[i] ?? ''); }
  /** Lignes du panneau ; les histogrammes sont triés par ordre décroissant de la première série affichée (sauf axe temporel). */
  lignes(p: Panneau) {
    const l = [...(this.donnees()[p.id]?.lignes ?? [])], c = this.indices(p)[0] ?? 0;
    if (p.recentPremier) return l.reverse();   // lignes chronologiques : les plus récentes en premier
    return p.type === 'bar' && !p.chrono ? l.sort((a, b) => (b.valeurs[c] ?? 0) - (a.valeurs[c] ?? 0)) : l;
  }
  libelles(p: Panneau) { return this.lignes(p).map(l => l.libelle); }
  series(p: Panneau) { const g = this.donnees()[p.id], l = this.lignes(p); return this.indices(p).map(i => ({ label: g?.colonnes[i] ?? '', data: l.map(x => x.valeurs[i] ?? 0) })); }
}
