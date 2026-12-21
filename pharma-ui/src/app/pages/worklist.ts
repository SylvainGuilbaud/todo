import { Component, OnDestroy, OnInit, inject, input, signal } from '@angular/core';
import { DatePipe } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { vq } from './view';
import { Api, GATEWAY, Tache } from '../api';
import { AuthService } from '../auth';
import { T, actionLabel } from '../i18n';

@Component({
  selector: 'app-worklist',
  imports: [FormsModule, RouterLink],
  template: `
    @if (embedded()) { <h2>✅ {{ t.worklist }} <span class="chip teal">{{ auth.user() }}</span></h2> } @else { <h1>{{ t.worklist }} <span class="chip teal">{{ auth.user() }}</span></h1> }
    <div class="tabs">
      <button [class.sec]="etat() !== 'actives'" (click)="setEtat('actives')">{{ t.todo }}</button>
      <button [class.sec]="etat() !== 'terminees'" (click)="setEtat('terminees')">{{ t.done }}</button>
      <span class="muted">{{ t.autoRefresh }}</span>
    </div>
    <div class="split">
      <div class="panel list">
        @for (k of taches(); track k.id) {
          <div class="row" [class.sel]="sel()?.id === k.id" (click)="choose(k)">
            <b>#{{ k.id }}</b> {{ k.commande?.pharmacieNom }}
            <div><span class="chip" [class.rose]="k.role !== 'Validation commandes'">{{ k.role }}</span><span class="muted">{{ loc(k.creee) }}</span></div>
          </div>
        } @empty { <p class="muted">{{ t.nothing }}</p> }
      </div>
      <div class="panel detail">
        @if (sel(); as k) {
          <h2>{{ t.worklist }} #{{ k.id }} · {{ k.commande?.pharmacieNom }}</h2>
          <p class="muted">{{ k.resume }}</p>
          <p><span class="chip">{{ t.channel }} : {{ k.commande?.canal }}</span><span class="chip">{{ t.role }} : {{ k.role }}</span><span class="chip teal">{{ k.etat }}</span></p>
          @if (k.commande?.motifs?.length) {
            <h3>{{ t.reasons }}</h3><ul>@for (m of k.commande.motifs; track m) { <li>{{ m }}</li> }</ul>
          }
          <h3>{{ t.lines }}</h3>
          <table><tr><th>{{ t.product }}</th><th>{{ t.qty }}</th></tr>
            @for (l of k.commande?.lignes ?? []; track $index) { <tr><td>{{ l.nom }}</td><td>{{ l.quantite }}</td></tr> }
          </table>
          @if (k.etat !== 'Terminée') {
            <textarea [(ngModel)]="commentaire" rows="2" [placeholder]="t.comment"></textarea>
            <div class="acts">
              @for (a of k.actions; track a) {
                <button [class.ko]="a === 'Refuser'" [class.ok]="a === 'Valider'" [disabled]="busy()" (click)="decide(k, a)">{{ label(a) }}</button>
              }
            </div>
          } @else {
            <p>{{ t.validator }} : <b>{{ k.valideur }}</b> · {{ t.decision }} : <b>{{ label(k.decision) }}</b> · {{ loc(k.termineeLe) }}</p>
          }
          @if (msg()) { <p class="ok-msg">{{ msg() }} @if (trace()) { · <a [routerLink]="['/view']" [queryParams]="vq(trace(), 'Visual Trace')">{{ t.seeTrace }}</a> }</p> }
          @if (k.traceUrl) { <p><a [routerLink]="['/view']" [queryParams]="vq(gw + k.traceUrl, 'Visual Trace')">🔍 {{ t.openTrace }}</a></p> }
        } @else { <p class="muted">{{ t.pick }}</p> }
      </div>
    </div>
    @if (err()) { <p class="error">{{ err() }}</p> }`,
  styles: `
    .tabs { display: flex; gap: .5rem; align-items: center; margin-bottom: 1rem; }
    .split { display: grid; grid-template-columns: minmax(18rem, 1fr) 2fr; gap: 1rem; align-items: start; }
    .row { padding: .6rem; border-radius: 8px; cursor: pointer; } .row:hover { background: #f2f5fa; } .row.sel { background: #e5edff; }
    .acts { display: flex; gap: .6rem; margin-top: .8rem; } textarea { width: 100%; margin-top: .8rem; box-sizing: border-box; }
    .ok-msg { color: #0f7d74; font-weight: 600; }`,
})
export class Worklist implements OnInit, OnDestroy {
  /** Les horodatages des tâches workflow sont en UTC ; on les affiche en heure locale (comme les traces). */
  loc(ts: string) {
    if (!ts) return '';
    const d = new Date(ts.replace(' ', 'T').replace(/\.(\d+)$/, (_, f) => '.' + f.padEnd(3, '0').slice(0, 3)) + 'Z');
    if (isNaN(d.getTime())) return ts;
    const p = (n: number, w = 2) => String(n).padStart(w, '0');
    return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())} ${p(d.getHours())}:${p(d.getMinutes())}:${p(d.getSeconds())}.${p(d.getMilliseconds(), 3)}`;
  }
  private readonly api = inject(Api);
  protected readonly auth = inject(AuthService);
  protected readonly t = T;
  protected readonly gw = GATEWAY; protected readonly vq = vq;
  protected readonly label = actionLabel;
  embedded = input(false);
  etat = signal<'actives' | 'terminees'>('actives');
  taches = signal<Tache[]>([]);
  sel = signal<Tache | null>(null);
  busy = signal(false); msg = signal(''); err = signal(''); trace = signal('');
  commentaire = '';
  private timer?: ReturnType<typeof setInterval>;

  ngOnInit() { this.load(); this.timer = setInterval(() => this.load(), 3000); }
  ngOnDestroy() { clearInterval(this.timer); }
  setEtat(e: 'actives' | 'terminees') { this.etat.set(e); this.sel.set(null); this.load(); }
  choose(k: Tache) { this.sel.set(k); this.msg.set(''); this.trace.set(''); }
  load() {
    this.api.validations(this.etat()).subscribe({
      next: l => { l = [...l].sort((x, y) => (y.creee ?? '').localeCompare(x.creee ?? '') || y.id - x.id); this.taches.set(l); const s = this.sel(); if (s) this.sel.set(l.find(x => x.id === s.id) ?? (this.msg() ? s : null)); this.err.set(''); },
      error: e => this.err.set(`${this.t.error} ${e.status}`),
    });
  }
  decide(k: Tache, action: string) {
    this.busy.set(true);
    this.api.decider(k.id, action, this.commentaire).subscribe({
      next: () => { this.busy.set(false); this.msg.set(`${this.t.decided} : ${actionLabel(action)}`); this.trace.set(k.traceUrl ? this.gw + k.traceUrl : ''); this.commentaire = ''; this.load(); },
      error: e => { this.busy.set(false); this.err.set(`${this.t.error} ${e.status} ${e.error?.erreur ?? ''}`); },
    });
  }
}
