/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Finds things in a frame: a hand, the middle of a head, the face, and the moment with the eyes open. People breathe and
// look around, so nobody is twice in the same place.
import { SEEN, SIZE, TILE, WINDOW } from './views.mjs';

const W = SIZE, H = SIZE;

// Where a hand is: the square of the frame a picture of it shows, or null. `view`: of VIEWS. `gloves`: it is covered, so
// what isn't like the empty studio is looked for instead of skin.
export function hand(f, view, { empty, gloves = false, right = false }) {
  const n = W * H, metre = SEEN / view.high, skin = new Uint8Array(n), id = new Int32Array(n), found = [];
  for (let j = 0; j < n; j++) {
    const [r, g, b] = [f[j * 3], f[j * 3 + 1], f[j * 3 + 2]], e = g / empty[j * 3 + 1];
    skin[j] = (gloves ? Math.abs(e / (r / empty[j * 3]) - 1) > .2 || e > 1.9 || e < .45 : r > g * 1.42 && b < g * 1.12 && g > .06) ? 1 : 0;
  }
  for (let z = 0; z < n; z++) {
    if (!skin[z] || id[z]) continue;
    const one = { id: found.length + 1, size: 0, low: 0, left: W }, todo = [z];
    id[z] = one.id;
    while (todo.length) {
      const j = todo.pop(), x = j % W;
      one.size++;
      one.low = Math.max(one.low, (j - x) / W);
      one.left = Math.min(one.left, x);
      for (const q of [x ? j - 1 : -1, x < W - 1 ? j + 1 : -1, j - W, j + W]) if (q >= 0 && q < n && skin[q] && !id[q]) { id[q] = one.id; todo.push(q); }
    }
    found.push(one);
  }
  // Where the back of it is, 6 to 13 centimetres over its lowest point: its middle and how wide it is without a gap, by row.
  const back = (one, low) => {
    const rows = [];
    for (let y = Math.max(0, Math.round(low - .13 * metre)); y < Math.round(low - .06 * metre); y++) {
      let a = -1, b = -1, wide = 0;
      for (let x = 0, run = 0; x < W; x++) if (id[y * W + x] === one.id) { if (a < 0) a = x; if (x - a < .11 * metre) b = x; wide = Math.max(wide, ++run); } else run = 0;
      if (a >= 0) rows.push({ middle: (a + b) / 2, wide, from: a, to: b });
    }
    return rows;
  };
  // A hand is narrow there. A bare belly over a belt isn't.
  const narrow = o => { const r = back(o, o.low).map(r => r.wide).sort((a, b) => a - b); return r.length > 0 && r[r.length >> 1] < .14 * metre; };
  const big = found.filter(o => o.size > 700 && (gloves || narrow(o)));
  if (!big.length) return null;
  const byLeft = (a, b) => a.left - b.left, lowest = Math.max(...big.map(o => o.low));
  let one;
  if (gloves) one = big.sort(byLeft)[0];
  // Turned to the side, the other hand hangs beside this one: the nearer one is the larger, or the leftmost. Only what hangs as
  // low counts for that: under a short top, the other arm and the belly are one.
  else if (view.turn) {
    const hang = big.filter(o => o.low > lowest - .17 * metre && o.size > 1500).map(o => ({ ...o, size: 0, left: W }));
    for (let j = Math.max(0, Math.round(lowest - .17 * metre)) * W; j < n; j++) {
      const o = id[j] && hang.find(o => o.id === id[j]);
      if (o) { o.size++; o.left = Math.min(o.left, j % W); }
    }
    one = hang.sort(right ? byLeft : (a, b) => b.size - a.size)[0];
  }
  else one = big.find(o => o.low === lowest);
  if (!one) return null;
  let low = one.low;
  if (gloves) { // the fingertips, not the leg beside them
    low = 0;
    for (let y = 0; y < H; y++) for (let x = 0; x < one.left + .06 * metre; x++) if (id[y * W + x] === one.id) { low = y; break; }
  }
  const rows = back(one, low);
  // Not whole in the picture, or two things in one.
  const across = rows.map(r => r.middle), out = rows.some(r => r.from < 2 || r.to > W - 3);
  if (!rows.length || low > H - 4 || out || Math.max(...across) - Math.min(...across) > .07 * metre) return null;
  const scale = view.show / view.high, zoom = { x: rows.reduce((s, r) => s + r.middle, 0) / rows.length - 192 * scale, y: low - view.over * metre - 176 * scale, scale };
  // Past the side of the frame there is nothing to show but more of its last points. Of the wall, or as a narrow strip, that
  // doesn't show. A wide one of somebody's arm does: it is the wrong hand, or they moved.
  const before = -(zoom.x + WINDOW.x * scale), after = zoom.x + (WINDOW.x + WINDOW.w) * scale - W;
  if (Math.max(before, after) < 30) return zoom;
  const column = before > after ? 0 : W - 1;
  let person = 0, all = 0;
  for (let y = Math.max(0, Math.round(zoom.y + WINDOW.y * scale)); y < Math.min(H, zoom.y + (WINDOW.y + WINDOW.h) * scale); y++, all++) {
    const i = (y * W + column) * 3;
    if (Math.min(f[i], f[i + 2]) < f[i + 1] * 1.2) person++;
  }
  return person > all * .4 ? null : zoom;
}

