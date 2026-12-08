import { Injectable, computed, signal } from '@angular/core';

const KEY = 'analytics-ui.auth';

interface Credentials { user: string; token: string; namespace: string; }

/** Identifiants conservés pour l'onglet seulement (sessionStorage) ; envoyés en HTTP Basic à /api/deepsee. */
@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly creds = signal<Credentials | null>(this.restore());
  readonly user = computed(() => this.creds()?.user ?? null);
  readonly namespace = computed(() => this.creds()?.namespace ?? 'TODO');
  readonly token = computed(() => this.creds()?.token ?? null);

  login(user: string, password: string, namespace: string) {
    // btoa ne gère pas l'Unicode : on encode d'abord en UTF-8
    const bytes = new TextEncoder().encode(`${user}:${password}`);
    const token = btoa(String.fromCharCode(...bytes));
    this.set({ user, token, namespace });
  }

  logout() { this.creds.set(null); sessionStorage.removeItem(KEY); }

  private set(c: Credentials) {
    this.creds.set(c);
    sessionStorage.setItem(KEY, JSON.stringify(c));
  }

  private restore(): Credentials | null {
    try { return JSON.parse(sessionStorage.getItem(KEY) ?? 'null'); } catch { return null; }
  }
}
