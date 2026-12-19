import { Injectable, inject } from '@angular/core';
import { Observable, forkJoin, map, of, shareReplay, switchMap } from 'rxjs';
import { DeepSeeService } from './deepsee.service';
import { DERNIER, from } from './queries';

/** Code couleur des familles (même palette que le notebook todo-globales-classes). */
const PALETTE: Record<string, string> = {
  'Application': '#2563eb',
  'BI / cubes (DeepSee)': '#c026d3',
  'Interopérabilité (Ens, messages de flux)': '#ea580c',
  'Autres': '#6b7280',
};
const FALLBACK = ['#0f766e', '#ca8a04', '#be123c', '#4d7c0f', '#0e7490'];

export interface FamilyMap {
  families: string[];                 // dans l'ordre des lignes renvoyées
  classToFamily: Map<string, string>; // clé de classe -> clé de famille (la plus volumineuse en cas de nom partagé, p. ex. « Sans classe »)
}

/** Familles et leur couleur ; classe -> famille (les enfants de chaque famille dans la hiérarchie Famille › Owner). */
@Injectable({ providedIn: 'root' })
export class FamilyService {
  private readonly api = inject(DeepSeeService);

  readonly map$: Observable<FamilyMap> = this.api
    .executeMdx(`SELECT {[Measures].[MoUtilises]} ON 0, NON EMPTY [Famille].[H1].[Famille].Members ON 1 ${from([DERNIER])}`)
    .pipe(
      switchMap(g => {
        const fams = g.rows;
        if (!fams.length) return of({ families: [], classToFamily: new Map() } as FamilyMap);
        return forkJoin(fams.map(f => this.api.executeMdx(
          `SELECT {[Measures].[MoUtilises]} ON 0, NON EMPTY [Famille].[H1].[Famille].&[${f.key || f.label}].Children ON 1 ${from([DERNIER])}`,
        ))).pipe(map(children => {
          const classToFamily = new Map<string, string>();
          const best = new Map<string, number>();
          children.forEach((c, i) => c.rows.forEach(r => {
            const v = r.values[0] ?? 0, k = r.key || r.label;
            if (!classToFamily.has(k) || v > (best.get(k) ?? -1)) { classToFamily.set(k, fams[i].key || fams[i].label); best.set(k, v); }
          }));
          return { families: fams.map(f => f.key || f.label), classToFamily };
        }));
      }),
      shareReplay(1),
    );

  color(family: string | undefined, families: string[] = []) {
    if (!family) return '#9ca3af';
    return PALETTE[family] ?? FALLBACK[Math.max(0, families.indexOf(family)) % FALLBACK.length];
  }
}
