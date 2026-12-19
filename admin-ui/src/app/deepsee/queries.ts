/** Requêtes MDX sur le cube AdminGlobalSize (Admin.Cube.GlobalSize : taille exacte des globales de TODO_DATA). */
export const CUBE = 'ADMINGLOBALSIZE';
export const MEASURES = '{[Measures].[MoUtilises],[Measures].[MoAlloues],[Measures].[Globales]}';

/** Filtre « Cliché » : le dernier cliché (sinon plusieurs jours s'additionneraient) ou tous. */
export const DERNIER = '[Cliche].[H1].[Cliche].&[Dernier cliché]';

export function from(clauses: string[]) {
  return `FROM [${CUBE}]` + clauses.map(c => ` %FILTER ${c}`).join('');
}

/** Membres enfants d'un chemin de clés dans la hiérarchie Famille > Owner (classe) > GlobalName (globale). */
export function famillePath(path: string[]) {
  return '[Famille].[H1].[Famille]' + path.map(k => `.&[${k}]`).join('');
}
