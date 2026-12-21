import { Component, computed, inject } from '@angular/core';
import { DomSanitizer } from '@angular/platform-browser';
import { ActivatedRoute } from '@angular/router';
import { Retour } from '../retour';
import { toSignal } from '@angular/core/rxjs-interop';
import { SWAGGER } from '../api';
import { L } from '../i18n';

/** Paramètres de la route /view pour afficher une adresse dans le portail : ``[routerLink]="['/view']" [queryParams]="vq(url, titre)"``. */
export const vq = (u: string, t = '') => ({ u, t });

/** Adresse autorisée : chemin du même site (relayé vers IRIS par nginx) ou Swagger UI. */
const permise = (u: string) => (u.startsWith('/') && !u.startsWith('//')) || u === SWAGGER;

/** Affiche une page IRIS ou Swagger dans le portail, sans le quitter. */
@Component({
  selector: 'app-view',
  template: `
    @if (url(); as u) {
      <div class="bar">
        @if (retour.dernier(); as c) { <button class="sec" (click)="retour.revenir()" [title]="c.titre">← {{ L('Retour', 'Back') }} : {{ c.titre }}</button> }
        <h2>{{ titre() }}</h2><a [href]="u" target="_blank" class="muted">↗ {{ L('Nouvelle fenêtre', 'New window') }}</a></div>
      <iframe [src]="src()" [title]="titre()"></iframe>
    } @else { <p class="muted">{{ L('Adresse non autorisée.', 'Address not allowed.') }}</p> }`,
  styles: `.bar { display: flex; align-items: center; gap: 1rem; } h2 { margin: .2rem 0 .6rem; font-size: 1.1rem; }
    iframe { width: 100%; height: calc(100vh - 7rem); min-height: 32rem; border: 1px solid #d8dee9; border-radius: 8px; background: #fff; }`,
})
export class View {
  private readonly san = inject(DomSanitizer);
  protected readonly retour = inject(Retour);
  protected readonly L = L;
  private readonly q = toSignal(inject(ActivatedRoute).queryParamMap);
  readonly url = computed(() => { const u = this.q()?.get('u') ?? ''; return permise(u) ? u : ''; });
  readonly titre = computed(() => this.q()?.get('t') || L('Page IRIS', 'IRIS page'));
  readonly src = computed(() => this.san.bypassSecurityTrustResourceUrl(this.url()));
}
