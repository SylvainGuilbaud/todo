import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, inject, signal } from '@angular/core';
import { Observable, forkJoin, map, of } from 'rxjs';
import { FamilyService } from '../deepsee/families';
import { DeepSeeService } from '../deepsee/deepsee.service';
import type { Grid } from '../deepsee/deepsee.models';
import { MEASURES, from } from '../deepsee/queries';
import { SnapshotService, BASE_LEVEL } from '../deepsee/snapshot.service';
import { T, formatNumber } from '../i18n';
import { ChartView } from '../widgets/chart';
import { DataTable } from '../widgets/data-table';

const M = '{[Measures].[MoUtilises]}';
/** Fusionne les lignes de même clé (membres « Sans classe » / « Partagée » dupliqués par famille) en sommant les mesures. */
function mergeDup$(o: Observable<Grid>): Observable<Grid> {
  return o.pipe(map(g => {
    const by = new Map<string, Grid['rows'][number]>();
    for (const r of g.rows) {
      const k = r.key || r.label, p = by.get(k);
      if (!p) { by.set(k, { ...r, values: [...r.values] }); continue; }
      p.values = p.values.map((v, i) => (v ?? 0) + (r.values[i] ?? 0));
    }
    const rows = [...by.values()].map(r => ({ ...r, formatted: r.values.map(v => (v == null ? '' : formatNumber(v, '#,###.#'))) }));
    rows.sort((a, b) => (b.values[0] ?? 0) - (a.values[0] ?? 0));
    return { ...g, rows };
  }));
}
const SANS_CLASSE = 'Sans classe';
const PARTAGEE = 'Partagée (plusieurs classes)';
const GREY = '#b8bec8';   // « Sans classe » : grisé, hors code couleur des familles

