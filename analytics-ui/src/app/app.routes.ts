import { Routes } from '@angular/router';
import { authGuard } from './deepsee/auth.guard';

export const routes: Routes = [
  { path: 'login', loadComponent: () => import('./pages/login').then(m => m.Login) },
  { path: '', canActivate: [authGuard], loadComponent: () => import('./pages/dashboard-list').then(m => m.DashboardList) },
  // le nom complet contient des « / » : il est passé en paramètre de requête (?name=Meteo/Pays)
  { path: 'dashboard', canActivate: [authGuard], loadComponent: () => import('./pages/dashboard-view').then(m => m.DashboardView) },
  { path: '**', redirectTo: '' },
];
