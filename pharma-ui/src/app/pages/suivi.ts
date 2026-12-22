import { DecimalPipe } from '@angular/common';
import { RouterLink } from '@angular/router';
import { vq } from './view';

import { Component, OnDestroy, OnInit, inject, signal } from '@angular/core';
import { Api, DerniereCommande, GATEWAY, SWAGGER, Supervision } from '../api';
import { L, T } from '../i18n';

@Component({
  selector: 'app-suivi',
  imports: [DecimalPipe, RouterLink],
  template: `
    <h1>{{ t.followTitle }}</h1>
    @if (s(); as v) {
      <div class="cards">
        <div class="panel"><b>{{ v.etat }}</b><span>{{ t.production }} · {{ v.production }}</span></div>
        <div class="panel"><b>{{ v.charge }}</b><span>{{ t.load }}</span></div>
        <div class="panel"><b>{{ v.commandes }}</b><span>{{ t.ordersDone }}</span></div>
        <div class="panel"><b>{{ v.statutsAvances }}</b><span>{{ t.advances }}</span></div>
        <div class="panel"><b>{{ v.receptions }}</b><span>{{ t.receipts }}</span></div>
      </div>
      <div class="panel"><h3>{{ t.last24 }}</h3>
        @for (x of v.parStatut; track x.statut) { <span class="chip">{{ x.statut }} : {{ x.n }}</span> }</div>
    }
    <div class="panel dern"><h3>🧾 {{ L('Dernières commandes', 'Latest orders') }}</h3>
      <table><thead><tr><th>N°</th><th>{{ L('Date et heure', 'Date and time') }}</th><th>{{ t.pharmacy }}</th><th>{{ t.channel }}</th><th>{{ t.state }}</th><th>{{ L('Montant HT', 'Amount') }}</th><th>Visual Trace</th></tr></thead>
        <tbody>@for (c of dernieres(); track c.id) {
          <tr><td>{{ c.id }}</td><td>{{ c.dateHeure.substring(0, 19) }}</td><td>{{ c.pharmacie }}</td><td>{{ c.canal }}</td><td><span class="chip" [class.teal]="c.statut === 'Livrée'">{{ c.statut }}</span></td>
            <td>{{ c.montant | number:'1.2-2' }} €</td><td>@if (c.traceUrl) { <a [routerLink]="['/view']" [queryParams]="vq(c.traceUrl, 'Visual Trace')">🔍 {{ L('Ouvrir', 'Open') }}</a> } @else { <span class="muted">—</span> }</td></tr>
        }</tbody></table></div>
    <p><a [routerLink]="['/view']" [queryParams]="vq(swagger, 'Swagger UI')">🧭 {{ t.openSwagger }}</a> · <a [routerLink]="['/view']" [queryParams]="vq('/csp/healthshare/pharma/EnsPortal.MessageViewer.zen?$NAMESPACE=PHARMA', 'Messages')">📨 {{ t.openMessages }}</a> · <a [routerLink]="['/view']" [queryParams]="vq('/csp/healthshare/pharma/EnsPortal.ProductionConfig.zen?$NAMESPACE=PHARMA', 'Production')">⚙️ Production</a></p>`,
  styles: `.dern { margin: 1rem 0; } .cards { display: flex; gap: 1rem; flex-wrap: wrap; margin-bottom: 1rem; } .cards b { display: block; font-size: 1.6rem; } .cards span { color: #667; font-size: .85rem; }`,
})
export class Suivi implements OnInit, OnDestroy {
  private readonly api = inject(Api);
  protected readonly t = T; protected readonly L = L; protected readonly vq = vq;
  dernieres = signal<DerniereCommande[]>([]); protected readonly gw = GATEWAY; protected readonly swagger = SWAGGER;
  s = signal<Supervision | null>(null);
  private timer?: ReturnType<typeof setInterval>;
  ngOnInit() { this.load(); this.timer = setInterval(() => this.load(), 3000); }
  ngOnDestroy() { clearInterval(this.timer); }
  private load() { this.api.supervision().subscribe(v => this.s.set(v)); this.api.dernieres(15).subscribe(d => this.dernieres.set(d)); }
}
