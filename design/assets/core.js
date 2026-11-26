/* Métro Pocket — shared prototype logic: i18n, DEMO data, pixel monster, review controls.
   All transit data here is FICTIONAL (DEMO). Station names are real places, times are invented. */
(function () {
  'use strict';
  const P = new URLSearchParams(location.search);
  const STATES = ['IDLE', 'READY', 'RUN', 'DEADLINE_PASSED', 'MISSED', 'UNKNOWN'];
  const SCREENS = ['home', 'route', 'settings'];

  const S = {
    state: STATES.includes(P.get('state')) ? P.get('state') : 'READY',
    lang: P.get('lang') === 'en' ? 'en' : 'fr',
    screen: SCREENS.includes(P.get('screen')) ? P.get('screen') : 'home',
    embed: P.get('embed') === '1',
    useLocation: true,
  };

  // ── Strings (FR default, EN) ──────────────────────────────────────
  const I18N = {
    fr: {
      app: 'Métro Pocket', demo: 'DEMO', demoNote: 'Données fictives : ce ne sont pas de vrais horaires',
      sHome: 'Accueil', sRoute: 'Trajet', sSettings: 'Réglages',
      leaveIn: 'Départ dans', lateBy: 'Retard de', recommended: 'Départ conseillé', lastRide: 'Dernier trajet',
      lastDeparts: 'Le dernier trajet part à', arrival: 'Arrivée prévue', next: 'Prochains passages',
      here: 'Position actuelle', home: 'Maison', from: 'De', to: 'À', seeRoute: 'Voir le trajet', back: 'Retour',
      walk: 'Marche', transfer: 'Correspondance', dir: 'Dir.', stops: 'arrêts', stop1: 'arrêt', wait: 'attente',
      board: 'Montée', alight: 'Descente', last: 'dernier', serviceEnded: 'Service terminé', min: 'min',
      source: 'Source : DEMO · mis à jour', noData: 'Données indisponibles',
      IDLE: 'Tu as le temps !', READY: 'Prépare-toi !', RUN: 'Pars maintenant !',
      DEADLINE_PASSED: 'Vérifie ton trajet.', MISSED: 'Dernier trajet manqué.', UNKNOWN: 'Horaires inconnus.',
      dDeadline: 'Départ conseillé dépassé. Le dernier trajet est peut-être encore possible.',
      dMissed: 'Plus aucun trajet en transport trouvé ce soir (DEMO).',
      dUnknown: 'Impossible de vérifier les horaires. Aucun temps n’est affiché.',
      homeAddr: 'Adresse de la maison', homeVal: '12 rue de l’Exemple, Vincennes',
      origin: 'Point de départ', useLoc: 'Utiliser ma position', manual: 'Saisir une station', manualVal: 'Place d’Italie',
      language: 'Langue', save: 'Enregistrer', saved: 'Enregistré (démo)', margin: 'Marge de sécurité : 5 min',
      locOn: 'Position : activée', locOff: 'Station manuelle',
      arrShort: 'arr.', recShort: 'Conseillé', myLoc: 'Ma position', lastShort: 'Dernier',
    },
    en: {
      app: 'Métro Pocket', demo: 'DEMO', demoNote: 'Fictional data: not real timetables',
      sHome: 'Home', sRoute: 'Route', sSettings: 'Settings',
      leaveIn: 'Leave in', lateBy: 'Late by', recommended: 'Recommended departure', lastRide: 'Last ride home',
      lastDeparts: 'The last ride leaves at', arrival: 'Estimated arrival', next: 'Next departures',
      here: 'Current location', home: 'Home', from: 'From', to: 'To', seeRoute: 'See route', back: 'Back',
      walk: 'Walk', transfer: 'Transfer', dir: 'To', stops: 'stops', stop1: 'stop', wait: 'wait',
      board: 'Board', alight: 'Get off', last: 'last', serviceEnded: 'Service ended', min: 'min',
      source: 'Source: DEMO · updated', noData: 'Data unavailable',
      IDLE: 'You have time!', READY: 'Get ready!', RUN: 'Leave now!',
      DEADLINE_PASSED: 'Check your route.', MISSED: 'Last ride missed.', UNKNOWN: 'Times unknown.',
      dDeadline: 'Recommended departure passed. The last ride may still be possible.',
      dMissed: 'No more transit route found tonight (DEMO).',
      dUnknown: 'Cannot verify timetables. No time is shown.',
      homeAddr: 'Home address', homeVal: '12 rue de l’Exemple, Vincennes',
      origin: 'Starting point', useLoc: 'Use my location', manual: 'Enter a station', manualVal: 'Place d’Italie',
      language: 'Language', save: 'Save', saved: 'Saved (demo)', margin: 'Safety margin: 5 min',
      locOn: 'Location: on', locOff: 'Manual station',
      arrShort: 'arr.', recShort: 'Leave at', myLoc: 'My location', lastShort: 'Last ride',
    },
  };
  const t = (k) => (I18N[S.lang][k] ?? k);

  // ── DEMO scenario (minutes from service-day midnight; >1440 = after midnight) ──
  const NOW = { IDLE: 1410, READY: 1429, RUN: 1441, DEADLINE_PASSED: 1449, MISSED: 1457, UNKNOWN: 1429 };
  const REC = 1447, LAST = 1452, ARR = 1486; // 00:07 recommended (5 min margin), 00:12 last ride, 00:46 arrival
  const hm = (m) => { m = ((m % 1440) + 1440) % 1440; return String(Math.floor(m / 60)).padStart(2, '0') + ':' + String(m % 60).padStart(2, '0'); };

  function model() {
    const st = S.state, now = NOW[st];
    const known = st !== 'UNKNOWN', available = known && st !== 'MISSED';
    const m6 = [1455, 1448, 1441, 1434, 1427, 1420, 1413].reverse(); // fictional M6 departures, last at 00:15
    const next = available ? m6.filter((x) => x > now).slice(0, 2).map((x) => ({ time: hm(x), inMin: x - now, last: x === 1455 })) : [];
    return {
      state: st, known, available, now: hm(now), remaining: REC - now,
      rec: hm(REC), last: hm(LAST), arr: hm(ARR),
      origin: S.useLocation ? t('here') : t('manualVal'),
      originStop: 'Place d’Italie', dest: t('home'),
      lines: ['M6', 'RER A'],
      next,
      legs: [
        { kind: 'walk', from: S.useLocation ? t('here') : 'Place d’Italie', to: 'Place d’Italie', dep: hm(1452), arr: hm(1455), dur: 3, dist: '220 m' },
        { kind: 'metro', line: 'M6', dir: 'Nation', from: 'Place d’Italie', to: 'Nation', dep: hm(1455), arr: hm(1470), dur: 15, stops: 9 },
        { kind: 'transfer', at: 'Nation', dep: hm(1470), arr: hm(1477), dur: 7, walkMin: 4, waitMin: 3 },
        { kind: 'rer', line: 'RER A', dir: 'Boissy-Saint-Léger', from: 'Nation', to: 'Vincennes', dep: hm(1477), arr: hm(1480), dur: 3, stops: 1 },
        { kind: 'walk', from: 'Vincennes', to: t('home'), dep: hm(1480), arr: hm(1486), dur: 6, dist: '450 m' },
      ],
    };
  }
  // Main countdown text; never shows a time when data is unknown.
  function countdown(m) {
    if (!m.known) return { big: '--', unit: t('min'), label: t('noData') };
    if (m.state === 'MISSED') return { big: '—', unit: '', label: t('serviceEnded') };
    if (m.remaining < 0) return { big: '+' + (-m.remaining), unit: t('min'), label: t('lateBy') };
    return { big: String(m.remaining), unit: t('min'), label: t('leaveIn') };
  }
  function detail(m) {
    if (m.state === 'DEADLINE_PASSED') return t('dDeadline');
    if (m.state === 'MISSED') return t('dMissed');
    if (m.state === 'UNKNOWN') return t('dUnknown');
    return '';
  }

  // ── Pixel monster "Mochi" (original design, 16×14 body on a 24×21 grid) ──
  const BODY = [
    '.....######.....',
    '...##......##...',
    '..#..........#..',
    '.#............#.',
    '.#............#.',
    '#..............#',
    '#..............#',
    '#..............#',
    '#..............#',
    '#..............#',
    '.#............#.',
    '..##........##..',
    '....########....',
  ];
  const ANT = { up: [[9, -3], [10, -3], [8, -2], [9, -2], [8, -1]], droop: [[8, -1], [7, -2], [6, -2], [5, -1]] };
  const FEET = { a: [[3, 13], [4, 13], [11, 13], [12, 13]], b: [[2, 13], [3, 13], [12, 13], [13, 13]], c: [[4, 13], [5, 13], [10, 13], [11, 13]] };
  const F = {
    open: [[5, 4], [5, 5], [10, 4], [10, 5]], blink: [[4, 5], [5, 5], [10, 5], [11, 5]],
    big: [[4, 4], [5, 4], [4, 5], [5, 5], [10, 4], [11, 4], [10, 5], [11, 5]],
    squint: [[4, 4], [5, 5], [4, 6], [11, 4], [10, 5], [11, 6]],
    worried: [[5, 4], [5, 5], [10, 4], [10, 5], [4, 3], [5, 2], [11, 3], [10, 2]],
    sad: [[4, 5], [5, 5], [10, 5], [11, 5], [5, 3], [10, 3]],
    dots: [[5, 5], [10, 5]], dotsR: [[6, 5], [11, 5]],
    smile: [[6, 7], [9, 7], [7, 8], [8, 8]], flat: [[7, 7], [8, 7]], openM: [[7, 7], [8, 7], [7, 8], [8, 8]],
    wavy: [[6, 8], [7, 7], [8, 8], [9, 7]], frown: [[7, 7], [8, 7], [6, 8], [9, 8]],
  };
  const X = {
    sweat: [[16, -1], [15, 0], [16, 0]],
    speedA: [[-3, 5], [-2, 5], [-3, 9], [-2, 9]], speedB: [[-3, 7], [-2, 7]],
    clockA: [[16, -6], [17, -6], [18, -6], [15, -5], [19, -5], [15, -4], [19, -4], [15, -3], [19, -3], [16, -2], [17, -2], [18, -2], [17, -5], [17, -4], [18, -4]],
    clockB: [[16, -6], [17, -6], [18, -6], [15, -5], [19, -5], [15, -4], [19, -4], [15, -3], [19, -3], [16, -2], [17, -2], [18, -2], [17, -5], [17, -4], [17, -3]],
    q: [[13, -7], [14, -7], [15, -7], [15, -6], [14, -5], [14, -3]],
    tearA: [[4, 6]], tearB: [[4, 7], [11, 6]],
    zz: [[14, -5], [15, -5], [15, -4], [14, -3], [15, -3]],
  };
  // Per-state frames: [eyes, mouth, extras(o), feet, antenna, dy, arms]
  const SPEC = {
    IDLE: { speed: '1.4s', fr: [
      { e: F.open, m: F.smile, x: [], ft: 'a', a: 'up', dy: 0, arm: 'down' },
      { e: F.blink, m: F.smile, x: [], ft: 'a', a: 'up', dy: 1, arm: 'down' }] },
    READY: { speed: '0.8s', fr: [
      { e: F.big, m: F.flat, x: [], ft: 'a', a: 'up', dy: 0, arm: 'up' },
      { e: F.big, m: F.smile, x: [], ft: 'a', a: 'up', dy: -1, arm: 'up2' }] },
    RUN: { speed: '0.36s', fr: [
      { e: F.squint, m: F.openM, x: [...X.sweat, ...X.speedA], ft: 'b', a: 'up', dy: 0, arm: 'swingA' },
      { e: F.squint, m: F.openM, x: [...X.speedB], ft: 'c', a: 'up', dy: -1, arm: 'swingB' }] },
    DEADLINE_PASSED: { speed: '0.9s', fr: [
      { e: F.worried, m: F.wavy, x: X.clockA, ft: 'a', a: 'up', dy: 0, arm: 'down' },
      { e: F.worried, m: F.wavy, x: X.clockB, ft: 'a', a: 'up', dy: 0, arm: 'down' }] },
    MISSED: { speed: '1.2s', fr: [
      { e: F.sad, m: F.frown, x: X.tearA, ft: 'a', a: 'droop', dy: 1, arm: 'down' },
      { e: F.sad, m: F.frown, x: X.tearB, ft: 'a', a: 'droop', dy: 1, arm: 'down' }] },
    UNKNOWN: { speed: '1.1s', fr: [
      { e: F.dots, m: F.flat, x: X.q, ft: 'a', a: 'up', dy: 0, arm: 'down', noCheek: true },
      { e: F.dotsR, m: F.flat, x: [], ft: 'a', a: 'up', dy: 0, arm: 'down', noCheek: true }] },
  };
  const ARMS = {
    down: [[-1, 7], [16, 7]], up: [[-1, 7], [16, 5], [17, 4]], up2: [[-1, 7], [16, 4], [17, 3]],
    swingA: [[-1, 6], [16, 8]], swingB: [[-1, 8], [16, 6]],
  };
  function frameSVG(f, cls) {
    const cells = new Map();
    const put = (x, y, c) => cells.set(x + ',' + (y + f.dy), c);
    BODY.forEach((row, y) => {
      const a = row.indexOf('#'), b = row.lastIndexOf('#');
      for (let x = a; x <= b; x++) put(x, y, row[x] === '#' ? 'o' : 'f');
    });
    for (let x = 6; x <= 9; x++) for (let y = 10; y <= 11; y++) put(x, y, 's'); // belly ticket
    if (!f.noCheek) { put(3, 6, 's'); put(12, 6, 's'); }
    ANT[f.a].forEach(([x, y]) => put(x, y, 'o'));
    FEET[f.ft].forEach(([x, y]) => put(x, y, 'o'));
    ARMS[f.arm].forEach(([x, y]) => put(x, y, 'o'));
    f.e.forEach(([x, y]) => put(x, y, 'o'));
    f.m.forEach(([x, y]) => put(x, y, 'o'));
    f.x.forEach(([x, y]) => put(x, y, 'o'));
    // merge horizontal runs
    const rows = {};
    for (const [k, c] of cells) { const [x, y] = k.split(',').map(Number); (rows[y] ||= []).push([x, c]); }
    let out = '';
    for (const y in rows) {
      const r = rows[y].sort((p, q) => p[0] - q[0]);
      let i = 0;
      while (i < r.length) {
        let j = i;
        while (j + 1 < r.length && r[j + 1][0] === r[j][0] + 1 && r[j + 1][1] === r[i][1]) j++;
        out += `<rect class="${r[i][1]}" x="${r[i][0]}" y="${y}" width="${j - i + 1}" height="1"/>`;
        i = j + 1;
      }
    }
    return `<g class="fr ${cls}">${out}</g>`;
  }
  const spriteCache = {};
  function sprite(state, opt = {}) {
    const spec = SPEC[state];
    const key = state;
    spriteCache[key] ||= frameSVG(spec.fr[0], 'fr0') + frameSVG(spec.fr[1], 'fr1');
    const size = opt.size || 96;
    const anim = opt.anim === false ? '' : ' anim';
    return `<svg class="monster${anim} ${opt.cls || ''}" viewBox="-4 -8 26 22" width="${size}" height="${Math.round(size * 22 / 26)}" shape-rendering="crispEdges" style="--mp-speed:${spec.speed}" role="img" aria-label="Mochi — ${state}: ${t(state)}">${spriteCache[key]}</svg>`;
  }

  // ── Review controls + messaging ───────────────────────────────────
  const STATE_KO = { IDLE: 'IDLE 여유', READY: 'READY 준비', RUN: 'RUN 서두름', DEADLINE_PASSED: 'DEADLINE_PASSED 권장 마감 경과', MISSED: 'MISSED 막차 놓침', UNKNOWN: 'UNKNOWN 정보 없음' };
  function toolbar() {
    const el = document.getElementById('mp-toolbar');
    if (!el || S.embed) return;
    const b = (k, v, label) => `<button type="button" data-set="${k}:${v}" aria-pressed="${S[k] === v}">${label}</button>`;
    el.innerHTML = `
      <a href="index.html">← 비교 화면</a>
      <span class="grp"><span class="lbl">화면</span>${b('screen', 'home', '홈')}${b('screen', 'route', '경로 상세')}${b('screen', 'settings', '설정')}</span>
      <span class="grp"><label class="lbl" for="mp-state">상태</label><select id="mp-state">${STATES.map((s) => `<option value="${s}" ${s === S.state ? 'selected' : ''}>${STATE_KO[s]}</option>`).join('')}</select></span>
      <span class="grp"><span class="lbl">언어</span>${b('lang', 'fr', 'FR')}${b('lang', 'en', 'EN')}</span>`;
    el.querySelector('#mp-state').onchange = (e) => set({ state: e.target.value });
  }
  function set(patch) {
    Object.assign(S, patch);
    const q = new URLSearchParams({ state: S.state, lang: S.lang, screen: S.screen });
    if (S.embed) q.set('embed', '1');
    history.replaceState(null, '', '?' + q);
    render();
  }
  function render() {
    document.documentElement.lang = S.lang;
    toolbar();
    const ctx = { S, t, m: model(), hm, sprite, countdown, detail, set, STATES, SCREENS };
    window.MP_RENDER(ctx);
  }
  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-set]');
    if (!el) return;
    const [k, v] = el.dataset.set.split(':');
    set({ [k]: v === 'true' ? true : v === 'false' ? false : v });
  });
  window.addEventListener('message', (e) => {
    if (e.origin !== location.origin && location.protocol !== 'file:') return;
    const d = e.data && e.data.mp;
    if (!d) return;
    const patch = {};
    if (STATES.includes(d.state)) patch.state = d.state;
    if (SCREENS.includes(d.screen)) patch.screen = d.screen;
    if (d.lang === 'fr' || d.lang === 'en') patch.lang = d.lang;
    set(patch);
  });
  if (S.embed) document.documentElement.classList.add('embed');
  window.MP = { start: render, set, S, STATES, SCREENS, sprite, t };
})();
