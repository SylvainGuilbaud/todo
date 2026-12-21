import { Routes } from '@angular/router';
import { authGuard } from './auth';
import { Login } from './pages/login';
import { Worklist } from './pages/worklist';
import { Order } from './pages/order';
import { Scenarios } from './pages/scenarios';
import { Dashboard } from './pages/dashboard';
import { Suivi } from './pages/suivi';
import { Pilotage } from './pages/pilotage';
import { View } from './pages/view';

export const routes: Routes = [
  { path: 'login', component: Login },
  { path: 'dashboard', component: Dashboard, canActivate: [authGuard] },
  { path: 'worklist', component: Worklist, canActivate: [authGuard] },
  { path: 'order', component: Order, canActivate: [authGuard] },
  { path: 'scenarios', component: Scenarios, canActivate: [authGuard] },
  { path: 'pilotage', component: Pilotage, canActivate: [authGuard] },
  { path: 'view', component: View, canActivate: [authGuard] },
  { path: 'suivi', component: Suivi, canActivate: [authGuard] },
  { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
  { path: '**', redirectTo: 'dashboard' },
];