@Component({
  selector: 'app-overview',
  imports: [ChartView, DataTable],
  template: `
    <h1>{{ t.ovTitle }}</h1>
    <p class="muted">{{ t.ovIntro }}</p>
    @if (data.error()) { <p class="error">{{ data.error() }}</p> }
    @if (data.value(); as d) {
      <div class="cards">
        <div class="card"><b>{{ total().used }}</b><span>{{ t.usedMb }}</span></div>
        <div class="card"><b>{{ total().alloc }}</b><span>{{ t.allocMb }}</span></div>
        <div class="card"><b>{{ total().count }}</b><span>{{ t.globalsCount }}</span></div>
      </div>
      <section class="panel bases"><h2>{{ t.byDatabase }} <small>{{ t.clickDatabase }}</small></h2>
        <table class="fam">
          <thead><tr><th>{{ t.database }}</th>@for (c of d.bases.columns; track $index) { <th>{{ c }}</th> }</tr></thead>
          <tbody>
            @for (r of d.bases.rows; track r.key) {
              <tr [class.on]="snap.database() === (r.key || r.label)" (click)="pickDatabase(r.key || r.label)">
                <th>{{ r.label }}</th>
                @for (v of r.formatted; track $index) { <td>{{ v }}</td> }
              </tr>
            }
          </tbody>
        </table></section>
      <div class="crumbs">
        <button type="button" (click)="family.set(null); klass.set(null)" [class.on]="!family()">{{ t.allFamilies }}</button>
        @if (family(); as f) { › <button type="button" [style.border-color]="colorFamily(f.key)" (click)="klass.set(null)" [class.on]="!klass()">{{ f.label }}</button> }
        @if (klass(); as c) { › <button type="button" class="on" [style.border-color]="colorClass(c.key)">{{ c.label }}</button> }
      </div>
      <div class="grid2">
        <section class="panel"><h2>{{ t.byFamily }} <small>{{ t.clickFamily }}</small></h2>
          <div class="chart donut"><app-chart [grid]="d.familles" subtype="donutChart" [legend]="false" [rowColors]="familyColors()" (pick)="pickFamily($event)" /></div>
          <table class="fam">
            <thead><tr><th></th>@for (c of d.synthese.columns; track $index) { <th>{{ c }}</th> }</tr></thead>
            <tbody>
              @for (r of d.synthese.rows; track r.key) {
                <tr [class.on]="family()?.key === (r.key || r.label)" (click)="pickFamily($index)">
                  <th><i [style.background]="colorFamily(r.key || r.label)"></i>{{ r.label }}</th>
                  @for (v of r.formatted; track $index) { <td>{{ v }}</td> }
                </tr>
              }
            </tbody>
          </table></section>
        <section class="panel"><h2>{{ family() ? t.classesOf + ' « ' + family()!.label + ' »' : t.top15Classes }} ({{ t.mb }}) <small>{{ t.clickClass }}</small></h2>
          @if (classes.value(); as c) { <div class="chart tall"><app-chart [grid]="c" subtype="barChart" [rowColors]="classColors()" (pick)="pickClass($event)" /></div> }</section>
        <section class="panel"><h2>{{ klass() ? t.globalsOfClass + ' « ' + klass()!.label + ' »' : t.top15Globals }} ({{ t.mb }})</h2>
          @if (globals.value(); as g) {
            @if (klass()) { <div class="chart small"><app-chart [grid]="g" subtype="barChart" [seriesColors]="globalSeriesColors()" /></div> }
            <app-data-table [grid]="g" />
          }</section>
      </div>
    } @else if (data.isLoading()) { <p>{{ t.loading }}</p> }`,
  styles: `.chart { height: 18rem; } .chart.donut { height: 10.5rem; } .chart.tall { height: 22rem; }
    .col { display: grid; gap: 1rem; align-content: start; min-width: 0; }
    .grid2 { grid-template-columns: minmax(24rem, 1.5fr) minmax(0, 1fr) minmax(0, 1.1fr); align-items: start; } .grid2 .panel { overflow-x: auto; } .chart.small { height: 14rem; margin-bottom: .6rem; } .grid2 section { min-width: 0; }
    h2 small { font-weight: 400; color: #667; }
    .crumbs { margin: 0 0 1rem; display: flex; gap: .4rem; align-items: center; flex-wrap: wrap; }
    .crumbs button { background: #fff; border: 2px solid #cbd5e1; border-radius: 999px; padding: .15rem .8rem; cursor: pointer; } .crumbs button.on { font-weight: 600; }
    table.fam { border-collapse: collapse; width: 100%; table-layout: auto; font-size: .82rem; margin-top: .4rem; }
    table.fam th, table.fam td { padding: .2rem .35rem; border-bottom: 1px solid #e3e6ea; } table.fam td { white-space: nowrap; } table.fam thead th { white-space: normal; vertical-align: bottom; font-size: .78rem; } table.fam tbody th { white-space: normal; }
    table.fam thead th { background: #eef1f5; text-align: right; } table.fam tbody th { text-align: left; font-weight: 500; }
    table.fam td { text-align: right; font-variant-numeric: tabular-nums; } table.fam tbody tr { cursor: pointer; } table.fam tbody tr:hover, table.fam tr.on { background: #f0f5ff; }
    table.fam i { display: inline-block; width: .8rem; height: .8rem; border-radius: 2px; margin-right: .4rem; vertical-align: -1px; }
    section.bases { margin-bottom: 1rem; } section.bases table.fam { max-width: 60rem; }
    .legend { list-style: none; display: flex; flex-wrap: wrap; gap: .3rem 1rem; padding: 0; margin: 0 0 .6rem; font-size: .85rem; }
    .legend i { display: inline-block; width: .8rem; height: .8rem; border-radius: 2px; margin-right: .3rem; vertical-align: -1px; }`,
})
export class Overview {
  private readonly api = inject(DeepSeeService);
  private readonly familiesSvc = inject(FamilyService);
  protected readonly snap = inject(SnapshotService);
  private F() { return from(this.snap.filters()); }
  /** Idem F() avec, si une famille est choisie, un filtre sur cette famille (les globales affichées lui appartiennent). */
  private FF(fam?: string) { return from([...this.snap.filters(), ...(fam ? [`[Famille].[H1].[Famille].&[${fam}]`] : [])]); }

  protected readonly t = T;
  readonly family = signal<{ key: string; label: string } | null>(null);
  readonly klass = signal<{ label: string; key: string } | null>(null);

  /** Familles + classe -> famille (couleurs). */
  readonly fam = rxResource({ stream: () => this.familiesSvc.map$ }).value;

