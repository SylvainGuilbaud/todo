import { HttpClient } from '@angular/common/http';
import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, effect, inject, linkedSignal, signal, untracked } from '@angular/core';
import { geoConicConformal, geoPath } from 'd3-geo';
import type { Feature, FeatureCollection } from 'geojson';
import { catchError, forkJoin, map, of } from 'rxjs';
import { Grid } from '../deepsee/deepsee.models';
import { DeepSeeService } from '../deepsee/deepsee.service';
import { ChartView } from '../widgets/chart';
import { DataTable } from '../widgets/data-table';
import { colorAt, gradient } from '../widgets/colors';
import { Viewport } from '../widgets/viewport';

const OBS = 'MeteoObservation';
const TEMP = 'MeteoTemperature';
const FRANCE = '[Geographie].[H1].[Pays].&[France]';
const VILLE = '[Geographie].[H1].[Ville]';
const JOUR = '[Date].[H1].[Jour]';

/**
 * Critères : `forecast` = disponible aussi en prévision (le cube MeteoTemperature ne porte que des températures) ;
 * `ascending` = classement du plus faible au plus fort (température min : les villes les plus froides d'abord) ;
 * `calc` = membre calculé MDX (sinon mesure du cube) ; `diverging` = échelle bleu → rouge, sinon dégradé de bleus.
 */
const MEASURES = [
  { id: 'TempMax', label: 'Température max', unit: '°C', diverging: true, forecast: true, ascending: false, calc: '' },
  { id: 'TempMin', label: 'Température min', unit: '°C', diverging: true, forecast: true, ascending: true, calc: '' },
  { id: 'TempMoy', label: 'Température moyenne', unit: '°C', diverging: true, forecast: true, ascending: false, calc: '' },
  { id: 'Amplitude', label: 'Amplitude thermique (max − min)', unit: '°C', diverging: false, forecast: true, ascending: false, calc: '[Measures].[TempMax]-[Measures].[TempMin]' },
  { id: 'PrecipitationsMoy', label: 'Précipitations', unit: 'mm', diverging: false, forecast: false, ascending: false, calc: '' },
  { id: 'Vent', label: 'Vent moyen', unit: 'm/s', diverging: false, forecast: false, ascending: false, calc: '' },
];
type Measure = (typeof MEASURES)[number];

/** Requête « une valeur par ville » : mesure ou membre calculé (WITH MEMBER) sur l'axe 0. */
function perCity(m: Measure, cube: string, slicer: string) {
  const w = m.calc ? `WITH MEMBER [Measures].[${m.id}] AS '${m.calc}' ` : '';
  return `${w}SELECT [Measures].[${m.id}] ON 0, NON EMPTY ${VILLE}.Members ON 1 FROM [${cube}] WHERE (${slicer})`;
}

const NONE = 'Non renseigné';
/** Comparaison de noms de départements : sans accents ni casse, apostrophes unifiées. */
const norm = (s: string) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const byName = (a: string, b: string) => a.localeCompare(b, 'fr');

const W = 760, H = 760;

interface Day { key: string; obs: number; forecast: boolean; }
interface Point { name: string; x: number; y: number; obs?: number; fc?: number; }

/** $H (jours depuis 1840-12-31) -> date : 47117 = 1970-01-01. */
const dayLabel = (key: string) =>
  new Date((Number(key) - 47117) * 86400000).toLocaleDateString('fr-FR', { weekday: 'short', day: 'numeric', month: 'short', timeZone: 'UTC' });
const esc = (s: string) => s.replace(/]/g, ']]');
const cityMember = (name: string) => `${VILLE}.&[${esc(name)}]`;

