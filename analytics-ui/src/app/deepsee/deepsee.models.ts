/** Réponses brutes de l'API %DeepSee.REST.v3 (seuls les champs utilisés sont typés). */
export interface Envelope<T> {
  Info: { Error: string | { ErrorCode: string; ErrorMessage: string } };
  Result: T;
}

export interface FolderItem { fullName: string; name: string; lastModified: string; itemType: string; }
export interface CubeItem { name: string; displayName: string; type: string; }

export interface WidgetControl {
  action: string;
  target: string;
  targetProperty: string;
  label: string;
  type: string;
}

export interface WidgetDef {
  name: string;
  title: string;
  type: string;      // pivot | portlet | ...
  subtype: string;   // columnChart, lineChart, pivot, DSW.Addons.worldMap...
  dataSource: string;
  controls?: WidgetControl[];
}

export interface GeometryDef { name: string; homeRow: number; homeCol: number; rowSpan: number; colSpan: number; }

export interface DashboardDef {
  name: string;
  fullName: string;
  title: string;
  description: string;
  gridCols: number;
  gridRows: number;
  widgets: WidgetDef[];
  widgetsGeometry: GeometryDef[];
}

export interface PivotDef { cubeName: string; baseMDX: string; }

interface RawTuple { Members: { Name: string }[]; }
export interface RawResult {
  Info: { Error: string | { ErrorMessage: string }; MDXText: string; RowCount: number; ColCount: number; Cube: string };
  Result: { Axes: { Tuples: RawTuple[] }[]; CellData: { ValueLogical: number | string | null; ValueFormatted: string }[] };
}

export interface FilterMember { text: string; value: string; }

/** Résultat aplati : lignes × colonnes. */
export interface Grid {
  columns: string[];
  rows: { label: string; values: (number | null)[]; formatted: string[] }[];
  mdx: string;
}
