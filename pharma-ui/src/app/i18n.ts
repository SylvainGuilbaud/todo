/** Interface trilingue FR / EN / ES : la langue est lue une fois au chargement (localStorage, sinon langue du navigateur) ; le sélecteur recharge la page. */
import { ES_TEXT } from './es';

export type Lang = 'fr' | 'en' | 'es';
const KEY = 'pharma-ui.lang';

function initial(): Lang {
  const s = localStorage.getItem(KEY);
  if (s === 'fr' || s === 'en' || s === 'es') return s;
  const nav = navigator.language.toLowerCase();
  return nav.startsWith('fr') ? 'fr' : nav.startsWith('es') ? 'es' : 'en';
}
export const LANG: Lang = initial();
export function setLang(l: Lang) { localStorage.setItem(KEY, l); location.reload(); }

const FR = {
  appName: 'PHARMA · Portail de workflow', language: 'Langue',
  worklist: 'Liste de travail', newOrder: 'Nouvelle commande', follow: 'Suivi', logout: 'Déconnexion', switchUser: "Changer d'utilisateur",
  // connexion
  loginTitle: 'Connexion au portail', loginIntro: "Choisissez un compte de démonstration : chacun voit les tâches des rôles de workflow dont il est membre.",
  otherAccount: 'Autre compte', user: 'Utilisateur', password: 'Mot de passe', signIn: 'Se connecter', badCreds: 'Identifiants refusés.', error: 'Erreur',
  rolesLabel: 'Rôles de workflow',
  // liste de travail
  todo: 'À traiter', done: 'Terminées', autoRefresh: 'Actualisation automatique toutes les 3 s', nothing: 'Aucune tâche.', pick: 'Sélectionnez une tâche pour voir la commande.',
  pharmacy: 'Pharmacie', channel: 'Canal', role: 'Rôle', state: 'État', created: 'Reçue à', completed: 'Terminée à', reasons: 'Motifs de validation', lines: 'Lignes de la commande',
  product: 'Produit', qty: 'Quantité', comment: 'Commentaire (facultatif)', validator: 'Valideur', decision: 'Décision',
  openTrace: 'Voir la trace du workflow', decided: 'Décision enregistrée', seeTrace: 'Voir la suite dans la trace',
  Valider: 'Valider', Refuser: 'Refuser', unassigned: 'Non assignée', assigned: 'Assignée', completedState: 'Terminée', youOnly: 'Acceptée par vous',
  // nouvelle commande
  orderTitle: 'Passer une commande (portail pharmacien)', orderIntro: "Simule un pharmacien qui commande par le portail : la commande passe par l'API, qui déclenche le flux d'interopérabilité (traitement direct, ou validation humaine si une règle s'applique).",
  circuit: 'Circuit de validation', circuitAuto: 'Automatique', search: 'Rechercher un produit', add: 'Ajouter', basket: 'Panier', emptyBasket: 'Panier vide.', send: 'Envoyer la commande',
  quick: 'Scénarios rapides', qSimple: 'Commande simple', qCostly: 'Médicament onéreux (1 niveau)', qTwo: 'Plus de 10 000 € (2 niveaux, BPL)', remove: 'Retirer',
  created201: 'Commande enregistrée', inValidation: 'Commande en validation', orderNo: 'Commande n°', levels: 'niveaux', amount: 'Montant estimé', process: 'Processus',
  lineTotal: 'Total ligne', grandTotal: 'Total général (HT)', discount: 'remise négociée', thresholdInfo: 'Validation humaine déclenchée au-delà de {a} € HT ; processus BPL à 2 niveaux au-delà de {b} €.', thresholdOver: 'Seuil dépassé : cette commande sera soumise à validation.', thresholdUnder: 'Sous le seuil : {r} € restants avant validation.', unitPrice: 'PU net',
  goWorklist: 'Aller à la liste de travail', sending: 'Envoi…', noProduct: 'Produit introuvable', stock: 'stock', stockOk: 'Disponible', stockLow: 'Tendu', stockOut: 'Rupture', productsAvailable: 'produit(s) du catalogue de l\'agence',
  // suivi
  followTitle: 'Suivi des flux', production: 'Production', stateLabel: 'État', ordersDone: 'Commandes créées', advances: 'Statuts avancés', receipts: 'Réceptions fournisseurs',
  last24: 'Commandes des dernières 24 h par statut', openSwagger: "Ouvrir l'API (Swagger UI)", openMessages: 'Messages de la production (Management Portal)', load: 'Charge',
};
const EN: typeof FR = {
  appName: 'PHARMA · Workflow portal', language: 'Language',
  worklist: 'Worklist', newOrder: 'New order', follow: 'Monitoring', logout: 'Sign out', switchUser: 'Switch user',
  loginTitle: 'Portal sign-in', loginIntro: 'Pick a demo account: each one sees the tasks of the workflow roles it belongs to.',
  otherAccount: 'Other account', user: 'User', password: 'Password', signIn: 'Sign in', badCreds: 'Credentials refused.', error: 'Error',
  rolesLabel: 'Workflow roles',
  todo: 'To do', done: 'Completed', autoRefresh: 'Refreshes automatically every 3 s', nothing: 'No tasks.', pick: 'Select a task to see the order.',
  pharmacy: 'Pharmacy', channel: 'Channel', role: 'Role', state: 'State', created: 'Received at', completed: 'Completed at', reasons: 'Reasons for validation', lines: 'Order lines',
  product: 'Product', qty: 'Quantity', comment: 'Comment (optional)', validator: 'Validator', decision: 'Decision',
  openTrace: 'Open the workflow trace', decided: 'Decision recorded', seeTrace: 'See what happens next in the trace',
  Valider: 'Approve', Refuser: 'Reject', unassigned: 'Unassigned', assigned: 'Assigned', completedState: 'Completed', youOnly: 'Accepted by you',
  orderTitle: 'Place an order (pharmacist portal)', orderIntro: 'Simulates a pharmacist ordering through the portal: the order goes through the API, which triggers the interoperability flow (direct processing, or human validation when a rule applies).',
  circuit: 'Validation circuit', circuitAuto: 'Automatic', search: 'Search a product', add: 'Add', basket: 'Basket', emptyBasket: 'Empty basket.', send: 'Send the order',
  quick: 'Quick scenarios', qSimple: 'Simple order', qCostly: 'Costly drug (1 level)', qTwo: 'Over €10,000 (2 levels, BPL)', remove: 'Remove',
  created201: 'Order recorded', inValidation: 'Order awaiting validation', orderNo: 'Order #', levels: 'levels', amount: 'Estimated amount', process: 'Process',
  lineTotal: 'Line total', grandTotal: 'Grand total (excl. VAT)', discount: 'negotiated discount', thresholdInfo: 'Human validation is triggered above {a} € excl. VAT; 2-level BPL process above {b} €.', thresholdOver: 'Threshold exceeded: this order will go to validation.', thresholdUnder: 'Below threshold: {r} € left before validation.', unitPrice: 'Net unit price',
  goWorklist: 'Go to the worklist', sending: 'Sending…', noProduct: 'Product not found', stock: 'stock', stockOk: 'Available', stockLow: 'Low', stockOut: 'Out of stock', productsAvailable: 'product(s) in the branch catalogue',
  followTitle: 'Flow monitoring', production: 'Production', stateLabel: 'State', ordersDone: 'Orders created', advances: 'Status changes', receipts: 'Supplier receipts',
  last24: 'Orders of the last 24 h by status', openSwagger: 'Open the API (Swagger UI)', openMessages: 'Production messages (Management Portal)', load: 'Load',
};
const ES: typeof FR = {
  appName: 'PHARMA · Portal de workflow', language: 'Idioma',
  worklist: 'Lista de trabajo', newOrder: 'Nuevo pedido', follow: 'Seguimiento', logout: 'Cerrar sesión', switchUser: 'Cambiar de usuario',
  loginTitle: 'Acceso al portal', loginIntro: 'Elija una cuenta de demostración: cada una ve las tareas de los roles de workflow a los que pertenece.',
  otherAccount: 'Otra cuenta', user: 'Usuario', password: 'Contraseña', signIn: 'Iniciar sesión', badCreds: 'Credenciales rechazadas.', error: 'Error',
  rolesLabel: 'Roles de workflow',
  todo: 'Por tratar', done: 'Terminadas', autoRefresh: 'Actualización automática cada 3 s', nothing: 'Ninguna tarea.', pick: 'Seleccione una tarea para ver el pedido.',
  pharmacy: 'Farmacia', channel: 'Canal', role: 'Rol', state: 'Estado', created: 'Recibida a las', completed: 'Terminada a las', reasons: 'Motivos de validación', lines: 'Líneas del pedido',
  product: 'Producto', qty: 'Cantidad', comment: 'Comentario (opcional)', validator: 'Validador', decision: 'Decisión',
  openTrace: 'Ver la traza del workflow', decided: 'Decisión registrada', seeTrace: 'Ver la continuación en la traza',
  Valider: 'Aprobar', Refuser: 'Rechazar', unassigned: 'Sin asignar', assigned: 'Asignada', completedState: 'Terminada', youOnly: 'Aceptada por usted',
  orderTitle: 'Realizar un pedido (portal del farmacéutico)', orderIntro: 'Simula a un farmacéutico que pide por el portal: el pedido pasa por la API, que activa el flujo de interoperabilidad (tratamiento directo, o validación humana si se aplica una regla).',
  circuit: 'Circuito de validación', circuitAuto: 'Automático', search: 'Buscar un producto', add: 'Añadir', basket: 'Cesta', emptyBasket: 'Cesta vacía.', send: 'Enviar el pedido',
  quick: 'Escenarios rápidos', qSimple: 'Pedido simple', qCostly: 'Medicamento costoso (1 nivel)', qTwo: 'Más de 10 000 € (2 niveles, BPL)', remove: 'Quitar',
  created201: 'Pedido registrado', inValidation: 'Pedido en validación', orderNo: 'Pedido n.º', levels: 'niveles', amount: 'Importe estimado', process: 'Proceso',
  lineTotal: 'Total línea', grandTotal: 'Total general (sin IVA)', discount: 'descuento negociado', thresholdInfo: 'La validación humana se activa por encima de {a} € sin IVA; proceso BPL de 2 niveles por encima de {b} €.', thresholdOver: 'Umbral superado: este pedido pasará a validación.', thresholdUnder: 'Bajo el umbral: faltan {r} € para la validación.', unitPrice: 'PU neto',
  goWorklist: 'Ir a la lista de trabajo', sending: 'Enviando…', noProduct: 'Producto no encontrado', stock: 'stock', stockOk: 'Disponible', stockLow: 'Ajustado', stockOut: 'Agotado', productsAvailable: 'producto(s) del catálogo de la delegación',
  followTitle: 'Seguimiento de los flujos', production: 'Producción', stateLabel: 'Estado', ordersDone: 'Pedidos creados', advances: 'Estados avanzados', receipts: 'Recepciones de proveedores',
  last24: 'Pedidos de las últimas 24 h por estado', openSwagger: 'Abrir la API (Swagger UI)', openMessages: 'Mensajes de la producción (Management Portal)', load: 'Carga',
};
export const T = LANG === 'fr' ? FR : LANG === 'es' ? ES : EN;
/** Texto en línea trilingüe : L('français', 'english') ; l'espagnol vient de ES_TEXT (clé = texte français), sinon l'anglais. */
export const L = (fr: string, en: string) => (LANG === 'fr' ? fr : LANG === 'es' ? (ES_TEXT[fr] ?? en) : en);
/** Locale des nombres et des dates. */
export const LOCALE = LANG === 'fr' ? 'fr-FR' : LANG === 'es' ? 'es-ES' : 'en-US';
/** Libellé d'une action de workflow (Valider / Refuser) dans la langue choisie ; une autre action est affichée telle quelle. */
export function actionLabel(a: string): string { return (T as Record<string, string>)[a] ?? a; }
