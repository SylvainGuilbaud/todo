import { rxResource } from '@angular/core/rxjs-interop';
import { Component, computed, effect, inject, signal, untracked } from '@angular/core';
import { DeepSeeService } from '../deepsee/deepsee.service';
import { Grid } from '../deepsee/deepsee.models';
import { MEASURES, famillePath, from } from '../deepsee/queries';
import { FamilyService } from '../deepsee/families';
import { T } from '../i18n';
import { SnapshotService } from '../deepsee/snapshot.service';

interface Node {
  label: string;
  key: string;
  family: string;            // famille d'origine (couleur)
  path: string[];            // clés des membres Famille > Classe > Globale
  values: (number | null)[]; // Mo utilisés, Mo alloués, nombre de globales
  formatted: string[];
  open: boolean;
  loading: boolean;
  children: Node[] | null;   // null : pas encore chargés
}
const LEAF_DEPTH = 2;        // niveau Globale : pas d'enfants
const LEVELS = ['Famille', 'Classe', 'Globale'];

/** Famille > Classe > Globale en arbre à déplier : chaque ouverture lance un MDX « .Children » (drilldown) avec le sous-total du parent. */
@Component({
  selector: 'app-explorer',
  template: `
    <h1>{{ t.exTitle }}</h1>
    <p class="muted">{{ t.exIntro }}</p>
    <div class="bar">
      <label>{{ t.sizeRange }}
        <select (change)="taille.set($any($event.target).value)">
          <option value="">{{ t.all }}</option>
          @for (t of tailles.value() ?? []; track t.value) { <option [value]="t.value">{{ t.text }}</option> }
        </select>
      </label>
      <label>{{ t.search }}
        <input [value]="search()" (input)="onSearch($any($event.target).value)" [placeholder]="t.searchPh">
      </label>
      <button type="button" (click)="expandAll()">{{ t.expandAll }}</button>
      <button type="button" (click)="collapseAll()">{{ t.collapseAll }}</button>
    </div>
    @if (error()) { <p class="error">{{ error() }}</p> }
    <table>
      <thead><tr><th>{{ t.treeHead }}</th><th>{{ t.usedMb }}</th><th>{{ t.allocMb }}</th><th>{{ t.globalsWord }}</th><th class="share"></th></tr></thead>
      <tbody>
        @for (r of rows(); track r.node.path.join('|')) {
          <tr [class]="'d' + r.depth" [class.nocls]="r.node.key === 'Sans classe'" (click)="toggle(r.node, r.depth)">
            <td [style.padding-left.rem]="0.5 + r.depth * 1.4" [style.border-left]="'4px solid ' + color(r.node)">
              @if (r.depth < 2) { <span class="tw">{{ r.node.loading ? '…' : r.node.open ? '▾' : '▸' }}</span> } @else { <span class="tw"></span> }
              {{ r.node.label }}
            </td>
            <td class="n">{{ r.node.formatted[0] }}</td><td class="n">{{ r.node.formatted[1] }}</td><td class="n">{{ r.node.formatted[2] }}</td>
            <td class="share"><i [style.width.%]="share(r.node)" [style.background]="color(r.node)"></i></td>
          </tr>
        }
      </tbody>
    </table>`,
  styles: `
    table { border-collapse: collapse; background: #fff; width: 100%; font-size: .9rem; }
    th, td { padding: .25rem .5rem; border-bottom: 1px solid #e3e6ea; white-space: nowrap; }
    thead th { background: #eef1f5; text-align: right; position: sticky; top: 0; } thead th:first-child { text-align: left; }
    td.n { text-align: right; font-variant-numeric: tabular-nums; }
    tr { cursor: pointer; } tr:hover { background: #f5f8ff; } tr.d0 { font-weight: 600; background: #f7f9fc; } tr.d2 { cursor: default; color: #445; }
    tr.nocls td:first-child { color: #9ca3af; }
    .tw { display: inline-block; width: 1rem; }
    .share { width: 10rem; } .share i { display: block; height: .6rem; background: #3b82f6; border-radius: 2px; }
    button { padding: .35rem .8rem; background: #1f3a5f; color: #fff; border: 0; border-radius: 4px; cursor: pointer; }`,
})
export class Explorer {
  protected readonly t = T;
  private readonly api = inject(DeepSeeService);
  private readonly fams = inject(FamilyService);
  color(n: Node) { return n.key === 'Sans classe' ? '#b8bec8' : this.fams.color(n.family); }
  private readonly snap = inject(SnapshotService);
  readonly taille = signal('');
  readonly search = signal('');
  readonly error = signal('');
  readonly roots = signal<Node[]>([]);

