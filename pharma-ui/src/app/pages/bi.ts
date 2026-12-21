import { Component, computed, inject, signal } from '@angular/core';
import { DomSanitizer } from '@angular/platform-browser';
import { L } from '../i18n';

interface Vue { id: string; icon: string; label: string; url: string; groupe: 'dash' | 'analyzer'; }

/** Tableaux de bord DeepSee du dossier « Pharma » (src/Pharma/Analytics/, générés par scripts/gen_pharma_dashboards.py), servis par DSW, et Analyzer des deux cubes.
 *  Tout est affiché dans le portail (même origine : le nginx du portail relaie /dsw, /MDX2JSON et /csp vers IRIS). */
const VUES: Vue[] = [
  { id: 'ventes', icon: '💶', label: L('Ventes', 'Sales'), url: '/dsw/index.html#/PHARMA/d/Pharma/Ventes.dashboard', groupe: 'dash' },
  { id: 'detail', icon: '🔎', label: L('Ventes : détail', 'Sales: detail'), url: '/dsw/index.html#/PHARMA/d/Pharma/VentesDetail.dashboard', groupe: 'dash' },
  { id: 'stocks', icon: '📦', label: L('Stocks et mouvements', 'Stock and movements'), url: '/dsw/index.html#/PHARMA/d/Pharma/Stocks.dashboard', groupe: 'dash' },
  { id: 'anaV', icon: '🧪', label: 'Analyzer · PharmaVentes', url: '/csp/pharma/_DeepSee.UI.Analyzer.zen?CUBE=PharmaVentes.cube&$NAMESPACE=PHARMA', groupe: 'analyzer' },
  { id: 'anaS', icon: '🧪', label: 'Analyzer · PharmaStocks', url: '/csp/pharma/_DeepSee.UI.Analyzer.zen?CUBE=PharmaStocks.cube&$NAMESPACE=PHARMA', groupe: 'analyzer' },
];

@Component({
  selector: 'app-bi',
  template: `
    <h1>{{ L('Analyses BI', 'BI analytics') }}</h1>
    <p class="muted">{{ L('Cubes PharmaVentes et PharmaStocks (temps réel) : tableaux de bord et Analyzer, sans quitter le portail.', 'PharmaVentes and PharmaStocks cubes (real time): dashboards and Analyzer, without leaving the portal.') }}</p>
    <div class="tabs">
      @for (v of vues; track v.id) { <button [class.sec]="v.id !== current()" (click)="current.set(v.id)">{{ v.icon }} {{ v.label }}</button> }
    </div>
    <iframe [src]="frame()" title="BI"></iframe>`,
  styles: `.tabs { display: flex; gap: .5rem; align-items: center; flex-wrap: wrap; margin: .6rem 0; }
    iframe { width: 100%; height: calc(100vh - 12rem); min-height: 32rem; border: 1px solid #d8dee9; border-radius: 8px; background: #fff; }`,
})
export class Bi {
  private readonly san = inject(DomSanitizer);
  protected readonly L = L;
  protected readonly vues = VUES;
  protected readonly current = signal(VUES[0].id);
  protected readonly frame = computed(() => this.san.bypassSecurityTrustResourceUrl(VUES.find(v => v.id === this.current())!.url));
}
