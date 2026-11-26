/* Mochi v2 — original 16×14 pixel monster with transit props (Concept D). Shared by concept-d.html and index.html. */
(function () {
  'use strict';
  // ── Mochi v2 (same 16×14 body as v1 + transit props) ────────────────
  const BODY = ['.....######.....', '...##......##...', '..#..........#..', '.#............#.', '.#............#.', '#..............#', '#..............#', '#..............#', '#..............#', '#..............#', '.#............#.', '..##........##..', '....########....'];
  const ANT = { up: [[9, -3], [10, -3], [8, -2], [9, -2], [8, -1]], left: [[6, -3], [7, -3], [7, -2], [8, -2], [8, -1]], droop: [[8, -1], [7, -2], [6, -2], [5, -1]] };
  const FEET = { a: [[3, 13], [4, 13], [11, 13], [12, 13]], b: [[2, 13], [3, 13], [12, 13], [13, 13]], c: [[4, 13], [5, 13], [10, 13], [11, 13]] };
  const rect = (x0, y0, x1, y1) => { const o = []; for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) if (x === x0 || x === x1 || y === y0 || y === y1) o.push([x, y]); return o; };
  const fillR = (x0, y0, x1, y1) => { const o = []; for (let x = x0; x <= x1; x++) for (let y = y0; y <= y1; y++) o.push([x, y]); return o; };
  const PROPS = {
    cup: { o: [[17, 7], [18, 7], [19, 7], [17, 8], [19, 8], [20, 8], [17, 9], [19, 9], [20, 9], [17, 10], [18, 10], [19, 10]], s: [[18, 8], [18, 9]] },
    steamA: { o: [[18, 5], [17, 4]] }, steamB: { o: [[18, 4], [19, 5]] },
    card: { o: rect(17, 0, 21, 3), s: [[18, 1], [19, 1], [20, 1]], f: [[18, 2], [19, 2], [20, 2]] },
    bag: { o: [[-4, 8], [-3, 8], ...rect(-5, 9, -2, 12)], s: [[-4, 10], [-3, 10], [-4, 11], [-3, 11]] },
    pack: { o: rect(-4, 3, -1, 9), s: fillR(-3, 4, -2, 8) },
    speedA: { o: [[-8, 5], [-7, 5], [-8, 9], [-7, 9]] }, speedB: { o: [[-8, 7], [-7, 7], [-6, 7]] },
    sweat: { o: [[16, -1], [15, 0], [16, 0]] },
    watchA: { o: [[18, 1], [19, 1], [20, 1], [17, 2], [21, 2], [17, 3], [21, 3], [17, 4], [21, 4], [18, 5], [19, 5], [20, 5], [19, 2], [19, 3], [20, 3]] },
    watchB: { o: [[18, 1], [19, 1], [20, 1], [17, 2], [21, 2], [17, 3], [21, 3], [17, 4], [21, 4], [18, 5], [19, 5], [20, 5], [19, 2], [19, 3], [19, 4]] },
    bang: { o: [[1, -6], [1, -5], [1, -4], [1, -2]] },
    tearA: { o: [[4, 6]] }, tearB: { o: [[4, 7], [11, 6]] },
    dropCard: { o: [[15, 12], [16, 12], [17, 12], [18, 12], [19, 12], [15, 13], [19, 13]], s: [[16, 13], [17, 13], [18, 13]] },
    dots2: { o: [[13, -4], [15, -4]] }, dots3: { o: [[13, -4], [15, -4], [17, -4]] },
  };
  const F = {
    relax: [[4, 5], [5, 5], [10, 5], [11, 5]], big: [[4, 4], [5, 4], [4, 5], [5, 5], [10, 4], [11, 4], [10, 5], [11, 5]],
    squint: [[4, 4], [5, 5], [4, 6], [11, 4], [10, 5], [11, 6]],
    worriedR: [[6, 4], [6, 5], [11, 4], [11, 5], [4, 3], [5, 2], [10, 3], [11, 2]],
    sad: [[4, 5], [5, 5], [10, 5], [11, 5], [5, 3], [10, 3]], up: [[5, 4], [10, 4]],
    smile: [[6, 7], [9, 7], [7, 8], [8, 8]], flat: [[7, 7], [8, 7]], openM: [[7, 7], [8, 7], [7, 8], [8, 8]],
    wavy: [[6, 8], [7, 7], [8, 8], [9, 7]], frown: [[7, 7], [8, 7], [6, 8], [9, 8]], dot: [[7, 7]],
  };
  const ARMS = { down: [[-1, 7], [16, 7]], cup: [[-1, 7], [16, 8]], card: [[-1, 7], [16, 5], [17, 4]], packA: [[16, 6]], packB: [[16, 8]], watch: [[-1, 7], [16, 6]] };
  const SPEC = {
    IDLE: { speed: '1.6s', fr: [
      { e: F.relax, m: F.smile, p: ['cup', 'steamA'], ft: 'a', a: 'up', dy: 0, arm: 'cup' },
      { e: F.relax, m: F.smile, p: ['cup', 'steamB'], ft: 'a', a: 'up', dy: 1, arm: 'cup' }] },
    READY: { speed: '0.9s', fr: [
      { e: F.big, m: F.smile, p: ['card', 'bag'], ft: 'a', a: 'up', dy: 0, arm: 'card' },
      { e: F.big, m: F.flat, p: ['card', 'bag'], ft: 'a', a: 'up', dy: -1, arm: 'card' }] },
    RUN: { speed: '0.36s', fr: [
      { e: F.squint, m: F.openM, p: ['pack', 'speedA', 'sweat'], ft: 'b', a: 'left', dy: 0, arm: 'packA' },
      { e: F.squint, m: F.openM, p: ['pack', 'speedB'], ft: 'c', a: 'up', dy: -1, arm: 'packB' }] },
    DEADLINE_PASSED: { speed: '0.8s', fr: [
      { e: F.worriedR, m: F.wavy, p: ['watchA', 'bang'], ft: 'a', a: 'up', dy: 0, arm: 'watch' },
      { e: F.worriedR, m: F.wavy, p: ['watchB'], ft: 'a', a: 'up', dy: 0, arm: 'watch' }] },
    MISSED: { speed: '1.3s', fr: [
      { e: F.sad, m: F.frown, p: ['tearA', 'dropCard'], ft: 'a', a: 'droop', dy: 1, arm: 'down' },
      { e: F.sad, m: F.frown, p: ['tearB', 'dropCard'], ft: 'a', a: 'droop', dy: 1, arm: 'down' }] },
    UNKNOWN: { speed: '0.9s', fr: [
      { e: F.up, m: F.dot, p: ['dots2'], ft: 'a', a: 'up', dy: 0, arm: 'down', noCheek: true },
      { e: F.up, m: F.dot, p: ['dots3'], ft: 'a', a: 'left', dy: 0, arm: 'down', noCheek: true }] },
  };
  function frame(f, cls) {
    const cells = new Map();
    const put = (x, y, c) => cells.set(x + ',' + (y + f.dy), c);
    BODY.forEach((row, y) => { const a = row.indexOf('#'), b = row.lastIndexOf('#'); for (let x = a; x <= b; x++) put(x, y, row[x] === '#' ? 'o' : 'f'); });
    fillR(6, 10, 9, 11).forEach(([x, y]) => put(x, y, 's'));
    if (!f.noCheek) { put(3, 6, 's'); put(12, 6, 's'); }
    f.p.forEach((k) => { const pr = PROPS[k]; (pr.f || []).forEach(([x, y]) => put(x, y, 'f')); (pr.s || []).forEach(([x, y]) => put(x, y, 's')); pr.o.forEach(([x, y]) => put(x, y, 'o')); });
    [...ANT[f.a], ...FEET[f.ft], ...ARMS[f.arm], ...f.e, ...f.m].forEach(([x, y]) => put(x, y, 'o'));
    const rows = {};
    for (const [k, c] of cells) { const [x, y] = k.split(',').map(Number); (rows[y] ||= []).push([x, c]); }
    let out = '';
    for (const y in rows) {
      const r = rows[y].sort((p, q) => p[0] - q[0]);
      for (let i = 0; i < r.length;) { let j = i; while (j + 1 < r.length && r[j + 1][0] === r[j][0] + 1 && r[j + 1][1] === r[i][1]) j++; out += `<rect class="${r[i][1]}" x="${r[i][0]}" y="${y}" width="${j - i + 1}" height="1"/>`; i = j + 1; }
    }
    return `<g class="fr ${cls}">${out}</g>`;
  }
  const cache = {};
  function svg(state, size, label) {
    const sp = SPEC[state];
    cache[state] ||= frame(sp.fr[0], 'fr0') + frame(sp.fr[1], 'fr1');
    return `<svg class="monster anim" viewBox="-9 -8 32 23" width="${size}" height="${Math.round(size * 23 / 32)}" shape-rendering="crispEdges" style="--mp-speed:${sp.speed}" role="img" aria-label="${label || 'Mochi ' + state}">${cache[state]}</svg>`;
  }
  window.MochiV2 = { svg };

})();
