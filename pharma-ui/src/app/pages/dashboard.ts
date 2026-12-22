import { Component, OnDestroy, OnInit, computed, inject, signal } from '@angular/core';
import { Router, RouterLink } from '@angular/router';
import { vq } from './view';
import { Analytique, Api, Exploration, FiltreMdx, GATEWAY, ListingSource, Supervision } from '../api';
import { AuthService } from '../auth';
import { L, LOCALE } from '../i18n';
import { ChartCmp } from './chart';

type Cube = 'ventes' | 'stocks';

/** Niveaux de chaque dimension (hiérarchie) des cubes : sert au drill-down. */
const NIVEAUX: Record<string, string[]> = {
  'Date.H1': ['Annee', 'Mois', 'Jour'], 'Heure.H1': ['Heure', 'HeureMinute'], 'Produit.H1': ['ATC1', 'Molecule', 'Produit'], 'Laboratoire.H1': ['Laboratoire'],
  'Pharmacie.H1': ['Region', 'Departement', 'Pharmacie'], 'Groupement.H1': ['Groupement'], 'Canal.H1': ['Canal'], 'Statut.H1': ['Statut'],
  'Type.H1': ['Type'], 'Type.H2': ['Froid'], 'Entrepot.H1': ['Region', 'Entrepot'], 'TypeMvt.H1': ['Type'], 'Froid.H1': ['Froid'],
};
const DIM_CUBES: Record<Cube, string[]> = {
  ventes: ['Date.H1', 'Heure.H1', 'Produit.H1', 'Laboratoire.H1', 'Pharmacie.H1', 'Groupement.H1', 'Canal.H1', 'Statut.H1', 'Type.H1', 'Type.H2', 'Entrepot.H1'],
  stocks: ['Date.H1', 'Heure.H1', 'Produit.H1', 'Laboratoire.H1', 'Entrepot.H1', 'TypeMvt.H1', 'Froid.H1'],
};
const NOM_DIM: Record<string, string> = { Date: L('Période', 'Period'), Heure: L('Heure', 'Hour'), Produit: L('Produit', 'Product'), Laboratoire: L('Laboratoire', 'Lab'), Pharmacie: L('Pharmacie', 'Pharmacy'),
  Groupement: L('Groupement', 'Group'), Canal: L('Canal', 'Channel'), Statut: L('Statut', 'Status'), Type: L('Conservation', 'Storage'), Entrepot: L('Agence', 'Branch'), TypeMvt: L('Mouvement', 'Movement'), Froid: L('Conservation', 'Storage') };

interface Expl { cube: Cube; dim: string; hier?: string; niveaux: string[]; mesures: string[]; top?: number; naturel?: boolean; queue?: number; }
interface Serie { label: string; col: number; color?: string; }
interface PanelSpec { titre: string; type: 'bar' | 'line' | 'doughnut'; series: Serie[]; horizontal?: boolean; stacked?: boolean; large?: boolean; vide?: string;
  expl?: Expl; q?: string; pickFiltre?: { dim: string; hier: string; niveau: string }; lien?: string; }
interface KpiSpec { label: string; q?: string; expl?: { cube: Cube; mesures: string[] }; col?: number; libelle?: string; somme?: string[]; compte?: boolean; unite?: string; dec?: number; color: string; live?: boolean; lien?: string; sous?: { col: number; un: string; pl: string }; }
interface Profil { id: string; icone: string; titre: string; sous: string; kpis: KpiSpec[]; panels: PanelSpec[]; }

const BLEU = '#2f6fed', VERT = '#13a89e', AMBRE = '#f4a62a', ROSE = '#e0556b', VIOLET = '#7a5af8';
const MES_KPI = ['CA', 'Quantite', 'Lignes', 'Remise'];

