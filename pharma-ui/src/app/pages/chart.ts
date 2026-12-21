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
  /** sélection d'une fenêtre (plage d'indices) à la souris : glisser horizontalement sur le graphique */
  selectable = input(false);
  /** fenêtre à mettre en évidence (indices inclus) */
  fenetre = input<{ from: number; to: number } | null>(null);
  plage = output<{ from: number; to: number }>();
  /** clic droit sur un élément (index) : l'écran propose toutes les dimensions du cube */
  menuContextuel = output<number>();
  private drag: { x0: number; x1: number } | null = null;
  private apresDrag = false;
  private ecoute = false;
  /** Plugin Chart.js : rectangle de la sélection en cours, ou de la fenêtre active. */
  private readonly surbrillance = {
    id: 'fenetre',
    beforeDatasetsDraw: (chart: Chart) => {
      const { ctx, chartArea: a, scales } = chart, x = scales['x']; if (!x) return;
      let x0: number, x1: number;
      if (this.drag) { x0 = Math.min(this.drag.x0, this.drag.x1); x1 = Math.max(this.drag.x0, this.drag.x1); }
      else { const f = this.fenetre(); if (!f) return; x0 = x.getPixelForValue(f.from); x1 = x.getPixelForValue(f.to); }
      ctx.save(); ctx.fillStyle = 'rgba(47,111,237,.14)'; ctx.strokeStyle = '#2f6fed'; ctx.setLineDash([5, 4]);
      ctx.fillRect(x0, a.top, x1 - x0, a.bottom - a.top); ctx.strokeRect(x0, a.top, x1 - x0, a.bottom - a.top); ctx.restore();
    },
  };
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
        onClick: (e, _els, chart) => { if (this.apresDrag) return; const r = chart.getElementsAtEventForMode(e.native as Event, type === 'line' ? 'index' : 'nearest', { intersect: type !== 'line' }, true); if (r.length) this.pick.emit(r[0].index); }, indexAxis: this.horizontal() ? 'y' : 'x',
        plugins: { legend: { display: donut || ds.length > 1, position: donut ? 'right' : 'top', labels: { usePointStyle: true, boxWidth: 8 } } },
        scales: donut ? {} : {
          x: { stacked: this.stacked(), grid: { display: this.horizontal(), color: '#eef2f8' }, border: { display: false }, ticks: this.horizontal() ? { callback: abrege } : {} },
          y: { stacked: this.stacked(), grid: { color: '#eef2f8' }, border: { display: false }, ticks: this.horizontal() ? {} : { callback: abrege } },
        },
      };
      this.fenetre();   // la mise en évidence se redessine quand la fenêtre change
      if (this.chart && this.courant === type) { this.chart.data = data as never; this.chart.options = options; this.chart.update(); }
      else { this.chart?.destroy(); this.courant = type; this.chart = new Chart(this.canvas().nativeElement, { type, data: data as never, options, plugins: [this.surbrillance] }); this.ecouter(); }
    });
  }
  /** Glisser-déposer horizontal : mousedown dans la zone du graphique, mousemove pour étendre, mouseup (n'importe où) pour valider. */
  private ecouter() {
    if (this.ecoute) return; this.ecoute = true;
    const c = this.canvas().nativeElement;
    const px = (e: MouseEvent) => e.clientX - c.getBoundingClientRect().left;
    c.addEventListener('mousedown', e => {
      const a = this.chart?.chartArea; if (!this.selectable() || !a || e.button !== 0) return;
      const x = px(e); if (x < a.left || x > a.right) return;
      this.drag = { x0: x, x1: x };
    });
    c.addEventListener('mousemove', e => { if (this.drag && this.chart) { const a = this.chart.chartArea; this.drag.x1 = Math.min(a.right, Math.max(a.left, px(e))); this.chart.draw(); } });
    c.addEventListener('contextmenu', e => {
      if (!this.chart) return;
      const t = this.type(), r = this.chart.getElementsAtEventForMode(e, t === 'line' ? 'index' : 'nearest', { intersect: t !== 'line' }, true);
      if (r.length) { e.preventDefault(); this.menuContextuel.emit(r[0].index); }
    });
    window.addEventListener('mouseup', this.relache);
  }
  private readonly relache = () => {
    const d = this.drag, x = this.chart?.scales['x']; this.drag = null;
    if (!d || !x || !this.chart) return;
    if (Math.abs(d.x1 - d.x0) > 6) {
      const n = this.labels().length, i = (v: number) => Math.min(n - 1, Math.max(0, Math.round(x.getValueForPixel(v) ?? 0)));
      this.apresDrag = true; setTimeout(() => (this.apresDrag = false));
      this.plage.emit({ from: Math.min(i(d.x0), i(d.x1)), to: Math.max(i(d.x0), i(d.x1)) });
    }
    this.chart.draw();
  };
  ngOnDestroy() { window.removeEventListener('mouseup', this.relache); this.chart?.destroy(); }
}
