import { Component, inject, signal } from '@angular/core';
import { HttpClient, HttpHeaders } from '@angular/common/http';
import { NgTemplateOutlet } from '@angular/common';
import { RouterLink } from '@angular/router';
import { vq } from './view';
import { Worklist } from './worklist';
import { firstValueFrom } from 'rxjs';
import { Api, GATEWAY, ReponseCommande, SWAGGER, Tache } from '../api';
import { DEMO_PASSWORD } from '../auth';
import { L } from '../i18n';

const sleep = (ms: number) => new Promise(r => setTimeout(r, ms));

interface Etat { logs: string[]; session?: string; trace?: string; busy?: boolean; }
interface Lien { label: string; url: string; }

/** Pilote les scénarios de démo : chaque bouton appelle l'API PHARMA (éventuellement « en tant que » un compte de démo) et affiche le résultat et le lien vers le Visual Trace. */
@Component({
  selector: 'app-scenarios',
  imports: [RouterLink, NgTemplateOutlet, Worklist],
  template: `
    <h1>🎬 {{ L('Scénarios de démonstration', 'Demo scenarios') }}</h1>
    <p class="muted">{{ L("Chaque étape s'exécute en un clic ; le Visual Trace de la session s'ouvre depuis le résultat.", 'Each step runs in one click; open the session Visual Trace from the result.') }}</p>
    <div class="grid">
      <!-- 1 -->
      <section class="panel"><span class="n">1</span><h3>⚡ {{ L('Le temps réel', 'Real time') }}</h3>
        <p>{{ L('La production pyprod crée des commandes sur 4 canaux et fait avancer les statuts.', 'The pyprod production creates orders on 4 channels and advances statuses.') }}</p>
        <div class="acts"><button (click)="temps()">{{ L('Mesurer 10 s de flux', 'Measure 10 s of flow') }}</button>
          @for (l of liens.prod; track l.label) { <a [routerLink]="['/view']" [queryParams]="vq(l.url, l.label)">{{ l.label }}</a> }</div>
        <ng-container [ngTemplateOutlet]="log" [ngTemplateOutletContext]="{ e: e('1') }" /></section>
      <!-- 2 -->
      <section class="panel"><span class="n">2</span><h3>📊 {{ L("L'analytics", 'Analytics') }}</h3>
        <p>{{ L('Cubes alimentés en temps réel : relancer la requête et voir les chiffres bouger ; détail de cellule = listing des boîtes.', 'Cubes fed in real time: refresh and watch the figures move; cell detail = listing.') }}</p>
        <div class="acts">@for (l of liens.analytics; track l.label) { <a class="btn" [routerLink]="['/view']" [queryParams]="vq(l.url, l.label)">{{ l.label }}</a> }</div></section>
      <!-- 3 -->
      <section class="panel"><span class="n">3</span><h3>🛒 {{ L('Commande simple', 'Simple order') }}</h3>
        <p>{{ L('Paracétamol ×2 : aucune règle, la commande est créée immédiatement (201).', 'Paracetamol ×2: no rule applies, the order is created immediately (201).') }}</p>
        <div class="acts"><button [disabled]="e('3').busy" (click)="commander('3', 'paracétamol', 2)">{{ L('Passer la commande', 'Place the order') }}</button>
          <a [routerLink]="['/view']" [queryParams]="vq(liens.minute.url, liens.minute.label)">{{ liens.minute.label }}</a></div>
        <ng-container [ngTemplateOutlet]="log" [ngTemplateOutletContext]="{ e: e('3') }" /></section>
      <!-- 4 -->
      <section class="panel"><span class="n">4</span><h3>👤 {{ L('Validation à 1 niveau', 'One-level validation') }}</h3>
        <p>{{ L('Adalimumab ×3 : médicament onéreux, tâche pour « Validation commandes ».', 'Adalimumab ×3: costly drug, task for “Validation commandes”.') }}</p>
        <div class="acts"><button [disabled]="e('4').busy" (click)="commander('4', 'adalimumab', 3)">1. {{ L('Passer la commande', 'Place the order') }}</button>
          <button class="ok" [disabled]="e('4').busy || !e('4').session" (click)="valider('4', 'pharmacien.resp')">2. {{ L('Valider en tant que', 'Approve as') }} pharmacien.resp</button>
          <a routerLink="/worklist">{{ L('ou depuis la liste de travail', 'or from the worklist') }}</a></div>
        <ng-container [ngTemplateOutlet]="log" [ngTemplateOutletContext]="{ e: e('4') }" /></section>
      <!-- 5 -->
      <section class="panel"><span class="n">5</span><h3>🧬 {{ L('BPL à 2 niveaux', 'Two-level BPL') }}</h3>
        <p>{{ L('Adalimumab ×30 (> 10 000 €) : processus graphique BPL, validation puis direction.', 'Adalimumab ×30 (> €10,000): graphical BPL process, validation then management.') }}</p>
        <div class="acts"><button [disabled]="e('5').busy" (click)="commander('5', 'adalimumab', 30, 'bpl')">1. {{ L('Passer la commande', 'Place the order') }}</button>
          <button class="ok" [disabled]="e('5').busy || !e('5').session" (click)="valider('5', 'pharmacien.resp')">2. pharmacien.resp</button>
          <button class="ok" [disabled]="e('5').busy || !e('5').session" (click)="valider('5', 'direction.co')">3. direction.co</button>
          @for (l of liens.bpl; track l.label) { <a [routerLink]="['/view']" [queryParams]="vq(l.url, l.label)">{{ l.label }}</a> }</div>
        <ng-container [ngTemplateOutlet]="log" [ngTemplateOutletContext]="{ e: e('5') }" /></section>
      <!-- 6 -->
      <section class="panel"><span class="n">6</span><h3>🧭 {{ L('Toutes les API', 'All APIs') }}</h3>
        <p>{{ L("Swagger UI : l'ensemble des API REST de l'instance IRIS (connexion basic).", 'Swagger UI: every REST API of the IRIS instance (basic login).') }}</p>
        <div class="acts"><a class="btn" [routerLink]="['/view']" [queryParams]="vq(swagger, 'Swagger UI')">{{ L('Ouvrir Swagger UI', 'Open Swagger UI') }}</a></div></section>
    </div>
    <section class="panel wl"><app-worklist [embedded]="true" /></section>
    <ng-template #log let-e="e">
      @for (x of e.logs; track $index) { <div class="line">{{ x }}</div> }
      @if (e.trace) { <div class="line"><a [routerLink]="['/view']" [queryParams]="vq(e.trace, 'Visual Trace')">🔍 {{ L('Ouvrir le Visual Trace', 'Open the Visual Trace') }}</a></div> }
    </ng-template>`,
  styles: `
    .grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(26rem, 1fr)); gap: 1rem; }
    .wl { margin-top: 1.2rem; } section { position: relative; } .n { position: absolute; right: 1rem; top: .4rem; font-size: 3.2rem; font-weight: 800; color: #e5edff; }
    .acts { display: flex; gap: .5rem; flex-wrap: wrap; align-items: center; margin: .6rem 0; }
    a.btn { background: var(--blue); color: #fff; padding: .5rem 1rem; border-radius: 8px; text-decoration: none; font-weight: 600; }
    .line { font-size: .85rem; padding: .15rem 0; border-top: 1px dashed #e6ebf3; }`,
})
export class Scenarios {
  private readonly http = inject(HttpClient);
  private readonly api = inject(Api);
  protected readonly L = L;
  protected readonly swagger = SWAGGER; protected readonly vq = vq;
  protected readonly liens = {
    prod: [{ label: L('Production (portail IRIS)', 'Production (IRIS portal)'), url: `${GATEWAY}/csp/healthshare/pharma/EnsPortal.ProductionConfig.zen?$NAMESPACE=PHARMA` },
           { label: L('Messages', 'Messages'), url: `${GATEWAY}/csp/healthshare/pharma/EnsPortal.MessageViewer.zen?$NAMESPACE=PHARMA` }] as Lien[],
    analytics: [{ label: 'Analyzer · PharmaVentes', url: `${GATEWAY}/csp/healthshare/pharma/_DeepSee.UI.Analyzer.zen?CUBE=PharmaVentes.cube&$NAMESPACE=PHARMA` },
                { label: 'Analyzer · PharmaStocks', url: `${GATEWAY}/csp/healthshare/pharma/_DeepSee.UI.Analyzer.zen?CUBE=PharmaStocks.cube&$NAMESPACE=PHARMA` }] as Lien[],
    /** Pivot « Pharma/Pivots/V_Commandes_Minute » (src/Pharma/Analytics) : ventes d'aujourd'hui par heure:minute, pour retrouver la commande qu'on vient de passer. */
    minute: { label: L('Analyzer · ventes par minute', 'Analyzer · sales per minute'), url: `${GATEWAY}/csp/healthshare/pharma/_DeepSee.UI.Analyzer.zen?PIVOT=Pharma/Pivots/V_Commandes_Minute.pivot&$NAMESPACE=PHARMA` } as Lien,
    bpl: [{ label: L('Voir le BPL graphique', 'Open the graphical BPL'), url: `${GATEWAY}/csp/healthshare/pharma/EnsPortal.BPLEditor.zen?BP=Pharma.BPL.ValidationDeuxNiveaux.bpl&$NAMESPACE=PHARMA` }] as Lien[],
  };
  private readonly etats = signal<Record<string, Etat>>({});
  e(k: string): Etat { return this.etats()[k] ?? { logs: [] }; }
  private set(k: string, f: (e: Etat) => Etat) { this.etats.update(m => ({ ...m, [k]: f(m[k] ?? { logs: [] }) })); }
  private log(k: string, s: string) { this.set(k, e => ({ ...e, logs: [...e.logs, s] })); }
  private hdr(user: string) { return new HttpHeaders({ Authorization: 'Basic ' + btoa(`${user}:${DEMO_PASSWORD}`) }); }