@Component({
  selector: 'app-france-page',
  imports: [ChartView, DataTable],
  template: `
    <h1>France : observations et prévisions</h1>
    <div class="bar">
      <label>Critère
        <select (change)="measureId.set($any($event.target).value)">
          @for (m of measures; track m.id) { <option [value]="m.id" [selected]="m.id === measureId()">{{ m.label }} ({{ m.unit }}){{ m.forecast ? '' : ' – observations' }}</option> }
        </select>
      </label>
      <label>Région
        <select (change)="setRegion($any($event.target).value)">
          <option value="">(toutes)</option>
          @for (r of regions(); track r) { <option [value]="r" [selected]="r === region()">{{ r }}</option> }
        </select>
      </label>
      <label>Département
        <select (change)="setDept($any($event.target).value)">
          <option value="">(tous)</option>
          @for (d of departmentOptions(); track d) { <option [value]="d" [selected]="d === dept()">{{ d }}</option> }
        </select>
      </label>
      <label>Ville
        <select (change)="chooseCity($any($event.target).value)">
          <option value="">(toutes)</option>
          @for (c of cityOptions(); track c) { <option [value]="c" [selected]="c === selected()">{{ c }}</option> }
        </select>
      </label>
      <label>Jour
        <select (change)="day.set($any($event.target).value)">
          @for (d of days.value() ?? []; track d.key) {
            <option [value]="d.key" [selected]="d.key === day()">{{ label(d.key) }}{{ d.obs ? '' : ' (prévision)' }}</option>
          }
        </select>
      </label>
      <label class="check"><input type="checkbox" [checked]="showObs()" (change)="showObs.set($any($event.target).checked)"> Observations</label>
      <button type="button" class="reset" [disabled]="!filtered()" (click)="reset()" title="Supprimer les filtres région, département et ville">Réinitialiser les filtres</button>
      <label class="check" [title]="measure().forecast ? '' : 'Les prévisions ne portent que sur les températures'"><input type="checkbox" [checked]="fcOn()" [disabled]="!measure().forecast" (change)="showFc.set($any($event.target).checked)"> Prévisions</label>
    </div>

    @for (e of errors(); track e) { <p class="error">{{ e }}</p> }

    <div class="layout">
      <section class="map" (mouseleave)="tip.set(null)">
        <svg [attr.viewBox]="'0 0 ' + w + ' ' + h"
             (wheel)="vp.wheel($event)" (pointerdown)="vp.down($event)" (pointermove)="vp.move($event)" (pointerup)="vp.up()">
          <rect [attr.width]="w" [attr.height]="h" class="sea" (click)="selected.set(null)" />
          <g [attr.transform]="vp.transform">
            @for (d of departments(); track d.code) { <path class="dep" [class.hl]="highlighted().has(d.key)" [attr.d]="d.d" vector-effect="non-scaling-stroke" /> }
            @for (p of points(); track p.name) {
              <g class="city" [class.sel]="p.name === selected()" (pointerenter)="hover($event, p)" (pointermove)="hover($event, p)" (click)="pick(p.name)">
                <circle [attr.cx]="p.x" [attr.cy]="p.y" [attr.r]="14 / k()" fill="transparent" />
                @if (fcOn() && p.fc !== undefined) {
                  <circle [attr.cx]="p.x" [attr.cy]="p.y" [attr.r]="6.5 / k()" fill="none" [attr.stroke]="fill(p.fc)" stroke-width="3.5" vector-effect="non-scaling-stroke" />
                }
                @if (showObs() && p.obs !== undefined) {
                  <circle [attr.cx]="p.x" [attr.cy]="p.y" [attr.r]="3.6 / k()" [attr.fill]="fill(p.obs)" stroke="#fff" stroke-width="1" vector-effect="non-scaling-stroke" />
                }
                @if ((!fcOn() || p.fc === undefined) && (!showObs() || p.obs === undefined)) {
                  <circle [attr.cx]="p.x" [attr.cy]="p.y" [attr.r]="1.8 / k()" fill="#999" />
                }
              </g>
            }
          </g>
        </svg>
        @if (tip(); as t) {
          <div class="tip" [style.left.px]="t.x + 12" [style.top.px]="t.y + 12">
            <b>{{ t.p.name }}</b><br>
            Observation : {{ val(t.p.obs) }}@if (measure().forecast) { <br>Prévision : {{ val(t.p.fc) }} }
          </div>
        }
        <div class="legend">
          <span>{{ fmt(domain()[0]) }}</span><i [style.background]="grad()"></i><span>{{ fmt(domain()[1]) }} {{ measure().unit }}</span>
          <span class="keys">● observation@if (measure().forecast) { &nbsp; ◯ prévision }</span>
        </div>
        <div class="zoom"><button type="button" (click)="vp.zoomBy(1.5)">+</button><button type="button" (click)="vp.zoomBy(1 / 1.5)">−</button><button type="button" (click)="vp.reset()">⟲</button></div>
      </section>

      <aside>
        @if (selected(); as name) {
          <h2>{{ name }} <button type="button" (click)="selected.set(null)">×</button></h2>
          <h3>{{ measureLabel() }} : {{ measure().forecast ? 'observations et prévisions' : 'observations' }}</h3>
          @if (history.value(); as g) {
            <div class="chart"><app-chart [grid]="g" [subtype]="measure().forecast ? 'lineChartMarkers' : 'columnChart'" /></div>
            <h3>Valeurs ({{ measure().unit }})</h3>
            <app-data-table class="tbl" [grid]="{ ...g, rows: g.rows.slice().reverse() }" />
          }
        } @else {
          <h2>{{ label(day()) }}</h2>
          <p class="muted">{{ nObs() }} villes observées{{ measure().forecast ? ' · ' + nFc() + ' villes prévues' : '' }}{{ region() || dept() ? ' (sélection)' : '' }}</p>
          <table>
            <thead><tr><th>Ville</th><th>Obs.</th>@if (measure().forecast) { <th>Prév.</th> }</tr></thead>
            <tbody>
              @for (p of ranking(); track p.name) {
                <tr (click)="pick(p.name)"><td>{{ p.name }}</td><td>{{ val(p.obs) }}</td>@if (measure().forecast) { <td>{{ val(p.fc) }}</td> }</tr>
              }
            </tbody>
          </table>
        }
      </aside>
    </div>`,
  styles: `
    .bar { display: flex; flex-wrap: wrap; gap: 1rem; margin-bottom: 1rem; align-items: end; }
    .bar label { display: grid; font-size: .8rem; gap: .15rem; }
    .bar label.check { display: flex; align-items: center; gap: .3rem; padding-bottom: .3rem; }
    .bar select { min-width: 10rem; padding: .25rem; }
    .layout { display: grid; grid-template-columns: minmax(0, 1fr) 22rem; gap: 1rem; align-items: start; }
    .map { position: relative; background: #dbe9f4; border-radius: 6px; box-shadow: 0 1px 3px #0002; overflow: hidden; }
    svg { display: block; width: 100%; max-height: 80vh; cursor: grab; touch-action: none; user-select: none; }
    .sea { fill: #dbe9f4; }
    .dep { fill: #f6f4ee; stroke: #b9b5a8; stroke-width: .6; }
    .dep.hl { fill: #fff3c4; stroke: #8a7a2a; stroke-width: 1.2; }
    .city { cursor: pointer; }
    .city:hover circle:not([fill=transparent]) { stroke-opacity: .6; }
    .city.sel circle:nth-child(2) { stroke: #000; }
    .tip { position: absolute; pointer-events: none; background: #fffe; border: 1px solid #0003; border-radius: 4px; padding: .3rem .5rem; font-size: .85rem; }
    .legend { position: absolute; left: .8rem; bottom: .8rem; display: flex; align-items: center; gap: .4rem; font-size: .75rem; background: #fffc; padding: .2rem .5rem; border-radius: 4px; }
    .legend i { width: 140px; height: 10px; border-radius: 2px; }
    .keys { margin-left: .6rem; }
    .zoom { position: absolute; right: .6rem; top: .6rem; display: grid; gap: .2rem; }
    .zoom button { width: 1.8rem; height: 1.8rem; cursor: pointer; }
    aside { background: #fff; border-radius: 6px; box-shadow: 0 1px 3px #0002; padding: .8rem 1rem; max-height: 80vh; overflow: auto; }
    aside h2 { display: flex; justify-content: space-between; font-size: 1.1rem; margin: 0 0 .4rem; }
    aside h2 button { border: 0; background: none; font-size: 1.2rem; cursor: pointer; }
    aside h3 { font-size: .9rem; margin: .8rem 0 .2rem; }
    .chart { height: 240px; }
    app-data-table.tbl { height: auto; max-height: 260px; }
    .reset { padding: .3rem .7rem; margin-bottom: .1rem; cursor: pointer; }
    table { width: 100%; border-collapse: collapse; font-size: .85rem; }
    th { text-align: right; position: sticky; top: 0; background: #eef1f5; }
    th:first-child, td:first-child { text-align: left; }
    td { text-align: right; padding: .15rem .3rem; border-bottom: 1px solid #eee; font-variant-numeric: tabular-nums; }
    tbody tr { cursor: pointer; }
    tbody tr:hover { background: #eef3f8; }`,
})
export class FrancePage {
  private readonly api = inject(DeepSeeService);
  private readonly http = inject(HttpClient);

