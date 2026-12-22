import { Component, HostListener, OnInit, computed, input, output, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { GATEWAY } from '../api';
import { Detail } from '../deepsee';
import { L, LOCALE } from '../i18n';
import { vq } from './view';

/** Colonnes métier d'abord (quantités, montants, produit, tiers, date, statut), puis les identifiants et le contexte, selon le cube. */
const METIER: Record<string, string[]> = {
  PharmaStocks: ['Session trace', 'Quantité', 'Qté entrée', 'Qté sortie', 'Valeur €', 'Type', 'Produit', 'Agence', 'Date et heure', 'Lot', 'Péremption', 'N° mouvement'],
  PharmaVentes: ['Session trace', 'Boîtes', 'CA HT', 'Prix unitaire', 'Remise %', 'Produit', 'Pharmacie', 'Date et heure', 'Statut', 'Canal', 'N° commande', 'Agence'],
};

/** Pop-up de détail : lignes sources d'une cellule MDX (DRILLTHROUGH), centrée, paginée, avec défilement interne (jamais plus large que l'écran). */
@Component({
  selector: 'app-detail-popup',
  imports: [RouterLink],
  template: `
    <div class="fond" (click)="fermer.emit()">
      <section class="pop" (click)="$event.stopPropagation()" role="dialog" aria-modal="true">
        <header>
          <h3>🔎 {{ titre() }}</h3><span class="src">DRILLTHROUGH · {{ source() }}</span>
          <button class="sec mini" (click)="fermer.emit()" [title]="L('Fermer (Échap)', 'Close (Esc)')">✕</button>
        </header>
        @if (erreur()) { <p class="error">{{ erreur() }}</p> }
        @else if (!donnees()) { <p class="muted">…</p> }
        @else {
          <div class="sc">
            <table>
              <thead><tr>@for (j of ordre(); track j) { <th [class.metier]="metier().has(donnees()!.colonnes[j])">{{ donnees()!.colonnes[j] }}</th> }</tr></thead>
              <tbody>
                @for (r of lignes(); track $index) {
                  <tr>@for (j of ordre(); track j) {
                    <td [class.n]="isNum(r[j])" [class.metier]="metier().has(donnees()!.colonnes[j])">@if (session(j) && +r[j] > 0) { <a [routerLink]="['/view']" [queryParams]="vq(trace(r[j]), 'Visual Trace')" (click)="lien.emit({ page: page(), taille: taille() })">🔍 {{ r[j] }}</a> } @else if (session(j)) { <a class="hist" [routerLink]="['/view']" [queryParams]="vq(messages(), 'Visual Trace')" (click)="lien.emit({ page: page(), taille: taille() })" [title]="L('Historique généré (sans trace propre) : ouvre le visualiseur de messages', 'Generated history (no own trace): opens the message viewer')">🔍 {{ L('Messages', 'Messages') }}</a> } @else { {{ isNum(r[j]) ? nb(+r[j]) : r[j] }} }</td> }</tr>
                } @empty { <tr><td class="muted">{{ L('Aucune ligne', 'No rows') }}</td></tr> }
              </tbody>
              @if (totaux(); as t) {
                <tfoot><tr>@for (j of ordre(); track j) { <td [class.n]="t[j] !== undefined">@if (t[j] !== undefined) { @if (moy(j)) { <small>{{ L('moy.', 'avg') }}</small> } {{ nb(t[j]!) }} } @else if (j === ordre()[0]) { Σ {{ L('Total', 'Total') }} ({{ total() }}{{ donnees()?.partiel ? '+' : '' }}) }</td> }</tr></tfoot>
              }
            </table>
          </div>
          <footer>
            <span class="muted">{{ debut() }}–{{ fin() }} {{ L('sur', 'of') }} {{ total() }}{{ donnees()?.partiel ? '+' : '' }} {{ L('lignes', 'rows') }}@if (donnees()?.partiel) { · {{ L('chargement du complément…', 'loading the rest…') }} }</span>
            <span class="pages">
              <button class="sec mini" [disabled]="page() === 0" (click)="aller(0)">«</button>
              <button class="sec mini" [disabled]="page() === 0" (click)="aller(page() - 1)">‹</button>
              <b>{{ page() + 1 }} / {{ nbPages() }}</b>
              <button class="sec mini" [disabled]="page() >= nbPages() - 1" (click)="aller(page() + 1)">›</button>
              <button class="sec mini" [disabled]="page() >= nbPages() - 1" (click)="aller(nbPages() - 1)">»</button>
            </span>
            <label class="muted">{{ L('Lignes par page', 'Rows per page') }}
              <select (change)="taille.set(+$any($event.target).value); page.set(0)">
                @for (n of tailles; track n) { <option [value]="n" [selected]="n === taille()">{{ n }}</option> }</select></label>
          </footer>
        }
      </section>
    </div>`,
  styles: `
    .fond { position: fixed; inset: 0; background: #0b254599; z-index: 100; display: flex; align-items: center; justify-content: center; padding: 1.5rem; box-sizing: border-box; }
    .pop { background: #fff; border-radius: 14px; box-shadow: 0 10px 40px #0b254566; padding: 1rem 1.2rem; box-sizing: border-box; width: min(1280px, 100%); max-height: 100%; min-width: 0; display: flex; flex-direction: column; }
    header { display: flex; align-items: baseline; gap: .8rem; } header h3 { margin: 0 0 .6rem; flex: 1; min-width: 0; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    .src { color: #8793a6; font-size: .72rem; font-weight: 600; white-space: nowrap; } button.mini { padding: .15rem .6rem; font-size: .85rem; }
    .sc { overflow: auto; min-width: 0; min-height: 0; flex: 1; border: 1px solid #eef2f8; border-radius: 8px; }
    table { border-collapse: collapse; font-size: .86rem; width: 100%; } th, td { padding: .3rem .6rem; border-bottom: 1px solid #eef2f8; text-align: left; white-space: nowrap; }
    th.metier, td.metier { background: #f3f8ff; } th.metier { background: #e6f0ff; }
    tfoot td { position: sticky; bottom: 0; background: #e6f0ff; font-weight: 700; border-top: 2px solid #b9cdf0; }
    th { position: sticky; top: 0; background: #f6f8fc; z-index: 1; } td.n { text-align: right; font-variant-numeric: tabular-nums; }
    a.hist { color: #8793a6; }
    footer { display: flex; align-items: center; justify-content: space-between; gap: 1rem; flex-wrap: wrap; margin-top: .7rem; } .pages { display: inline-flex; align-items: center; gap: .4rem; }`,
})
export class DetailPopup implements OnInit {
  titre = input.required<string>();
  source = input('');
  donnees = input<Detail | undefined>();
  erreur = input<string | undefined>();
  fermer = output<void>();
  /** Page et taille de page à l'ouverture (restauration après un retour de Visual Trace). */
  pageInitiale = input(0); tailleInitiale = input(25);
  /** Émis juste avant d'ouvrir un lien : l'écran mémorise alors son contexte pour pouvoir y revenir. */
  lien = output<{ page: number; taille: number }>();
  protected readonly L = L; protected readonly vq = vq;
  protected readonly tailles = [10, 25, 50, 100, 250, 500, 1000];
  taille = signal(25); page = signal(0);
  /** Ordre d'affichage des colonnes : métier du cube d'abord, le reste ensuite dans l'ordre du listing. */
  ordre = computed(() => {
    const cols = this.donnees()?.colonnes ?? [], pri = METIER[this.source()] ?? [];
    const tete = pri.map(c => cols.indexOf(c)).filter(i => i >= 0);
    return [...tete, ...cols.map((_, i) => i).filter(i => !tete.includes(i))];
  });
  metier = computed(() => new Set(METIER[this.source()] ?? []));
  ngOnInit() { this.taille.set(this.tailleInitiale()); this.page.set(this.pageInitiale()); }
  total = computed(() => this.donnees()?.lignes.length ?? 0);
  nbPages = computed(() => Math.max(1, Math.ceil(this.total() / this.taille())));
  lignes = computed(() => this.donnees()?.lignes.slice(this.page() * this.taille(), (this.page() + 1) * this.taille()) ?? []);
  debut = computed(() => (this.total() ? this.page() * this.taille() + 1 : 0));
  fin = computed(() => Math.min(this.total(), (this.page() + 1) * this.taille()));
  /** Totaux de l'ensemble des lignes (toutes pages) pour les colonnes numériques (hors identifiants) ; moyenne pour le prix unitaire et la remise. */
  private readonly moyennes = new Set<number>();
  moy(j: number) { return this.moyennes.has(j); }
  totaux = computed(() => {
    this.moyennes.clear();
    const d = this.donnees(); if (!d?.lignes.length) return null;
    const t: Record<number, number | undefined> = {}; let any = false;
    d.colonnes.forEach((c, j) => {
      const moy = /prix|%/i.test(c); if (/session|^n°|n° |lot|id$/i.test(c)) return;
      let somme = 0, n = 0, ok = true;
      for (const r of d.lignes) {
        const v = r[j]; if (v === '' || v === null || v === undefined) continue;
        const x = typeof v === 'number' ? v : /^-?\d+([.,]\d+)?$/.test(String(v)) ? Number(String(v).replace(',', '.')) : NaN;
        if (Number.isNaN(x)) { ok = false; break; } somme += x; n++;
      }
      if (ok && n) { t[j] = moy ? somme / n : somme; if (moy) this.moyennes.add(j); any = true; }
    });
    return any ? t : null;
  });
  aller(p: number) { this.page.set(Math.min(Math.max(0, p), this.nbPages() - 1)); }
  isNum(v: unknown) { return typeof v === 'number'; }
  nb(v: number) { return v.toLocaleString(LOCALE, { maximumFractionDigits: 2 }); }
  session(j: number) { return /^session/i.test(this.donnees()?.colonnes[j] ?? ''); }
  trace(s: string | number) { return `${GATEWAY}/csp/healthshare/pharma/EnsPortal.VisualTrace.zen?SESSIONID=${s}&$NAMESPACE=PHARMA`; }
  messages() { return `${GATEWAY}/csp/healthshare/pharma/EnsPortal.MessageViewer.zen?$NAMESPACE=PHARMA`; }
  @HostListener('document:keydown.escape') echap() { this.fermer.emit(); }
}
