import { Injectable, computed, signal } from '@angular/core';
import { HttpInterceptorFn } from '@angular/common/http';
import { CanActivateFn, Router } from '@angular/router';
import { inject } from '@angular/core';
import { tap } from 'rxjs';

const KEY = 'pharma-ui.auth';

/** Compte IRIS de démonstration (créé par Pharma.Setup:Workflow) : mot de passe commun IRIS4Good/ (créés dans iris-merge.cpf), rôles de workflow indiqués à titre d'information. */
export interface DemoAccount { user: string; label: string; roles: string[]; }
export const DEMO_PASSWORD = 'IRIS4Good/';
export const DEMO_ACCOUNTS: DemoAccount[] = [
  { user: 'pharmacien.resp', label: 'Pharmacien responsable', roles: ['Validation commandes'] },
  { user: 'logistique.resp', label: 'Responsable logistique', roles: ['Validation commandes'] },
  { user: 'direction.co', label: 'Direction commerciale', roles: ['Validation commandes', 'Direction commerciale'] },
];

interface Credentials { user: string; token: string; }

/** Identifiants conservés pour l'onglet seulement (sessionStorage) ; envoyés en HTTP Basic à /pharma/api. */
@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly creds = signal<Credentials | null>(this.restore());
  constructor() { const t = this.creds()?.token; if (t) this.cookie(t); }
  readonly user = computed(() => this.creds()?.user ?? null);
  readonly token = computed(() => this.creds()?.token ?? null);
  readonly account = computed(() => DEMO_ACCOUNTS.find(a => a.user === this.user()) ?? null);

  login(user: string, password: string) {
    // btoa ne gère pas l'Unicode : on encode d'abord en UTF-8
    const bytes = new TextEncoder().encode(`${user}:${password}`);
    const token = btoa(String.fromCharCode(...bytes));
    const c = { user, token };
    this.creds.set(c);
    sessionStorage.setItem(KEY, JSON.stringify(c));
    this.cookie(token);
  }

  logout() { this.creds.set(null); sessionStorage.removeItem(KEY); this.cookie(null); }

  /** Cookie de session (SameSite=Strict) lu par le nginx du portail pour authentifier les pages IRIS affichées dans le portail ; supprimé à la déconnexion. */
  private cookie(token: string | null) {
    document.cookie = token ? `pharma_auth=${token}; path=/; SameSite=Strict` : 'pharma_auth=; path=/; max-age=0; SameSite=Strict';
  }

  private restore(): Credentials | null {
    try { return JSON.parse(sessionStorage.getItem(KEY) ?? 'null'); } catch { return null; }
  }
}

export const authGuard: CanActivateFn = () =>
  inject(AuthService).token() ? true : inject(Router).parseUrl('/login');

export const authInterceptor: HttpInterceptorFn = (req, next) => {
  const auth = inject(AuthService);
  const router = inject(Router);
  const token = auth.token();
  // une requête qui porte déjà son Authorization (scénarios de démo « en tant que ») n'est pas modifiée
  if (!token || !req.url.startsWith('/pharma/api') || req.headers.has('Authorization')) return next(req);
  return next(req.clone({ setHeaders: { Authorization: `Basic ${token}` } })).pipe(
    tap({ error: e => { if (e.status === 401) { auth.logout(); router.navigateByUrl('/login'); } } }),
  );
};
