import { Routes } from '@angular/router';
import { authGuard } from './deepsee/auth.guard';

export const routes: Routes = [
  { path: 'login', loadComponent: () => import('./pages/login').then(m => m.Login) },
  { path: '', canActivate: [authGuard], loadComponent: () => import('./pages/map-page').then(m => m.MapPage) },
  { path: 'france', canActivate: [authGuard], loadComponent: () => import('./pages/france-page').then(m => m.FrancePage) },
  { path: '**', redirectTo: '' },
];
