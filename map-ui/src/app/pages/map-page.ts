import { HttpClient } from '@angular/common/http';
import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, inject, signal } from '@angular/core';
import { forkJoin } from 'rxjs';
import { geoNaturalEarth1, geoPath } from 'd3-geo';
import { feature } from 'topojson-client';
import type { GeometryCollection, Topology } from 'topojson-specification';
import type { Feature, FeatureCollection } from 'geojson';
import { DeepSeeService } from '../deepsee/deepsee.service';
import { ChartView } from '../widgets/chart';
import { DataTable } from '../widgets/data-table';
import { colorAt, gradient } from '../widgets/colors';
import { Viewport } from '../widgets/viewport';

const CUBE = 'MeteoObservation';
const PAYS = '[Geographie].[H1].[Pays]';

/** Critères affichables : mesure du cube MeteoObservation, unité, échelle de couleurs. */
const MEASURES = [
  { id: 'TempMax', label: 'Température max moyenne', unit: '°C', diverging: true },
  { id: 'TempMin', label: 'Température min moyenne', unit: '°C', diverging: true },
  { id: 'TempMoy', label: 'Température moyenne', unit: '°C', diverging: true },
  { id: 'TempMaxRecord', label: 'Record de chaleur', unit: '°C', diverging: true },
  { id: 'TempMinRecord', label: 'Record de froid', unit: '°C', diverging: true },
  { id: 'PrecipitationsMoy', label: 'Précipitations moyennes par jour', unit: 'mm', diverging: false },
  { id: 'Vent', label: 'Vent moyen', unit: 'm/s', diverging: false },
  { id: 'Observations', label: "Nombre d'observations", unit: '', diverging: false },
];

/** Noms des pays du cube absents du fond de carte (Natural Earth) sous le même libellé. */
const ALIASES: Record<string, string> = { 'Korea, South': 'South Korea', 'Türkiye': 'Turkey' };

const FILTERS = [
  { key: 'year', label: 'Année', spec: '[Date].[H1].[Annee]' },
  { key: 'month', label: "Mois de l'année", spec: '[MoisAnnee].[H1].[MoisDeLAnnee]' },
  { key: 'source', label: 'Source', spec: '[Source].[H1].[Source]' },
] as const;
type FilterKey = (typeof FILTERS)[number]['key'];

const W = 960, H = 500;

