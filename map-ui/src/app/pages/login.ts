import { Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { AuthService } from '../deepsee/auth.service';
import { DeepSeeService } from '../deepsee/deepsee.service';

@Component({
  selector: 'app-login',
  imports: [FormsModule],
  template: `
    <form (ngSubmit)="submit()">
      <h1>Connexion</h1>
      <label>Utilisateur <input name="u" [(ngModel)]="user" autocomplete="username" required></label>
      <label>Mot de passe <input name="p" type="password" [(ngModel)]="password" autocomplete="current-password" required></label>
      <label>Namespace <input name="n" [(ngModel)]="namespace" required></label>
      @if (error()) { <p class="error">{{ error() }}</p> }
      <button type="submit" [disabled]="busy()">Se connecter</button>
    </form>`,
  styles: `
    form { display: grid; gap: .8rem; max-width: 22rem; margin: 3rem auto; background: #fff; padding: 1.5rem; border-radius: 8px; box-shadow: 0 1px 4px #0003; }
    label { display: grid; gap: .2rem; font-size: .9rem; }
    input { padding: .4rem; }
    button { padding: .5rem; background: #1f3a5f; color: #fff; border: 0; border-radius: 4px; cursor: pointer; }`,
})
export class Login {
  private readonly auth = inject(AuthService);
  private readonly api = inject(DeepSeeService);
  private readonly router = inject(Router);
  user = '';
  password = '';
  namespace = 'TODO';
  readonly error = signal('');
  readonly busy = signal(false);

  submit() {
    this.busy.set(true);
    this.error.set('');
    this.auth.login(this.user, this.password, this.namespace);
    this.api.cubes().subscribe({
      next: () => this.router.navigateByUrl('/'),
      error: e => {
        this.auth.logout();
        this.busy.set(false);
        this.error.set(e.status === 401 ? 'Identifiants refusés.' : (e.message ?? 'Erreur'));
      },
    });
  }
}