// How far the middle of somebody is from that of the frame's window, by their outline.
export function middle(a, rows) {
  let sum = 0, n = 0;
  for (let y = 20; y < rows; y += 2) {
    let from = -1, to = -1;
    for (let x = 0; x < W; x++) if (a[y * W + x] > .6) { if (from < 0) from = x; to = x; }
    if (from > 0 && to < W - 1) { sum += (from + to) / 2; n++; }
  }
  return n > 20 ? sum / n : null;
}

// Of a few moments, the one with the most light and dark around the eyes: they are open.
export function awake(frames) {
  const clear = frames.map(f => {
    let sum = 0;
    for (let y = 110; y < 215; y++) for (let x = 120; x < 290; x++) { const a = f[(y * W + x) * 3 + 1], b = f[((y + 2) * W + x) * 3 + 1]; sum += Math.abs(a - b) / (a + b + .02); }
    return sum;
  });
  return frames[clear.indexOf(Math.max(...clear))];
}

// Hair goes where it is on the sheet there is, so that a new hairstyle sits as the others do: the face is the same one,
// and it is looked for. FACE: brows to mouth, on a tile at half its size.
const HALF = { w: TILE.w / 2, h: TILE.h / 2 }, FACE = { m: [40, 59, 86, 115], f: [34, 56, 82, 106] };
const EYES = { m: [[53.5, 71], [79.5, 71]], f: [[52.3, 68.4], [75.9, 70.9]] };
// Light and dark against what is around, which stays the same when all of it gets brighter.
function relief(light, w, h) {
  const blur = r => {
    const pass = (from, to, n, m, step, next) => { for (let i = 0; i < m; i++) for (let k = 0; k < n; k++) { let s = 0, c = 0; for (let q = Math.max(0, k - r); q <= Math.min(n - 1, k + r); q++) { s += from[i * next + q * step]; c++; } to[i * next + k * step] = s / c; } };
    const a = new Float32Array(w * h), b = new Float32Array(w * h);
    pass(light, a, w, h, 1, w); pass(a, b, h, w, w, 1);
    return b;
  };
  const fine = blur(1), wide = blur(5);
  return fine.map((v, i) => Math.max(-.35, Math.min(.35, v - wide[i])));
}
// What the faces of a sheet have in common. `tiles`: red, green and blue of each.
export function usual(tiles) {
  const light = new Float32Array(HALF.w * HALF.h);
  for (let y = 0; y < HALF.h; y++) for (let x = 0; x < HALF.w; x++) {
    const v = tiles.map(t => { const i = (y * 2 * TILE.w + x * 2) * 3 + 1; return t[i] + t[i + 3] + t[i + TILE.w * 3] + t[i + TILE.w * 3 + 3]; }).sort((a, b) => a - b);
    light[y * HALF.w + x] = Math.log(8 + v[v.length >> 1] / 4);
  }
  return relief(light, HALF.w, HALF.h);
}
// { x, y } of the window on this frame that is most like it, and how much it is (1: the same).
export function face(f, sex, at, like, far = 62) {
  const sx = at.w / HALF.w, sy = at.h / HALF.h, w = Math.floor(W / sx), h = Math.floor(H / sy), light = new Float32Array(w * h), [x0, y0, x1, y1] = FACE[sex];
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    let sum = 0, n = 0;
    for (let v = Math.floor(y * sy); v < (y + 1) * sy; v++) for (let u = Math.floor(x * sx); u < (x + 1) * sx; u++) { sum += f[(v * W + u) * 3 + 1]; n++; }
    light[y * w + x] = Math.log(.025 + sum / n) * .8;
  }
  const mine = relief(light, w, h), X = at.x / sx, Y = at.y / sy;
  let best = { much: -1 };
  const try_ = (dx, dy) => {
    let n = 0, a = 0, b = 0, ab = 0, aa = 0, bb = 0;
    for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) {
      const p = like[y * HALF.w + x], q = mine[(y + dy) * w + x + dx];
      n++; a += p; b += q; ab += p * q; aa += p * p; bb += q * q;
    }
    const much = (ab - a * b / n) / Math.sqrt((aa - a * a / n) * (bb - b * b / n) + 1e-9);
    if (much > best.much) best = { much, x: dx * sx, y: dy * sy };
  };
  for (let dy = Math.max(-y0, Math.round(Y - far / sy)); dy <= Math.min(h - y1, Y + far / sy); dy++) for (let dx = Math.max(-x0, Math.round(X - far / sx)); dx <= Math.min(w - x1, X + far / sx); dx++) try_(dx, dy);
  return best;
}
// Of a few moments { frame, x, y, much }, the one that shows the face best: most like the others, with both eyes open.
export function best(moments, sex, at) {
  const open = moments.map(m => Math.min(...EYES[sex].map(([ex, ey]) => {
    const v = [], x0 = Math.round(m.x + ex * at.w / HALF.w), y0 = Math.round(m.y + ey * at.h / HALF.h);
    for (let y = y0 - 9; y <= y0 + 9; y++) for (let x = x0 - 14; x <= x0 + 14; x++) v.push(Math.log(.02 + m.frame[(clampTo(y, H) * W + clampTo(x, W)) * 3 + 1]));
    v.sort((a, b) => a - b);
    return v[v.length >> 1] - v[Math.floor(v.length * .06)]; // how much darker the pupil is than the skin
  })));
  const most = Math.max(...open), score = moments.map((m, i) => m.much + .35 * open[i] / most);
  return moments[score.indexOf(Math.max(...score))];
}
const clampTo = (v, n) => Math.max(0, Math.min(n - 1, v));