@Component({
  selector: 'app-map-page',
  imports: [ChartView, DataTable],
  template: `
    <h1>Carte du monde</h1>
    <div class="bar">
      <label>Critère
        <select (change)="measureId.set($any($event.target).value)">
          @for (m of measures; track m.id) { <option [value]="m.id">{{ m.label }}{{ m.unit ? ' (' + m.unit + ')' : '' }}</option> }
        </select>
      </label>
      @for (f of filterDefs; track f.key) {
        <label>{{ f.label }}
          <select (change)="setFilter(f.key, $any($event.target).value)">
            <option value="" [selected]="!chosen()[f.key]">(tous)</option>
            @for (o of options()[f.key]; track o.value) { <option [value]="o.value" [selected]="o.value === chosen()[f.key]">{{ o.text }}</option> }
          </select>
        </label>
      }
      <button type="button" class="reset" [disabled]="!filtered()" (click)="reset()" title="Supprimer les filtres Année, Mois, Source et le pays choisi">Réinitialiser les filtres</button>
    </div>

    @if (data.error(); as e) { <p class="error">{{ e.message }}</p> }

    <div class="layout">
      <section class="map" (mouseleave)="tip.set(null)">
        <svg [attr.viewBox]="'0 0 ' + w + ' ' + h"
             (wheel)="vp.wheel($event)" (pointerdown)="vp.down($event)" (pointermove)="vp.move($event)" (pointerup)="vp.up()">
          <rect [attr.width]="w" [attr.height]="h" class="sea" (click)="selected.set(null)" />
          <g [attr.transform]="vp.transform">
            @for (c of countries(); track c.name) {
              <path [attr.d]="c.d" [attr.fill]="fill(c.name)" [class.sel]="c.name === selected()"
                    vector-effect="non-scaling-stroke"
                    (pointerenter)="hover($event, c.name)" (pointermove)="hover($event, c.name)"
                    (click)="pick(c.name)" />
            }
          </g>
        </svg>
        @if (tip(); as t) {
          <div class="tip" [style.left.px]="t.x + 12" [style.top.px]="t.y + 12">
            <b>{{ t.name }}</b><br>{{ t.text }}
          </div>
        }
        <div class="legend">
          <span>{{ fmt(domain()[0]) }}</span>
          <i [style.background]="gradient()"></i>
          <span>{{ fmt(domain()[1]) }} {{ measure().unit }}</span>
        </div>
        <div class="zoom"><button type="button" (click)="vp.zoomBy(1.5)">+</button><button type="button" (click)="vp.zoomBy(1 / 1.5)">−</button><button type="button" (click)="vp.reset()">⟲</button></div>
      </section>

      <aside>
        @if (selected(); as name) {
          <h2>{{ name }} <button type="button" (click)="selected.set(null)">×</button></h2>
          <p class="muted">{{ measure().label }} — {{ fmtValue(values().get(name)) }}</p>
          <h3>Cycle saisonnier</h3>
          @if (monthly.value(); as g) {
            <div class="chart"><app-chart [grid]="g" subtype="columnChart" /></div>
            <app-data-table class="tbl" [grid]="g" />
          }
          <h3>Évolution annuelle</h3>
          @if (yearly.value(); as g) {
            <div class="chart"><app-chart [grid]="g" subtype="lineChartMarkers" /></div>
            <app-data-table class="tbl" [grid]="g" />
          }
        } @else {
          <h2>Classement</h2>
          <ol>
            @for (r of ranking(); track r.name) {
              <li (click)="pick(r.name)"><span>{{ r.name }}</span><b>{{ fmtValue(r.value) }}</b></li>
            }
          </ol>
        }
      </aside>
    </div>`,
  styles: `
    .bar { display: flex; flex-wrap: wrap; gap: 1rem; margin-bottom: 1rem; }
    .bar label { display: grid; font-size: .8rem; gap: .15rem; }
    .bar select { min-width: 10rem; padding: .25rem; }
    .layout { display: grid; grid-template-columns: minmax(0, 1fr) 22rem; gap: 1rem; align-items: start; }
    .map { position: relative; background: #fff; border-radius: 6px; box-shadow: 0 1px 3px #0002; overflow: hidden; }
    svg { display: block; width: 100%; height: auto; cursor: grab; touch-action: none; user-select: none; }
    .sea { fill: #dbe9f4; }
    path { stroke: #fff; stroke-width: .5; cursor: pointer; }
    path:hover { stroke: #222; stroke-width: 1.2; }
    path.sel { stroke: #000; stroke-width: 2; }
    .tip { position: absolute; pointer-events: none; background: #fffe; border: 1px solid #0003; border-radius: 4px; padding: .3rem .5rem; font-size: .85rem; }
    .legend { position: absolute; left: .8rem; bottom: .8rem; display: flex; align-items: center; gap: .4rem; font-size: .75rem; background: #fffc; padding: .2rem .5rem; border-radius: 4px; }
    .legend i { width: 160px; height: 10px; border-radius: 2px; }
    .zoom { position: absolute; right: .6rem; top: .6rem; display: grid; gap: .2rem; }
    .zoom button { width: 1.8rem; height: 1.8rem; cursor: pointer; }
    aside { background: #fff; border-radius: 6px; box-shadow: 0 1px 3px #0002; padding: .8rem 1rem; max-height: 80vh; overflow: auto; }
    aside h2 { display: flex; justify-content: space-between; font-size: 1.1rem; }
    aside h3 { font-size: .9rem; margin: .8rem 0 .2rem; }
    aside h2 button { border: 0; background: none; font-size: 1.2rem; cursor: pointer; }
    .chart { height: 180px; }
    app-data-table.tbl { height: auto; max-height: 200px; }
    .reset { align-self: end; padding: .3rem .7rem; cursor: pointer; }
    ol { margin: 0; padding: 0; list-style: none; font-size: .85rem; }
    li { display: flex; justify-content: space-between; padding: .2rem .3rem; border-bottom: 1px solid #eee; cursor: pointer; }
    li:hover { background: #eef3f8; }`,
})
export class MapPage {
  private readonly api = inject(DeepSeeService);
  private readonly http = inject(HttpClient);

  protected readonly measures = MEASURES;
  protected readonly filterDefs = FILTERS;
  protected readonly w = W;
  protected readonly h = H;
  protected readonly measureId = signal(MEASURES[0].id);
  protected readonly measure = computed(() => MEASURES.find(m => m.id === this.measureId())!);
  protected readonly chosen = signal<Record<FilterKey, string>>({ year: '', month: '', source: '' });
  protected readonly selected = signal<string | null>(null);
  protected readonly tip = signal<{ name: string; text: string; x: number; y: number } | null>(null);
  protected readonly vp = new Viewport(W, H);

  // ----- valeurs possibles des filtres (Info/FilterMembers, indépendant des tableaux de bord)
  private readonly members = rxResource({
    stream: () => forkJoin(FILTERS.map(f => this.api.filterMembers(CUBE, f.spec))),
  });
  protected readonly options = computed(() => {
    const m = this.members.value() ?? [[], [], []];
    const out = {} as Record<FilterKey, { text: string; value: string }[]>;
    FILTERS.forEach((f, i) => {
      // « NOW » est un membre relatif de la dimension temporelle ; années les plus récentes d'abord
      const list = m[i].filter(x => x.text !== 'NOW').map(x => ({ text: String(x.text), value: x.value }));
      out[f.key] = f.key === 'year' ? list.reverse() : list;
    });
    return out;
  });

  protected readonly filtered = computed(() => Object.values(this.chosen()).some(v => v) || !!this.selected());
  /** Supprime tous les filtres (Année, Mois, Source), le pays choisi, et recadre la carte. */
  protected reset() {
    this.chosen.set({ year: '', month: '', source: '' });
    this.selected.set(null);
    this.vp.reset();
  }