  protected readonly measures = MEASURES;
  protected readonly w = W;
  protected readonly h = H;
  protected readonly vp = new Viewport(W, H, 16);
  protected readonly k = computed(() => this.vp.view().k);
  protected readonly label = dayLabel;

  protected readonly measureId = signal(MEASURES[0].id);
  protected readonly measure = computed(() => MEASURES.find(m => m.id === this.measureId())!);
  protected readonly measureLabel = computed(() => `${this.measure().label} (${this.measure().unit})`);
  protected readonly grad = computed(() => gradient(this.measure().diverging));
  protected readonly showObs = signal(true);
  protected readonly showFc = signal(true);
  /** Prévisions réellement affichées : cochées ET disponibles pour le critère. */
  protected readonly fcOn = computed(() => this.showFc() && this.measure().forecast);
  protected readonly selected = signal<string | null>(null);
  protected readonly tip = signal<{ p: Point; x: number; y: number } | null>(null);

  // ----- jours proposés : prévisions (cube MeteoTemperature) + 14 derniers jours d'observations (cube MeteoObservation)
  protected readonly days = rxResource({
    stream: () => forkJoin([
      this.api.executeMdx(`SELECT [Measures].[Lignes] ON 0, NON EMPTY ${JOUR}.Members ON 1 FROM [${TEMP}] WHERE ([Origine].[H1].[Origine].&[FORECAST],${FRANCE})`),
      this.api.executeMdx(`SELECT [Measures].[Observations] ON 0, NON EMPTY TAIL(${JOUR}.Members, 14) ON 1 FROM [${OBS}] WHERE ${FRANCE}`),
    ]).pipe(map(([fc, ob]): Day[] => {
      const byKey = new Map<string, Day>();
      for (const r of ob.rows) byKey.set(r.key, { key: r.key, obs: r.values[0] ?? 0, forecast: false });
      for (const r of fc.rows) byKey.set(r.key, { key: r.key, obs: byKey.get(r.key)?.obs ?? 0, forecast: true });
      return [...byKey.values()].sort((a, b) => Number(a.key) - Number(b.key));
    })),
  });
  /** Jour affiché par défaut : le plus récent dont l'observation est (à peu près) complète. */
  protected readonly day = linkedSignal<Day[] | undefined, string>({
    source: () => this.days.value(),
    computation: (days, prev) => {
      if (!days?.length) return prev?.value ?? '';
      if (prev?.value && days.some(d => d.key === prev.value)) return prev.value;
      const max = Math.max(...days.map(d => d.obs));
      return ([...days].reverse().find(d => d.obs >= max / 2) ?? days[days.length - 1]).key;
    },
  });

