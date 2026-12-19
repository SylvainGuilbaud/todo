import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, map } from 'rxjs';
import { AuthService } from './auth.service';
import { dataLabel, formatNumber } from '../i18n';
import {
  CubeItem, Envelope, FilterMember, Grid, RawResult,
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

  /** Valeurs possibles d'un filtre, p. ex. cube « MeteoObservation », spec « [Geographie].[H1].[Pays] ». */
  filterMembers(cube: string, spec: string): Observable<FilterMember[]> {
    return this.unwrap(this.http.get<Envelope<{ FilterMembers: FilterMember[] }>>(
      this.url(`Info/FilterMembers/${encodeURIComponent(cube)}/${encodeURIComponent(spec)}`),
    )).pipe(map(r => r.FilterMembers));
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
  const label = (t: { Members: { Name: string }[] }) => t.Members.map(m => dataLabel(m.Name)).join(' / ');
  const axes = raw.Result.Axes;
  const columns = (axes[0]?.Tuples ?? []).map(label);
  const colKeys = (axes[0]?.Tuples ?? []).map(t => (t as { MemberInfo?: { memberKey: string }[] }).MemberInfo?.[0]?.memberKey ?? '');
  const rowTuples = axes[1]?.Tuples ?? [];
  const cells = raw.Result.CellData ?? [];
  const n = columns.length;
  const rows = (rowTuples.length ? rowTuples : [{ Members: [{ Name: '' }], MemberInfo: [] }]).map((t, r) => {
    const slice = cells.slice(r * n, (r + 1) * n);
    return {
      label: label(t),
      key: (t as { MemberInfo?: { memberKey: string }[] }).MemberInfo?.[0]?.memberKey ?? '',
      members: t.Members.map((m, i) => ({ name: dataLabel(m.Name), level: (t as { MemberInfo?: { levelName?: string }[] }).MemberInfo?.[i]?.levelName ?? '' })),
      values: slice.map(c => (typeof c.ValueLogical === 'number' ? c.ValueLogical : null)),
      formatted: slice.map(c => (typeof c.ValueLogical === 'number' ? formatNumber(c.ValueLogical, c.Format) : (c.ValueFormatted ?? ''))),
    };
  });
  return { columns, colKeys, rows, mdx: raw.Info.MDXText };
}

