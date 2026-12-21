import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, inject } from '@angular/core';
import { FamilyService } from '../deepsee/families';
import { DeepSeeService } from '../deepsee/deepsee.service';
import { CUBE } from '../deepsee/queries';
import { SnapshotService } from '../deepsee/snapshot.service';
import { T } from '../i18n';
import { ChartView } from '../widgets/chart';
import { DataTable } from '../widgets/data-table';

@Component({
  selector: 'app-evolution',
  imports: [ChartView, DataTable],
  template: `
    <h1>{{ t.evTitle }}</h1>
    <p class="muted">{{ t.evIntro }} {{ t.evNote }}</p>
    @if (data.error()) { <p class="error">{{ data.error() }}</p> }
    @if (data.value(); as g) {
      <section class="panel"><h2>{{ t.evChart }}</h2><div class="chart"><app-chart [grid]="g" subtype="columnChartStacked" [seriesColors]="colors()" /></div></section>
      <section class="panel" style="margin-top:1rem"><h2>{{ t.values }}</h2><app-data-table [grid]="g" /></section>
    } @else if (data.isLoading()) { <p>{{ t.loading }}</p> }`,
  styles: `.chart { height: 22rem; }`,
})
export class Evolution {
  protected readonly t = T;
  private readonly api = inject(DeepSeeService);
  private readonly fam = inject(FamilyService);
  private readonly snap = inject(SnapshotService);
  readonly colors = computed(() => (this.data.value()?.colKeys ?? []).map(c => this.fam.color(c)));
  readonly data = rxResource({
    params: () => this.snap.database(),
    stream: () => this.api.executeMdx(
      `SELECT NON EMPTY [Famille].[H1].[Famille].Members ON 0, NON EMPTY [Date].[H1].[Jour].Members ON 1 FROM [${CUBE}] WHERE [Measures].[MoUtilises]${this.snap.dbFilters().map(f => ' %FILTER ' + f).join('')}`),
  });
}