  // ----- positions des villes : mesures Latitude / Longitude des deux cubes
  private readonly coords = rxResource({
    stream: () => forkJoin([OBS, TEMP].map(cube =>
      this.api.executeMdx(`SELECT {[Measures].[Latitude],[Measures].[Longitude]} ON 0, NON EMPTY ${VILLE}.Members ON 1 FROM [${cube}] WHERE ${FRANCE}`))),
    defaultValue: [] as Grid[],
  });
  private readonly position = computed(() => {
    const out = new Map<string, [number, number]>();
    for (const g of this.coords.value()) for (const r of g.rows) {
      if (r.values[0] !== null && r.values[1] !== null) out.set(r.label, [r.values[1], r.values[0]]);  // [lon, lat]
    }
    return out;
  });

  // ----- valeurs du jour
  private readonly obsDay = rxResource({
    params: () => (this.day() ? { d: this.day(), m: this.measure() } : undefined),
    stream: ({ params }) => this.api.executeMdx(perCity(params.m, OBS, `${FRANCE},${JOUR}.&[${params.d}]`)),
  });
  private readonly fcDay = rxResource({
    params: () => (this.day() && this.measure().forecast ? { d: this.day(), m: this.measure() } : undefined),
    stream: ({ params }) => this.api.executeMdx(
      perCity(params.m, TEMP, `[Origine].[H1].[Origine].&[FORECAST],${FRANCE},${JOUR}.&[${params.d}]`)),
  });

