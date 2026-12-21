import { Component, ElementRef, effect, input, output, viewChild, OnDestroy } from '@angular/core';
import { Chart, ChartConfiguration, registerables } from 'chart.js';

Chart.register(...registerables);
Chart.defaults.font.family = "-apple-system, 'Helvetica Neue', Arial, sans-serif";
Chart.defaults.color = '#5b6b82';

const abrege = (v: string | number) => (Number(v) >= 1000 ? Number(v) / 1000 + ' k' : v);
export const PALETTE = ['#2f6fed', '#13a89e', '#f4a62a', '#e0556b', '#7a5af8', '#00b8d9', '#8793a6', '#36b37e'];

/** Graphique Chart.js réutilisable : (re)dessiné quand les données changent, sans animation parasite lors des rafraîchissements temps réel. */
@Component({
  selector: 'app-chart',
  template: `<div class="wrap"><canvas #c></canvas></div>`,
  styles: `.wrap { position: relative; height: 100%; min-height: 220px; } canvas { position: absolute; inset: 0; }`,
})
export class ChartCmp implements OnDestroy {
  type = input<'bar' | 'line' | 'doughnut'>('bar');
  labels = input<string[]>([]);
  datasets = input<{ label: string; data: number[]; color?: string }[]>([]);
  horizontal = input(false);
  /** libellé sélectionné : les autres éléments sont estompés */
  selected = input('');
  /** index de l'élément cliqué (drill-down) */
  pick = output<number>();
  stacked = input(false);
  private readonly canvas = viewChild.required<ElementRef<HTMLCanvasElement>>('c');
  private chart?: Chart;
  private courant = '';

  constructor() {
    effect(() => {
      const type = this.type(), labels = this.labels(), ds = this.datasets(), sel = this.selected();
      const dim = (colors: string[]) => (sel ? colors.map((c, i) => (labels[i] === sel ? c : c + '44')) : colors);
      const donut = type === 'doughnut';
      const data = {
        labels,
        datasets: ds.map((d, i) => {
          const color = d.color ?? PALETTE[i % PALETTE.length];
          return donut
            ? { label: d.label, data: d.data, backgroundColor: dim(labels.map((_, i) => PALETTE[i % PALETTE.length])), borderWidth: 2, borderColor: '#fff' }
            : { label: d.label, data: d.data, backgroundColor: type === 'line' ? color + '22' : (sel ? dim(labels.map(() => color)) : color), borderColor: color, borderWidth: type === 'line' ? 2.5 : 0,
                borderRadius: type === 'bar' ? 5 : 0, fill: type === 'line', tension: .35, pointRadius: type === 'line' ? 2 : 0 };
        }),
      };
      const options: ChartConfiguration['options'] = {
        responsive: true, maintainAspectRatio: false, animation: false, onHover: (e, els) => { const t = e.native?.target as HTMLElement | undefined; if (t) t.style.cursor = els.length ? 'pointer' : 'default'; },
        onClick: (e, _els, chart) => { const r = chart.getElementsAtEventForMode(e.native as Event, type === 'line' ? 'index' : 'nearest', { intersect: type !== 'line' }, true); if (r.length) this.pick.emit(r[0].index); }, indexAxis: this.horizontal() ? 'y' : 'x',
        plugins: { legend: { display: donut || ds.length > 1, position: donut ? 'right' : 'top', labels: { usePointStyle: true, boxWidth: 8 } } },
        scales: donut ? {} : {
          x: { stacked: this.stacked(), grid: { display: this.horizontal(), color: '#eef2f8' }, border: { display: false }, ticks: this.horizontal() ? { callback: abrege } : {} },
          y: { stacked: this.stacked(), grid: { color: '#eef2f8' }, border: { display: false }, ticks: this.horizontal() ? {} : { callback: abrege } },
        },
      };
      if (this.chart && this.courant === type) { this.chart.data = data as never; this.chart.options = options; this.chart.update(); }
      else { this.chart?.destroy(); this.courant = type; this.chart = new Chart(this.canvas().nativeElement, { type, data: data as never, options }); }
    });
  }
  ngOnDestroy() { this.chart?.destroy(); }
}
