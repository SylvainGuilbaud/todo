import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { vq } from './view';
import { Api, Dispo, GATEWAY, Pharmacie, ReponseCommande } from '../api';
import { LOCALE, T } from '../i18n';

interface Ligne { produit: number; nom: string; quantite: number; prix: number; }
const SEUIL_VALIDATION = 3000, SEUIL_BPL = 10000;

@Component({
  selector: 'app-order',
  imports: [FormsModule, RouterLink],
  template: `
    <h1>{{ t.orderTitle }}</h1><p class="muted">{{ t.orderIntro }}</p>
    <div class="panel">
      <h3>{{ t.quick }}</h3>
      <button class="sec" (click)="quick('paracétamol', 2)">{{ t.qSimple }}</button>
      <button class="sec" (click)="quick('adalimumab', 3)">{{ t.qCostly }}</button>
      <button class="sec" (click)="quick('adalimumab', 30, 'bpl')">{{ t.qTwo }}</button>
    </div>
    <div class="panel form">
      <label>{{ t.pharmacy }}<select [(ngModel)]="pharmacie" (ngModelChange)="search()">@for (p of pharmacies(); track p.id) { <option [ngValue]="p.id">{{ p.nom }} ({{ p.ville }})</option> }</select></label>
      <label>{{ t.channel }}<select [(ngModel)]="canal"><option>Portail</option><option>Mobile</option><option>EDI</option><option>Téléphone</option></select></label>
      <label>{{ t.circuit }}<select [(ngModel)]="circuit"><option value="">{{ t.circuitAuto }}</option><option value="pyprod">pyprod</option><option value="bpl">BPL</option></select></label>
    </div>
    <div class="panel">
      <input [(ngModel)]="q" [placeholder]="t.search" (input)="search()" (focus)="open()" (blur)="close()">
      @if (showList()) {
        <p class="muted nb">{{ found().length }} {{ t.productsAvailable }}</p>
        <div class="hits">@for (p of found(); track p.produit) { <div class="hit" [class.rup]="p.etat === 'Rupture'">
          <span class="etat" [class.tendu]="p.etat === 'Tendu'" [class.rupt]="p.etat === 'Rupture'">{{ etat(p.etat) }}</span>
          {{ p.nom }} <span class="muted">{{ p.dci }}@if (p.laboratoire) { · {{ p.laboratoire }} } · {{ p.prix }} € · {{ t.stock }} {{ p.stock }}@if (p.froid) { · ❄ }</span>
          <button class="sec" [disabled]="p.etat === 'Rupture'" (mousedown)="$event.preventDefault()" (click)="add(p, 1)">{{ t.add }}</button></div> }
        </div>
      }
      <h3>{{ t.basket }}</h3>
      @for (l of basket(); track $index) { <div class="hit">{{ l.nom }} × <input type="number" min="1" [(ngModel)]="l.quantite" style="width:5rem"> · {{ t.unitPrice }} {{ net(l.prix).toFixed(2) }} € · <b>{{ t.lineTotal }} : {{ fmt(net(l.prix) * l.quantite) }} €</b> <button class="sec" (click)="remove($index)">{{ t.remove }}</button></div> }
      @empty { <p class="muted">{{ t.emptyBasket }}</p> }
      @if (basket().length) {
        <p class="total"><b>{{ t.grandTotal }} : {{ fmt(total()) }} €</b>@if (remise()) { <span class="muted"> ({{ t.discount }} {{ remise() }} %)</span> }</p>
        <p [class.over]="total() > seuil" class="seuil">{{ total() > seuil ? t.thresholdOver : t.thresholdUnder.replace('{r}', fmt(seuil - total())) }}</p>
      }
      <p class="muted">{{ t.thresholdInfo.replace('{a}', fmt(seuil)).replace('{b}', fmt(seuilBpl)) }}</p>
      <button [disabled]="!basket().length || busy()" (click)="send()">{{ busy() ? t.sending : t.send }}</button>
    </div>
    @if (rep(); as r) {
      <div class="panel res">
        <h3>{{ r.commande ? t.created201 + ' · ' + t.orderNo + r.commande : t.inValidation }}</h3>
        @if (r.circuit) { <p>{{ t.process }} : <span class="chip">{{ r.circuit }}</span> {{ r.niveaux }} {{ t.levels }} · {{ t.amount }} : {{ r.montantEstime }} €</p> }
        @for (m of r.motifs ?? []; track m) { <span class="chip rose">{{ m }}</span> }
        <p>
          @if (r.traceUrl) { <a [routerLink]="['/view']" [queryParams]="vq(gw + r.traceUrl, 'Visual Trace')">🔍 {{ t.openTrace }}</a> · }
          <a routerLink="/worklist">{{ t.goWorklist }}</a>
        </p>
      </div>
    }
    @if (err()) { <p class="error">{{ err() }}</p> }`,
  styles: `.total { font-size: 1.1rem; margin: .6rem 0 .2rem; } .seuil { color: #0d6b4a; margin: 0 0 .4rem; } .seuil.over { color: #a1212f; font-weight: 600; } .panel { margin-bottom: 1rem; } .panel button { margin-right: .5rem; } .form { display: flex; gap: 1rem; flex-wrap: wrap; }
    label { display: grid; gap: .2rem; font-size: .85rem; } .hit { padding: .3rem 0; } .hit.rup { opacity: .5; } .etat { display: inline-block; min-width: 6rem; text-align: center; font-size: .75rem; border-radius: 999px; padding: .05rem .5rem; margin-right: .4rem; background: #d8f3e8; color: #0d6b4a; } .etat.tendu { background: #fdecc8; color: #8a5a00; } .etat.rupt { background: #fadadd; color: #a1212f; } .nb { margin: .3rem 0 0; } .hits { max-height: 11rem; overflow-y: auto; border: 1px solid #d8dee9; border-radius: 8px; padding: .2rem .7rem; margin: .3rem 0 .8rem; background: #fff; }`,
})
export class Order {
  private readonly api = inject(Api);
  protected readonly t = T; protected readonly gw = GATEWAY; protected readonly vq = vq;
  pharmacies = signal<Pharmacie[]>([]); found = signal<Dispo[]>([]); basket = signal<Ligne[]>([]);
  rep = signal<ReponseCommande | null>(null); err = signal(''); busy = signal(false);
  pharmacie = 1; canal = 'Portail'; circuit = ''; q = '';

