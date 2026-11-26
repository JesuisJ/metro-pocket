/* Métro Pocket — Concept D "Retro Pocket" prototype logic.
   Design-review only (final apps are native). ALL transit data is MOCK / DEMO:
   station names are real places, every time, train position and timetable is invented. */
(function () {
  'use strict';
  const P = new URLSearchParams(location.search);
  const STATES = ['IDLE', 'READY', 'RUN', 'DEADLINE_PASSED', 'MISSED', 'UNKNOWN'];
  const SCREENS = ['home', 'route', 'settings'];
  const VIEWS = ['m320', 'm390', 'm430', 'd800', 'd1280', 'compact', 'hw'];
  const S = {
    state: STATES.includes(P.get('state')) ? P.get('state') : 'READY',
    lang: P.get('lang') === 'en' ? 'en' : 'fr',
    screen: SCREENS.includes(P.get('screen')) ? P.get('screen') : 'home',
    view: VIEWS.includes(P.get('view')) ? P.get('view') : (P.get('embed') === '1' ? 'fluid' : 'm390'),
    embed: P.get('embed') === '1',
    useLocation: true,
    toast: '',
  };

  // ── Strings ─────────────────────────────────────────────────────────
  const I = {
    fr: {
      demo: 'DEMO', demoData: 'Données fictives (DEMO)', sHome: 'Accueil', sRoute: 'Trajet', sSettings: 'Réglages',
      openSettings: 'Ouvrir les réglages', compact: 'Mode compact', expand: 'Agrandir', now: 'Heure actuelle',
      leaveIn: 'Départ dans', lateBy: 'Départ conseillé dépassé de', missedLbl: 'Dernier trajet passé', unknownLbl: 'Horaires indisponibles',
      leaveBy: 'Pars avant', margin: 'marge de 5 min incluse',
      b_IDLE: 'Tu as le temps !', b_READY: 'Prépare-toi !', b_RUN: 'Pars maintenant !', b_DEADLINE_PASSED: 'Vérifie ton trajet.', b_MISSED: 'Dernier trajet manqué.', b_UNKNOWN: 'J’attends les infos…',
      d_DEADLINE_PASSED: 'Le départ conseillé est passé, mais le dernier trajet (départ {t}) est peut-être encore possible.',
      d_MISSED: 'Le dernier trajet est parti. Plus aucun trajet en transport trouvé ce soir (DEMO).',
      d_UNKNOWN: 'Données manquantes : aucune heure n’est affichée.',
      lastRide: 'Dernier trajet', here: 'Position actuelle', home: 'Maison',
      routeStart: 'Départ du trajet', lastBoard: 'Dernier {l}', arrival: 'Arrivée', seeRoute: 'Voir le trajet',
      nextTitle: 'Prochain passage', walkTo: 'Marche {n} min jusqu’à la station', catchOk: 'Attrapable', catchTight: 'Juste', catchNo: 'Trop tard',
      catchRule: 'Attrapable = marche + {m} min de marge.', plusOne: '+1 = le lendemain (après minuit).',
      hwBy: 'AV', hwEnd: 'FIN',
      then: 'Ensuite', simPos: 'Position du train simulée · DEMO', serviceEnded: 'Service terminé (DEMO)', noData: 'Données indisponibles',
      inMin: 'dans {n} min', min: 'min', dir: 'direction', stops: 'arrêts', stop1: 'arrêt',
      summary: 'Résumé', duration: 'Durée', transfers: '1 correspondance', walking: 'Marche', nextDay: 'Les heures marquées +1 sont après minuit (le lendemain).',
      board: 'Montée', alight: 'Descente', walk: 'Marche', transfer: 'Correspondance', wait: 'attente', arrivalHome: 'Arrivée prévue',
      routeMissed: 'Ce trajet n’est plus possible ce soir (DEMO).', routeUnknown: 'Impossible d’afficher le trajet : données indisponibles.',
      setTitle: 'Réglages', homeAddr: 'Adresse de la maison', homeVal: '12 rue de l’Exemple, 94300 Vincennes', fictional: 'Adresse fictive pour la démo.',
      search: 'Rechercher', searchOff: 'Recherche d’adresse non connectée (DEMO).', useLoc: 'Utiliser ma position',
      locNote: 'Autorisation de localisation non demandée dans ce prototype.', manual: 'Station de départ (saisie manuelle)', manualVal: 'Place d’Italie',
      language: 'Langue', dataSrc: 'Source des données', dataDemo: 'DEMO : horaires fictifs', prim: 'API PRIM : non connectée',
      save: 'Enregistrer', saved: 'Enregistré sur cet appareil (démo).', nextDayShort: 'le lendemain',
      hwCaption: 'Référence matériel : écran 128×64, 2 couleurs, 3 boutons. Concept uniquement, aucun matériel.',
      compactCaption: 'Aperçu du mode compact (mini-fenêtre de bureau). Le vrai mode « toujours au premier plan » sera étudié plus tard.',
    },
    en: {
      demo: 'DEMO', demoData: 'Fictional data (DEMO)', sHome: 'Home', sRoute: 'Route', sSettings: 'Settings',
      openSettings: 'Open settings', compact: 'Compact mode', expand: 'Expand', now: 'Current time',
      leaveIn: 'Leave in', lateBy: 'Past recommended time by', missedLbl: 'Last ride has left', unknownLbl: 'Times unavailable',
      leaveBy: 'Leave by', margin: '5-min margin included',
      b_IDLE: 'You have time!', b_READY: 'Get ready!', b_RUN: 'Leave now!', b_DEADLINE_PASSED: 'Check your route.', b_MISSED: 'Last ride missed.', b_UNKNOWN: 'Waiting for info…',
      d_DEADLINE_PASSED: 'The recommended time has passed, but the last ride (leaves {t}) may still be possible.',
      d_MISSED: 'The last ride has left. No more transit route found tonight (DEMO).',
      d_UNKNOWN: 'Data missing: no time is shown.',
      lastRide: 'Last ride home', here: 'Current location', home: 'Home',
      routeStart: 'Route starts', lastBoard: 'Last {l}', arrival: 'Arrival', seeRoute: 'See route',
      nextTitle: 'Next departure', walkTo: '{n}-min walk to the station', catchOk: 'Catchable', catchTight: 'Tight', catchNo: 'Too late',
      catchRule: 'Catchable = walk + {m}-min margin.', plusOne: '+1 = next day (after midnight).',
      hwBy: 'BY', hwEnd: 'END',
      then: 'Then', simPos: 'Simulated train position · DEMO', serviceEnded: 'Service ended (DEMO)', noData: 'Data unavailable',
      inMin: 'in {n} min', min: 'min', dir: 'towards', stops: 'stops', stop1: 'stop',
      summary: 'Summary', duration: 'Duration', transfers: '1 transfer', walking: 'Walking', nextDay: 'Times marked +1 are after midnight (next day).',
      board: 'Board', alight: 'Get off', walk: 'Walk', transfer: 'Transfer', wait: 'wait', arrivalHome: 'Estimated arrival',
      routeMissed: 'This route is no longer possible tonight (DEMO).', routeUnknown: 'Cannot show the route: data unavailable.',
      setTitle: 'Settings', homeAddr: 'Home address', homeVal: '12 rue de l’Exemple, 94300 Vincennes', fictional: 'Fictional address for the demo.',
      search: 'Search', searchOff: 'Address search not connected (DEMO).', useLoc: 'Use my location',
      locNote: 'Location permission is not requested in this prototype.', manual: 'Starting station (manual entry)', manualVal: 'Place d’Italie',
      language: 'Language', dataSrc: 'Data source', dataDemo: 'DEMO: fictional timetables', prim: 'PRIM API: not connected',
      save: 'Save', saved: 'Saved on this device (demo).', nextDayShort: 'next day',
      hwCaption: 'Hardware reference: 128×64 screen, 2 colours, 3 buttons. Concept only, no hardware.',
      compactCaption: 'Compact mode preview (small desktop window). A real always-on-top mode will be studied later.',
    },
  };
  const t = (k, v = {}) => (I[S.lang][k] ?? k).replace(/\{(\w+)\}/g, (_, x) => v[x]);

  // ── MOCK scenario. Minutes from service-day midnight; ≥1440 means after midnight. ──
  const NOW = { IDLE: 1410, READY: 1429, RUN: 1441, DEADLINE_PASSED: 1449, MISSED: 1457, UNKNOWN: null };
  const MARGIN = 5;        // safety margin for the recommended departure (home screen countdown)
  const CATCH_MARGIN = 2;  // separate margin for 'can I catch the next train?' (walk to station + this)
  const LEGS = [
    { kind: 'walk', from: 'here', to: 'Place d’Italie', dep: 1452, arr: 1455, dist: '220 m' },
    { kind: 'metro', line: 'M6', dir: 'Nation', from: 'Place d’Italie', to: 'Nation', dep: 1455, arr: 1470, stops: 9 },
    { kind: 'transfer', at: 'Nation', dep: 1470, arr: 1477, walkMin: 4, waitMin: 3 },
    { kind: 'rer', line: 'RER A', dir: 'Boissy-Saint-Léger', from: 'Nation', to: 'Vincennes', dep: 1477, arr: 1480, stops: 1 },
    { kind: 'walk', from: 'Vincennes', to: 'home', dep: 1480, arr: 1486, dist: '450 m' },
  ];
  const ROUTE_DEP = LEGS[0].dep, ARR = LEGS[LEGS.length - 1].arr, REC = ROUTE_DEP - MARGIN;
  const LAST_BOARD = LEGS[1].dep; // last M6 boarding time
  const M6_DEPS = [1413, 1420, 1427, 1434, 1441, 1448, 1455]; // fictional M6 departures at Place d'Italie
  const WALK_TO_STATION = LEGS[0].arr - LEGS[0].dep;
  const TRACK = ['Glacière', 'Corvisart', 'Place d’Italie', 'Nationale'];

  const hm = (m) => { m = ((m % 1440) + 1440) % 1440; return String(Math.floor(m / 60)).padStart(2, '0') + ':' + String(m % 60).padStart(2, '0'); };
  // Derive the monster state from data only (so countdown and state cannot disagree).
  function deriveState(now) {
    if (now == null) return 'UNKNOWN';
    if (now > ROUTE_DEP) return 'MISSED';           // last ride already left (confirmed by mock data)
    const rem = REC - now;
    if (rem < 0) return 'DEADLINE_PASSED';           // recommended time passed, last ride still ahead
    if (rem < 10) return 'RUN';
    if (rem <= 30) return 'READY';
    return 'IDLE';
  }
  // ok: arrive at the platform with ≥ CATCH_MARGIN min to spare; tight: 0..CATCH_MARGIN-1 spare; no: cannot reach in time.
  function catchStatus(inMin, walk = WALK_TO_STATION) {
    const spare = inMin - walk;
    if (spare < 0) return 'no';
    if (spare < CATCH_MARGIN) return 'tight';
    return 'ok';
  }
  function model() {
    const now = NOW[S.state];
    const known = now != null, state = deriveState(now), available = known && state !== 'MISSED';
    const next = available ? M6_DEPS.filter((x) => x > now).slice(0, 2).map((x) => ({ t: x, inMin: x - now, catch: catchStatus(x - now), last: x === LAST_BOARD })) : [];
    return { now, known, state, available, rem: known ? REC - now : null, next };
  }
  // Time label; adds a "+1" day tag when the time is after midnight and "now" is still before midnight.
  const T = (m, now) => `<time>${hm(m)}</time>${m >= 1440 && (now == null || now < 1440) ? `<sup class="d1" title="${t('nextDayShort')}">+1</sup>` : ''}`;

  // Mochi v2 sprite lives in assets/mochi-v2.js (shared with index.html)
  const mochi = (state, size) => window.MochiV2.svg(state, size, `Mochi : ${t('b_' + state)}`);
  const fillR = (x0, y0, x1, y1) => { const o = []; for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) o.push([x, y]); return o; };
  // ── Pixel icons (7×7) ───────────────────────────────────────────────
  const ICONS = {
    home: ['...#...', '..###..', '.#####.', '#######', '.#...#.', '.#.#.#.', '.#####.'],
    route: ['##.....', '##.....', '.#.....', '.####..', '....#..', '....##.', '....##.'],
    settings: ['.#.#.#.', '#######', '.##.##.', '###.###', '.##.##.', '#######', '.#.#.#.'],
    pin: ['.###...', '#...#..', '#.#.#..', '#...#..', '.#.#...', '..#....', '.......'],
    walk: ['...##..', '...##..', '..###..', '.#.##..', '...#.#.', '..#..#.', '.#...#.'],
    metro: ['.#####.', '#.....#', '#.#.#.#', '#.....#', '#######', '.#...#.', '#.....#'],
    rer: ['#######', '#.#.#.#', '#######', '#.#.#.#', '#######', '.#...#.', '#.....#'],
    transfer: ['..#....', '.######', '..#....', '.......', '....#..', '######.', '....#..'],
    station: ['.#####.', '#######', '##...##', '##...##', '##...##', '#######', '.#####.'],
    mini: ['#######', '#.....#', '#.###.#', '#.###.#', '#.....#', '#######', '.......'],
  };
  const ico = (k, cls = '') => `<svg class="px-ico ${cls}" viewBox="0 0 7 7" shape-rendering="crispEdges" aria-hidden="true">${ICONS[k].map((r, y) => [...r].map((c, x) => c === '#' ? `<rect x="${x}" y="${y}" width="1" height="1"/>` : '').join('')).join('')}</svg>`;
  const chip = (l) => `<span class="line-chip ${l.startsWith('RER') ? 'rer' : ''}">${l}</span>`;

  // ── Blocks ──────────────────────────────────────────────────────────
  function countdown(m) {
    if (!m.known) return { big: '--', unit: '', label: t('unknownLbl') };
    if (m.state === 'MISSED') return { big: '--', unit: '', label: t('missedLbl') };
    if (m.rem < 0) return { big: '+' + (-m.rem), unit: t('min'), label: t('lateBy') };
    return { big: String(m.rem), unit: t('min'), label: t('leaveIn') };
  }
  const detail = (m) => ({ DEADLINE_PASSED: t('d_DEADLINE_PASSED', { t: hm(ROUTE_DEP) }), MISSED: t('d_MISSED'), UNKNOWN: t('d_UNKNOWN') }[m.state] || '');

  function topbar(m) {
    const tabs = SCREENS.map((s) => `<button type="button" class="tab" data-go="${s}" ${S.screen === s ? 'aria-current="page"' : ''}>${ico(s)}<span>${t({ home: 'sHome', route: 'sRoute', settings: 'sSettings' }[s])}</span></button>`).join('');
    return `<header class="top">
      <span class="logo">Métro Pocket</span>
      <span class="clock" aria-label="${t('now')}">${m.known ? hm(m.now) : '--:--'}</span>
      <span class="demo-chip" title="${t('demoData')}">${t('demo')}</span>
      <nav class="tabs-top" aria-label="Navigation">${tabs}</nav>
      <button type="button" class="icon-btn mini-btn" data-view="compact" aria-label="${t('compact')}" title="${t('compact')}">${ico('mini')}</button>
      <button type="button" class="icon-btn gear" data-go="settings" aria-label="${t('openSettings')}" title="${t('openSettings')}">${ico('settings')}</button>
    </header>`;
  }
  function bottomNav() {
    return `<nav class="tabs-bottom" aria-label="Navigation">${SCREENS.map((s) => `<button type="button" class="tab" data-go="${s}" ${S.screen === s ? 'aria-current="page"' : ''}>${ico(s)}<span>${t({ home: 'sHome', route: 'sRoute', settings: 'sSettings' }[s])}</span></button>`).join('')}</nav>`;
  }
  function hero(m, big) {
    const cd = countdown(m), d = detail(m);
    return `<section class="device" aria-live="polite">
      <div class="bezel"><div class="lcd">
        <span class="lcd-demo">${t('demo')}</span>
        <div class="mochi-wrap">${mochi(m.state, big ? 190 : 118)}</div>
        <div class="lcd-info">
          <p class="bubble" role="status">${t('b_' + m.state)}</p>
          <p class="cd-label">${cd.label}</p>
          <p class="cd"><span class="cd-num">${cd.big}</span><span class="cd-unit">${cd.unit}</span></p>
          <p class="leave-by">${m.known && m.state !== 'MISSED' ? `${t('leaveBy')} <b>${T(REC, m.now)}</b> <span class="sm">· ${t('margin')}</span>` : '&nbsp;'}</p>
        </div>
      </div></div>
      ${d ? `<p class="device-note">${d}</p>` : ''}
    </section>`;
  }
  function lastRideCard(m) {
    const gone = m.state === 'MISSED';
    return `<section class="card ride ${gone ? 'is-gone' : ''}">
      <h2 class="card-title">${t('lastRide')}</h2>
      <p class="od">${ico('pin')}<span>${S.useLocation ? t('here') : t('manualVal')}</span><span class="arrow" aria-hidden="true">→</span><span>${t('home')}</span></p>
      <p class="chips">${chip('M6')}<span aria-hidden="true">›</span>${chip('RER A')}</p>
      ${m.known ? `<dl class="stats">
        <div><dt>${t('routeStart')}</dt><dd>${T(ROUTE_DEP, m.now)}</dd></div>
        <div><dt>${t('lastBoard', { l: 'M6' })}</dt><dd>${T(LAST_BOARD, m.now)}</dd></div>
        <div><dt>${t('arrival')}</dt><dd>${T(ARR, m.now)}</dd></div></dl>` : `<p class="muted">${t('noData')}</p>`}
      ${m.known && m.now < 1440 ? `<p class="sim plus1">${t('plusOne')}</p>` : ''}
      <button type="button" class="btn" data-go="route">${t('seeRoute')}</button>
    </section>`;
  }
  function nextCard(m) {
    let body;
    if (!m.known) body = `<p class="muted">${t('noData')}</p>`;
    else if (!m.available || !m.next.length) body = `<p class="muted">${t('serviceEnded')}</p>${track(null)}`;
    else {
      const n = m.next[0], n2 = m.next[1];
      body = `<div class="next-main"><span class="next-min">${t('inMin', { n: n.inMin })}</span>
          <span class="badge ${n.catch}" data-catch="${n.catch}">${t({ ok: 'catchOk', tight: 'catchTight', no: 'catchNo' }[n.catch])}</span></div>
        <p class="walk">${ico('walk')}<span>${t('walkTo', { n: WALK_TO_STATION })}</span></p>
        ${track(n.inMin)}
        ${n2 ? `<p class="muted">${t('then')} ${T(n2.t, m.now)} (${t('inMin', { n: n2.inMin })})</p>` : ''}
        <p class="sim">${t('catchRule', { m: CATCH_MARGIN })}</p>`;
    }
    return `<section class="card next">
      <h2 class="card-title">${t('nextTitle')}</h2>
      <p class="od">${chip('M6')}<span>Place d’Italie</span><span class="arrow" aria-hidden="true">→</span><span>Nation</span></p>
      ${body}
    </section>`;
  }
  // Pixel track: dotted line + stops + a moving pixel train. Position is SIMULATED.
  function track(inMin) {
    const pos = (i) => 10 + i * 26.6; // % positions of the 4 stops
    const from = inMin == null ? null : Math.max(0, 2 - inMin / 2); // 2 min between stops (mock assumption)
    const train = from == null ? '' : `<span class="train" style="--from:${pos(from)}%;--to:${pos(2)}%">${ico('metro')}</span>`;
    return `<div class="track" aria-label="${t('simPos')}">
      <div class="rail"></div>
      ${TRACK.map((s, i) => `<span class="stop ${i === 2 ? 'me' : ''}" style="left:${pos(i)}%"><i></i><em>${s}</em></span>`).join('')}
      ${train}
    </div><p class="sim">${t('simPos')}</p>`;
  }
  // Proportional strip of the whole route (desktop home). Widths follow mock leg durations.
  function stripCard(m) {
    if (!m.known) return '';
    const total = ARR - ROUTE_DEP;
    const lab = (l) => l.kind === 'walk' ? `${ico('walk')}${l.arr - l.dep}′` : l.kind === 'transfer' ? `${ico('transfer')}${l.arr - l.dep}′` : `${l.line} · ${l.arr - l.dep}′`;
    return `<section class="card strip-card ${m.state === 'MISSED' ? 'is-gone' : ''}"><h2 class="card-title">${t('lastRide')} · ${total} ${t('min')}</h2>
      <div class="strip">${LEGS.map((l) => `<div class="seg-x ${l.kind === 'metro' ? 'pt' : l.kind === 'rer' ? 'pt rer' : ''}" style="flex:${Math.max(l.arr - l.dep, 6)}" title="${hm(l.dep)}–${hm(l.arr)}"><span class="bar">${lab(l)}</span><small>${hm(l.dep)}</small></div>`).join('')}</div>
      <p class="sim">${t('demoData')} · ${t('arrival')} ${T(ARR, m.now)}</p></section>`;
  }
  function routeScreen(m) {
    if (!m.known) return `<section class="card"><h2 class="card-title">${t('lastRide')}</h2><p>${t('routeUnknown')}</p></section>`;
    const walkTotal = LEGS.filter((l) => l.kind === 'walk').reduce((a, l) => a + l.arr - l.dep, 0) + LEGS[2].walkMin;
    const row = (cls, time, icon, title, sub) => `<li class="${cls}"><span class="tl-time">${time}</span><span class="tl-ico">${ico(icon)}</span><div class="tl-body"><b>${title}</b>${sub ? `<span>${sub}</span>` : ''}</div></li>`;
    const L = LEGS, now = m.now, dur = (l) => `${l.arr - l.dep} ${t('min')}`;
    const items = [
      row('node', T(L[0].dep, now), 'pin', S.useLocation ? t('here') : t('manualVal'), ''),
      row('leg walk', '', 'walk', `${t('walk')} · ${dur(L[0])}`, L[0].dist),
      row('node', T(L[1].dep, now), 'station', 'Place d’Italie', `${t('board')} ${chip('M6')}`),
      row('leg pt', '', 'metro', `${chip('M6')} ${t('dir')} Nation`, `${L[1].stops} ${t('stops')} · ${dur(L[1])}`),
      row('node', T(L[1].arr, now), 'station', 'Nation', t('alight')),
      row('leg xfer', '', 'transfer', `${t('transfer')} · ${dur(L[2])}`, `${t('walk')} ${L[2].walkMin} ${t('min')} + ${t('wait')} ${L[2].waitMin} ${t('min')}`),
      row('node', T(L[3].dep, now), 'station', 'Nation', `${t('board')} ${chip('RER A')}`),
      row('leg pt', '', 'rer', `${chip('RER A')} ${t('dir')} Boissy-Saint-Léger`, `${L[3].stops} ${t('stop1')} · ${dur(L[3])}`),
      row('node', T(L[3].arr, now), 'station', 'Vincennes', t('alight')),
      row('leg walk', '', 'walk', `${t('walk')} · ${dur(L[4])}`, L[4].dist),
      row('node end', T(L[4].arr, now), 'home', t('arrivalHome'), `${t('home')} · Vincennes`),
    ];
    return `<section class="card summary ${m.state === 'MISSED' ? 'is-gone' : ''}">
        <h2 class="card-title">${t('lastRide')}</h2>
        <p class="od">${ico('pin')}<span>${S.useLocation ? t('here') : t('manualVal')}</span><span class="arrow" aria-hidden="true">→</span><span>${t('home')}</span></p>
        <dl class="stats">
          <div><dt>${t('routeStart')}</dt><dd>${T(ROUTE_DEP, now)}</dd></div>
          <div><dt>${t('arrival')}</dt><dd>${T(ARR, now)}</dd></div>
          <div><dt>${t('duration')}</dt><dd data-total>${ARR - ROUTE_DEP} ${t('min')}</dd></div></dl>
        <p class="muted">${t('transfers')} · ${t('walking')} ${walkTotal} ${t('min')} · ${t('leaveBy')} ${T(REC, now)} (${t('margin')})</p>
        ${now < 1440 ? `<p class="muted">${t('nextDay')}</p>` : ''}
        ${m.state === 'MISSED' ? `<p class="warn-box">${t('routeMissed')}</p>` : ''}
      </section>
      <section class="card ${m.state === 'MISSED' ? 'is-gone' : ''}"><ol class="timeline">${items.join('')}</ol>
        <p class="sim">${t('demoData')}</p></section>`;
  }
  function settingsScreen() {
    return `<section class="card settings">
      <h2 class="card-title">${t('setTitle')}</h2>
      <div class="field"><label for="addr">${t('homeAddr')}</label>
        <div class="inline"><input id="addr" type="text" value="${t('homeVal')}" autocomplete="off"><button type="button" class="btn ghost" disabled aria-disabled="true">${t('search')}</button></div>
        <p class="hint">${t('fictional')} ${t('searchOff')}</p></div>
      <div class="field"><div class="row"><span id="locl">${t('useLoc')}</span>
        <button type="button" class="switch" role="switch" aria-labelledby="locl" aria-checked="${S.useLocation}" data-toggle-loc></button></div>
        <p class="hint">${t('locNote')}</p></div>
      ${!S.useLocation ? `<div class="field"><label for="st">${t('manual')}</label><input id="st" type="text" value="${t('manualVal')}"></div>` : ''}
      <div class="field"><span class="lbl" id="langl">${t('language')}</span>
        <div class="seg" role="group" aria-labelledby="langl"><button type="button" data-lang="fr" aria-pressed="${S.lang === 'fr'}">Français</button><button type="button" data-lang="en" aria-pressed="${S.lang === 'en'}">English</button></div></div>
      <div class="field"><span class="lbl">${t('dataSrc')}</span>
        <p class="src-row"><span class="demo-chip">${t('demo')}</span>${t('dataDemo')}</p><p class="hint">${t('prim')}</p></div>
      <button type="button" class="btn" data-save>${t('save')}</button>
      <p class="toast" role="status">${S.toast}</p>
    </section>`;
  }
  function compactView(m) {
    const cd = countdown(m), n = m.next[0];
    return `<div class="compact-stage"><div class="win" role="dialog" aria-label="Métro Pocket — ${t('compact')}">
      <div class="win-bar"><span class="logo sm">Métro Pocket</span><span class="demo-chip">${t('demo')}</span></div>
      <div class="device mini"><div class="bezel"><div class="lcd">
        <div class="mochi-wrap">${mochi(m.state, 96)}</div>
        <p class="bubble" role="status">${t('b_' + m.state)}</p>
        <p class="cd-label">${cd.label}</p>
        <p class="cd"><span class="cd-num">${cd.big}</span><span class="cd-unit">${cd.unit}</span></p>
        <p class="leave-by">${m.known && m.state !== 'MISSED' ? `${t('leaveBy')} <b>${T(REC, m.now)}</b>` : '&nbsp;'}</p>
        <p class="mini-next">${n ? `${chip('M6')} ${t('inMin', { n: n.inMin })}` : (m.known ? t('serviceEnded') : t('noData'))}</p>
      </div></div></div>
      <button type="button" class="btn expand" data-view="${S.lastView || (S.embed ? 'fluid' : 'd1280')}">${t('expand')}</button>
    </div><p class="caption">${t('compactCaption')}</p></div>`;
  }
  function hwView(m) {
    const cd = countdown(m), n = m.next[0];
    const short = { IDLE: 'OK', READY: 'GO?', RUN: 'GO!', DEADLINE_PASSED: '!?', MISSED: ':(', UNKNOWN: '...' }[m.state];
    return `<div class="hw-stage"><div class="hw-case">
      <div class="hw-scale"><div class="hw-screen" role="img" aria-label="128×64">
        <div class="hw-l">${mochi(m.state, 52)}<span>${short}</span></div>
        <div class="hw-r"><span class="hw-big">${cd.big}${cd.unit ? "'" : ''}</span>
          <span>${m.known && m.state !== 'MISSED' ? t('hwBy') + ' ' + hm(REC) : '-- --'}</span>
          <span>${n ? 'M6 ' + n.inMin + "'" : (m.known ? t('hwEnd') : '???')}</span><span class="hw-demo">DEMO</span></div>
      </div></div>
      <div class="hw-btns"><i></i><i></i><i></i></div><div class="hw-lbl"><span>A</span><span>B</span><span>C</span></div>
    </div><p class="caption">${t('hwCaption')}</p></div>`;
  }

  function render() {
    document.documentElement.lang = S.lang;
    const m = model();
    const app = document.getElementById('app');
    app.dataset.vw = S.view; app.dataset.scr = S.screen; app.dataset.st = m.state;
    let inner;
    if (S.view === 'compact') inner = compactView(m);
    else if (S.view === 'hw') inner = hwView(m);
    else {
      const main = S.screen === 'home'
        ? `<div class="home-grid">${hero(m, false)}<div class="cards">${lastRideCard(m)}${nextCard(m)}${stripCard(m)}</div></div>`
        : S.screen === 'route' ? `<div class="stack">${routeScreen(m)}</div>` : `<div class="stack narrow">${settingsScreen()}</div>`;
      inner = `<div class="app">${topbar(m)}<main class="main">${main}</main>${bottomNav()}</div>`;
    }
    app.innerHTML = `<div class="frame">${inner}</div>`;
    toolbar();
    S.toast = '';
  }

  // ── Review toolbar (hidden when embedded) ───────────────────────────
  const KO = { IDLE: 'IDLE 여유', READY: 'READY 준비', RUN: 'RUN 서두름', DEADLINE_PASSED: 'DEADLINE_PASSED 권장 마감 경과', MISSED: 'MISSED 막차 놓침', UNKNOWN: 'UNKNOWN 정보 없음' };
  const VK = { m320: '모바일 320', m390: '모바일 390', m430: '모바일 430', d800: '데스크톱 800', d1280: '데스크톱 1280', compact: 'Compact', hw: '하드웨어 128×64' };
  function toolbar() {
    const el = document.getElementById('mp-toolbar');
    if (!el || S.embed) return;
    const b = (attr, v, label, on) => `<button type="button" ${attr}="${v}" aria-pressed="${on}">${label}</button>`;
    el.innerHTML = `<a href="index.html">← 비교 화면</a>
      <span class="grp"><span class="lbl">화면</span>${b('data-go', 'home', '홈', S.screen === 'home')}${b('data-go', 'route', '경로 상세', S.screen === 'route')}${b('data-go', 'settings', '설정', S.screen === 'settings')}</span>
      <span class="grp"><label class="lbl" for="tb-state">상태</label><select id="tb-state">${STATES.map((s) => `<option value="${s}" ${s === S.state ? 'selected' : ''}>${KO[s]}</option>`).join('')}</select></span>
      <span class="grp"><span class="lbl">언어</span>${b('data-lang', 'fr', 'FR', S.lang === 'fr')}${b('data-lang', 'en', 'EN', S.lang === 'en')}</span>
      <span class="grp"><span class="lbl">보기</span>${VIEWS.map((v) => b('data-view', v, VK[v], S.view === v)).join('')}</span>`;
    el.querySelector('#tb-state').onchange = (e) => set({ state: e.target.value });
  }
  function set(p) {
    if (p.view && p.view !== 'compact' && p.view !== 'hw') S.lastView = p.view;
    if (p.view === 'compact' && S.view !== 'compact' && S.view !== 'hw') S.lastView = S.view;
    Object.assign(S, p);
    const q = new URLSearchParams({ state: S.state, lang: S.lang, screen: S.screen, view: S.view });
    if (S.embed) q.set('embed', '1');
    history.replaceState(null, '', '?' + q);
    render();
  }
  document.addEventListener('click', (e) => {
    const g = e.target.closest('[data-go]'); if (g) return set({ screen: g.dataset.go, view: S.view === 'compact' || S.view === 'hw' ? (S.lastView || 'm390') : S.view });
    const l = e.target.closest('[data-lang]'); if (l) return set({ lang: l.dataset.lang });
    const v = e.target.closest('[data-view]'); if (v) return set({ view: v.dataset.view });
    if (e.target.closest('[data-toggle-loc]')) return set({ useLocation: !S.useLocation });
    if (e.target.closest('[data-save]')) return set({ toast: t('saved') });
  });
  window.addEventListener('message', (e) => {
    const d = e.data && e.data.mp; if (!d) return;
    const p = {};
    if (STATES.includes(d.state)) p.state = d.state;
    if (SCREENS.includes(d.screen)) p.screen = d.screen;
    if (d.lang === 'fr' || d.lang === 'en') p.lang = d.lang;
    if (d.vp) p.view = d.vp === 'compact' ? 'compact' : 'fluid';
    set(p);
  });
  if (S.embed) document.documentElement.classList.add('embed');
  // Exposed for automated tests only.
  window.MPD = { S, set, model, deriveState, catchStatus, CATCH_MARGIN, MARGIN, LEGS, REC, ROUTE_DEP, ARR, LAST_BOARD, NOW, hm, STATES };
  render();
})();
