import { Component, OnDestroy, OnInit, inject, signal } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { Api, Simulation } from './api';
import { AuthService, DEMO_ACCOUNTS, DEMO_PASSWORD } from './auth';
import { Retour } from './retour';
import { L, LANG, T, setLang } from './i18n';


@Component({
  selector: 'app-root',
  imports: [RouterOutlet, RouterLink, RouterLinkActive],
  template: `
    @if (auth.user(); as u) {
      <aside>
        <div class="logo"><span>💊</span><div><b>PHARMA</b><small>InterSystems IRIS</small></div></div>
        <nav>
          <a routerLink="/dashboard" routerLinkActive="on"><i>📊</i>{{ L('Tableaux de bord', 'Dashboards') }}</a>
          <a routerLink="/pilotage" routerLinkActive="on"><i>🧭</i>{{ L('Pilotage', 'Steering') }}</a>
          <a routerLink="/scenarios" routerLinkActive="on"><i>🎬</i>{{ L('Scénarios de démo', 'Demo scenarios') }}</a>
          <a routerLink="/worklist" routerLinkActive="on"><i>✅</i>{{ t.worklist }}</a>
          <a routerLink="/order" routerLinkActive="on"><i>🛒</i>{{ t.newOrder }}</a>
          <a routerLink="/suivi" routerLinkActive="on"><i>📡</i>{{ t.follow }}</a>
        </nav>
        <div class="sim">
          <div class="row"><b>{{ L('Simulateur', 'Simulator') }}</b>
            <button class="sw" [class.on]="sim()?.actif" (click)="basculer()" [title]="L('Activer / arrêter tous les messages aléatoires', 'Start / stop all random messages')"><span></span></button></div>
          <small>{{ sim()?.actif ? L('Actif : max 1 message / 5 s, 1 workflow / 15 min', 'Running: max 1 message / 5 s, 1 workflow / 15 min') : L('Arrêté : aucun message généré', 'Stopped: no message generated') }}</small>
          @if (sim()?.actif && (sim()?.prochainWorkflowDans ?? 0) > 0) { <small>{{ L('Prochain workflow possible dans', 'Next workflow possible in') }} {{ minutes() }} min</small> }
        </div>
        <div class="foot">
          <label>{{ t.switchUser }}
            <select (change)="switchTo($any($event.target).value)">
              @for (a of accounts; track a.user) { <option [value]="a.user" [selected]="a.user === u">{{ a.label }}</option> }
              @if (!auth.account()) { <option [value]="u" selected>{{ u }}</option> }
            </select></label>
          <div class="row2">
            <select [value]="lang" (change)="setLang($any($event.target).value)" [title]="t.language"><option value="fr">FR</option><option value="en">EN</option><option value="es">ES</option></select>
            <button class="sec" (click)="logout()">{{ t.logout }}</button>
          </div>
        </div>
      </aside>
    }
    <main [class.full]="!auth.user()"><router-outlet /></main>`,
  styles: `
    :host { display: flex; min-height: 100vh; }
    aside { width: 250px; flex: none; background: linear-gradient(180deg, #0b2545, #13407a); color: #dbe8ff; display: flex; flex-direction: column; padding: 1.2rem .9rem; position: sticky; top: 0; height: 100vh; box-sizing: border-box; }
    .logo { display: flex; gap: .7rem; align-items: center; padding: 0 .4rem 1.2rem; } .logo span { font-size: 1.8rem; } .logo b { color: #fff; letter-spacing: .08em; display: block; } .logo small { opacity: .7; }
    nav { display: grid; gap: .2rem; }
    nav a { color: #cfe0ff; text-decoration: none; padding: .6rem .8rem; border-radius: 10px; display: flex; gap: .7rem; align-items: center; font-weight: 500; }
    nav a i { font-style: normal; width: 1.4rem; text-align: center; } nav a:hover { background: #ffffff14; } nav a.on { background: #ffffff26; color: #fff; font-weight: 700; box-shadow: inset 3px 0 0 #36b37e; }
    .sim { margin-top: 1.4rem; background: #ffffff14; border-radius: 12px; padding: .8rem; display: grid; gap: .4rem; } .sim small { opacity: .8; line-height: 1.3; }
    .row { display: flex; justify-content: space-between; align-items: center; color: #fff; }
    .sw { width: 46px; height: 26px; border-radius: 20px; background: #6b7a90; padding: 3px; position: relative; transition: .2s; } .sw span { display: block; width: 20px; height: 20px; border-radius: 50%; background: #fff; transition: .2s; }
    .sw.on { background: #36b37e; } .sw.on span { transform: translateX(20px); }
    .foot { margin-top: auto; display: grid; gap: .6rem; font-size: .8rem; } .foot select { width: 100%; } .row2 { display: flex; gap: .5rem; } .row2 select { width: 4.5rem; } .row2 button { flex: 1; }
    main { flex: 1; padding: 1.6rem 2rem; min-width: 0; } main.full { padding: 2rem; max-width: 1100px; margin: 0 auto; }`,
})
export class App implements OnInit, OnDestroy {
  protected readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly api = inject(Api);
  private readonly retour = inject(Retour);   // instancié dès le départ : mémorise l'écran d'origine à chaque ouverture d'une page IRIS
  protected readonly t = T;
  protected readonly L = L;
  protected readonly lang = LANG;
  protected readonly accounts = DEMO_ACCOUNTS;
  protected readonly setLang = setLang;
  sim = signal<Simulation | null>(null);
  private timer?: ReturnType<typeof setInterval>;

  ngOnInit() { this.timer = setInterval(() => this.rafraichir(), 5000); this.rafraichir(); }
  ngOnDestroy() { clearInterval(this.timer); }
  private rafraichir() { if (this.auth.token()) this.api.simulation().subscribe({ next: s => this.sim.set(s), error: () => {} }); }
  minutes() { return Math.ceil((this.sim()?.prochainWorkflowDans ?? 0) / 60); }
  basculer() { this.api.piloterSimulation(!this.sim()?.actif).subscribe(s => this.sim.set(s)); }
  switchTo(user: string) { this.auth.login(user, DEMO_PASSWORD); this.router.navigateByUrl('/worklist').then(() => location.reload()); }
  logout() { this.auth.logout(); this.sim.set(null); this.router.navigateByUrl('/login'); }
}