  protected readonly errors = computed(() =>
    [this.days, this.coords, this.tree, this.obsDay, this.fcDay].map(r => r.error()?.message).filter((e): e is string => !!e));

  // ----- fond de carte : départements métropolitains (Etalab), projection conique conforme
  private readonly geo = rxResource({ stream: () => this.http.get<FeatureCollection>('geo/departements.geojson') });
  private readonly projection = computed(() => {
    const g = this.geo.value();
    return g ? geoConicConformal().parallels([44, 49]).rotate([-3, 0]).fitSize([W, H], g) : null;
  });
  protected readonly departments = computed(() => {
    const g = this.geo.value(), proj = this.projection();
    if (!g || !proj) return [];
    const path = geoPath(proj);
    return g.features.map(f => ({ code: String(f.properties?.['code']), key: norm(String(f.properties?.['nom'])), d: path(f as Feature) ?? '' }));
  });

  // ----- hiérarchie Région > Département > Ville (cube MeteoObservation), pour les listes de sélection
  private readonly tree = rxResource({
    // les deux cubes : une ville peut n'avoir que des prévisions (ou que des observations)
    stream: () => forkJoin([OBS, TEMP].flatMap(cube => [
      this.api.executeMdx(`SELECT [Measures].[Lignes] ON 0, NON EMPTY NONEMPTYCROSSJOIN([Geographie].[H1].[Region].Members,[Geographie].[H1].[Departement].Members) ON 1 FROM [${cube}] WHERE ${FRANCE}`.replace('[Measures].[Lignes]', cube === OBS ? '[Measures].[Observations]' : '[Measures].[Lignes]')),
      this.api.executeMdx(`SELECT [Measures].[Lignes] ON 0, NON EMPTY NONEMPTYCROSSJOIN([Geographie].[H1].[Departement].Members,[Geographie].[H1].[Ville].Members) ON 1 FROM [${cube}] WHERE ${FRANCE}`.replace('[Measures].[Lignes]', cube === OBS ? '[Measures].[Observations]' : '[Measures].[Lignes]')),
    ])).pipe(map(([rd1, dc1, rd2, dc2]) => {
      const pair = (g: Grid, upper: string, lower: string) => g.rows.map(r =>
        [r.members.find(m => m.level === upper)?.name, r.members.find(m => m.level === lower)?.name] as const)
        .filter((p): p is readonly [string, string] => !!p[0] && !!p[1] && p[0] !== NONE && p[1] !== NONE);
      return {
        deptRegion: new Map([...pair(rd1, 'Region', 'Departement'), ...pair(rd2, 'Region', 'Departement')].map(([r, d]) => [d, r])),
        cityDept: new Map([...pair(dc1, 'Departement', 'Ville'), ...pair(dc2, 'Departement', 'Ville')].map(([d, c]) => [c, d])),
      };
    })),
  });
  private readonly deptRegion = computed(() => this.tree.value()?.deptRegion ?? new Map<string, string>());
  private readonly cityDept = computed(() => this.tree.value()?.cityDept ?? new Map<string, string>());

  protected readonly region = signal('');
  protected readonly dept = signal('');
  /** Régions et départements qui ont au moins une ville sur la carte (l'outre-mer en est donc exclu). */
  private readonly metroDepts = computed(() =>
    new Set(this.allPlaced().map(p => this.cityDept().get(p.name)).filter((d): d is string => !!d)));
  protected readonly departmentOptions = computed(() =>
    [...this.metroDepts()].filter(d => !this.region() || this.deptRegion().get(d) === this.region()).sort(byName));
  protected readonly regions = computed(() =>
    [...new Set([...this.metroDepts()].map(d => this.deptRegion().get(d)).filter((r): r is string => !!r))].sort(byName));

