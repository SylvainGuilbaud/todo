import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, inject } from '@angular/core';
import { RouterLink } from '@angular/router';
import { DeepSeeService } from '../deepsee/deepsee.service';

@Component({
  selector: 'app-dashboard-list',
  imports: [RouterLink],
  template: `
    <h1>Tableaux de bord</h1>
    @if (list.error(); as e) { <p class="error">{{ e.message }}</p> }
    @else if (list.isLoading()) { <p class="muted">Chargement…</p> }
    @for (g of groups(); track g.folder) {
      <h2>{{ g.folder }}</h2>
      <ul>
        @for (d of g.items; track d.fullName) {
          <li><a routerLink="/dashboard" [queryParams]="{ name: d.fullName }">{{ d.name }}</a>
            <span class="muted"> · modifié le {{ d.lastModified }}</span></li>
        }
      </ul>
    }`,
})
export class DashboardList {
  private readonly api = inject(DeepSeeService);
  protected readonly list = rxResource({ stream: () => this.api.dashboards() });
  protected readonly groups = computed(() => {
    const byFolder = new Map<string, NonNullable<ReturnType<typeof this.list.value>>>();
    for (const d of this.list.value() ?? []) {
      const folder = d.fullName.includes('/') ? d.fullName.slice(0, d.fullName.lastIndexOf('/')) : '(racine)';
      byFolder.set(folder, [...(byFolder.get(folder) ?? []), d]);
    }
    return [...byFolder].map(([folder, items]) => ({ folder, items }));
  });
}