const PROFILS: Profil[] = [
  {
    id: 'pharmacie', icone: '💊', titre: L('Pharmacien responsable', 'Pharmacist in charge'), sous: L('Mes commandes, mes alertes de stock et mes validations', 'My orders, stock alerts and approvals'),
    kpis: [
      { label: L('Commandes en cours', 'Orders in progress'), q: 'statuts', somme: ['Reçue', 'Préparée', 'Expédiée'], color: BLEU, live: true },
      { label: L('Livrées (24 h)', 'Delivered (24 h)'), q: 'statuts', libelle: 'Livrée', color: VERT },
      { label: L('À valider', 'To approve'), q: 'taches', libelle: 'VALIDATION COMMANDES', col: 0, color: ROSE, lien: '/worklist' },
      { label: L('CA en attente de validation', 'Revenue awaiting approval'), q: 'attente', col: 0, unite: ' €', sous: { col: 1, un: L('commande à valider', 'order to approve'), pl: L('commandes à valider', 'orders to approve') }, color: AMBRE, live: true, lien: '/worklist' },
      { label: L('Alertes de rupture', 'Stock-out alerts'), q: 'stocks-bas', compte: true, color: AMBRE },
    ],
    panels: [
      { titre: L('Produits commandés (boîtes) : classe › molécule › produit', 'Products ordered (boxes): class › molecule › product'), type: 'bar', horizontal: true, large: true,
        expl: { cube: 'ventes', dim: 'Produit', niveaux: ['ATC1', 'Molecule', 'Produit'], mesures: ['Quantite', 'CA'], top: 12 }, series: [{ label: L('Boîtes', 'Boxes'), col: 0 }] },
      { titre: L('Statut des commandes (24 h)', 'Order status (24 h)'), type: 'doughnut', q: 'statuts', pickFiltre: { dim: 'Statut', hier: 'H1', niveau: 'Statut' }, series: [{ label: 'n', col: 0 }] },
      { titre: L('Alertes de stock bas (stock / seuil)', 'Low stock alerts (stock / threshold)'), type: 'bar', horizontal: true, large: true, q: 'stocks-bas',
        vide: L('Aucune alerte : tous les stocks sont au-dessus de leur seuil', 'No alert: every stock is above its threshold'), series: [{ label: 'Stock', col: 0, color: ROSE }, { label: L('Seuil', 'Threshold'), col: 1, color: '#c7d1e0' }] },
      { titre: L('Commandes par canal (CA)', 'Orders by channel (revenue)'), type: 'doughnut', expl: { cube: 'ventes', dim: 'Canal', niveaux: ['Canal'], mesures: ['CA'] }, series: [{ label: 'CA', col: 0 }] },
    ],
  },
  {
    id: 'logistique', icone: '🚚', titre: L('Responsable logistique', 'Logistics manager'), sous: L('Pipeline des commandes, stocks et réapprovisionnements', 'Order pipeline, stock and replenishment'),
    kpis: [
      { label: L('Reçues', 'Received'), q: 'statuts', libelle: 'Reçue', color: BLEU, live: true },
      { label: L('Préparées', 'Prepared'), q: 'statuts', libelle: 'Préparée', color: VIOLET, live: true },
      { label: L('Expédiées', 'Shipped'), q: 'statuts', libelle: 'Expédiée', color: AMBRE, live: true },
      { label: L('Livrées (24 h)', 'Delivered (24 h)'), q: 'statuts', libelle: 'Livrée', color: VERT },
      { label: L('Alertes de rupture', 'Stock-out alerts'), q: 'stocks-bas', compte: true, color: ROSE },
    ],
    panels: [
      { titre: L('Pipeline des commandes (24 h)', 'Order pipeline (24 h)'), type: 'bar', q: 'statuts', pickFiltre: { dim: 'Statut', hier: 'H1', niveau: 'Statut' }, series: [{ label: 'n', col: 0, color: BLEU }] },
      { titre: L('Entrées et sorties par agence (boîtes) : région › agence', 'Receipts and issues by branch (boxes)'), type: 'bar', large: true,
        expl: { cube: 'stocks', dim: 'Entrepot', niveaux: ['Region', 'Entrepot'], mesures: ['Entrees', 'Sorties'] }, series: [{ label: L('Entrées', 'Receipts'), col: 0, color: VERT }, { label: L('Sorties', 'Issues'), col: 1, color: ROSE }] },
      { titre: L('Stocks sous seuil à réapprovisionner', 'Stocks to replenish'), type: 'bar', horizontal: true, large: true, q: 'stocks-bas', vide: L('Aucun stock sous son seuil', 'No stock below its threshold'),
        series: [{ label: 'Stock', col: 0, color: ROSE }, { label: L('Seuil', 'Threshold'), col: 1, color: '#c7d1e0' }] },
      { titre: L('Stock net par conservation', 'Net stock by storage'), type: 'doughnut', expl: { cube: 'stocks', dim: 'Froid', niveaux: ['Froid'], mesures: ['StockNet', 'Valeur'] }, series: [{ label: 'Stock', col: 0 }] },
      { titre: L('Charge par heure (lignes) : heure › minute', 'Load by hour (lines)'), type: 'bar', large: true,
        expl: { cube: 'ventes', dim: 'Heure', niveaux: ['Heure', 'HeureMinute'], mesures: ['Lignes'], naturel: true }, series: [{ label: L('Lignes', 'Lines'), col: 0, color: VIOLET }] },
      { titre: L('Valeur du stock par conservation (€)', 'Stock value by storage (€)'), type: 'bar', expl: { cube: 'stocks', dim: 'Froid', niveaux: ['Froid'], mesures: ['StockNet', 'Valeur'] }, series: [{ label: '€', col: 1, color: AMBRE }] },
    ],
  },
  {
    id: 'direction', icone: '🏛️', titre: L('Direction commerciale', 'Sales management'), sous: L('Performance commerciale et validations de direction', 'Commercial performance and management approvals'),
    kpis: [
      { label: L('Chiffre d\'affaires HT', 'Net revenue'), expl: { cube: 'ventes', mesures: MES_KPI }, col: 0, unite: ' €', color: BLEU },
      { label: L('Boîtes vendues', 'Boxes sold'), expl: { cube: 'ventes', mesures: MES_KPI }, col: 1, color: VERT },
      { label: L('Remise moyenne', 'Average discount'), expl: { cube: 'ventes', mesures: MES_KPI }, col: 3, unite: ' %', dec: 1, color: VIOLET },
      { label: L('Validations direction en attente', 'Management approvals pending'), q: 'taches', libelle: 'DIRECTION COMMERCIALE', col: 0, color: ROSE, live: true, lien: '/worklist' },
      { label: L('CA en attente de validation', 'Revenue awaiting approval'), q: 'attente', col: 0, unite: ' €', sous: { col: 1, un: L('commande à valider', 'order to approve'), pl: L('commandes à valider', 'orders to approve') }, color: AMBRE, live: true, lien: '/worklist' },
    ],
    panels: [
      { titre: L('CA HT par mois : mois › jour', 'Revenue by month'), type: 'line', large: true, expl: { cube: 'ventes', dim: 'Date', niveaux: ['Mois', 'Jour'], mesures: ['CA'], naturel: true, queue: 13 }, series: [{ label: 'CA HT (€)', col: 0 }] },
      { titre: L('CA par conservation', 'Revenue by storage'), type: 'doughnut', expl: { cube: 'ventes', dim: 'Type', hier: 'H2', niveaux: ['Froid'], mesures: ['CA'] }, series: [{ label: 'CA', col: 0 }] },
      { titre: L('CA par région : région › département › pharmacie', 'Revenue by region › department › pharmacy'), type: 'bar', horizontal: true, large: true,
        expl: { cube: 'ventes', dim: 'Pharmacie', niveaux: ['Region', 'Departement', 'Pharmacie'], mesures: ['CA'], top: 15 }, series: [{ label: 'CA HT (€)', col: 0, color: VERT }] },
      { titre: L('CA par canal', 'Revenue by channel'), type: 'doughnut', expl: { cube: 'ventes', dim: 'Canal', niveaux: ['Canal'], mesures: ['CA'] }, series: [{ label: 'CA', col: 0 }] },
      { titre: L('Top 8 laboratoires', 'Top 8 labs'), type: 'bar', horizontal: true, large: true, expl: { cube: 'ventes', dim: 'Laboratoire', niveaux: ['Laboratoire'], mesures: ['CA'], top: 8 }, series: [{ label: 'CA HT (€)', col: 0, color: AMBRE }] },
      { titre: L('Tâches de workflow par rôle', 'Workflow tasks by role'), type: 'bar', stacked: true, q: 'taches', lien: '/worklist', series: [{ label: L('En cours', 'Open'), col: 0, color: ROSE }, { label: L('Terminées', 'Done'), col: 1, color: VERT }] },
    ],
  },
  {
    id: 'global', icone: '📊', titre: L('Vue d\'ensemble', 'Overview'), sous: L('Ventes, stocks et activité en temps réel (administrateur)', 'Sales, stock and live activity (administrator)'),
    kpis: [
      { label: L('Chiffre d\'affaires HT', 'Net revenue'), expl: { cube: 'ventes', mesures: MES_KPI }, col: 0, unite: ' €', color: BLEU },
      { label: L('Boîtes vendues', 'Boxes sold'), expl: { cube: 'ventes', mesures: MES_KPI }, col: 1, color: VERT },
      { label: L('Lignes de commande', 'Order lines'), expl: { cube: 'ventes', mesures: MES_KPI }, col: 2, color: AMBRE },
      { label: L('Remise moyenne', 'Average discount'), expl: { cube: 'ventes', mesures: MES_KPI }, col: 3, unite: ' %', dec: 1, color: VIOLET },
      { label: L('Commandes simulées (direct)', 'Simulated orders (live)'), q: 'sup', color: ROSE, live: true },
    ],
    panels: [
      { titre: L('CA HT par mois : mois › jour', 'Revenue by month'), type: 'line', large: true, expl: { cube: 'ventes', dim: 'Date', niveaux: ['Mois', 'Jour'], mesures: ['CA'], naturel: true, queue: 13 }, series: [{ label: 'CA HT (€)', col: 0 }] },
      { titre: L('CA par canal', 'Revenue by channel'), type: 'doughnut', expl: { cube: 'ventes', dim: 'Canal', niveaux: ['Canal'], mesures: ['CA'] }, series: [{ label: 'CA', col: 0 }] },
      { titre: L('CA par classe thérapeutique › molécule › produit', 'Revenue by therapeutic class'), type: 'bar', horizontal: true, large: true,
        expl: { cube: 'ventes', dim: 'Produit', niveaux: ['ATC1', 'Molecule', 'Produit'], mesures: ['CA'], top: 15 }, series: [{ label: 'CA HT (€)', col: 0 }] },
      { titre: L('CA par agence', 'Revenue by branch'), type: 'bar', expl: { cube: 'ventes', dim: 'Entrepot', niveaux: ['Entrepot'], mesures: ['CA'] }, series: [{ label: 'CA HT (€)', col: 0, color: VERT }] },
      { titre: L('Entrées et sorties par agence (boîtes)', 'Receipts and issues by branch'), type: 'bar', large: true,
        expl: { cube: 'stocks', dim: 'Entrepot', niveaux: ['Region', 'Entrepot'], mesures: ['Entrees', 'Sorties'] }, series: [{ label: L('Entrées', 'Receipts'), col: 0, color: VERT }, { label: L('Sorties', 'Issues'), col: 1, color: ROSE }] },
      { titre: L('Activité des 14 derniers jours (lignes)', 'Last 14 days (lines)'), type: 'bar', expl: { cube: 'ventes', dim: 'Date', niveaux: ['Jour'], mesures: ['Lignes'], naturel: true, queue: 14 }, series: [{ label: L('Lignes', 'Lines'), col: 0, color: VIOLET }] },
    ],
  },
];
const cleNiveau = (f: { dim: string; hier: string }) => `${f.dim}.${f.hier}`;
const rang = (f: { dim: string; hier: string; niveau: string }) => (NIVEAUX[cleNiveau(f)] ?? []).indexOf(f.niveau);
/** Niveaux qui n'existent que dans un des deux cubes (région d'agence : cube des stocks seulement). */
const INVALIDES: Record<Cube, string[]> = { ventes: ['Entrepot.H1.Region'], stocks: [] };
const valide = (cube: Cube, f: { dim: string; hier: string; niveau: string }) => DIM_CUBES[cube].includes(cleNiveau(f)) && !INVALIDES[cube].includes(`${cleNiveau(f)}.${f.niveau}`);

