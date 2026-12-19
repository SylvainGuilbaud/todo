import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { DeepSeeService } from '../deepsee/deepsee.service';
import { Grid } from '../deepsee/deepsee.models';
import { MEASURES, CUBE } from '../deepsee/queries';
import { SnapshotService } from '../deepsee/snapshot.service';
import { T } from '../i18n';
import { ChartView } from '../widgets/chart';
import { DataTable } from '../widgets/data-table';

const exemple = (filters: string[]) => `SELECT ${MEASURES} ON 0,
NON EMPTY {[Classe].[H1].[Classe].&[Meteo.Temperature],
           [Classe].[H1].[Classe].&[Meteo.Temperature].Children} ON 1
FROM [${CUBE}]${filters.map(f => '\n%FILTER ' + f).join('')}`;

@Component({
  selector: 'app-mdx',
  imports: [FormsModule, ChartView, DataTable],
  template: `
    <h1>{{ t.mdxTitle }}</h1>
    <p class="muted">{{ t.mdxIntro }} <code>POST /api/deepsee/v3/{{ '{namespace}' }}/Data/MDXExecute</code>.</p>
    <textarea [(ngModel)]="mdx" rows="7" spellcheck="false"></textarea>
    <div class="bar">
      <button type="button" (click)="run()" [disabled]="busy()">{{ t.run }}</button>
      <label>{{ t.chart }}
        <select [(ngModel)]="chart"><option value="">{{ t.tableOnly }}</option><option value="columnChart">{{ t.columns }}</option><option value="barChart">{{ t.bars }}</option><option value="pieChart">{{ t.pie }}</option><option value="lineChartMarkers">{{ t.lines }}</option></select>
      </label>
    </div>
    @if (error()) { <p class="error">{{ error() }}</p> }
    @if (grid(); as g) {
      <p class="muted">{{ g.rows.length }} {{ t.rowsWord }} · {{ t.executed }} <code>{{ g.mdx }}</code></p>
      @if (chart()) { <section class="panel chart"><app-chart [grid]="g" [subtype]="chart()" /></section> }
      <section class="panel" style="margin-top:1rem"><app-data-table [grid]="g" /></section>
    }`,
  styles: `textarea { width: 100%; font-family: ui-monospace, monospace; padding: .5rem; box-sizing: border-box; }
    .chart { height: 22rem; } button { padding: .45rem 1rem; background: #1f3a5f; color: #fff; border: 0; border-radius: 4px; cursor: pointer; }`,
})
export class MdxConsole {
  protected readonly t = T;
  private readonly api = inject(DeepSeeService);
  private readonly snap = inject(SnapshotService);
  readonly mdx = signal(exemple(this.snap.filters()));
  readonly chart = signal('');
  readonly grid = signal<Grid | null>(null);
  readonly error = signal('');
  readonly busy = signal(false);

  run() {
    this.busy.set(true);
    this.error.set('');
    this.api.executeMdx(this.mdx()).subscribe({
      next: g => { this.grid.set(g); this.busy.set(false); },
      error: e => { this.grid.set(null); this.error.set(e.message ?? String(e)); this.busy.set(false); },
    });
  }
}
