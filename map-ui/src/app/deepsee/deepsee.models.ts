/** Réponses brutes de l'API %DeepSee.REST.v3 (seuls les champs utilisés sont typés). */
export interface Envelope<T> {
  Info: { Error: string | { ErrorCode: string; ErrorMessage: string } };
  Result: T;
}

export interface CubeItem { name: string; displayName: string; type: string; }

interface RawTuple { Members: { Name: string }[]; MemberInfo?: { memberKey: string; levelName?: string }[]; }
export interface RawResult {
  Info: { Error: string | { ErrorMessage: string }; MDXText: string; RowCount: number; ColCount: number; Cube: string };
  Result: { Axes: { Tuples: RawTuple[] }[]; CellData: { ValueLogical: number | string | null; ValueFormatted: string }[] };
}

export interface FilterMember { text: string; value: string; }

/** Résultat aplati : lignes × colonnes. */
export interface Grid {
  columns: string[];
  rows: { label: string; key: string; members: { level: string; name: string }[]; values: (number | null)[]; formatted: string[] }[];
  mdx: string;
}