const PAR_UTILISATEUR: Record<string, string> = { 'pharmacien.resp': 'pharmacie', 'logistique.resp': 'logistique', 'direction.co': 'direction' };

interface Filtre extends FiltreMdx { libelle: string; }

/** Tableaux de bord par profil avec drill-down sur les dimensions des cubes DeepSee : un clic sur un graphique filtre tous les autres composants et descend d'un niveau ;
 *  le listing des lignes des tables sources est synchronisé avec les sélections. */
@Component({
  selector: 'app-dashboard',
  imports: [ChartCmp, RouterLink],
  template: `
    <div class="head">
      <div><h1>{{ profil().icone }} {{ profil().titre }}</h1><p class="muted">{{ profil().sous }}</p></div>
      <div class="tabs">
        @for (p of profils; track p.id) { <button [class.sec]="p.id !== profilId()" (click)="choisir(p.id)" [title]="p.sous">{{ p.icone }} {{ p.titre }}</button> }
      </div>
    </div>

    <div class="filtres">
      <span class="muted">{{ filtres().length ? L('Sélection :', 'Selection:') : L('Cliquez sur un graphique pour filtrer et descendre d\\'un niveau (tous les composants et le listing suivent).', 'Click a chart to filter and drill down (all components and the listing follow).') }}</span>
      @for (f of filtres(); track f.dim + f.hier + f.niveau) {
        <span class="fchip"><b>{{ nomDim(f.dim) }}</b> › {{ f.libelle }} <button (click)="retirer(f)" [title]="L('Retirer (et les niveaux inférieurs)', 'Remove')">×</button></span>
      }
      @if (filtres().length) { <button class="sec petit" (click)="filtres.set([]); load()">{{ L('Tout réinitialiser', 'Reset all') }}</button> }
    </div>

    <div class="kpis">
      @for (k of vue().kpis; track k.label) {
        <div class="kpi" [class.live]="k.live" [class.lien]="k.lien" [style.--c]="k.color" (click)="k.lien && aller(k.lien)"><span>{{ k.label }}</span><b>{{ k.texte }}</b>@if (k.sousTexte) { <em>{{ k.sousTexte }}</em> }@if (k.lien) { <small>{{ L('Ouvrir la liste ›', 'Open the list ›') }}</small> }</div>
      }
    </div>

    <div class="grid">
      @for (p of vue().panels; track p.titre) {
        <div class="panel" [class.w2]="p.large" [class.empty]="p.vide"><h3>{{ p.titre }}@if (p.niveauLibelle) { <span class="niv">{{ p.niveauLibelle }}</span> }</h3>
          @if (p.fil.length) {
            <div class="fil"><button class="out" (click)="remonter(p)" [title]="L('Drill-out : remonter d un niveau', 'Drill out: up one level')">↑</button>
              <a (click)="racine(p)">{{ L('Tout', 'All') }}</a>
              @for (f of p.fil; track f.niveau; let i = $index) { › <a (click)="allerA(p, i)" [class.cur]="i === p.fil.length - 1">{{ f.libelle }}</a> }
            </div>
          }
          @if (p.vide) { <p class="vide">✔ {{ p.vide }}</p> }
          @else { <div class="ch"><app-chart [type]="p.type" [horizontal]="!!p.horizontal" [stacked]="!!p.stacked" [labels]="p.labels" [datasets]="p.datasets" [selected]="p.selection" (pick)="cliquer(p, $event)" /></div> }
        </div>
      }
    </div>

    <div class="panel listing">
      <div class="lhead"><h3>🗂️ {{ L('Lignes des tables sources', 'Source table rows') }}</h3>
        <div class="tabs"><button [class.sec]="cubeListing() !== 'ventes'" (click)="setCube('ventes')">{{ L('Lignes de commande', 'Order lines') }}</button>
          <button [class.sec]="cubeListing() !== 'stocks'" (click)="setCube('stocks')">{{ L('Mouvements de stock', 'Stock movements') }}</button></div></div>
      @if (listing(); as l) {
        <p class="muted">{{ L('Les', 'The') }} {{ l.lignes.length }} {{ L('lignes les plus récentes', 'most recent rows') }}@if (l.total !== '') { {{ L('sur', 'of') }} {{ fmt(+l.total, 0) }} }
          {{ filtresCube().length ? L('pour la sélection :', 'for the selection:') : L('(aucune sélection)', '(no selection)') }}
          @for (f of filtresCube(); track f.dim + f.niveau) { <span class="fchip mini">{{ f.libelle }}</span> }</p>
        <div class="scroll"><table><thead><tr>@for (c of l.colonnes; track c) { <th>{{ c }}</th> }</tr></thead>
          <tbody>@for (r of l.lignes; track $index) { <tr>@for (v of r; track $index) { <td>@if ($index === sessionCol(l) && +v > 0) { <a [routerLink]="['/view']" [queryParams]="vq(traceUrl(v), 'Visual Trace')" [title]="L('Ouvrir dans Visual Trace', 'Open in Visual Trace')">🔍 {{ v }}</a> } @else { {{ v }} }</td> }</tr> }</tbody></table></div>
      }
    </div>
    <p class="muted foot">{{ L('Source : cubes DeepSee PharmaVentes et PharmaStocks (requêtes MDX et listings), tables opérationnelles · actualisation toutes les 5 s', 'Source: DeepSee cubes PharmaVentes and PharmaStocks (MDX and listings), operational tables · refreshes every 5 s') }}</p>`,
  styles: `
    .head { display: flex; justify-content: space-between; align-items: end; gap: 1rem; margin-bottom: .8rem; flex-wrap: wrap; } .head h1 { margin: 0; } .head p { margin: .2rem 0 0; }
    .tabs { display: flex; gap: .4rem; flex-wrap: wrap; }
    .filtres { display: flex; gap: .5rem; flex-wrap: wrap; align-items: center; margin-bottom: .8rem; min-height: 2rem; font-size: .88rem; }
    .fchip { background: #0b2545; color: #fff; border-radius: 20px; padding: .25rem .4rem .25rem .8rem; font-size: .82rem; } .fchip b { opacity: .7; font-weight: 600; }
    .fchip button { background: #ffffff33; padding: 0 .45rem; margin-left: .3rem; border-radius: 50%; line-height: 1.2rem; } .fchip.mini { padding: .1rem .6rem; font-size: .75rem; margin-left: .3rem; }
    .petit { padding: .25rem .7rem; font-size: .8rem; }
    .kpis { display: grid; grid-template-columns: repeat(auto-fit, minmax(13rem, 1fr)); gap: 1rem; margin-bottom: 1rem; }
    .kpi { background: #fff; border-radius: 14px; padding: 1rem 1.2rem; box-shadow: 0 2px 10px #0b254514; border-left: 5px solid var(--c); display: grid; gap: .2rem; }
    .kpi.lien { cursor: pointer; } .kpi.lien:hover { box-shadow: 0 4px 18px #0b254533; } .kpi small { color: var(--blue); font-weight: 600; }
    .kpi em { font-style: normal; color: #5b6b82; font-size: .85rem; }
    .kpi span { color: #5b6b82; font-size: .8rem; font-weight: 600; text-transform: uppercase; letter-spacing: .04em; } .kpi b { font-size: 1.7rem; font-variant-numeric: tabular-nums; color: #0b2545; }
    .kpi.live b:after { content: ' ●'; color: #36b37e; font-size: .8rem; animation: p 1.6s infinite; } @keyframes p { 50% { opacity: .2; } }
    .grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 1rem; margin-bottom: 1rem; } .w2 { grid-column: span 2; }
    .ch { height: 280px; } .panel h3 { font-size: .95rem; margin-bottom: .6rem; } .niv { margin-left: .6rem; font-size: .7rem; background: #e5edff; color: var(--blue); border-radius: 12px; padding: .1rem .5rem; font-weight: 600; }
    .fil { font-size: .82rem; margin: -.2rem 0 .5rem; color: #5b6b82; } .fil a { cursor: pointer; color: var(--blue); font-weight: 600; } .fil a.cur { color: #0b2545; }
    .out { padding: 0 .5rem; margin-right: .4rem; font-size: .9rem; border-radius: 6px; background: #e5edff; color: var(--blue); }
    .foot { text-align: right; font-size: .8rem; }
    .vide { color: #0f7d74; background: #dff5f2; border-radius: 10px; padding: 1.2rem; margin: 0; } .panel.empty { align-self: start; }
    .lhead { display: flex; justify-content: space-between; align-items: center; gap: 1rem; flex-wrap: wrap; }
    .scroll { max-height: 380px; overflow: auto; border: 1px solid #e6ebf3; border-radius: 10px; } .scroll thead th { position: sticky; top: 0; background: #f2f5fa; font-size: .8rem; white-space: nowrap; } .scroll td { font-size: .85rem; white-space: nowrap; }
    @media (max-width: 1100px) { .grid { grid-template-columns: 1fr; } .w2 { grid-column: auto; } }`,
})
export class Dashboard implements OnInit, OnDestroy {
  private readonly api = inject(Api);
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  protected readonly L = L;
  protected readonly profils = PROFILS;
  profilId = signal(PAR_UTILISATEUR[this.auth.user() ?? ''] ?? 'global');
  profil = computed(() => PROFILS.find(p => p.id === this.profilId()) ?? PROFILS[3]);
  filtres = signal<Filtre[]>([]);
  cubeListing = signal<Cube>('ventes');
  listing = signal<ListingSource | null>(null);
  sql = signal<Record<string, Analytique>>({});
  expl = signal<Record<string, Exploration>>({});
  sup = signal<Supervision | null>(null);
  private timer?: ReturnType<typeof setInterval>;

