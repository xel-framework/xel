/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Cuts somebody out from the purple wall and the floor before it, and makes the tile: the game's own colours, on the
// backdrop of the sheets. All light here is linear, 1 being an ordinary white.
import { SIZE, TILE } from './views.mjs';

const W = SIZE, H = SIZE, N = W * H;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
const median = v => v.sort((a, b) => a - b)[v.length >> 1];
// Calls f with each neighbour of point j that is in the frame.
const around = (j, f) => { const x = j % W; if (x) f(j - 1); if (x < W - 1) f(j + 1); if (j >= W) f(j - W); if (j < N - W) f(j + W); };

// The mask with every point of it made a square, `r` further on each side.
function grow(mask, r) {
  const wide = new Uint8Array(N), out = new Uint8Array(N);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (mask[y * W + x]) wide.fill(1, y * W + Math.max(0, x - r), y * W + Math.min(W - 1, x + r) + 1);
  for (let x = 0; x < W; x++) for (let y = 0; y < H; y++) if (wide[y * W + x]) for (let q = Math.max(0, y - r); q <= Math.min(H - 1, y + r); q++) out[q * W + x] = 1;
  return out;
}

// Fills in what isn't known (`known` 0) from what is around it: the picture is halved until it has no gaps, then the
// gaps of each size take what the next smaller one has there.
function fill(values, known) {
  const levels = [{ v: values, m: known, w: W, h: H }];
  for (let t = levels[0]; t.w >= 3 && t.h >= 3; t = levels.at(-1)) {
    const w = Math.ceil(t.w / 2), h = Math.ceil(t.h / 2), v = new Float32Array(w * h * 3), m = new Float32Array(w * h);
    for (let y = 0; y < t.h; y++) for (let x = 0; x < t.w; x++) {
      const j = y * t.w + x, k = (y >> 1) * w + (x >> 1);
      if (!t.m[j]) continue;
      m[k] += t.m[j];
      for (let c = 0; c < 3; c++) v[k * 3 + c] += t.m[j] * t.v[j * 3 + c];
    }
    for (let k = 0; k < w * h; k++) if (m[k]) {
      for (let c = 0; c < 3; c++) v[k * 3 + c] /= m[k];
      m[k] = Math.min(1, m[k]);
    }
    levels.push({ v, m, w, h });
  }
  for (let i = levels.length - 2; i >= 0; i--) {
    const t = levels[i], s = levels[i + 1], v = new Float32Array(t.v.length);
    for (let y = 0; y < t.h; y++) for (let x = 0; x < t.w; x++) {
      const j = y * t.w + x, a = Math.min(1, t.m[j]);
      const u = clamp((x + .5) / 2 - .5, 0, s.w - 1.001), q = clamp((y + .5) / 2 - .5, 0, s.h - 1.001), x0 = Math.floor(u), y0 = Math.floor(q), fx = u - x0, fy = q - y0;
      const x1 = Math.min(s.w - 1, x0 + 1), y1 = Math.min(s.h - 1, y0 + 1), at = (x, y, c) => s.v[(y * s.w + x) * 3 + c];
      for (let c = 0; c < 3; c++) v[j * 3 + c] = a * t.v[j * 3 + c] + (1 - a) * ((at(x0, y0, c) * (1 - fx) + at(x1, y0, c) * fx) * (1 - fy) + (at(x0, y1, c) * (1 - fx) + at(x1, y1, c) * fx) * fy);
    }
    t.v = v;
  }
  return levels[0].v;
}

