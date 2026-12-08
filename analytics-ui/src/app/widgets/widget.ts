import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, inject, input } from '@angular/core';
import { EMPTY } from 'rxjs';
import { DeepSeeService } from '../deepsee/deepsee.service';
import { WidgetDef } from '../deepsee/deepsee.models';
import { CHART_TYPES, ChartView } from './chart';
import { DataTable } from './data-table';

@Component({
  selector: 'app-widget',
  imports: [ChartView, DataTable],
  template: `
    <h3>{{ def().title || def().name }}</h3>
    <div class="body">
      @if (!def().dataSource) {
        <p class="muted">Widget sans source de données.</p>
      } @else if (data.error(); as e) {
        <p class="error">{{ e.message }}</p>
      } @else if (data.value(); as g) {
        @if (isChart()) { <app-chart [grid]="g" [subtype]="def().subtype" /> }
        @else { <app-data-table [grid]="g" /> }
      } @else {
        <p class="muted">Chargement…</p>
      }
    </div>`,
  styles: `
    :host { display: flex; flex-direction: column; background: #fff; border-radius: 6px; box-shadow: 0 1px 3px #0002; padding: .6rem .8rem; min-height: 0; }
    h3 { margin: 0 0 .4rem; font-size: .95rem; }
    .body { flex: 1; min-height: 0; }`,
})
export class Widget {
  readonly def = input.required<WidgetDef>();
  /** Expressions de filtre complètes, appliquées au pivot. */
  readonly filters = input<string[]>([]);
  private readonly api = inject(DeepSeeService);

  protected readonly isChart = computed(() => this.def().subtype in CHART_TYPES);
  protected readonly data = rxResource({
    params: () => ({ ds: this.def().dataSource, filters: this.filters() }),
    stream: ({ params }) => (params.ds ? this.api.executePivot(params.ds, params.filters) : EMPTY),
  });
}