  /** Filtres applicables à un cube (un seul par dimension : le plus profond). */
  private filtresDe(cube: Cube, sauf?: string): FiltreMdx[] {
    const parDim = new Map<string, Filtre>();
    for (const f of this.filtres()) {
      if (!valide(cube, f) || cleNiveau(f) === sauf) continue;
      const e = parDim.get(cleNiveau(f));
      if (!e || rang(f) > rang(e)) parDim.set(cleNiveau(f), f);
    }
    return [...parDim.values()].map(f => ({ dim: f.dim, hier: f.hier, niveau: f.niveau, cle: f.cle }));
  }
  filtresCube = computed(() => this.filtres().filter(f => valide(this.cubeListing(), f)));
  nomDim = (d: string) => NOM_DIM[d] ?? d;

  /** Niveau affiché par un panneau selon les sélections : (index du niveau, filtre parent à envoyer, libellé sélectionné). */
  private niveauDe(e: Expl) {
    const cle = `${e.dim}.${e.hier ?? 'H1'}`;
    const propres = this.filtres().filter(f => cleNiveau(f) === cle && e.niveaux.includes(f.niveau));
    let j = -1;
    for (const f of propres) j = Math.max(j, e.niveaux.indexOf(f.niveau));
    const feuille = j === e.niveaux.length - 1;
    const d = j < 0 ? 0 : feuille ? j : j + 1;
    const parent = propres.find(f => e.niveaux.indexOf(f.niveau) === d - 1);
    const sel = feuille ? propres.find(f => e.niveaux.indexOf(f.niveau) === j)?.libelle ?? '' : '';
    return { d, cle, parent, sel };
  }