  readonly tailles = rxResource({ stream: () => this.api.filterMembers('ADMINGLOBALSIZE', '[Taille].[H1].[Tranche]') });

  /** Familles (premier niveau) : rechargées quand un filtre change. */
  private readonly families = rxResource({
    params: () => ({ c: this.snap.choice(), t: this.taille() }),
    stream: ({ params }) => this.api.executeMdx(this.mdx(params.t, '[Famille].[H1].[Famille].Members')),
  });
  private readonly version = signal(0);   // incrémenté quand l'arbre (mutable) change

  constructor() {
    effect(() => {
      const g = this.families.value();
      const err = this.families.error();
      untracked(() => {
        if (g) this.roots.set(g.rows.map(r => this.node(r, [])));
        this.error.set(err ? (err as Error).message ?? String(err) : '');
      });
    });
  }

  private mdx(t: string, set: string, extra: string[] = []) {
    const filters = [...this.snap.filters(), ...(t ? [`[Taille].[H1].[Tranche].${t}`] : []), ...extra];
    return `SELECT ${MEASURES} ON 0, NON EMPTY ${set} ON 1 ${from(filters)}`;
  }

  /** Enfants d'un nœud. Une classe présente dans plusieurs familles (« Sans classe »…) n'est pas adressable par son chemin Famille › Classe :
   *  ses globales sont donc lues en filtrant sur la famille et sur la classe. */
  private childrenMdx(path: string[]) {
    if (path.length >= 2) return this.mdx(this.taille(), '[Globale].[H1].[Globale].Members',
      [`[Famille].[H1].[Famille].&[${path[0]}]`, `[Classe].[H1].[Classe].&[${path[1]}]`]);
    return this.mdx(this.taille(), `${famillePath(path)}.Children`);
  }

  private familyOf(key: string) { return key; }

  private node(r: Grid['rows'][number], parent: string[]): Node {
    const key = r.key || r.label;
    return { label: r.label, key, family: parent.length ? this.familyOf(parent[0]) : key, path: [...parent, key], values: r.values, formatted: r.formatted, open: false, loading: false, children: null };
  }

  /** Les lignes visibles, aplaties, filtrées par la recherche (sur les nœuds déjà chargés). */
  readonly rows = computed(() => {
    const q = this.search().trim().toLowerCase();
    const out: { node: Node; depth: number }[] = [];
    const walk = (nodes: Node[], depth: number) => {
      for (const n of nodes) {
        const match = !q || n.label.toLowerCase().includes(q) || (n.children?.some(c => this.matches(c, q)) ?? false);
        if (!match) continue;
        out.push({ node: n, depth });
        if ((n.open || q) && n.children) walk(n.children, depth + 1);
      }
    };
    this.roots(); this.version();
    walk(this.roots(), 0);
    return out;
  });
  private matches(n: Node, q: string): boolean { return n.label.toLowerCase().includes(q) || (n.children?.some(c => this.matches(c, q)) ?? false); }

  share(n: Node) {
    const total = this.roots().reduce((s, r) => s + (r.values[0] ?? 0), 0);
    return total ? Math.min(100, ((n.values[0] ?? 0) / total) * 100) : 0;
  }

  toggle(n: Node, depth: number) {
    if (depth >= LEAF_DEPTH) return;
    if (n.open) { n.open = false; this.version.update(v => v + 1); return; }
    if (n.children) { n.open = true; this.version.update(v => v + 1); return; }
    n.loading = true;
    this.version.update(v => v + 1);
    this.api.executeMdx(this.childrenMdx(n.path)).subscribe({
      next: g => { n.children = g.rows.map(r => this.node(r, n.path)); n.open = true; n.loading = false; this.version.update(v => v + 1); },
      error: e => { n.loading = false; this.error.set(e.message ?? String(e)); this.version.update(v => v + 1); },
    });
  }

  /** La recherche porte sur les lignes chargées : on charge d'abord les classes de chaque famille (sans les déplier). */
  onSearch(v: string) {
    this.search.set(v);
    if (!v.trim()) return;
    for (const r of this.roots()) {
      if (r.children || r.loading) continue;
      r.loading = true;
      this.api.executeMdx(this.mdx(this.taille(), `${famillePath(r.path)}.Children`)).subscribe({
        next: g => { r.children = g.rows.map(x => this.node(x, r.path)); r.loading = false; this.version.update(n => n + 1); },
        error: e => { r.loading = false; this.error.set(e.message ?? String(e)); },
      });
    }
  }

  expandAll() { for (const r of this.roots()) if (!r.open) this.toggle(r, 0); }
  collapseAll() { const walk = (ns: Node[]) => ns.forEach(n => { n.open = false; if (n.children) walk(n.children); }); walk(this.roots()); this.version.update(v => v + 1); }
}
