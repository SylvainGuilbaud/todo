import { Routes } from '@angular/router';
import { authGuard } from './deepsee/auth.guard';

export const routes: Routes = [
  { path: 'login', loadComponent: () => import('./pages/login').then(m => m.Login) },
  { path: '', canActivate: [authGuard], loadComponent: () => import('./pages/overview').then(m => m.Overview) },
  { path: 'explorer', canActivate: [authGuard], loadComponent: () => import('./pages/explorer').then(m => m.Explorer) },
  { path: 'evolution', canActivate: [authGuard], loadComponent: () => import('./pages/evolution').then(m => m.Evolution) },
  { path: 'mdx', canActivate: [authGuard], loadComponent: () => import('./pages/mdx').then(m => m.MdxConsole) },
  { path: '**', redirectTo: '' },
];