  private inScope(city: string) {
    const d = this.cityDept().get(city);
    if (this.dept()) return d === this.dept();
    if (this.region()) return !!d && this.deptRegion().get(d) === this.region();
    return true;
  }

  /** Villes placées sur la carte métropolitaine (avant filtre région / département). */
  private readonly allPlaced = computed(() => {
    const proj = this.projection();
    if (!proj) return [];
    const out: { name: string; x: number; y: number }[] = [];
    for (const [name, lonlat] of this.position()) {
      const xy = proj(lonlat);
      if (xy && xy[0] >= 0 && xy[0] <= W && xy[1] >= 0 && xy[1] <= H) out.push({ name, x: xy[0], y: xy[1] });  // sinon outre-mer…
    }
    return out;
  });
  private readonly placed = computed(() => this.allPlaced().filter(p => this.inScope(p.name)));
  protected readonly cityOptions = computed(() => this.placed().map(p => p.name).sort(byName));
  /** Départements surlignés : le département choisi, ou tous ceux de la région choisie. */
  protected readonly highlighted = computed(() => {
    const out = new Set<string>();
    if (this.dept()) out.add(norm(this.dept()));
    else if (this.region()) for (const [d, r] of this.deptRegion()) if (r === this.region()) out.add(norm(d));
    return out;
  });

  protected readonly points = computed<Point[]>(() => {
    const values = (g: Grid | undefined) => new Map((g?.rows ?? []).map(r => [r.label, r.values[0] ?? undefined]));
    const obs = values(this.obsDay.value()), fc = this.measure().forecast ? values(this.fcDay.value()) : new Map<string, number | undefined>();
    // les villes avec une valeur au-dessus des autres, pour qu'elles restent cliquables
    return this.placed().map(p => ({ ...p, obs: obs.get(p.name), fc: fc.get(p.name) }))
      .sort((a, b) => Number(a.obs !== undefined || a.fc !== undefined) - Number(b.obs !== undefined || b.fc !== undefined));
  });
  protected readonly nObs = computed(() => this.points().filter(p => p.obs !== undefined).length);
  protected readonly nFc = computed(() => this.points().filter(p => p.fc !== undefined).length);
  protected readonly ranking = computed(() =>
    this.points().filter(p => p.obs !== undefined || p.fc !== undefined)
      // décroissant par défaut ; température min : croissant (les plus froides d'abord)
      .sort((a, b) => (this.measure().ascending ? -1 : 1) * ((b.obs ?? b.fc ?? 0) - (a.obs ?? a.fc ?? 0))));

  /** Échelle ajustée aux valeurs du jour (observations et prévisions ensemble) ; les grandeurs positives partent de 0. */
  protected readonly domain = computed<[number, number]>(() => {
    const v = this.points().flatMap(p => [p.obs, p.fc]).filter((x): x is number => x !== undefined);
    if (!v.length) return [0, 1];
    const lo = this.measure().diverging ? Math.min(...v) : Math.min(0, ...v), hi = Math.max(...v);
    return hi - lo < 0.5 ? [lo, lo + 0.5] : [lo, hi];
  });
  protected fill(v: number) { const [lo, hi] = this.domain(); return colorAt(this.measure().diverging, (v - lo) / (hi - lo)); }
  protected fmt(v: number) { return v.toFixed(Math.abs(v) >= 100 ? 0 : 1); }
  protected val(v: number | undefined) { return v === undefined ? '–' : `${v.toFixed(1)} ${this.measure().unit}`; }

