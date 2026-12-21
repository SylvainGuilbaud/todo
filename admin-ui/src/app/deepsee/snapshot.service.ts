import { Injectable, computed, inject, signal } from '@angular/core';
import { DeepSeeService } from './deepsee.service';
import { CUBE, DERNIER } from './queries';
import { LOCALE } from '../i18n';

const KEY = 'admin-ui.capture';
const KEY_DB = 'admin-ui.database';
export const BASE_LEVEL = '[Base].[H1].[Base]';
const FMT = new Intl.DateTimeFormat(LOCALE, { dateStyle: 'long', timeStyle: 'short' });

/** « 2026-12-18 17:45:00 » (clé du membre Capture du cube) -> date et heure locales lisibles. */
export function formatCapture(ts: string | null) {
  const m = ts ? /^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})/.exec(ts) : null;
  return m ? FMT.format(new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5])) : (ts ?? '–');
}

/** Capture (date et heure du cliché de taille des globales) choisie : filtre commun à tous les écrans. */
@Injectable({ providedIn: 'root' })
export class SnapshotService {
  private readonly api = inject(DeepSeeService);

  /** Toutes les captures disponibles, de la plus récente à la plus ancienne. */
  readonly captures = signal<string[]>([]);
  /** 'latest' (par défaut), 'all' (toutes, cumul) ou la clé d'une capture. */
  readonly choice = signal<string>(sessionStorage.getItem(KEY) ?? 'latest');
  readonly latest = computed(() => this.captures()[0] ?? null);
  /** Bases de données mesurées (répertoires). */
  readonly databases = signal<string[]>([]);
  /** '' = toutes les bases (vue transverse), sinon le répertoire d'une base. */
  readonly database = signal<string>(sessionStorage.getItem(KEY_DB) ?? '');

  /** Clauses %FILTER à ajouter aux requêtes MDX. */
  readonly filters = computed<string[]>(() => {
    const c = this.choice();
    const f = c === 'all' ? [] : [c === 'latest' ? DERNIER : `[Capture].[H1].[Capture].&[${c}]`];
    return [...f, ...this.dbFilters()];
  });

  /** Filtre sur la base choisie (vide : vue transverse). */
  readonly dbFilters = computed<string[]>(() => (this.database() ? [`${BASE_LEVEL}.&[${this.database()}]`] : []));

  selectDatabase(dir: string) {
    this.database.set(dir);
    sessionStorage.setItem(KEY_DB, dir);
  }

  select(choice: string) {
    this.choice.set(choice);
    sessionStorage.setItem(KEY, choice);
  }

  refresh() {
    this.api.executeMdx(`SELECT {[Measures].[Globales]} ON 0, NON EMPTY [Capture].[H1].[Capture].Members ON 1 FROM [${CUBE}]`).subscribe({
      next: g => {
        const list = g.rows.map(r => r.key || r.label).sort().reverse();
        this.captures.set(list);
        // une capture mémorisée qui n'existe plus (purge) : retour à la dernière
        const c = this.choice();
        if (c !== 'latest' && c !== 'all' && !list.includes(c)) this.select('latest');
      },
      error: () => this.captures.set([]),
    });
    this.api.executeMdx(`SELECT {[Measures].[Globales]} ON 0, NON EMPTY ${BASE_LEVEL}.Members ON 1 FROM [${CUBE}]`).subscribe({
      next: g => {
        const list = g.rows.map(r => r.key || r.label).sort();
        this.databases.set(list);
        if (this.database() && !list.includes(this.database())) this.selectDatabase('');
      },
      error: () => this.databases.set([]),
    });
  }
}