  vue = computed(() => {
    const p = this.profil(), s = this.sql(), x = this.expl();
    return {
      kpis: p.kpis.map(k => ({ ...k, texte: this.fmt(this.valeur(k, s, x), k.dec ?? 0) + (k.unite ?? ''), sousTexte: k.sous ? this.sousTexte(k, s) : '' })),
      panels: p.panels.map(sp => {
        let lignes: { libelle: string; cle?: string; valeurs: number[] }[] = [], niveauLibelle = '', selection = '', fil: Filtre[] = [];
        if (sp.expl) {
          lignes = x[this.cleReq(sp)]?.lignes ?? [];
          const n = this.niveauDe(sp.expl);
          niveauLibelle = n.d > 0 || this.filtres().length ? sp.expl.niveaux[n.d] : '';
          selection = n.sel;
          fil = this.filtres().filter(f => cleNiveau(f) === `${sp.expl!.dim}.${sp.expl!.hier ?? 'H1'}` && sp.expl!.niveaux.includes(f.niveau)).sort((a, b) => rang(a) - rang(b));
        } else if (sp.q) {
          lignes = s[sp.q]?.lignes ?? [];
          const f = this.filtres().find(f => sp.pickFiltre && f.dim === sp.pickFiltre.dim);
          selection = f?.libelle ?? '';
          if (f) fil = [f];
        }
        // tous les graphiques en barres (et secteurs) sont triés par valeur décroissante, sauf les axes temporels (jours, heures) qui restent chronologiques
        if (sp.type !== 'line' && !sp.expl?.naturel) {
          const poids = (l: { valeurs: number[] }) => sp.stacked ? sp.series.reduce((s, x) => s + (l.valeurs[x.col] ?? 0), 0) : (l.valeurs[sp.series[0].col] ?? 0);
          lignes = [...lignes].sort((a, b) => poids(b) - poids(a));
        }
        return { ...sp, vide: sp.vide && sp.q && s[sp.q] && lignes.length === 0 ? sp.vide : '', labels: lignes.map(l => l.libelle), niveauLibelle, selection, fil,
                 datasets: sp.series.map(se => ({ label: se.label, color: se.color, data: lignes.map(l => l.valeurs[se.col] ?? 0) })), lignes };
      }),
    };
  });