  // ----- détail d'une ville : 40 derniers jours (observations puis prévisions)
  /**
   * Historique d'une ville : 40 derniers jours d'observations (cube MeteoObservation) puis prévisions (cube MeteoTemperature),
   * deux requêtes fusionnées par jour. Une ville absente d'un cube (prévisions seules, observations seules) donne une série vide.
   */
  protected readonly history = rxResource({
    params: () => (this.selected() ? { city: this.selected()!, m: this.measure() } : undefined),
    stream: ({ params }) => {
      const m = params.m, city = cityMember(params.city);
      const calc = m.calc ? `WITH MEMBER [Measures].[${m.id}] AS '${m.calc}' ` : '';
      const series = (cube: string, rows: string, slicer: string) =>
        this.api.executeMdx(`${calc}SELECT [Measures].[${m.id}] ON 0, NON EMPTY ${rows} ON 1 FROM [${cube}] WHERE (${slicer})`)
          .pipe(catchError(() => of(null)));
      return forkJoin([
        series(OBS, `TAIL(${JOUR}.Members, 40)`, city),
        m.forecast ? series(TEMP, `${JOUR}.Members`, `[Origine].[H1].[Origine].&[FORECAST],${city}`) : of(null),
      ]).pipe(map(([obs, fc]) => {
        const byDay = new Map<string, { obs: number | null; fc: number | null }>();
        for (const r of obs?.rows ?? []) byDay.set(r.key, { obs: r.values[0], fc: null });
        for (const r of fc?.rows ?? []) byDay.set(r.key, { obs: byDay.get(r.key)?.obs ?? null, fc: r.values[0] });
        const days = [...byDay].sort((x, y) => Number(x[0]) - Number(y[0])).slice(-40);
        const cols = m.forecast ? ['Observations', 'Prévisions'] : ['Observations'];
        const grid: Grid = {
          columns: cols, mdx: '',
          rows: days.map(([key, v]) => {
            const values = m.forecast ? [v.obs, v.fc] : [v.obs];
            return { label: dayLabel(key), key, members: [], values, formatted: values.map(x => (x === null ? '–' : x.toFixed(1))) };
          }),
        };
        return grid;
      }));
    },
  });

  constructor() {
    // Le cadrage de la carte suit la sélection : ville choisie (clic, liste) > région / département choisis > France entière.
    // Ne dépend que des positions et de la sélection, pas du jour ni du critère : changer de jour ne déplace pas la carte.
    effect(() => {
      const city = this.selected();
      const pts = this.placed();
      const scoped = !!(this.region() || this.dept());
      untracked(() => {
        const c = city ? this.allPlaced().find(p => p.name === city) : undefined;
        if (c) this.vp.fit([c.x, c.y, c.x, c.y], 6);
        else if (scoped && pts.length) this.vp.fit([Math.min(...pts.map(p => p.x)), Math.min(...pts.map(p => p.y)), Math.max(...pts.map(p => p.x)), Math.max(...pts.map(p => p.y))]);
        else this.vp.reset();
      });
    });
  }

  protected readonly filtered = computed(() => !!(this.region() || this.dept() || this.selected()));
  /** Supprime les filtres géographiques (région, département, ville) et recadre la carte. */
  protected reset() {
    this.region.set('');
    this.dept.set('');
    this.selected.set(null);
  }

  protected setRegion(r: string) {
    this.region.set(r);
    if (this.dept() && this.deptRegion().get(this.dept()) !== r) this.dept.set('');  // « toutes » vide aussi le département
    this.dropCityIfOutOfScope();
  }
  protected setDept(d: string) {
    this.dept.set(d);
    if (d) this.region.set(this.deptRegion().get(d) ?? this.region());
    this.dropCityIfOutOfScope();
  }
  private dropCityIfOutOfScope() { const c = this.selected(); if (c && !this.inScope(c)) this.selected.set(null); }

  /** Choix d'une ville dans la liste (le zoom suit via l'effet du constructeur). */
  protected chooseCity(name: string) { this.selected.set(name || null); }

  protected pick(name: string) { if (!this.vp.dragging) this.selected.set(name); }
  protected hover(e: PointerEvent, p: Point) {
    if (this.vp.dragging) { this.tip.set(null); return; }
    const host = (e.currentTarget as SVGElement).ownerSVGElement!.parentElement!.getBoundingClientRect();
    this.tip.set({ p, x: e.clientX - host.left, y: e.clientY - host.top });
  }
}
