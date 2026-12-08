import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, inject, input, linkedSignal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { forkJoin, of, switchMap } from 'rxjs';
import { DeepSeeService } from '../deepsee/deepsee.service';
import { DashboardDef, FilterMember } from '../deepsee/deepsee.models';
import { Widget } from '../widgets/widget';

interface FilterSpec { label: string; spec: string; members: FilterMember[]; }

@Component({
  selector: 'app-dashboard-view',
  imports: [RouterLink, Widget],
  template: `
    <p><a routerLink="/">← Tableaux de bord</a></p>
    @if (dash.error(); as e) { <p class="error">{{ e.message }}</p> }
    @else if (dash.value(); as d) {
      <h1>{{ d.title || d.name }}</h1>
      <p class="muted">{{ d.description }}</p>

      <div class="filters">
        @for (f of filterSpecs(); track f.spec) {
          <label>{{ f.label }}
            <select (change)="setFilter(f.spec, $any($event.target).value)">
              <option value="">(tous)</option>
              @for (m of f.members; track m.value) { <option [value]="m.value">{{ m.text }}</option> }
            </select>
          </label>
        }
      </div>

      <div class="grid" [style.grid-template-columns]="'repeat(' + d.gridCols + ', 1fr)'">
        @for (w of d.widgets; track w.name) {
          <app-widget [def]="w" [filters]="filters()" [style]="place(d, w.name)" />
        }
      </div>
    } @else { <p class="muted">Chargement…</p> }`,
  styles: `
    .filters { display: flex; flex-wrap: wrap; gap: 1rem; margin-bottom: 1rem; }
    .filters label { display: grid; font-size: .8rem; gap: .15rem; }
    .filters select { min-width: 10rem; padding: .25rem; }
    .grid { display: grid; gap: .8rem; grid-auto-rows: 80px; }`,
})
export class DashboardView {
  /** Paramètre de requête ?name=Meteo/Pays (voir withComponentInputBinding). */
  readonly name = input.required<string>();
  private readonly api = inject(DeepSeeService);

  protected readonly dash = rxResource({ params: () => this.name(), stream: ({ params }) => this.api.dashboard(params) });

  /** Filtres du tableau de bord : contrôles « applyFilter » de ses widgets, dédoublonnés ; membres lus dans le cube du premier pivot. */
  protected readonly filterSpecs$ = rxResource({
    params: () => this.dash.value(),
    stream: ({ params: d }) => {
      const first = d.widgets.find(w => w.dataSource);
      const specs = new Map<string, string>();
      for (const w of d.widgets) for (const c of w.controls ?? []) {
        if (c.action === 'applyFilter' && c.targetProperty && !specs.has(c.targetProperty)) specs.set(c.targetProperty, c.label || c.targetProperty);
      }
      if (!first || !specs.size) return of([] as FilterSpec[]);
      return this.api.pivotDef(first.dataSource).pipe(
        switchMap(p => forkJoin([...specs].map(([spec, label]) =>
          this.api.filterMembers(p.cubeName, spec).pipe(
            switchMap(members => of({ label, spec, members })),
          )))),
      );
    },
  });
  protected readonly filterSpecs = computed(() => this.filterSpecs$.value() ?? []);

  private readonly selected = linkedSignal<string, Record<string, string>>({ source: this.name, computation: () => ({}) });
  protected readonly filters = computed(() =>
    Object.entries(this.selected()).filter(([, v]) => v).map(([spec, v]) => `${spec}.${v}`));

  setFilter(spec: string, value: string) { this.selected.update(s => ({ ...s, [spec]: value })); }

  protected place(d: DashboardDef, widget: string) {
    const g = d.widgetsGeometry.find(x => x.name === widget);
    return g ? { 'grid-area': `${g.homeRow + 1} / ${g.homeCol + 1} / span ${g.rowSpan} / span ${g.colSpan}` } : {};
  }
}