  setFilter(key: FilterKey, value: string) { this.chosen.update(c => ({ ...c, [key]: value })); }

  /** Tranche MDX (WHERE) : filtres choisis, sauf ceux de la dimension portée en axe. */
  private slicer(extra: string[], exclude?: FilterKey) {
    const c = this.chosen();
    const parts = [...extra, ...FILTERS.filter(f => f.key !== exclude && c[f.key]).map(f => `${f.spec}.${c[f.key]}`)];
    return parts.length ? ` WHERE (${parts.join(',')})` : '';
  }

  // ----- requêtes MDX
  protected readonly data = rxResource({
    params: () => ({ m: this.measureId(), c: this.chosen() }),
    stream: ({ params }) => this.api.executeMdx(
      `SELECT [Measures].[${params.m}] ON 0, NON EMPTY ${PAYS}.Members ON 1 FROM [${CUBE}]${this.slicer([])}`),
  });

  protected readonly values = computed(() => {
    const out = new Map<string, number>();
    for (const r of this.data.value()?.rows ?? []) if (r.values[0] !== null) out.set(ALIASES[r.label] ?? r.label, r.values[0]);
    return out;
  });

  /** Classement : les plus froids en premier pour les critères de température minimale. */
  protected readonly ranking = computed(() => {
    const coldFirst = this.measureId() === 'TempMin' || this.measureId() === 'TempMinRecord';
    return [...this.values()].map(([name, value]) => ({ name, value }))
      .sort((a, b) => coldFirst ? a.value - b.value : b.value - a.value);
  });

  protected readonly monthly = rxResource({
    params: () => (this.selected() ? { name: this.selected()!, m: this.measureId(), c: this.chosen() } : undefined),
    stream: ({ params }) => this.api.executeMdx(
      `SELECT [Measures].[${params.m}] ON 0, NON EMPTY [MoisAnnee].[H1].[MoisDeLAnnee].Members ON 1 FROM [${CUBE}]${this.slicer([this.member(params.name)], 'month')}`),
  });
  protected readonly yearly = rxResource({
    params: () => (this.selected() ? { name: this.selected()!, m: this.measureId(), c: this.chosen() } : undefined),
    stream: ({ params }) => this.api.executeMdx(
      `SELECT [Measures].[${params.m}] ON 0, NON EMPTY [Date].[H1].[Annee].Members ON 1 FROM [${CUBE}]${this.slicer([this.member(params.name)], 'year')}`),
  });

  private member(mapName: string) {
    const real = Object.entries(ALIASES).find(([, v]) => v === mapName)?.[0] ?? mapName;
    return `${PAYS}.&[${real.replace(/]/g, ']]')}]`;
  }

  // ----- fond de carte (world-atlas, copié dans /geo/ par angular.json)
  private readonly topo = rxResource({ stream: () => this.http.get<Topology>('geo/countries-110m.json') });
  protected readonly countries = computed(() => {
    const t = this.topo.value();
    if (!t) return [];
    const fc = feature(t, t.objects['countries'] as GeometryCollection) as FeatureCollection;
    const features = fc.features.filter(f => f.properties?.['name'] !== 'Antarctica') as Feature[];
    const proj = geoNaturalEarth1().fitSize([W, H], { type: 'FeatureCollection', features });
    const path = geoPath(proj);
    return features.map(f => ({ name: f.properties!['name'] as string, d: path(f) ?? '' }));
  });

  // ----- couleurs
  protected readonly domain = computed<[number, number]>(() => {
    const v = [...this.values().values()];
    if (!v.length) return [0, 1];
    const lo = Math.min(...v), hi = Math.max(...v);
    if (this.measure().diverging) { const a = Math.max(Math.abs(lo), Math.abs(hi)); return [-a, a]; }
    return [lo, hi];
  });
  protected readonly gradient = computed(() => gradient(this.measure().diverging));

  protected fill(name: string) {
    const v = this.values().get(name);
    if (v === undefined) return '#e4e4e4';
    const [lo, hi] = this.domain();
    return colorAt(this.measure().diverging, hi === lo ? 0.5 : (v - lo) / (hi - lo));
  }
  protected fmt(v: number) { return Math.abs(v) >= 100 ? v.toFixed(0) : v.toFixed(1); }
  protected fmtValue(v: number | undefined) {
    return v === undefined ? 'pas de donnée' : `${this.fmt(v)} ${this.measure().unit}`.trim();
  }

  // ----- interactions
  protected pick(name: string) { if (!this.vp.dragging) this.selected.set(name); }

  protected hover(e: PointerEvent, name: string) {
    if (this.vp.dragging) { this.tip.set(null); return; }
    const host = (e.currentTarget as SVGElement).ownerSVGElement!.parentElement!.getBoundingClientRect();
    this.tip.set({ name, text: this.fmtValue(this.values().get(name)), x: e.clientX - host.left, y: e.clientY - host.top });
  }
}