// Clothes: a point is the studio's when it is as it was with nobody there, but for how much light it gets: a wall keeps
// its colour, a floor goes towards the blue of the sky in a shadow. `empty`: the frame with nobody. `floor`: which dark
// colours are the floor's too, in the deepest shadow, where there is next to no light to tell by.
//   dark: purple, still    blue: with only the sky's light    deep: darker yet    gaps: also large ones inside the clothes
//   lit: none of them, only the lit floor (nobody's feet are in the picture)
const SHADOW = [.063, .073, .107]; // the light a full shadow leaves of the floor's, by colour
// What makes the game's light on somebody there an ordinary one: the wall's evening sun is a little warm.
const DAY = [.17905, .19214, .16352];
export function cutClothes(f, empty, floor = 'lit') {
  const is = Object.fromEntries(floor.split(',').map(k => [k, true]));
  const studio = Float32Array.from(empty), wall = new Uint8Array(N);
  for (let j = 0; j < N; j++) wall[j] = empty[j * 3 + 2] > empty[j * 3 + 1] * 2.5 ? 1 : 0;
  // The light of this moment against that of the empty studio, from the rim, where nobody stands.
  const rim = [[[], [], []], [[], [], []]];
  for (let y = 2; y < H - 2; y += 2) for (let x = 2; x < W - 2; x += y < 14 || x < 20 || x > W - 24 ? 3 : W) {
    const j = y * W + x, i = j * 3, r = f[i], g = f[i + 1], b = f[i + 2], e = empty[i + 1];
    const plain = wall[j] ? b > g * 2.1 && b < g * 6 && r > g * 1.2 && r < g * 2.3 && g < e * 3.4 && g > e * .5 : b > g * 1.4 && b < g * 2.4 && r > g * 1.4 && r < g * 2.2 && g > e * .55;
    if (plain) for (let c = 0; c < 3; c++) rim[wall[j]][c].push(f[i + c] / empty[i + c]);
  }
  const level = rim.map((colours, k) => colours.map(v => v.length > 12 ? v.sort((a, b) => a - b)[Math.floor(v.length * (k ? .5 : .6))] : 1));
  for (let j = 0; j < N; j++) for (let c = 0; c < 3; c++) studio[j * 3 + c] *= level[wall[j]][c];

  const ground = new Uint8Array(N), light = new Float32Array(N * 3); // light: how much of the studio's each point has
  for (let j = 0; j < N; j++) {
    const i = j * 3, q = [0, 1, 2].map(c => light[i + c] = f[i + c] / studio[i + c]), [r, g, b] = [f[i], f[i + 1], f[i + 2]];
    if (wall[j]) {
      const m = (q[0] + q[1] + q[2]) / 3;
      ground[j] = m > .62 && m < 1.4 && Math.max(...q.map(a => Math.abs(a / m - 1))) < .13 ? 1 : 0;
      continue;
    }
    const sun = Math.max(0, (q[1] - SHADOW[1]) / (1 - SHADOW[1])), slack = .004 / studio[i + 1];
    let ok = sun < 1.25 && q[1] > .012 && (!is.lit || g > .2)
      && Math.max(...q.map((a, c) => { const should = SHADOW[c] + sun * (1 - SHADOW[c]); return Math.abs(a - should) / (should + slack); })) < .17;
    if (!ok && q[1] < .3) ok = is.dark && Math.min(r, b) > g * 1.28 && b > r * 1.15 && r < g * 2.3
      || is.blue && q[1] < .11 && r > g * 1.02 && r < g * 1.8 && b > g * 3 && b > r * 2.5
      || is.deep && q[1] < .16 && b > g * 1.5 && b > r * 1.9;
    ground[j] = ok ? 1 : 0;
  }
  // From what is the studio for certain, on to where its light changes little by little: bounced off a white shirt, or
  // deeper in a shadow.
  for (const todo = [...ground.keys()].filter(j => ground[j]); todo.length;) {
    const j = todo.pop();
    around(j, q => {
      const i = q * 3, r = f[i], g = f[i + 1], b = f[i + 2];
      if (ground[q] || Math.min(r, b) < g * (wall[q] ? 1.38 : 1.4) || r > g * 2.4 || is.lit && !wall[q] && g < .2) return;
      if (wall[q] && (b < r * 1.25 || light[i + 1] > 1.7 || light[i + 1] < .4)) return;
      let step = 0;
      for (let c = 0; c < 3; c++) step = Math.max(step, Math.abs(f[i + c] - f[j * 3 + c]) / (f[j * 3 + c] + f[i + c] + .01));
      if (step < .055) { ground[q] = 1; todo.push(q); }
    });
  }
  // Specks: garment alone in the studio, or studio inside the garment.
  for (const [what, size] of [[0, 7], [1, is.gaps ? 2500 : 26]]) {
    const seen = new Uint8Array(N);
    for (let z = 0; z < N; z++) {
      if (seen[z] || ground[z] !== what) continue;
      const all = [z];
      let rim = false;
      seen[z] = 1;
      for (let k = 0; k < all.length; k++) {
        const j = all[k], x = j % W;
        rim ||= !x || x === W - 1 || j < W || j >= N - W;
        around(j, q => { if (!seen[q] && ground[q] === what) { seen[q] = 1; all.push(q); } });
      }
      if (!rim && all.length < size) for (const j of all) ground[j] = 1 - what;
    }
  }
  // At the edge a point is part garment, part studio. How much of each: from what both are a little further in.
  const edge = grow(ground, 3), near = grow(ground.map(g => 1 - g), 2), some = new Float32Array(N), sure = new Float32Array(N), sv = new Float32Array(N * 3), gv = new Float32Array(N * 3);
  for (let j = 0; j < N; j++) for (let c = 0; c < 3; c++) {
    if (!near[j]) { some[j] = 1; sv[j * 3 + c] = light[j * 3 + c]; }
    if (!edge[j]) { sure[j] = 1; gv[j * 3 + c] = f[j * 3 + c]; }
  }
  const lights = fill(sv, some), garment = fill(gv, sure), a = new Float32Array(N), c = new Float32Array(N * 3), shade = new Float32Array(N);
  for (let j = 0; j < N; j++) {
    shade[j] = wall[j] ? 1 : clamp((lights[j * 3 + 1] - SHADOW[1]) / (.92 - SHADOW[1]));
    if (some[j]) continue;
    let t = 1;
    if (edge[j]) {
      let p = 0, q = 0;
      for (let k = 0; k < 3; k++) {
        const back = studio[j * 3 + k] * lights[j * 3 + k], own = garment[j * 3 + k], z = 1 / (back + own + .01) ** 2;
        p += z * (f[j * 3 + k] - back) * (own - back); q += z * (own - back) ** 2;
      }
      t = q > 1e-6 ? clamp(p / q) : 0;
      if (ground[j]) t = Math.min(t, .6);
      t = clamp((t - .06) / .84);
    }
    a[j] = t;
    for (let k = 0; k < 3; k++) {
      const own = t > .02 ? Math.max(0, f[j * 3 + k] - (1 - t) * studio[j * 3 + k] * lights[j * 3 + k]) : 0, m = edge[j] ? t * t : 1;
      c[j * 3 + k] = own * m + garment[j * 3 + k] * t * (1 - m);
    }
  }
  // Dark clothes take the purple of the wall and floor at their edge: it comes off.
  const close = grow(ground, 9);
  for (let j = 0; j < N; j++) if (close[j] && a[j] > .02) {
    const r = c[j * 3], g = c[j * 3 + 1], b = c[j * 3 + 2], l = g / a[j];
    if (l < .12 && b > r * .85 && Math.min(r, b) > g * 1.12) {
      const k = Math.min(1, (.12 - l) / .06);
      c[j * 3] += k * (Math.min(r, g * 1.12) - r);
      c[j * 3 + 2] += k * (Math.min(b, g * 1.02) - b);
    }
  }
  return { a, c, shade, white: DAY };
}