  ngOnInit() { this.load(); this.timer = setInterval(() => this.load(), 5000); }
  ngOnDestroy() { clearInterval(this.timer); }
  choisir(id: string) { this.profilId.set(id); this.filtres.set([]); this.load(); }
  aller(url: string) { this.router.navigateByUrl(url); }
  /** Visual Trace de la session d'une ligne du listing (colonne « Session trace » : listing du cube des ventes). */
  protected readonly vq = vq;
  traceUrl(session: string | number) { return `${GATEWAY}/csp/healthshare/pharma/EnsPortal.VisualTrace.zen?SESSIONID=${session}&$NAMESPACE=PHARMA`; }
  sessionCol(l: ListingSource) { return l.colonnes.findIndex(c => /^session/i.test(c)); }
  setCube(c: Cube) { this.cubeListing.set(c); this.load(); }
  fmt(v: number, d: number) { return v.toLocaleString(LOCALE, { minimumFractionDigits: d, maximumFractionDigits: d }); }

  private cleReq(sp: PanelSpec) { return sp.titre; }
  private cleKpi(k: KpiSpec) { return 'kpi:' + k.expl!.cube + ':' + k.expl!.mesures.join(','); }

  /** Un clic sur un élément filtre tous les composants et fait descendre le panneau d'un niveau ; un second clic sur l'élément sélectionné le retire. */
  cliquer(p: { titre: string; expl?: Expl; q?: string; pickFiltre?: { dim: string; hier: string; niveau: string }; lien?: string; lignes: { libelle: string; cle?: string }[] }, i: number) {
    const m = p.lignes[i]; if (!m) return;
    if (p.expl) {
      const n = this.niveauDe(p.expl), niveau = p.expl.niveaux[n.d], hier = p.expl.hier ?? 'H1';
      const existant = this.filtres().find(f => f.dim === p.expl!.dim && f.hier === hier && f.niveau === niveau && f.cle === m.cle);
      if (existant) { this.retirer(existant); return; }
      this.ajouter({ dim: p.expl.dim, hier, niveau, cle: m.cle ?? m.libelle, libelle: m.libelle });
    } else if (p.pickFiltre) {
      const existant = this.filtres().find(f => f.dim === p.pickFiltre!.dim && f.cle === m.libelle);
      if (existant) { this.retirer(existant); return; }
      this.ajouter({ ...p.pickFiltre, cle: m.libelle, libelle: m.libelle });
    } else if (p.lien) this.aller(p.lien);
  }
  /** Drill-out : un niveau plus haut, ou directement à la racine / à un niveau précis du fil d'Ariane du panneau. */
  remonter(p: { fil: Filtre[] }) { const f = p.fil[p.fil.length - 1]; if (f) this.retirer(f); }
  racine(p: { fil: Filtre[] }) { if (p.fil[0]) this.retirer(p.fil[0]); }
  allerA(p: { fil: Filtre[] }, i: number) { const f = p.fil[i + 1]; if (f) this.retirer(f); }
  private ajouter(f: Filtre) {
    this.filtres.update(l => [...l.filter(x => !(cleNiveau(x) === cleNiveau(f) && rang(x) >= rang(f))), f]);
    this.load();
  }
  retirer(f: Filtre) {
    this.filtres.update(l => l.filter(x => !(cleNiveau(x) === cleNiveau(f) && rang(x) >= rang(f))));
    this.load();
  }