  readonly data = rxResource({
    params: () => ({ c: this.snap.choice(), d: this.snap.database() }),
    stream: () => forkJoin({
      total: this.api.executeMdx(`SELECT ${MEASURES} ON 0 ${this.F()}`),
      familles: this.api.executeMdx(`SELECT ${M} ON 0, NON EMPTY [Famille].[H1].[Famille].Members ON 1 ${this.F()}`),
      synthese: this.api.executeMdx(`SELECT ${MEASURES} ON 0, NON EMPTY [Famille].[H1].[Famille].Members ON 1 ${this.F()}`),
      bases: this.api.executeMdx(`SELECT ${MEASURES} ON 0, NON EMPTY ${BASE_LEVEL}.Members ON 1 ${from(this.snap.filters().filter(f => !f.startsWith(BASE_LEVEL)))}`),
    }),
  });

  /** Classes : les 15 plus grosses, ou celles de la famille choisie (drilldown famille › classe). */
  readonly classes = rxResource({
    params: () => ({ f: this.family(), c: this.snap.choice(), d: this.snap.database() }),
    stream: ({ params: { f: params } }) => mergeDup$(this.api.executeMdx(params
      ? `SELECT ${M} ON 0, NON EMPTY HEAD(ORDER([Famille].[H1].[Famille].&[${params.key}].Children,[Measures].[MoUtilises],BDESC),25) ON 1 ${this.F()}`
      : `SELECT ${M} ON 0, NON EMPTY HEAD(ORDER([Classe].[H1].[Classe].Members,[Measures].[MoUtilises],BDESC),15) ON 1 ${this.F()}`)),
  });

  /** Globales : celles de la classe choisie (drilldown classe › globale), sinon les 15 plus grosses. */
  readonly globals = rxResource({
    params: () => ({ k: this.klass(), f: this.family(), c: this.snap.choice(), d: this.snap.database() }),
    stream: ({ params: { k: params, f: fam } }) => this.api.executeMdx(params
      ? `SELECT {[Measures].[MoUtilises],[Measures].[MoAlloues]} ON 0, NON EMPTY ORDER(${this.classChildren(params.key)},[Measures].[MoUtilises],BDESC) ON 1 ${this.FF(fam?.key)}`
      : `SELECT {[Measures].[MoUtilises],[Measures].[MoAlloues]} ON 0, NON EMPTY HEAD(ORDER([Globale].[H1].[Globale].Members,[Measures].[MoUtilises],BDESC),15) ON 1 ${this.FF(fam?.key)}`),
  });

  readonly total = computed(() => {
    const f = this.data.value()?.total.rows[0]?.formatted ?? [];
    return { used: f[0] ?? '–', alloc: f[1] ?? '–', count: f[2] ?? '–' };
  });

  private classChildren(key: string) { return `[Classe].[H1].[Classe].&[${key}].Children`; }

  colorFamily(key: string) { return this.familiesSvc.color(key, this.fam()?.families); }
  colorClass(classKey: string) { if (classKey === SANS_CLASSE || classKey === PARTAGEE) return GREY; return this.colorFamily(this.family()?.key ?? this.fam()?.classToFamily.get(classKey) ?? ''); }
  readonly familyColors = computed(() => (this.data.value()?.familles.rows ?? []).map(r => this.colorFamily(r.key || r.label)));
  readonly classColors = computed(() => (this.classes.value()?.rows ?? []).map(r => this.colorClass(r.key || r.label)));
  readonly globalSeriesColors = computed(() => { const c = this.colorClass(this.klass()?.key ?? ''); return [c, c + '66']; });

  pickDatabase(dir: string) {
    this.snap.selectDatabase(this.snap.database() === dir ? '' : dir);
    this.family.set(null);
    this.klass.set(null);
  }
  pickFamily(i: number) {
    const r = this.data.value()?.familles.rows[i];
    if (!r) return;
    const key = r.key || r.label;
    this.family.set(this.family()?.key === key ? null : { key, label: r.label });
    this.klass.set(null);
  }
  pickClass(i: number) {
    const r = this.classes.value()?.rows[i];
    if (!r) return;
    const key = r.key || SANS_CLASSE;
    this.klass.set(this.klass()?.key === key ? null : { label: r.label, key });
  }
}