// Hair: there is wall between the strands, so how purple a point is says how much of it is wall. That needs no floor in
// the picture, and nobody in purple. The wall behind them is worked out from what shows of it, as a smooth surface.
const SKY = { m: [.022169, .023789, .020245], f: [.019473, .026937, .031851] }; // as DAY, each face's own, against the wall's light
export function cutHair(f, sex) {
  const T = (x, y) => [1, x, y, x * x, x * y, y * y], seen = [];
  for (let y = 3; y < H * .8; y += 4) for (let x = 3; x < W - 3; x += 4) {
    const i = (y * W + x) * 3;
    seen.push({ x: x / W * 2 - 1, y: y / H * 2 - 1, v: [f[i], f[i + 1], f[i + 2]], purple: (Math.min(f[i], f[i + 2]) - f[i + 1]) / (f[i + 1] + .01) });
  }
  const usual = median(seen.filter(p => p.y < -.75 || Math.abs(p.x) > .92 && p.y < .1).map(p => p.purple)), plain = seen.filter(p => p.purple > usual * .8 && p.purple < usual * 1.25);
  const surface = [0, 1, 2].map(c => {
    let k, trust = plain.map(() => 1);
    for (let round = 0; round < 4; round++) {
      const m = Array.from({ length: 6 }, () => new Float64Array(7));
      plain.forEach((p, n) => { const t = T(p.x, p.y); for (let i = 0; i < 6; i++) { m[i][6] += trust[n] * t[i] * p.v[c]; for (let j = 0; j < 6; j++) m[i][j] += trust[n] * t[i] * t[j]; } });
      k = solve(m);
      trust = plain.map(p => 1 / (1 + ((T(p.x, p.y).reduce((s, t, i) => s + t * k[i], 0) - p.v[c]) / (.03 * p.v[c] + 1e-4)) ** 2));
    }
    return k;
  });
  const back = new Float32Array(N * 3), a = new Float32Array(N), c = new Float32Array(N * 3);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = (y * W + x) * 3, t = T(x / W * 2 - 1, y / H * 2 - 1);
    for (let k = 0; k < 3; k++) back[i + k] = Math.max(1e-4, t.reduce((s, u, n) => s + u * surface[k][n], 0));
    const wall = (Math.min(f[i], f[i + 2]) - f[i + 1]) / (Math.min(back[i], back[i + 2]) - back[i + 1]);
    a[i / 3] = f[i + 1] > back[i + 1] * 1.6 ? 1 : 1 - clamp((wall - .03) / .9);
  }
  // What isn't joined to the wall is inside the person: lips and other pink skin, not a hole.
  const open = new Uint8Array(N), todo = [];
  for (let i = 0; i < W; i++) todo.push(i);
  for (let y = 0; y < H; y++) todo.push(y * W, y * W + W - 1);
  while (todo.length) { const j = todo.pop(); if (!open[j] && a[j] <= .45) { open[j] = 1; around(j, q => todo.push(q)); } }
  const strands = grow(open, 7);
  for (let j = 0; j < N; j++) {
    if (!strands[j] && a[j] > .12 || a[j] > .97) a[j] = 1;
    for (let k = 0; k < 3; k++) c[j * 3 + k] = Math.max(0, f[j * 3 + k] - (1 - a[j]) * back[j * 3 + k]);
  }
  const middle = back[(Math.floor(H * .2) * W + Math.floor(W * .5)) * 3 + 1];
  return { a, c, thin: true, white: SKY[sex].map(v => v / middle) };
}
// Six equations; the seventh column is what they come to.
function solve(m) {
  for (let i = 0; i < 6; i++) {
    let p = i;
    for (let r = i; r < 6; r++) if (Math.abs(m[r][i]) > Math.abs(m[p][i])) p = r;
    [m[i], m[p]] = [m[p], m[i]];
    for (let r = 0; r < 6; r++) if (r !== i) { const u = m[r][i] / m[i][i]; for (let j = i; j < 7; j++) m[r][j] -= u * m[i][j]; }
  }
  return m.map((r, i) => r[6] / r[i]);
}