  load() {
    const p = this.profil();
    for (const q of new Set([...p.kpis.map(k => k.q), ...p.panels.map(x => x.q)].filter((x): x is string => !!x))) {
      if (q === 'sup') this.api.supervision().subscribe(s => this.sup.set(s));
      else this.api.analytics(q).subscribe(r => this.sql.update(d => ({ ...d, [q]: r })));
    }
    for (const k of p.kpis) if (k.expl) {
      this.api.explorer({ cube: k.expl.cube, mesures: k.expl.mesures, filtres: this.filtresDe(k.expl.cube) }).subscribe(r => this.expl.update(d => ({ ...d, [this.cleKpi(k)]: r })));
    }
    for (const sp of p.panels) if (sp.expl) {
      const e = sp.expl, n = this.niveauDe(e);
      const filtres = this.filtresDe(e.cube, n.cle);
      if (n.parent && valide(e.cube, n.parent)) filtres.push({ dim: n.parent.dim, hier: n.parent.hier, niveau: n.parent.niveau, cle: n.parent.cle });
      this.api.explorer({ cube: e.cube, dim: e.dim, hier: e.hier ?? 'H1', niveau: e.niveaux[n.d], mesures: e.mesures, filtres, top: e.top, tri: e.naturel ? 'naturel' : 'valeur', queue: n.d === 0 ? e.queue : undefined })
        .subscribe(r => this.expl.update(d => ({ ...d, [this.cleReq(sp)]: r })));
    }
    this.api.listing(this.cubeListing(), this.filtresDe(this.cubeListing()), 100).subscribe(l => this.listing.set(l));
  }

