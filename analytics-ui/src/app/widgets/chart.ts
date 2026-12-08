import { Component, ElementRef, OnDestroy, effect, input, viewChild } from '@angular/core';
import { Chart, ChartConfiguration, ChartType, registerables } from 'chart.js';
import { Grid } from '../deepsee/deepsee.models';

Chart.register(...registerables);

/** Sous-types DSW rendus par un graphique (les autres, « pivot » compris, sont rendus en tableau). */
export const CHART_TYPES: Record<string, { type: ChartType; horizontal?: boolean; markers?: boolean; fill?: boolean; stacked?: boolean }> = {
  columnChart: { type: 'bar' },
  columnChartStacked: { type: 'bar', stacked: true },
  barChart: { type: 'bar', horizontal: true },
  barChartStacked: { type: 'bar', horizontal: true, stacked: true },
  lineChart: { type: 'line' },
  lineChartMarkers: { type: 'line', markers: true },
  areaChart: { type: 'line', fill: true },
  pieChart: { type: 'pie' },
  donutChart: { type: 'doughnut' },
};

const color = (i: number, n: number) => `hsl(${Math.round((i * 360) / Math.max(n, 1) + 210) % 360} 65% 48%)`;

@Component({
  selector: 'app-chart',
  template: `<canvas #canvas></canvas>`,
  styles: `:host { display: block; position: relative; width: 100%; height: 100%; min-height: 0; }`,
})
export class ChartView implements OnDestroy {
  readonly grid = input.required<Grid>();
  readonly subtype = input.required<string>();
  private readonly canvas = viewChild.required<ElementRef<HTMLCanvasElement>>('canvas');
  private chart?: Chart;

  constructor() {
    effect(() => {
      const cfg = this.config(this.grid(), CHART_TYPES[this.subtype()]);
      this.chart?.destroy();
      this.chart = new Chart(this.canvas().nativeElement, cfg);
    });
  }

  ngOnDestroy() { this.chart?.destroy(); }

  private config(g: Grid, spec: (typeof CHART_TYPES)[string]): ChartConfiguration {
    const circular = spec.type === 'pie' || spec.type === 'doughnut';
    const labels = g.rows.map(r => r.label);
    // une série par colonne, une catégorie par ligne ; secteurs : première colonne seulement
    const cols = circular ? g.columns.slice(0, 1) : g.columns;
    const datasets = cols.map((name, c) => ({
      label: name,
      data: g.rows.map(r => r.values[c]),
      backgroundColor: circular ? labels.map((_, i) => color(i, labels.length)) : color(c, cols.length),
      borderColor: color(c, cols.length),
      fill: !!spec.fill,
      pointRadius: spec.markers ? 3 : 0,
      tension: 0.2,
      spanGaps: true,
    }));
    return {
      type: spec.type,
      data: { labels, datasets },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: false,
        indexAxis: spec.horizontal ? 'y' : 'x',
        plugins: { legend: { display: circular || (cols.length > 1 && cols.length <= 12), position: 'bottom' } },
        scales: circular ? {} : { x: { stacked: spec.stacked }, y: { stacked: spec.stacked } },
      },
    };
  }
}