// The backdrop of the sheets, red, green and blue: 1, y, yy, yyy, yyyy, x, xy, … xxxx, from -1 to 1 across the tile.
const BACKDROP = [
  [118.2, -40.5, -45.3, 9.1, 13.9, .2, -.6, 2.1, 2.6, -49, 8.2, 30.7, -.6, .1, 17.3],
  [105.3, -34, -36, 6.3, 9.9, -.1, 0, 3.3, 3.7, -42.9, 6.5, 24.9, -.6, -1, 16.3],
  [141.8, -36.8, -45, .4, 5.2, 1.1, -1.1, 3.2, 4.8, -50.4, 10.4, 32.9, -1.7, .2, 17],
];
function backdrop(x, y) {
  const u = (x + .5) / TILE.w * 2 - 1, v = (y + .5) / TILE.h * 2 - 1, t = [];
  for (let i = 0; i <= 4; i++) for (let j = 0; i + j <= 4; j++) t.push(u ** i * v ** j);
  return BACKDROP.map(k => k.reduce((s, q, i) => s + q * t[i], 0));
}

// Bright parts bend towards white rather than being cut off, dark ones stay dark.
const film = x => { x = Math.max(0, x); return x * (2.51 * x + .03) / (x * (2.43 * x + .59) + .14); };