  /** Ligne d'explication sous un indicateur (ex. « 9 commandes à valider »). */
  private sousTexte(k: KpiSpec, s: Record<string, Analytique>): string {
    const n = s[k.q!]?.lignes[0]?.valeurs[k.sous!.col] ?? 0;
    return `${this.fmt(n, 0)} ${n > 1 ? k.sous!.pl : k.sous!.un}`;
  }

  private valeur(k: KpiSpec, s: Record<string, Analytique>, x: Record<string, Exploration>): number {
    if (k.q === 'sup') return this.sup()?.commandes ?? 0;
    if (k.expl) return x[this.cleKpi(k)]?.lignes[0]?.valeurs[k.col ?? 0] ?? 0;
    const r = k.q ? s[k.q] : undefined; if (!r) return 0;
    if (k.compte) return r.lignes.length;
    if (k.somme) return r.lignes.filter(l => k.somme!.includes(l.libelle)).reduce((t, l) => t + (l.valeurs[k.col ?? 0] ?? 0), 0);
    if (k.libelle) return r.lignes.find(l => l.libelle.toUpperCase() === k.libelle!.toUpperCase())?.valeurs[k.col ?? 0] ?? 0;
    return r.lignes[0]?.valeurs[k.col ?? 0] ?? 0;
  }
}
