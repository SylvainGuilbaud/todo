// Pilotage analytique LABO : écrans de visualisation alimentés par des requêtes MDX directement sur les cubes (API REST DeepSee),
// sur le modèle de la page de pilotage PHARMA : onglets par cube, graphique / tableau, drill-down, drill-through,
// API DeepSee utilisées (avec curl), liens vers Analyzer en vue intégrée, éditeur MDX libre.
// Dépend de index.html : $, esc, auth, vue, dlg, fermer.
const Pilotage = (() => {
  const DS = '/api/deepsee/v3/LABO', NS = 'LABO';
  const ANALYZER = c => `/csp/healthshare/labo/_DeepSee.UI.Analyzer.zen?CUBE=${c}&$NAMESPACE=${NS}`;
  const MODELE = c => `/csp/healthshare/labo/_DeepSee.UI.ModelBrowser.zen?CUBE=${c}&$NAMESPACE=${NS}`;

  // panneau : [titre, mesure, "Dimension/Niveau", type (bar|line|pie|table), top]
  const p = (t, m, ax, type = 'bar', top = 0) => ({ t, m, ax, type, top });
  const CUBES = {
    LaboDemandes: { lib: 'Demandes', ico: '🧾', kpis: ['Nb', 'Analyses', 'Delai'], panels: [
      p('Demandes par mois', 'Nb', 'Date/Mois', 'line'), p('Par statut', 'Nb', 'Statut/Statut', 'pie'), p('Par origine', 'Nb', 'Origine/Origine'),
      p('Par priorité', 'Nb', 'Priorite/Priorite', 'pie'), p('Top prescripteurs', 'Nb', 'Prescripteur/Prescripteur', 'bar', 8),
      p('Par laboratoire', 'Nb', 'Laboratoire/Laboratoire'), p('Par marché patient', 'Nb', 'PatientPays/Marche'),
      p('Par tranche d’âge', 'Nb', 'PatientAge/Age'), p('Par sexe', 'Nb', 'PatientSexe/Sexe', 'pie') ] },
    LaboEchantillons: { lib: 'Échantillons', ico: '🧫', kpis: ['Nb', 'NonConformes', 'Acheminement'], panels: [
      p('Échantillons par mois', 'Nb', 'Jour/Mois', 'line'), p('Conformité', 'Nb', 'Conformite/Conformite', 'pie'),
      p('Motifs de non-conformité', 'Nb', 'Motif/Motif'), p('Par tube', 'Nb', 'Tube/Tube'), p('Par établissement', 'Nb', 'Etablissement/Etablissement', 'bar', 8) ] },
    LaboResultats: { lib: 'Résultats', ico: '🔬', kpis: ['Nb', 'Anormaux', 'Critiques', 'Valeur'], panels: [
      p('Résultats par mois', 'Nb', 'Date/Mois', 'line'), p('Par discipline', 'Nb', 'Examen/Discipline'), p('Top examens', 'Nb', 'Examen/Examen', 'bar', 10),
      p('Interprétation', 'Nb', 'Interpretation/Interpretation', 'pie'), p('Par automate', 'Nb', 'Automate/Automate'),
      p('Validation biologique', 'Nb', 'Valide/Valide', 'pie'), p('Par origine', 'Nb', 'Origine/Origine'), p('Résultats critiques par discipline', 'Critiques', 'Examen/Discipline') ] },
    LaboMicrobiologie: { lib: 'Microbiologie', ico: '🦠', kpis: ['Nb', 'Resistants', 'CMI'], panels: [
      p('Isolats par mois', 'Nb', 'Date/Mois', 'line'), p('Par germe', 'Nb', 'Germe/Germe', 'bar', 10), p('Sensibilité', 'Nb', 'Sensibilite/Sensibilite', 'pie'),
      p('Résistances par antibiotique', 'Resistants', 'Antibiotique/Antibiotique', 'bar', 10), p('Par prélèvement', 'Nb', 'Prelevement/Prelevement') ] },
    LaboAnapath: { lib: 'Anatomopathologie', ico: '🧬', kpis: ['Nb', 'Numerisees', 'TailleMo'], panels: [
      p('Dossiers par mois', 'Nb', 'Date/Mois', 'line'), p('Par organe', 'Nb', 'Organe/Organe', 'bar', 10), p('Type d’examen', 'Nb', 'TypeExamen/TypeExamen', 'pie'),
      p('Conclusions', 'Nb', 'Conclusion/Conclusion', 'pie'), p('Colorations', 'Nb', 'Coloration/Coloration'), p('Numérisation', 'Nb', 'Numerisation/Numerisation', 'pie') ] },
    LaboGenetique: { lib: 'Génétique', ico: '🧪', kpis: ['Nb', 'Pathogenes'], panels: [
      p('Variants par mois', 'Nb', 'Date/Mois', 'line'), p('Top gènes', 'Nb', 'Gene/Gene', 'bar', 10), p('Classification', 'Nb', 'Classe/Classe', 'pie'),
      p('Zygotie', 'Nb', 'Zygotie/Zygotie', 'pie'), p('Indications', 'Nb', 'Indication/Indication'), p('Techniques', 'Nb', 'Technique/Technique', 'pie') ] },
    LaboBiobanque: { lib: 'Biobanque', ico: '❄️', kpis: ['Nb', 'Volume', 'Decongelations'], panels: [
      p('Échantillons par mois', 'Nb', 'Date/Mois', 'line'), p('Par collection', 'Nb', 'Collection/Collection'), p('Matériel', 'Nb', 'Materiel/Materiel', 'pie'),
      p('Conteneurs', 'Nb', 'Conteneur/Conteneur'), p('Statut', 'Nb', 'Statut/Statut', 'pie') ] },
  };
  const EXEMPLES = {
    LaboResultats: [
      ['Résultats par discipline', 'SELECT {[Measures].[Nb],[Measures].[Critiques]} ON 0, NON EMPTY [Examen].[H1].[Discipline].Members ON 1 FROM [LaboResultats]'],
      ['Top 5 examens', 'SELECT {[Measures].[Nb]} ON 0, NON EMPTY TOPCOUNT([Examen].[H1].[Examen].Members,5,[Measures].[Nb]) ON 1 FROM [LaboResultats]'],
      ['Urgences par mois', 'SELECT {[Measures].[Nb]} ON 0, NON EMPTY [Date].[H1].[Mois].Members ON 1 FROM [LaboResultats] WHERE ([Origine].[H1].[Origine].&[URGENCES])'],
      ['Croisement discipline × interprétation', 'SELECT NON EMPTY [Interpretation].[H1].[Interpretation].Members ON 0, NON EMPTY [Examen].[H1].[Discipline].Members ON 1 FROM [LaboResultats] WHERE ([Measures].[Nb])'],
      ['Détail (drill-through)', 'DRILLTHROUGH MAXROWS 50 SELECT {[Measures].[Nb]} ON 0 FROM [LaboResultats] WHERE ([Examen].[H1].[Discipline].&[BIOCHIMIE])'] ],
    LaboDemandes: [
      ['Demandes par statut', 'SELECT {[Measures].[Nb],[Measures].[Analyses]} ON 0, NON EMPTY [Statut].[H1].[Statut].Members ON 1 FROM [LaboDemandes]'],
      ['Délai moyen par laboratoire', 'SELECT {[Measures].[Delai]} ON 0, NON EMPTY [Laboratoire].[H1].[Laboratoire].Members ON 1 FROM [LaboDemandes]'] ],
    LaboMicrobiologie: [
      ['Résistances par germe', 'SELECT {[Measures].[Nb],[Measures].[Resistants]} ON 0, NON EMPTY [Germe].[H1].[Germe].Members ON 1 FROM [LaboMicrobiologie]'] ],
  };

  const S = { mdx: localStorage.getItem('labo_pl_mdx') === '1', cube: 'LaboDemandes', onglet: 'LaboDemandes', ctx: {}, pan: {}, meta: {}, log: {}, prêt: false };
  const sec = () => $('p-pilotage');
  const fmt = v => v == null || v === '' || isNaN(v) ? '—' : Number(v).toLocaleString('fr-FR', { maximumFractionDigits: 1 });
  const PAL = ['#0b7a75', '#e8a33a', '#3b82f6', '#c0392b', '#8b5cf6', '#2e9e78', '#d97706', '#64748b', '#ec4899', '#14b8a6'];

  // ---- appels DeepSee (tous journalisés pour le bouton « API ») ----
  async function ds(cle, methode, chemin, corps) {
    const t0 = performance.now();
    const r = await fetch(DS + chemin, { method: methode, headers: { Authorization: 'Basic ' + auth, 'Content-Type': 'application/json' }, body: corps ? JSON.stringify(corps) : undefined });
    if (!r.ok) throw new Error(r.status === 401 ? '401' : `${methode} ${chemin} : ${r.status}`);
    const j = await r.json();
    (S.log[cle] = S.log[cle] || []).push({ methode, url: DS + chemin, corps, ms: Math.round(performance.now() - t0), mdx: j.Info && j.Info.MDXText });
    const e = j.Info && j.Info.Error;
    if (e) throw new Error(typeof e === 'string' ? e : (e.ErrorMessage || JSON.stringify(e)));
    return j;
  }
  const mdxExec = (cle, mdx) => ds(cle, 'POST', '/Data/MDXExecute', { MDX: mdx });
  const mdxDrill = (cle, mdx) => ds(cle, 'POST', '/Data/MDXDrillthrough', { MDX: mdx });

  async function meta(cube) {
    if (S.meta[cube]) return S.meta[cube];
    const [f, m] = await Promise.all([ds('meta:' + cube, 'GET', '/Info/Filters/' + cube), ds('meta:' + cube, 'GET', '/Info/Measures/' + cube)]);
    const niveaux = f.Result.Filters.map(x => { const [d, h, n] = x.value.replace(/[\[\]]/g, '').split('.'); return { cap: x.caption, spec: x.value, dim: d, hier: h, niv: n }; });
    const mesures = {}; m.Result.Measures.forEach(x => { mesures[x.name] = x.caption; });
    return S.meta[cube] = { niveaux, mesures };
  }

  // ---- construction MDX ----
  const spec = ax => { const [d, n] = ax.split('/'); return `[${d}].[H1].[${n}]`; };
  const mes = m => `[Measures].[${m}]`;
  const where = ctx => ctx.length ? ` WHERE (${ctx.map(c => c.mdx).join(',')})` : '';
  const ctxDe = cube => S.ctx[cube] = S.ctx[cube] || [];
  function mdxPanneau(cube, pn, ax, m) {
    const set = pn.top ? `TOPCOUNT(${spec(ax)}.Members,${pn.top},${mes(m[0])})` : `${spec(ax)}.Members`;
    return `SELECT {${m.map(mes).join(',')}} ON 0, NON EMPTY ${set} ON 1 FROM [${cube}]${where(ctxDe(cube))}`;
  }
  const mdxKpi = (cube, ms) => `SELECT {${ms.map(mes).join(',')}} ON 0 FROM [${cube}]${where(ctxDe(cube))}`;

  // ---- lecture d'un résultat MDXExecute ----
  function lire(j) {
    const ax = j.Result.Axes, cd = j.Result.CellData || [], nom = t => t.Members.map(x => x.Name).join(' / ');
    const cols = ax[0].Tuples.map(nom), rows = ax[1] ? ax[1].Tuples : [null];
    const cell = (r, c) => { const v = cd[r * cols.length + c]; return v ? (v.ValueLogical === '' ? null : Number(v.ValueLogical)) : null; };
    return { cols, rows: rows.map((t, r) => ({ cap: t ? nom(t) : '', info: t ? t.MemberInfo[0] : null, v: cols.map((_, c) => cell(r, c)) })) };
  }

  // ---- dessin ----
  function dessin(type, rows, k, cleLigne) {
    const max = Math.max(...rows.map(r => Math.abs(r.v[k] || 0)), 1), tot = rows.reduce((a, r) => a + (r.v[k] || 0), 0);
    const a = (r, i) => `data-ligne="${i}" ${cleLigne ? 'class="lg"' : ''} title="${esc(r.cap)} : ${fmt(r.v[k])}${cleLigne ? ' — cliquer pour filtrer / descendre' : ''}"`;
    if (type === 'pie') {
      let cum = 0;
      const seg = rows.map((r, i) => { const d = (r.v[k] || 0) / (tot || 1) * 100, s = `${PAL[i % 10]} ${cum}% ${cum + d}%`; cum += d; return s; });
      return `<div class="pie"><div class="disque" style="background:conic-gradient(${seg.join(',')})"></div><div class="leg">` +
        rows.map((r, i) => `<div ${a(r, i)}><i style="background:${PAL[i % 10]}"></i>${esc(r.cap)} <b>${fmt(r.v[k])}</b> <small>${tot ? Math.round((r.v[k] || 0) / tot * 100) : 0} %</small></div>`).join('') + '</div></div>';
    }
    if (type === 'line') {
      const W = 520, H = 150, n = rows.length, x = i => 28 + (n < 2 ? 0.5 : i / (n - 1)) * (W - 40), y = v => H - 22 - (v || 0) / max * (H - 40);
      const pts = rows.map((r, i) => `${x(i)},${y(r.v[k])}`).join(' ');
      return `<svg viewBox="0 0 ${W} ${H}" class="ln"><polyline points="${pts}" fill="none" stroke="${PAL[0]}" stroke-width="2"/>` +
        rows.map((r, i) => `<circle cx="${x(i)}" cy="${y(r.v[k])}" r="4" fill="${PAL[0]}" ${a(r, i)}><title>${esc(r.cap)} : ${fmt(r.v[k])}</title></circle>` +
          (n <= 14 || i % Math.ceil(n / 12) === 0 ? `<text x="${x(i)}" y="${H - 6}" text-anchor="middle" font-size="9" fill="#6b7785">${esc(r.cap.slice(0, 8))}</text>` : '')).join('') +
        `<text x="2" y="${y(max) + 3}" font-size="9" fill="#6b7785">${fmt(max)}</text></svg>`;
    }
    return '<div class="bars">' + rows.map((r, i) => `<div class="br" ${a(r, i)}><span class="bl">${esc(r.cap)}</span><span class="bt"><span class="bb" style="width:${Math.max(1, Math.abs(r.v[k] || 0) / max * 100)}%;background:${PAL[0]}"></span></span><b>${fmt(r.v[k])}</b></div>`).join('') + '</div>';
  }
  const tableau = (cols, rows, cleLigne, cube) => '<table><tr><th></th>' + cols.map(c => `<th style="text-align:right">${esc(c)}</th>`).join('') + (cube ? '<th></th>' : '') + '</tr>' +
    rows.map((r, i) => `<tr data-ligne="${i}"><td ${cleLigne ? `class="lg" data-ligne="${i}"` : ''}>${esc(r.cap)}</td>` + r.v.map(v => `<td style="text-align:right">${fmt(v)}</td>`).join('') +
      (cube && r.info ? `<td><button title="Détail (drill-through) sur ce membre" data-dt="${i}">🔎</button></td>` : cube ? '<td></td>' : '') + '</tr>').join('') + '</table>';

  // ---- onglet cube ----
  const cle = (cube, i) => `${cube}:${i}`;
  const etat = (cube, i) => S.pan[cle(cube, i)] = S.pan[cle(cube, i)] || {};
  function ossature(cube) {
    const C = CUBES[cube];
    return `<div class="card" id="pl-ctx"></div><div class="card" id="pl-mdxbox"></div><div class="kpis card" id="pl-kpi" style="margin:12px 0"></div><div class="pgrid">` +
      C.panels.map((pn, i) => `<div class="card pn" id="pn-${i}"><div class="ph"><h2>${esc(pn.t)}</h2><div class="pb" id="pb-${i}"></div></div><div id="pc-${i}" class="pcont">…</div></div>`).join('') + '</div>';
  }
  function filAriane(cube) {
    const c = ctxDe(cube);
    $('pl-ctx').innerHTML = `<div class="row"><b>Contexte :</b> ` + (c.length ? c.map((f, i) => `<span class="chip">${esc(f.dim)} = ${esc(f.cap)} <a href="javascript:void 0" data-rm="${i}" title="Retirer ce filtre">✕</a></span>`).join('') + ` <button class="sec" data-pl="remonter">↑ Remonter</button><button class="sec" data-pl="tout">Tout</button>` : '<span style="color:var(--mut)">aucun filtre — cliquez une barre, un secteur ou une ligne pour filtrer tous les panneaux et descendre d’un niveau</span>') +
      `<span style="flex:1"></span><button class="sec" data-pl="detail" title="Drill-through : lignes de faits sous le contexte courant">🔎 Détail</button><button class="sec" data-pl="api-cube">API</button></div>`;
  }
  async function kpis(cube) {
    const C = CUBES[cube], M = (await meta(cube)).mesures;
    try {
      const j = await mdxExec('kpi:' + cube, mdxKpi(cube, C.kpis)), r = lire(j);
      $('pl-kpi').innerHTML = C.kpis.map((m, i) => `<div class="kpi"><b>${fmt(r.rows[0].v[i])}</b><span>${esc(M[m] || m)}</span></div>`).join('') +
        `<div class="kpi" style="flex:none;text-align:right"><button class="sec" data-pl="api" data-k="kpi:${cube}">API</button></div>`;
    } catch (e) { $('pl-kpi').innerHTML = `<span class="err">${esc(e.message)}</span>`; }
  }
  function barrePanneau(cube, i) {
    const pn = CUBES[cube].panels[i], st = etat(cube, i), ax = st.ax || pn.ax, type = st.type || pn.type, niv = S.meta[cube].niveaux;
    const types = [['bar', '▬', 'Barres'], ['line', '📈', 'Courbe'], ['pie', '◔', 'Secteurs'], ['table', '▦', 'Tableau']];
    $('pb-' + i).innerHTML = types.map(t => `<button class="${t[0] === type ? 'on' : ''}" title="${t[2]}" data-pl="type" data-i="${i}" data-v="${t[0]}">${t[1]}</button>`).join('') +
      `<select data-pl="axe" data-i="${i}" title="Changer la dimension / le niveau (drill)">` + niv.map(n => `<option value="${n.dim}/${n.niv}" ${`${n.dim}/${n.niv}` === ax ? 'selected' : ''}>${esc(n.dim === n.niv ? n.cap : n.dim + ' · ' + n.cap)}</option>`).join('') + '</select>' +
      `<button data-pl="api" data-k="${cle(cube, i)}" title="API DeepSee utilisées">API</button>` +
      `<a href="${vue(ANALYZER(cube), 'Analyzer · ' + CUBES[cube].lib)}" title="Ouvrir le cube dans Analyzer (intégré)">↗</a>`;
  }
  async function panneau(cube, i) {
    const pn = CUBES[cube].panels[i], st = etat(cube, i), ax = st.ax || pn.ax, type = st.type || pn.type, m = [pn.m], M = (await meta(cube)).mesures;
    barrePanneau(cube, i); majMdx(cube);
    S.log[cle(cube, i)] = [];
    try {
      const j = await mdxExec(cle(cube, i), mdxPanneau(cube, pn, ax, m)), r = lire(j);
      st.res = r; st.mdx = j.Info.MDXText;
      $('pc-' + i).innerHTML = (r.rows.length ? (type === 'table' ? tableau(r.cols.map(c => M[pn.m] || c), r.rows, true, cube) : dessin(type, r.rows, 0, true)) : '<span style="color:var(--mut)">Aucune donnée pour ce contexte</span>') +
        '';
    } catch (e) { $('pc-' + i).innerHTML = `<span class="err">${esc(e.message)}</span>`; }
  }
  let QMDX = [];
  function majMdx(cube) {
    const b = $('pl-mdxbox'); if (!b) return;
    QMDX = [['Indicateurs', mdxKpi(cube, CUBES[cube].kpis)], ...CUBES[cube].panels.map((pn, i) => [pn.t, mdxPanneau(cube, pn, etat(cube, i).ax || pn.ax, [pn.m])])];
    b.innerHTML = QMDX.map(([t, q], i) => `<h3>${esc(t)}</h3><div class="row"><div class="mdx" style="flex:1;min-width:0"><code>${esc(q)}</code></div><button class="primary" data-mx="${i}" title="Exécuter cette requête MDX et afficher la réponse">▶ Exécuter</button></div><div class="run" id="mxr-${i}"></div>`).join('');
  }
  async function lancerMdx(btn) {
    const i = +btn.dataset.mx, out = $('mxr-' + i), q = QMDX[i][1], t0 = performance.now();
    out.innerHTML = '…'; btn.disabled = true;
    try {
      const r = await fetch(DS + '/Data/MDXExecute', { method: 'POST', headers: { Authorization: 'Basic ' + auth, 'Content-Type': 'application/json' }, body: JSON.stringify({ MDX: q }) });
      const txt = await r.text(); let j = null; try { j = JSON.parse(txt); } catch {}
      const e = j && j.Info && j.Info.Error, ms = Math.round(performance.now() - t0);
      let res = '';
      if (j && !e && j.Result) { try { const l = lire(j); res = tableau(l.cols, l.rows, false, null); } catch {} }
      out.innerHTML = `<p><span class="${r.ok && !e ? 'ok' : 'ko'}">HTTP ${r.status}${e ? ' — erreur' : ' — OK'}</span> — ${ms} ms` + (j && j.Info ? ` — ${j.Info.RowCount ?? '?'} ligne(s) × ${j.Info.ColCount ?? '?'} colonne(s)` : '') + '</p>' +
        (e ? `<div class="msg-ko">${esc(typeof e === 'string' ? e : (e.ErrorMessage || JSON.stringify(e)))}</div>` : res) +
        `<details><summary>Message de retour (JSON)</summary><pre class="rep" style="background:#f1f4f6;padding:8px;border-radius:6px;overflow:auto;max-height:45vh;font-size:12px">${esc(j ? JSON.stringify(j, null, 1).slice(0, 30000) : txt.slice(0, 30000))}</pre></details>`;
    } catch (er) { out.innerHTML = `<div class="msg-ko">${esc(er.message)}</div>`; }
    btn.disabled = false;
  }
  document.addEventListener('click', e => { const b = e.target.closest('[data-mx]'); if (b) lancerMdx(b); });
  const tout = async cube => { filAriane(cube); majMdx(cube); await Promise.all([kpis(cube), ...CUBES[cube].panels.map((_, i) => panneau(cube, i))]); $('pl-maj').textContent = 'Actualisé à ' + new Date().toLocaleTimeString('fr-FR'); };

  // ---- drill-down : clic sur un membre = filtre global + descente d'un niveau dans le panneau ----
  async function descendre(cube, i, ligne) {
    const st = etat(cube, i), pn = CUBES[cube].panels[i], ax = st.ax || pn.ax, r = st.res.rows[ligne], inf = r.info;
    if (!inf || !inf.memberKey && inf.memberKey !== 0) return;
    const [d, n] = ax.split('/'), niv = S.meta[cube].niveaux, sp = spec(ax), mdx = `${sp}.&[${inf.memberKey}]`;
    const c = ctxDe(cube).filter(f => f.dim !== d);   // un seul filtre par dimension : le plus profond remplace le précédent
    c.push({ dim: d, niv: n, cap: r.cap, mdx }); S.ctx[cube] = c;
    const k = niv.findIndex(x => x.dim === d && x.niv === n), suiv = niv[k + 1];
    if (suiv && suiv.dim === d) st.ax = `${d}/${suiv.niv}`;   // niveau suivant de la même hiérarchie (année → mois → jour…)
    await tout(cube);
  }
  async function remonter(cube) {
    const c = ctxDe(cube), f = c.pop();
    if (f) for (let i = 0; i < CUBES[cube].panels.length; i++) { const st = etat(cube, i), ax = st.ax || CUBES[cube].panels[i].ax; if (ax.startsWith(f.dim + '/')) st.ax = `${f.dim}/${f.niv}`; }
    await tout(cube);
  }

  // ---- drill-through (fenêtre paginée) ----
  async function detail(cube, extra, titre) {
    const ctx = [...ctxDe(cube).map(c => c.mdx), ...(extra ? [extra] : [])], M = CUBES[cube].kpis[0];
    const mdx = `DRILLTHROUGH MAXROWS 500 SELECT {${mes(M)}} ON 0 FROM [${cube}]${ctx.length ? ` WHERE (${ctx.join(',')})` : ''}`;
    $('dlg-t').textContent = '🔎 ' + titre; $('dlg-b').innerHTML = '…'; dlg.showModal();
    try {
      const j = await mdxDrill('dt', mdx), rows = (j.Result && j.Result.children) || [];
      window.__dt = { rows, page: 0, mdx, cube };
      dtRendu();
    } catch (e) { $('dlg-b').innerHTML = `<div class="msg-ko">${esc(e.message)}</div><p><code>${esc(mdx)}</code></p>`; }
  }
  function dtRendu() {
    const { rows, page, mdx } = window.__dt, N = 12, cols = rows.length ? Object.keys(rows[0]).filter(k => !k.startsWith('%') || k === '%ID') : [];
    const pg = rows.slice(page * N, page * N + N), np = Math.ceil(rows.length / N);
    $('dlg-b').innerHTML = `<div class="row"><b>${rows.length}</b> ligne(s) <span style="flex:1"></span>` +
      (np > 1 ? `<button class="sec" ${page ? '' : 'disabled'} onclick="Pilotage.dtPage(-1)">‹</button> ${page + 1} / ${np} <button class="sec" ${page + 1 < np ? '' : 'disabled'} onclick="Pilotage.dtPage(1)">›</button>` : '') + `</div>` +
      (rows.length ? `<div style="overflow:auto"><table><tr>${cols.map(c => `<th>${esc(c)}</th>`).join('')}</tr>${pg.map(r => `<tr>${cols.map(c => `<td>${esc(r[c])}</td>`).join('')}</tr>`).join('')}</table></div>` : '<p>Aucune ligne.</p>') +
      `<h3>Requête</h3><div class="mdx"><code>${esc(mdx)}</code></div><h3>API</h3>${apiHtml([{ methode: 'POST', url: DS + '/Data/MDXDrillthrough', corps: { MDX: mdx } }])}`;
  }

  // ---- API DeepSee utilisées ----
  const REG = [];
  const apiHtml = ls => ls.length ? ls.map(l => { const n = REG.push(l) - 1; return `<div class="apic"><div class="row"><b>${l.methode}</b> <code>${esc(l.url)}</code>${l.ms != null ? ` <small>${l.ms} ms</small>` : ''}<span style="flex:1"></span><button class="primary" data-run="${n}" title="Exécuter cet appel avec le compte connecté et afficher la réponse">▶ Exécuter</button></div>` +
    (l.corps ? `<pre>${esc(JSON.stringify(l.corps, null, 1))}</pre>` : '') + `<div class="run"></div></div>`; }).join('') : '<p>Aucun appel enregistré.</p>';
  async function lancer(btn) {
    const l = REG[+btn.dataset.run], out = btn.closest('.apic').querySelector('.run'), t0 = performance.now();
    out.innerHTML = '…'; btn.disabled = true;
    try {
      const r = await fetch(l.url, { method: l.methode, headers: { Authorization: 'Basic ' + auth, 'Content-Type': 'application/json' }, body: l.corps ? JSON.stringify(l.corps) : undefined });
      const txt = await r.text(); let aff = txt; try { aff = JSON.stringify(JSON.parse(txt), null, 1); } catch {}
      out.innerHTML = `<p><span class="${r.ok ? 'ok' : 'ko'}">HTTP ${r.status}</span> — ${Math.round(performance.now() - t0)} ms — ${txt.length.toLocaleString('fr-FR')} caractères</p><pre class="rep">${esc(aff.length > 30000 ? aff.slice(0, 30000) + '\n… (tronqué)' : aff)}</pre>`;
    } catch (e) { out.innerHTML = `<div class="msg-ko">${esc(e.message)}</div>`; }
    btn.disabled = false;
  }
  document.addEventListener('click', e => { const b = e.target.closest('[data-run]'); if (b) lancer(b); });
  // l'API s'affiche dans un bloc au-dessus des widgets (pas en fenêtre)
  function boite(titre, html) {
    let b = $('pl-apibox'); if (!b) { b = document.createElement('div'); b.id = 'pl-apibox'; b.className = 'card'; $('pl-corps').prepend(b); }
    b.innerHTML = `<div class="row"><h2 style="margin:0;flex:1">${esc(titre)}</h2><button class="sec" onclick="this.closest('#pl-apibox').remove()">✕ Fermer</button></div>` + html;
    b.scrollIntoView({ block: 'nearest' });
  }
  function afficherApi(k, titre) {
    boite('API DeepSee utilisées' + (titre ? ' — ' + titre : ''), `<p style="color:var(--mut)">Appels REST DeepSee <code>${DS}</code> réalisés par ce panneau (même compte que l’application).</p>` + apiHtml(S.log[k] || []));
  }

  // ---- éditeur MDX libre ----
  function ongletMdx() {
    const cube = S.cube;
    sec().querySelector('#pl-corps').innerHTML = `<div class="card"><div class="tools"><b>Cube</b><select id="mx-cube">${Object.keys(CUBES).map(c => `<option ${c === cube ? 'selected' : ''}>${c}</option>`).join('')}</select>
      <select id="mx-ex"><option value="">Exemples…</option></select><span class="sp"></span>
      <a id="mx-an" href="#">↗ Analyzer</a><a id="mx-mo" href="#">↗ Modèle du cube</a></div>
      <textarea id="mx" spellcheck="false" rows="5"></textarea>
      <div class="row" style="margin-top:8px"><button class="primary" id="mx-run">▶ Exécuter</button><span style="color:var(--mut)">SELECT … ou DRILLTHROUGH … (Ctrl+Entrée)</span><span style="flex:1"></span><button class="sec" id="mx-api">API</button></div>
      <div id="mx-res" style="margin-top:12px"></div></div>
      <div class="card" style="margin-top:12px"><h2>Explorateur du cube</h2><div id="mx-exp">…</div></div>`;
    const maj = async () => {
      const c = $('mx-cube').value; S.cube = c;
      $('mx-an').href = vue(ANALYZER(c), 'Analyzer · ' + CUBES[c].lib); $('mx-mo').href = vue(MODELE(c), 'Modèle · ' + CUBES[c].lib);
      const ex = EXEMPLES[c] || [['Mesures par défaut', `SELECT {${CUBES[c].kpis.map(mes).join(',')}} ON 0 FROM [${c}]`]];
      $('mx-ex').innerHTML = '<option value="">Exemples…</option>' + ex.map((e, i) => `<option value="${i}">${esc(e[0])}</option>`).join('');
      $('mx-ex').onchange = () => { if ($('mx-ex').value !== '') $('mx').value = ex[$('mx-ex').value][1]; };
      if (!$('mx').value || /FROM \[Labo\w+\]/.test($('mx').value)) $('mx').value = ex[0][1];
      const m = await meta(c);
      $('mx-exp').innerHTML = `<h3>Mesures</h3><div class="row">${Object.entries(m.mesures).map(([k, v]) => `<button class="sec" data-ins="${esc(mes(k))}" title="${esc(v)}">${esc(k)}</button>`).join('')}</div>` +
        `<h3>Niveaux (cliquer pour insérer le jeu de membres)</h3><div class="row">${m.niveaux.map(n => `<button class="sec" data-ins="${esc(n.spec + '.Members')}" title="${esc(n.cap)}">${esc(n.dim === n.niv ? n.dim : n.dim + '.' + n.niv)}</button>`).join('')}</div>`;
    };
    $('mx-cube').onchange = () => { $('mx').value = ''; maj(); };
    $('mx-run').onclick = executer; $('mx-api').onclick = () => afficherApi('mdx', 'éditeur MDX');
    $('mx').onkeydown = e => { if (e.ctrlKey && e.key === 'Enter') executer(); };
    $('mx-exp').onclick = e => { const b = e.target.closest('[data-ins]'); if (b) { const t = $('mx'), a = t.selectionStart; t.setRangeText(b.dataset.ins, a, t.selectionEnd, 'end'); t.focus(); } };
    maj();
  }
  async function executer() {
    const mdx = $('mx').value.trim(), out = $('mx-res'); if (!mdx) return;
    S.log.mdx = []; out.innerHTML = '…'; const t0 = performance.now();
    try {
      if (/^DRILLTHROUGH/i.test(mdx)) {
        const j = await mdxDrill('mdx', mdx), rows = (j.Result && j.Result.children) || [], cols = rows.length ? Object.keys(rows[0]) : [];
        out.innerHTML = `<p><b>${rows.length}</b> ligne(s) — ${Math.round(performance.now() - t0)} ms</p><div style="overflow:auto;max-height:50vh"><table><tr>${cols.map(c => `<th>${esc(c)}</th>`).join('')}</tr>${rows.slice(0, 200).map(r => `<tr>${cols.map(c => `<td>${esc(r[c])}</td>`).join('')}</tr>`).join('')}</table></div>`;
        return;
      }
      const j = await mdxExec('mdx', mdx), r = lire(j), multi = r.cols.length > 1;
      window.__mx = { r, j };
      out.innerHTML = `<p><b>${r.rows.length}</b> ligne(s) × ${r.cols.length} colonne(s) — ${Math.round(performance.now() - t0)} ms — requête normalisée : <code>${esc(j.Info.MDXText)}</code></p>` +
        (r.rows.length > 1 && r.rows[0].info ? `<div class="row" style="margin-bottom:8px"><button class="sec" data-g="bar">▬ Barres</button><button class="sec" data-g="line">📈 Courbe</button><button class="sec" data-g="pie">◔ Secteurs</button><button class="sec" data-g="table">▦ Tableau</button>${multi ? `<select id="mx-k">${r.cols.map((c, i) => `<option value="${i}">${esc(c)}</option>`).join('')}</select>` : ''}</div>` : '') +
        `<div id="mx-g">${tableau(r.cols, r.rows, false, null)}</div><details style="margin-top:8px"><summary>Réponse JSON brute</summary><pre style="max-height:40vh;overflow:auto">${esc(JSON.stringify(j, null, 1))}</pre></details>`;
      const dessiner = t => { const k = $('mx-k') ? +$('mx-k').value : 0; $('mx-g').innerHTML = t === 'table' ? tableau(r.cols, r.rows, false, null) : dessin(t, r.rows, k, false); };
      out.querySelectorAll('[data-g]').forEach(b => b.onclick = () => dessiner(b.dataset.g));
      if ($('mx-k')) $('mx-k').onchange = () => dessiner('bar');
    } catch (e) { out.innerHTML = `<div class="msg-ko">${esc(e.message)}</div>`; }
  }

  // ---- squelette de la page ----
  function rendre() {
    const onglets = Object.entries(CUBES).map(([c, v]) => `<button class="tab ${S.onglet === c ? 'on' : ''}" data-tab="${c}">${v.ico} ${esc(v.lib)}</button>`).join('') +
      `<button class="tab ${S.onglet === 'mdx' ? 'on' : ''}" data-tab="mdx">✏️ Requête MDX</button>`;
    sec().innerHTML = `<h1>Pilotage analytique <small style="font-weight:400;color:var(--mut)">— requêtes MDX sur les cubes DeepSee (espace LABO)</small></h1>
      <div class="tabs">${onglets}<span style="flex:1"></span><small id="pl-maj" style="color:var(--mut)"></small>
        <label class="sec" style="cursor:pointer" title="Afficher les requêtes MDX au-dessus des panneaux"><input type="checkbox" id="pl-mdx" ${S.mdx ? 'checked' : ''}> MDX</label>
        <button class="sec" data-pl="maj" title="Relancer les requêtes (les cubes ne se mettent pas à jour tout seuls)">↻ Actualiser</button>
        <a class="sec" id="pl-an" href="#" title="Analyzer, intégré à l’application">↗ Analyzer</a><button class="sec" data-pl="apis" title="Liste des API DeepSee">API DeepSee</button></div><div id="pl-corps"></div>`;
    sec().classList.toggle('show-mdx', S.mdx);
    S.prêt = true; ouvrir(S.onglet);
  }
  async function ouvrir(o) {
    S.onglet = o; const c = o === 'mdx' ? S.cube : o; if (o !== 'mdx') S.cube = o;
    sec().querySelectorAll('.tab').forEach(b => b.classList.toggle('on', b.dataset.tab === o));
    $('pl-an').href = vue(ANALYZER(c), 'Analyzer · ' + CUBES[c].lib);
    if (o === 'mdx') { ongletMdx(); return; }
    await meta(o).catch(e => { $('pl-corps').innerHTML = `<div class="msg-ko">${esc(e.message)}</div>`; throw e; });
    $('pl-corps').innerHTML = ossature(o); await tout(o);
  }
  function listeApis() {
    const L = [['GET', '/Info/Cubes', 'liste des cubes'], ['GET', '/Info/Filters/{cube}', 'dimensions et niveaux (menus de drill-down)'], ['GET', '/Info/Measures/{cube}', 'mesures (légendes, explorateur)'],
      ['POST', '/Data/MDXExecute', 'exécution d’une requête SELECT : KPI, panneaux, éditeur MDX'], ['POST', '/Data/MDXDrillthrough', 'DRILLTHROUGH : lignes de faits (listing « Détail » de chaque cube)']];
    boite('API DeepSee utilisées par le pilotage', `<p>Base : <code>${DS}</code> — accès au compte connecté, relayé par nginx.</p><table><tr><th></th><th>Appel</th><th>Usage</th></tr>${L.map(l => `<tr><td><b>${l[0]}</b></td><td><code>${l[1]}</code></td><td>${esc(l[2])}</td></tr>`).join('')}</table>` +
      `<p>Aussi : <a href="${vue(ANALYZER(S.cube), 'Analyzer')}">Analyzer</a> et <a href="${vue(MODELE(S.cube), 'Modèle')}">modèle du cube</a> (pages IRIS intégrées).</p>`);
  }

  // ---- événements (délégation) ----
  document.addEventListener('click', async e => {
    const s = sec(); if (!s || !s.contains(e.target)) return;
    const t = e.target.closest('[data-tab]'); if (t) return ouvrir(t.dataset.tab);
    const rm = e.target.closest('[data-rm]'); if (rm) { ctxDe(S.cube).splice(+rm.dataset.rm, 1); return tout(S.cube); }
    const b = e.target.closest('[data-pl]');
    if (b) {
      const k = b.dataset.pl, c = S.cube;
      if (k === 'maj') return S.onglet === 'mdx' ? executer() : (S.meta = {}, ouvrir(S.onglet));
      if (k === 'tout') { S.ctx[c] = []; for (let i = 0; i < CUBES[c].panels.length; i++) delete etat(c, i).ax; return tout(c); }
      if (k === 'remonter') return remonter(c);
      if (k === 'detail') return detail(c, null, CUBES[c].lib + ' — lignes de faits');
      if (k === 'type') { etat(c, +b.dataset.i).type = b.dataset.v; return panneau(c, +b.dataset.i); }
      if (k === 'api') return afficherApi(b.dataset.k, b.dataset.k.startsWith('kpi') ? 'indicateurs' : CUBES[c].panels[+b.dataset.k.split(':')[1]].t);
      if (k === 'api-cube') return afficherApi('meta:' + c, 'métadonnées du cube ' + c);
      if (k === 'apis') return listeApis();
    }
    const pn = e.target.closest('.pn'); if (!pn) return;
    const i = +pn.id.slice(3), dt = e.target.closest('[data-dt]'), lg = e.target.closest('.lg[data-ligne],[data-ligne].lg');
    const st = etat(S.cube, i);
    if (dt) { const r = st.res.rows[+dt.dataset.dt], ax = st.ax || CUBES[S.cube].panels[i].ax; return detail(S.cube, `${spec(ax)}.&[${r.info.memberKey}]`, r.cap); }
    if (lg) return descendre(S.cube, i, +lg.dataset.ligne);
  });
  document.addEventListener('change', e => {
    if (e.target.id === 'pl-mdx') { S.mdx = e.target.checked; localStorage.setItem('labo_pl_mdx', S.mdx ? '1' : '0'); sec().classList.toggle('show-mdx', S.mdx); return; }
    const a = e.target.closest('[data-pl="axe"]'); if (!a || !sec().contains(a)) return;
    const i = +a.dataset.i; etat(S.cube, i).ax = a.value; panneau(S.cube, i);
  });

  // ---- styles ----
  const css = document.createElement('style');
  css.textContent = `
    .tabs { display:flex; gap:6px; align-items:center; flex-wrap:wrap; margin-bottom:12px; border-bottom:1px solid var(--line); padding-bottom:8px; }
    .tab { border:1px solid var(--line); background:#fff; border-radius:8px 8px 0 0; padding:6px 12px; cursor:pointer; } .tab.on { background:var(--acc); color:#fff; border-color:var(--acc); font-weight:600; }
    a.sec { text-decoration:none; color:var(--ink); }
    .pgrid { display:grid; grid-template-columns:repeat(auto-fill,minmax(400px,1fr)); gap:14px; }
    .pn .ph { display:flex; justify-content:space-between; align-items:flex-start; gap:8px; margin-bottom:8px; flex-wrap:wrap; } .pn h2 { margin:0; }
    .pb { display:flex; gap:3px; align-items:center; flex-wrap:wrap; } .pb button, .pb a { border:1px solid var(--line); background:#fff; border-radius:5px; padding:2px 7px; cursor:pointer; font-size:12px; text-decoration:none; color:var(--ink); }
    .pb button.on { background:var(--acc); color:#fff; } .pb select { max-width:150px; font-size:12px; padding:2px; border:1px solid var(--line); border-radius:5px; }
    .pcont { min-height:60px; } .lg { cursor:pointer; } .lg:hover { background:#e6efee; }
    .bars .br { display:grid; grid-template-columns:34% 1fr auto; gap:8px; align-items:center; padding:2px 4px; border-radius:4px; font-size:13px; }
    .bl { overflow:hidden; text-overflow:ellipsis; white-space:nowrap; } .bt { background:#eef2f4; border-radius:4px; height:12px; display:block; } .bb { display:block; height:12px; border-radius:4px; }
    .pie { display:flex; gap:16px; align-items:center; flex-wrap:wrap; } .disque { width:130px; height:130px; border-radius:50%; flex:none; -webkit-mask:radial-gradient(circle 38px,transparent 97%,#000 100%); mask:radial-gradient(circle 38px,transparent 97%,#000 100%); }
    .leg { flex:1; min-width:140px; font-size:13px; } .leg > div { padding:2px 4px; border-radius:4px; } .leg i { display:inline-block; width:10px; height:10px; border-radius:2px; margin-right:6px; }
    svg.ln { width:100%; height:auto; } svg.ln circle { cursor:pointer; }
    #pl-mdxbox { display:none; margin:12px 0; } #p-pilotage.show-mdx #pl-mdxbox { display:block; } #pl-mdxbox h3 { font-size:12px; margin:8px 0 2px; } #pl-mdxbox .mdx { font-size:12px; margin:0; } #pl-mdxbox code { display:block; padding:6px 8px; white-space:pre-wrap; }
    .mdx { margin-top:8px; font-size:11px; color:var(--mut); word-break:break-all; } .mdx code, .apic code { background:#f1f4f6; padding:1px 4px; border-radius:4px; }
    .chip { background:#e6efee; border-radius:12px; padding:2px 10px; font-size:12px; } .chip a { margin-left:6px; text-decoration:none; color:var(--warn); }
    .apic pre.rep { max-height:45vh; }
    .apic { border:1px solid var(--line); border-radius:8px; padding:8px 10px; margin-bottom:8px; } .apic pre, #mx-res pre { background:#f1f4f6; padding:8px; border-radius:6px; overflow:auto; font-size:12px; margin:6px 0 0; }
    #mx { width:100%; font:13px/1.4 ui-monospace,Menlo,monospace; padding:8px; border:1px solid var(--line); border-radius:6px; }
  `;
  document.head.appendChild(css);

  return { afficher() { if (!S.prêt) rendre(); }, dtPage(d) { window.__dt.page += d; dtRendu(); } };
})();
