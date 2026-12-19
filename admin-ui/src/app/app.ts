import { Component, effect, inject } from '@angular/core';
import { Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { AuthService } from './deepsee/auth.service';
import { LANG, T, setLang } from './i18n';
import { SnapshotService, formatCapture } from './deepsee/snapshot.service';

@Component({
  selector: 'app-root',
  imports: [RouterOutlet, RouterLink, RouterLinkActive],
  templateUrl: './app.html',
  styleUrl: './app.css',
})
export class App {
  protected readonly auth = inject(AuthService);
  protected readonly t = T;
  protected readonly snap = inject(SnapshotService);
  protected readonly fmt = formatCapture;
  constructor() { effect(() => { if (this.auth.token()) this.snap.refresh(); }); }
  protected readonly lang = LANG;
  protected readonly setLang = setLang;
  private readonly router = inject(Router);

  logout() {
    this.auth.logout();
    this.router.navigateByUrl('/login');
  }
}
