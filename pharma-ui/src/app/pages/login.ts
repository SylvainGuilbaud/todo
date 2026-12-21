import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { HttpClient } from '@angular/common/http';
import { AuthService, DEMO_ACCOUNTS, DEMO_PASSWORD } from '../auth';
import { T } from '../i18n';

@Component({
  selector: 'app-login',
  imports: [FormsModule],
  template: `
    <h1>{{ t.loginTitle }}</h1>
    <p class="muted">{{ t.loginIntro }}</p>
    <div class="cards">
      @for (a of accounts; track a.user) {
        <button class="acc" (click)="enter(a.user, pwd)">
          <b>{{ a.label }}</b><span class="muted">{{ a.user }}</span>
          <span>{{ t.rolesLabel }} : @for (r of a.roles; track r) { <span class="chip">{{ r }}</span> }</span>
        </button>
      }
    </div>
    <div class="panel other">
      <h3>{{ t.otherAccount }}</h3>
      <input [(ngModel)]="user" [placeholder]="t.user" autocomplete="username">
      <input [(ngModel)]="password" type="password" [placeholder]="t.password" autocomplete="current-password" (keyup.enter)="enter(user, password)">
      <button (click)="enter(user, password)">{{ t.signIn }}</button>
    </div>
    @if (err()) { <p class="error">{{ err() }}</p> }`,
  styles: `
    .cards { display: flex; gap: 1rem; flex-wrap: wrap; margin: 1rem 0; }
    .acc { background: #fff; color: inherit; text-align: left; box-shadow: 0 2px 10px #0b254514; border-radius: 12px; padding: 1rem 1.2rem; min-width: 17rem; display: grid; gap: .3rem; border-top: 5px solid var(--blue); }
    .acc:hover { box-shadow: 0 4px 16px #0b254533; }
    .other { display: flex; gap: .6rem; align-items: center; flex-wrap: wrap; } .other h3 { margin: 0 1rem 0 0; }`,
})
export class Login {
  private readonly auth = inject(AuthService);
  private readonly router = inject(Router);
  private readonly http = inject(HttpClient);
  protected readonly t = T;
  protected readonly accounts = DEMO_ACCOUNTS;
  protected readonly pwd = DEMO_PASSWORD;
  user = ''; password = '';
  err = signal('');
  /** Vérifie les identifiants sur l'API avant d'entrer. */
  enter(user: string, password: string) {
    this.err.set('');
    this.auth.login(user, password);
    this.http.get('/pharma/api/validations').subscribe({
      next: () => this.router.navigateByUrl('/dashboard'),
      error: () => { this.auth.logout(); this.err.set(this.t.badCreds); },
    });
  }
}
