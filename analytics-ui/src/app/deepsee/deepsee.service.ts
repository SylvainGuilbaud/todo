import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, map } from 'rxjs';
import { AuthService } from './auth.service';
import {
  CubeItem, DashboardDef, Envelope, FilterMember, FolderItem, Grid, PivotDef, RawResult,
} from './deepsee.models';

/** Client de l'API REST %DeepSee.REST.v3 : /api/deepsee/v3/{namespace}/{Info|Data|Command}/... */
@Injectable({ providedIn: 'root' })
export class DeepSeeService {
  private readonly http = inject(HttpClient);
  private readonly auth = inject(AuthService);

  private url(path: string) {
    return `/api/deepsee/v3/${encodeURIComponent(this.auth.namespace())}/${path}`;
  }

  /** Les erreurs applicatives arrivent en HTTP 200 dans Info.Error : on les convertit en erreurs RxJS. */
  private unwrap<T>(o: Observable<Envelope<T>>): Observable<T> {
    return o.pipe(
      map(r => {
        const err = r.Info?.Error;
        if (err) throw new Error(typeof err === 'string' ? err : err.ErrorMessage);
        return r.Result;
      }),
    );
  }

  /** Ouvre la session : renvoie la liste des cubes (sert aussi à valider les identifiants). */
  cubes() {
    return this.unwrap(this.http.get<Envelope<{ Cubes: CubeItem[] }>>(this.url('Info/Cubes'))).pipe(map(r => r.Cubes));
  }

  dashboards() {
    return this.unwrap(this.http.get<Envelope<{ Dashboards: FolderItem[] }>>(this.url('Info/Dashboards')))
      .pipe(map(r => r.Dashboards));
  }

  dashboard(fullName: string) {
    const name = fullName.endsWith('.dashboard') ? fullName : `${fullName}.dashboard`;
    return this.unwrap(this.http.get<Envelope<DashboardDef>>(this.url(`Data/GetDashboard/${name}`)));
  }

  pivotDef(pivot: string) {
    return this.unwrap(this.http.get<Envelope<PivotDef>>(this.url(`Data/GetPivot/${pivot}`)));
  }

  /** Valeurs possibles d'un filtre, p. ex. cube « MeteoObservation », spec « [Geographie].[H1].[Pays] ». */
  filterMembers(cube: string, spec: string): Observable<FilterMember[]> {
    return this.unwrap(this.http.get<Envelope<{ FilterMembers: FilterMember[] }>>(
      this.url(`Info/FilterMembers/${encodeURIComponent(cube)}/${encodeURIComponent(spec)}`),
    )).pipe(map(r => r.FilterMembers));
  }

  /** filters : expressions complètes, p. ex. « [Geographie].[H1].[Pays].&[France] ». */
  executePivot(pivot: string, filters: string[] = []): Observable<Grid> {
    return this.grid(this.http.post<RawResult>(this.url('Data/PivotExecute'), { PIVOT: pivot, FILTERS: filters }));
  }

  executeMdx(mdx: string): Observable<Grid> {
    return this.grid(this.http.post<RawResult>(this.url('Data/MDXExecute'), { MDX: mdx }));
  }

  private grid(o: Observable<RawResult>): Observable<Grid> {
    return o.pipe(map(raw => {
      const err = raw.Info?.Error;
      if (err) throw new Error(typeof err === 'string' ? err : err.ErrorMessage);
      return toGrid(raw);
    }));
  }
}

/** Axe 0 = colonnes, axe 1 = lignes ; CellData est une liste plate, ligne par ligne. */
export function toGrid(raw: RawResult): Grid {
  const label = (t: { Members: { Name: string }[] }) => t.Members.map(m => m.Name).join(' / ');
  const axes = raw.Result.Axes;
  const columns = (axes[0]?.Tuples ?? []).map(label);
  const rowTuples = axes[1]?.Tuples ?? [];
  const cells = raw.Result.CellData ?? [];
  const n = columns.length;
  const rows = (rowTuples.length ? rowTuples : [{ Members: [{ Name: '' }] }]).map((t, r) => {
    const slice = cells.slice(r * n, (r + 1) * n);
    return {
      label: label(t),
      values: slice.map(c => (typeof c.ValueLogical === 'number' ? c.ValueLogical : null)),
      formatted: slice.map(c => c.ValueFormatted ?? ''),
    };
  });
  return { columns, rows, mdx: raw.Info.MDXText };
}

