import { L } from './i18n';
import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, concat, map } from 'rxjs';

/** Résultat d'une requête DeepSee mis à plat : colonnes (axe 0) et lignes (axe 1). */
/** Détail d'une cellule MDX : lignes de la table source (listing du cube), obtenues par DRILLTHROUGH (requête SQL dans le contexte de la cellule). */
export interface Detail { colonnes: string[]; lignes: (string | number)[][]; /** true tant que le complément est en cours de chargement */ partiel?: boolean; }

export interface Grille { colonnes: string[]; lignes: { libelle: string; valeurs: number[]; cle?: string; niveau?: string; dim?: string; hier?: string }[]; mdx: string; }

/** Niveau d'une hiérarchie du cube (Info/Filters) : « [Pharmacie].[H1].[Region] » et son libellé. */
export interface Niveau { caption: string; dim: string; hier: string; niveau: string; }
/** Membre sélectionné lors d'un drill-down (filtre de contexte). */
export interface Membre { dim: string; hier: string; niveau: string; cle: string; nom: string; }
/** cle / niveau : clé du membre et niveau de la hiérarchie (MemberInfo de la réponse DeepSee), pour le drill-down. */

interface Brut {
  Info: { Error?: string | { ErrorMessage: string }; MDXText: string };
  Result: { Axes: { Tuples: { Members: { Name: string }[]; MemberInfo?: { memberKey?: string; levelName?: string; dimName?: string; hierName?: string }[] }[] }[]; CellData?: { ValueLogical?: number | string }[] };
}

const NS = 'PHARMA';

/** Client de l'API REST DeepSee d'IRIS (%DeepSee.REST.v3) : /api/deepsee/v3/PHARMA/Data/{PivotExecute|MDXExecute}.
 *  Même origine que le portail : le nginx relaie vers IRIS avec le compte connecté (cookie pharma_auth). */
@Injectable({ providedIn: 'root' })
export class DeepSee {
  private readonly http = inject(HttpClient);
  private readonly base = `/api/deepsee/v3/${NS}/Data`;

  /** Exécute un pivot enregistré (dossier « Pharma/Pivots »), avec d'éventuels filtres MDX. */
  pivot(nom: string, filtres: string[] = []): Observable<Grille> {
    return this.http.post<Brut>(`${this.base}/PivotExecute`, { PIVOT: `Pharma/Pivots/${nom}.pivot`, FILTERS: filtres }).pipe(map(aplatir));
  }

  /** Exécute une requête MDX sur un cube (PharmaVentes, PharmaStocks). */
  /** Dimensions du cube : tous les niveaux de ses hiérarchies, dans l'ordre de définition (API Info/Filters). */
  niveaux(cube: string): Observable<Niveau[]> {
    return this.http.get<{ Result: { Filters: { caption: string; value: string }[] } }>(`/api/deepsee/v3/${NS}/Info/Filters/${cube}`).pipe(map(r =>
      r.Result.Filters.flatMap(f => { const m = /^\[([^\]]+)\]\.\[([^\]]+)\]\.\[([^\]]+)\]$/.exec(f.value); return m ? [{ caption: L(f.caption, f.caption), dim: m[1], hier: m[2], niveau: m[3] }] : []; })));
  }

  /** Membre MDX d'un niveau : « [Pharmacie].[H1].[Region].&[Occitanie] ». */
  static membre(m: { dim: string; hier: string; niveau: string; cle: string }) { return `[${m.dim}].[${m.hier}].[${m.niveau}].&[${String(m.cle).replace(/]/g, ']]')}]`; }
  /** Contexte (WHERE) : un membre par hiérarchie (le plus récent l'emporte), les autres dimensions se croisent. */
  static contexte(filtres: Membre[]) {
    const par = new Map<string, Membre>(); for (const f of filtres) par.set(`${f.dim}.${f.hier}`, f);
    return par.size ? ` WHERE (${[...par.values()].map(DeepSee.membre).join(',')})` : '';
  }

  /** Vue drill-down : les membres du niveau ``axe``, dans le contexte des membres déjà choisis. */
  vue(cube: string, mesures: string[], axe: { dim: string; hier: string; niveau: string }, filtres: Membre[], extra = ''): Observable<Grille> {
    return this.mdx(`SELECT {${mesures.map(m => `[Measures].[${m}]`).join(',')}} ON 0, NON EMPTY [${axe.dim}].[${axe.hier}].[${axe.niveau}].Members ON 1 FROM [${cube}]${DeepSee.contexte(filtres)}${extra}`);
  }

  /** DRILLTHROUGH : les lignes sources (listing du cube) du contexte, au plus ``max``. */
  detail(cube: string, filtres: Membre[], max = 10000, extra = ''): Observable<Detail> {
    // La sérialisation REST coûte ~2,4 ms/ligne (le SQL source est instantané) : première page vite, complément ensuite.
    const premier = 100;
    if (max <= premier) return this.detailBrut(cube, filtres, max, extra);
    return concat(
      this.detailBrut(cube, filtres, premier, extra).pipe(map(d => ({ ...d, partiel: d.lignes.length >= premier }))),
      this.detailBrut(cube, filtres, max, extra));
  }

  private detailBrut(cube: string, filtres: Membre[], max: number, extra = ''): Observable<Detail> {
    return this.http.post<{ Info: { Error?: string | { ErrorMessage: string } }; Result?: { children?: Record<string, string | number>[] } }>(
      `${this.base}/MDXDrillthrough`, { MDX: `DRILLTHROUGH MAXROWS ${max} SELECT {[Measures].[${cube === 'PharmaStocks' ? 'Entrees' : 'CA'}]} ON 0 FROM [${cube}]${DeepSee.contexte(filtres)}${extra}` }).pipe(map(r => {
      const err = r.Info?.Error; if (err) throw new Error(typeof err === 'string' ? err : err.ErrorMessage);
      const rows = r.Result?.children ?? [], colonnes = rows.length ? Object.keys(rows[0]) : [];
      return { colonnes, lignes: rows.map(o => colonnes.map(c => o[c])) };
    }));
  }

  mdx(requete: string): Observable<Grille> {
    return this.http.post<Brut>(`${this.base}/MDXExecute`, { MDX: requete }).pipe(map(aplatir));
  }
}

function aplatir(raw: Brut): Grille {
  const err = raw.Info?.Error;
  if (err) throw new Error(typeof err === 'string' ? err : err.ErrorMessage);
  const nom = (t: { Members: { Name: string }[] }) => t.Members.map(m => m.Name).join(' / ');
  const axes = raw.Result.Axes;
  const colonnes = (axes[0]?.Tuples ?? []).map(nom), lignesT = axes[1]?.Tuples ?? [];
  const cellules = raw.Result.CellData ?? [], n = colonnes.length;
  const lignes = (lignesT.length ? lignesT : [{ Members: [{ Name: '' }] }]).map((t, r) => ({
    libelle: nom(t), valeurs: cellules.slice(r * n, (r + 1) * n).map(c => Number(c.ValueLogical ?? 0) || 0),
    cle: t.MemberInfo?.[0]?.memberKey, niveau: t.MemberInfo?.[0]?.levelName, dim: t.MemberInfo?.[0]?.dimName, hier: t.MemberInfo?.[0]?.hierName,
  }));
  return { colonnes, lignes, mdx: raw.Info.MDXText };
}