  async temps() {
    this.set('1', () => ({ logs: [L('Mesure en cours…', 'Measuring…')] }));
    const a = await firstValueFrom(this.api.supervision());
    await sleep(10000);
    const b = await firstValueFrom(this.api.supervision());
    this.set('1', () => ({ logs: [`+${b.commandes - a.commandes} ${L('commandes', 'orders')}, +${b.statutsAvances - a.statutsAvances} ${L('statuts avancés', 'status changes')}, +${b.receptions - a.receptions} ${L('réceptions', 'receipts')} (10 s)`] }));
  }

  async commander(k: string, produit: string, qte: number, circuit?: string) {
    this.set(k, () => ({ logs: [], busy: true }));
    try {
      const [prods, pharm] = await Promise.all([firstValueFrom(this.api.catalogue(produit, 1)), firstValueFrom(this.api.pharmacies())]);
      const body: Record<string, unknown> = { pharmacie: pharm[0].id, canal: 'Portail', lignes: [{ produit: prods[0].id, quantite: qte }] };
      if (circuit) body['circuit'] = circuit;
      const r = await firstValueFrom(this.api.commander(body as never));
      const b = r.body as ReponseCommande;
      this.log(k, `${r.status} · ${b.commande ? L('commande n°', 'order #') + b.commande : (b.statut ?? '')} ${b.circuit ? '· ' + b.circuit + ' · ' + b.niveaux + ' ' + L('niveau(x)', 'level(s)') + ' · ' + b.montantEstime + ' €' : ''}`);
      if (b.commande) {
        const c = await firstValueFrom(this.api.commande(b.commande));
        const hm = c.dateHeure.substring(11, 16);
        this.log(k, L(`Cube PharmaVentes : N° commande ${c.id} à ${hm}. Dans l'Analyzer (lien « ventes par minute »), repérer la ligne ${hm} (ou filtrer Heure de commande › Heure:minute = ${hm}) (le listing d'une cellule est limité à 1000 lignes, les plus anciennes de la sélection).`,
                      `PharmaVentes cube: order #${c.id} at ${hm}. In the Analyzer (“sales per minute” link), find the ${hm} row (or filter Order hour › Hour:minute = ${hm}) (a cell listing is capped at 1000 rows, the oldest of the selection).`));
      }
      this.set(k, e => ({ ...e, busy: false, session: b.session ? String(b.session) : undefined, trace: b.traceUrl ? GATEWAY + b.traceUrl : undefined }));
    } catch (x: unknown) { this.log(k, 'Erreur ' + ((x as { status?: number }).status ?? '')); this.set(k, e => ({ ...e, busy: false })); }
  }

