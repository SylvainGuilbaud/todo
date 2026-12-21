import { Injectable, inject } from '@angular/core';
import { NavigationStart, Router } from '@angular/router';

/** Contexte d'écran mémorisé avant d'ouvrir une page IRIS (Visual Trace, Analyzer...) dans le portail : adresse de l'écran, libellé et état des composants. */
export interface Contexte { url: string; titre: string; etat: Record<string, unknown>; }
const CLE = 'pharma_retour';

/** Retour au contexte d'origine : l'écran qui ouvre une page IRIS mémorise son état (onglet, sélection, drill-down, pop-up de détail et page) ;
 *  le bouton « Retour » de la page IRIS (ou le bouton Précédent du navigateur) le restaure. Pile en sessionStorage : survit à un rechargement. */
@Injectable({ providedIn: 'root' })
export class Retour {
  private readonly router = inject(Router);
  /** Parties de l'état à restaurer, consommées une seule fois par les composants à leur création. */
  private aRestaurer: Record<string, unknown> | null = null;

  /** Vrai si l'écran d'origine vient de mémoriser son état détaillé juste avant la navigation. */
  private fraiche = false;
  private static readonly TITRES: Record<string, string> = {
    '/dashboard': 'Tableaux de bord', '/pilotage': 'Pilotage', '/scenarios': 'Scénarios de démo', '/worklist': 'Liste de travail', '/order': 'Nouvelle commande', '/suivi': 'Suivi',
  };

  constructor() {
    // Toute ouverture d'une page IRIS (/view) depuis un autre écran mémorise cet écran, même sans état détaillé : le bouton « Retour » est toujours proposé.
    this.router.events.subscribe(e => {
      if (!(e instanceof NavigationStart)) return;
      const cible = e.url.split('?')[0], origine = this.router.url.split('?')[0];
      if (cible === '/view' && origine !== '/view' && e.navigationTrigger === 'imperative' && !this.fraiche && Retour.TITRES[origine])
        this.ecrire([...this.lire(), { url: origine, titre: Retour.TITRES[origine], etat: {} }]);
      this.fraiche = false;
    });
  }

  private lire(): Contexte[] { try { return JSON.parse(sessionStorage.getItem(CLE) ?? '[]'); } catch { return []; } }
  private ecrire(p: Contexte[]) { sessionStorage.setItem(CLE, JSON.stringify(p.slice(-10))); }

  /** À appeler avant de quitter l'écran courant (le clic sur le lien déclenche ensuite la navigation). */
  memoriser(titre: string, etat: Record<string, unknown>) { this.fraiche = true; this.ecrire([...this.lire(), { url: this.router.url.split('?')[0], titre, etat }]); }
  dernier(): Contexte | null { return this.lire().at(-1) ?? null; }

  /** Bouton « Retour » : dépile le contexte, prépare sa restauration puis revient à l'écran d'origine. */
  revenir() {
    const p = this.lire(), c = p.pop(); if (!c) return;
    this.ecrire(p); this.aRestaurer = c.etat;
    this.router.navigateByUrl(c.url);
  }
  /** Retour par le bouton Précédent du navigateur : si l'écran rouvert est celui du dernier contexte, on le restaure aussi. */
  restaurerSiPrecedent(url: string) {
    if (this.aRestaurer) return;
    const nav = this.router.getCurrentNavigation(), c = this.dernier();
    if (nav?.trigger === 'popstate' && c && c.url === url) { this.aRestaurer = c.etat; const p = this.lire(); p.pop(); this.ecrire(p); }
  }
  /** Partie de l'état destinée au composant ``cle`` (une seule fois). */
  consommer<T>(cle: string): T | null {
    if (!this.aRestaurer || !(cle in this.aRestaurer)) return null;
    const v = this.aRestaurer[cle] as T; delete this.aRestaurer[cle];
    if (!Object.keys(this.aRestaurer).length) this.aRestaurer = null;
    return v;
  }
}