  constructor() { this.api.pharmacies().subscribe(p => { this.pharmacies.set(p); if (p.length) this.pharmacie = p[0].id; this.search(); }); }
  readonly seuil = SEUIL_VALIDATION; readonly seuilBpl = SEUIL_BPL;
  remise() { return this.pharmacies().find(p => p.id === this.pharmacie)?.remiseNegociee ?? 0; }
  net(prix: number) { return prix * (1 - this.remise() / 100); }
  total() { return this.basket().reduce((s, l) => s + this.net(l.prix) * (l.quantite || 0), 0); }
  fmt(n: number) { return n.toLocaleString(LOCALE, { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
  showList = signal(false);
  /** Liste proposée dès le focus, sans saisie minimale : le catalogue complet (limité), filtré au fil de la frappe. */
  open() { this.showList.set(true); this.search(); }
  close() { setTimeout(() => this.showList.set(false), 150); }
  search() { this.api.disponibilites(this.pharmacie, this.q.trim()).subscribe(r => this.found.set(r)); }
  etat(e: string) { return e === 'Rupture' ? this.t.stockOut : e === 'Tendu' ? this.t.stockLow : this.t.stockOk; }
  add(p: Dispo, n: number) { this.basket.update(b => [...b, { produit: p.produit, nom: p.nom, quantite: n, prix: p.prix }]); this.q = ''; this.search(); }
  remove(i: number) { this.basket.update(b => b.filter((_, k) => k !== i)); }
  quick(nom: string, n: number, circuit = '') {
    this.api.disponibilites(this.pharmacie, nom, 1).subscribe(r => { if (!r.length) { this.err.set(this.t.noProduct); return; } this.err.set(''); this.basket.set([{ produit: r[0].produit, nom: r[0].nom, quantite: n, prix: r[0].prix }]); this.circuit = circuit; });
  }
  send() {
    this.busy.set(true); this.err.set('');
    const body: any = { pharmacie: this.pharmacie, canal: this.canal, lignes: this.basket().map(l => ({ produit: l.produit, quantite: l.quantite })) };
    if (this.circuit) body.circuit = this.circuit;
    this.api.commander(body).subscribe({
      next: r => { this.busy.set(false); this.rep.set(r.body); this.basket.set([]); },
      error: e => { this.busy.set(false); this.err.set(`${this.t.error} ${e.status} ${e.error?.erreur ?? ''}`); },
    });
  }
}