// The tile, from the part of the frame it shows: red, green, blue, and how much of each point isn't wall (255: none of it).
export function tile(cut, at) {
  const { w, h } = TILE, sx = at.w / w, sy = at.h / h, points = w * h, px = new Float32Array(points * 3), cover = new Float32Array(points), shade = new Float32Array(points).fill(1), out = new Uint8ClampedArray(points * 4);
  const wallNear = (x, y) => [[-4, 0], [5, 0], [0, -4], [0, 5], [-3, -3], [4, -3], [-3, 4], [4, 4]].some(([p, q]) => { const u = Math.round(x) + p, v = Math.round(y) + q; return u >= 0 && v >= 0 && u < W && v < H && cut.a[v * W + u] < .5; });
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const x0 = at.x + x * sx, y0 = Math.min(H - sy, at.y + y * sy), x1 = x0 + sx, y1 = y0 + sy, j = y * w + x, c = [0, 0, 0];
    let t = 0, a = 0, d = 0;
    for (let v = Math.floor(y0); v < y1; v++) for (let u = Math.floor(x0); u < x1; u++) {
      const k = (Math.min(x1, u + 1) - Math.max(x0, u)) * (Math.min(y1, v + 1) - Math.max(y0, v)), i = clamp(v, 0, H - 1) * W + clamp(u, 0, W - 1);
      if (k <= 0) continue;
      t += k; a += k * cut.a[i];
      if (cut.shade) d += k * cut.shade[i];
      for (let n = 0; n < 3; n++) c[n] += k * cut.c[i * 3 + n];
    }
    a /= t; cover[j] = a;
    if (cut.shade) shade[j] = .7 + .3 * d / t; // a light shadow on the floor
    const v = c.map((z, i) => z / t / Math.max(.04, a) * cut.white[i]);
    // Thin hair lets the wall's purple through.
    if (cut.thin && (a < .995 || wallNear(x0, y0))) {
      const purple = v[2] > v[1] * .9 && v[0] > v[1] * 1.12;
      v[2] = Math.min(v[2], v[1] * (purple ? .74 : 2.2));
      v[0] = Math.min(v[0], v[1] * (purple ? 1.22 : 1.9));
    }
    const l = .25 * v[0] + .65 * v[1] + .1 * v[2];
    for (let i = 0; i < 3; i++) px[j * 3 + i] = 255 * Math.min(1, film(l + (v[i] - l) * 1.06)) ** (1 / 2.2);
  }
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const j = y * w + x, a = cover[j], b = backdrop(x, y), inside = a > .98 && x && y && x < w - 1 && y < h - 1;
    for (let i = 0; i < 3; i++) {
      let p = px[j * 3 + i];
      if (inside) p += .3 * (p - (px[j * 3 + i - 3] + px[j * 3 + i + 3] + px[(j - w) * 3 + i] + px[(j + w) * 3 + i]) / 4); // a little sharper
      out[j * 4 + i] = clamp(p, 0, 255) * a + b[i] * shade[j] * (1 - a) + (((x * 7 + y * 13 + i * 5) % 8) / 8 - .44) * .9; // no bands in the backdrop
    }
    out[j * 4 + 3] = 255 * (1 - shade[j] * (1 - a));
  }
  return out;
}