  /** Cherche la tâche de la session chez l'utilisateur (elle apparaît après quelques instants) et la valide. */
  async valider(k: string, user: string) {
    this.set(k, e => ({ ...e, busy: true }));
    const session = this.e(k).session;
    try {
      let tache: Tache | undefined;
      for (let i = 0; i < 8 && !tache; i++) {
        const l = await firstValueFrom(this.http.get<Tache[]>('/pharma/api/validations', { headers: this.hdr(user) }));
        tache = l.find(t => String(t.session) === session);
        if (!tache) await sleep(1000);
      }
      if (!tache) { this.log(k, L(`Aucune tâche pour ${user} (déjà traitée ?)`, `No task for ${user} (already handled?)`)); return; }
      await firstValueFrom(this.http.post(`/pharma/api/validations/${tache.id}`, { action: 'Valider', commentaire: L('Validé depuis les scénarios', 'Approved from scenarios') }, { headers: this.hdr(user) }));
      this.log(k, `✔ ${user} : ${L('tâche', 'task')} #${tache.id} ${L('validée', 'approved')} (${tache.role})`);
    } catch (x: unknown) { this.log(k, `Erreur ${user} ` + ((x as { status?: number }).status ?? '')); }
    finally { this.set(k, e => ({ ...e, busy: false })); }
  }
}
