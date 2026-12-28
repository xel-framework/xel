/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
'use strict';

const stage = document.getElementById('stage');
const res = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'xel_wheel';
const post = (name, data = {}) => fetch(`https://${res}/${name}`, { method: 'POST', body: JSON.stringify(data) }).catch(() => {});
const el = (cls, text, style) => {
  const e = document.createElement(cls === 'half' ? 'section' : 'div');
  e.className = cls;
  if (text !== undefined) e.textContent = text;
  if (style) for (const [k, v] of Object.entries(style)) e.style[k] = typeof v === 'number' ? `${v}px` : v;
  return e;
};
const drawing = (name) => (itemArt(name) ? art(itemArt(name)) : icon(itemIcon(name)));

// The eight places of the game's wheel, from the top, clockwise: where their middle is on 1400 x 788.
const PLACES = [[700, 186], [868, 266], [912, 384], [868, 502], [700, 582], [532, 502], [488, 384], [532, 266]];
const HANDS = 2;
// What the game puts where: a gun has a place to itself, two for handguns and two for the others. The rest share one.
const GEAR = 3;
const GUNS = { handguns: [0, 1], longGuns: [6, 4] };
const SHARED = { tools: GEAR, melee: 5, thrown: 7 };
const placeOf = (item) => (['vest', 'rod'].includes(picture(item)) ? GEAR : SHARED[item.weaponKind]);
const KINDS_ON = { food: ['food', 'drink'], care: ['care'], gear: ['gear'], arms: ['weapon'], wear: [], other: ['other'] };
const KIND_ICON = { all: 'bag', food: 'food', care: 'heart', gear: 'tool', arms: 'gun', wear: 'shirt', other: 'parcel' };

let S = { open: false, tab: 1, view: null, text: null, keys: {}, rounds: null };
let place = HANDS; // aimed at on the wheel
let turn = PLACES.map(() => 0); // which of the weapons of a place is in front
let pull = [0, 0]; // where the mouse was moved to, from the middle
let last = null;
let moved = false; // since it opened: until then it stands on what is in the hand
let kind = 'all';
let at = null; // {side, slot} in the grid
let drag = null;

ART.fist = [['#e3a27f', 'M2.6 9.4Q2.4 6.6 5 6l5.6-1.2q3-.6 5 1.2l2.4 2H22v8.6h-4.6l-2.6 2.2q-1 .8-2.4.8H7.2q-3 0-3.6-2.8z'],
  ['#c67d5d', 'M19.4 8H22v8.6h-3.4q1.4-4 .8-8.6zM3.4 14.6q1.4 2 4.4 2h5q2.6 0 4.2-1.6l.4 1.6-2.6 2.2q-1 .8-2.4.8H7.2q-3 0-3.6-2.8z'],
  ['#8d4b38', 'M5.6 10.2h.8v5.4h-.8zM8.4 10.6h.8v5.6h-.8zM11.2 10.6h.8v5.4h-.8z'],
  ['#f0b896', 'M4.4 8.2q4.4-1.8 9 .2 1.8.8 1.4 2.4-.4 1.2-2 .9l-7.6-1.3Q3.4 9.8 4.4 8.2z']];
const picture = (item) => itemArt(item.name) || itemIcon(item.name);
function weapons() {
  const out = PLACES.map(() => []);
  for (const item of S.view?.player.items ?? []) {
    const two = GUNS[item.weaponKind];
    if (two) {
      // A revolver at the top, a pistol beside it, unless that one is taken. A third, from before there was a limit, waits behind.
      const first = item.weaponKind === 'handguns' && picture(item) !== 'revolver' ? 1 : 0;
      out[[two[first], two[1 - first]].find((p) => !out[p].length) ?? two[1]].push(item);
    } else if (item.usable && placeOf(item) !== undefined) out[placeOf(item)].push(item);
  }
  return out;
}
// The line the places stand on. It isn't seen through them, so it is drawn from one to the next.
const RING = (() => {
  let d = '';
  let drawn = false;
  for (let a = 0; a <= 720; a++) {
    const x = 700 + 202 * Math.sin((a * Math.PI) / 360);
    const y = 384 - 202 * Math.cos((a * Math.PI) / 360);
    const under = PLACES.some(([px, py]) => Math.abs(x - px) < 69 && Math.abs(y - py) < 44);
    if (!under) d += `${drawn ? 'L' : 'M'}${x.toFixed(1)} ${y.toFixed(1)}`;
    drawn = !under;
  }
  return d;
})();
function ring() {
  const line = shape('svg', { viewBox: '0 0 1400 788', class: 'ring' });
  line.append(shape('path', { d: RING }));
  return line;
}
const front = (list, p) => list[((turn[p] % list.length) + list.length) % list.length];

function aimed() {
  if (S.tab !== 1) return;
  const list = weapons()[place];
  post('aim', { slot: place === HANDS ? 0 : list.length ? front(list, place).slot : null });
}

function wheel() {
  const all = weapons();
  const nodes = [ring()];
  let name = S.text.empty;
  let sub = S.text.slots[place];
  const inHand = all.flat().find((item) => item.held);
  PLACES.forEach(([x, y], p) => {
    const item = all[p].length ? front(all[p], p) : null;
    const on = p === place;
    const t = el(`tile${on ? ' on' : ''}`, undefined, { left: x - 69, top: y - 44, width: 138, height: 88 });
    t.style.setProperty('--art', '54px');
    if (p === HANDS ? !inHand : item?.held) t.classList.add('held');
    if (p === HANDS) {
      t.append(art('fist'));
      if (on) { name = S.text.none; sub = inHand ? S.text.away : S.text.hand; }
    } else if (item) {
      t.append(drawing(item.name));
      const left = S.rounds?.[item.weapon];
      if (left) {
        const foot = el('foot', left.clip === undefined ? '' : `${left.clip} `);
        const rest = left.all - (left.clip ?? 0);
        foot.append(Object.assign(document.createElement('i'), { textContent: rest, className: left.all ? '' : 'out' }));
        t.classList.add('foot-on');
        t.append(foot);
      } else if (item.worn) t.append(el('tick', '✓'));
      if (on) {
        name = item.label;
        if (all[p].length > 1) nodes.push(el('of', `${all[p].indexOf(item) + 1} / ${all[p].length}`, { left: x - 70, top: y + 50 }));
      } else if (item.count > 1 && !left) t.append(Object.assign(document.createElement('b'), { textContent: item.count }));
    }
    nodes.push(t);
  });
  const mid = el('name mid', name);
  mid.append(Object.assign(document.createElement('small'), { textContent: sub }));
  return [...nodes, mid];
}

const kilos = (g) => (g / 1000).toLocaleString(document.documentElement.lang || undefined, { maximumFractionDigits: 1 });
// Some slots of the pockets or the bag, side by side. What isn't of the kind asked for fades.
function tiles(side, slots, x, y, w, h, cols) {
  const by = new Map(S.view[side].items.map((item) => [item.slot, item]));
  return slots.map((slot, i) => {
    const item = by.get(slot);
    const on = at?.side === side && at.slot === slot;
    const t = el(`tile${item ? '' : ' none'}${on ? ' on' : ''}${item && kind !== 'all' && kindOf(item) !== kind ? ' faded' : ''}`, undefined,
      { left: x + (i % cols) * (w + GAP), top: y + Math.floor(i / cols) * (h + GAP), width: w, height: h });
    t.style.setProperty('--art', `${Math.min(52, h - 18)}px`);
    t.dataset.side = side;
    t.dataset.slot = slot;
    if (item) {
      t.append(drawing(item.name));
      if (item.drawn || item.worn) t.append(el('tick', '✓'));
      else if (item.count > 1) t.append(Object.assign(document.createElement('b'), { textContent: item.count }));
    }
    return t;
  });
}
const GAP = 8;
const kindOf = (item) => {
  if (item.wear) return 'wear';
  if (item.weaponKind) return 'arms';
  const of = itemKind(item);
  return Object.keys(KINDS_ON).find((k) => KINDS_ON[k].includes(of)) ?? 'other';
};
const upTo = (n, first = 1) => Array.from({ length: n }, (_, i) => first + i);
function gauge(side, x, y, w) {
  const inv = S.view[side];
  const load = el('load', undefined, { left: x, top: y + 25, width: w });
  const fill = document.createElement('div');
  fill.style.width = `${Math.min(100, (inv.weight / Math.max(1, inv.maxWeight)) * 100)}%`;
  load.append(fill);
  return [el('kg', `${kilos(inv.weight)} / ${kilos(inv.maxWeight)} ${S.text.kg}`, { left: x, top: y, width: w }), load];
}

const bagged = () => S.view?.carried && S.view.other;
const itemAt = (spot) => spot && S.view?.[spot.side]?.items.find((item) => item.slot === spot.slot);
function grid() {
  if (!S.view) return [];
  const T = S.text;
  const { player, other } = S.view;
  const bag = bagged() ? other : null;
  // What the wheel's other half shows isn't shown here again.
  const arms = (player.rooms ?? []).find((r) => r.name === 'weapons');
  const inArms = (item) => arms && item.slot >= arms.first && item.slot < arms.first + arms.slots;
  const all = [...player.items.filter((item) => !inArms(item)), ...(bag?.items ?? [])];

  const kinds = el('kinds');
  for (const id of ['all', ...Object.keys(KINDS_ON)]) {
    const count = id === 'all' ? all.length : all.filter((item) => kindOf(item) === id).length;
    if (!count && id !== 'all' && id !== kind) continue;
    const s = Object.assign(document.createElement('span'), { className: id === kind ? 'on' : '' });
    s.append(icon(KIND_ICON[id]), T[id], Object.assign(document.createElement('i'), { textContent: count }));
    s.onclick = () => { kind = id === kind ? 'all' : id; draw(); };
    kinds.append(s);
  }
  const out = [kinds];
  const head = (label, x, y, w, inv, used, most) => {
    const h = el('box', `${label} `, { left: x, top: y });
    if (most) h.append(Object.assign(document.createElement('i'), { textContent: `${used} / ${most}` }));
    out.push(h);
    if (inv) out.push(...gauge(inv, x + w - 190, y - 4, 190));
  };

  // The pockets, few and large; more of them, on a server that has more, get smaller in the same place.
  const [x1, w1, y] = [152, 352, 206];
  const n = player.slots;
  const cols = n <= 6 ? 3 : 5;
  const rows = Math.ceil(n / cols);
  const tall = Math.min(84, Math.floor((player.rooms?.length ? 184 : 400) / rows) - GAP);
  head(T.pockets, x1, y - 38, w1, 'player', player.items.filter((item) => item.slot <= n).length, n);
  out.push(...tiles('player', upTo(n), x1, y, Math.floor((w1 + GAP) / cols) - GAP, tall, cols));

  // On them: what is there, then free places to the end of the row.
  const worn = (player.rooms ?? []).find((r) => r.name === 'wear');
  if (worn) {
    const has = player.items.filter((item) => item.slot >= worn.first && item.slot < worn.first + worn.slots).map((item) => item.slot).sort((a, b) => a - b);
    const free = upTo(worn.slots, worn.first).filter((slot) => !has.includes(slot));
    const cells = Math.min(worn.slots, Math.max(8, Math.ceil((has.length + 1) / 4) * 4));
    const lines = Math.ceil(cells / 4);
    const top = y + rows * (tall + GAP) + 44;
    head(T.on, x1, top - 36, w1);
    out.push(...tiles('player', [...has, ...free].slice(0, cells), x1, top, 82, Math.min(62, Math.floor((590 - top) / lines) - GAP), 4));
  }

  // The bag: most of the room.
  const [x2, w2] = [560, 688];
  if (bag) {
    const wide = bag.slots <= 24 ? 6 : 8;
    const deep = Math.ceil(bag.slots / wide);
    head(T.bag, x2, y - 38, w2, 'other', bag.items.length, bag.slots);
    out.push(...tiles('other', upTo(bag.slots), x2, y, Math.floor((w2 + GAP) / wide) - GAP, Math.min(88, Math.floor(388 / deep) - GAP), wide));
  } else {
    head(T.bag, x2, y - 38, w2);
    const none = el('nobag', undefined, { left: x2, top: y, width: w2, height: 376 });
    none.append(icon('bag'), T.nobag);
    out.push(none);
  }

  const item = itemAt(at);
  if (item) {
    const name = el('name', item.label, { left: x1, top: 622 });
    const more = [`${kilos(item.weight)} ${T.kg}`, item.count > 1 ? `x${item.count}` : '', item.description].filter(Boolean).join(' · ');
    name.append(Object.assign(document.createElement('small'), { textContent: more }));
    const acts = el('acts');
    const add = (label, run) => { const s = Object.assign(document.createElement('span'), { textContent: label }); s.onclick = run; acts.append(s); };
    if (at.side === 'player') {
      if (S.view.drop) add(T.drop, () => post('act', { what: 'drop', slot: item.slot, count: item.count }));
      if (item.usable) add(item.held ? T.away : item.worn ? T.off : item.wear ? T.put : T.use, () => post('act', { what: 'use', slot: item.slot }));
    }
    out.push(name, acts);
  }
  return out;
}

// The button that changes halves, as the game's wheel shows it. The key does it too.
function mouse() {
  const svg = shape('svg', { viewBox: '0 0 24 30', class: 'mouse' });
  svg.append(shape('rect', { x: 2, y: 2, width: 20, height: 26, rx: 9, fill: '#fff', stroke: '#111', 'stroke-width': 1.5 }),
    shape('path', { d: 'M13 2.8h1q7 .8 7.2 8V13H13z', fill: '#e2324a' }),
    shape('path', { d: 'M12 2v11M2.6 13h18.8', stroke: '#111', 'stroke-width': 1.5, fill: 'none' }),
    shape('rect', { x: 10, y: 6, width: 4, height: 6, rx: 2, fill: '#fff', stroke: '#111', 'stroke-width': 1.3 }));
  return svg;
}

// The game behind, as its own wheel leaves it: blurred, two thirds as bright, red a little to the right and the rest to the
// left. The figures were measured on it, for a window 1920 wide; the photo is 320.
const glass = document.getElementById('glass');
const pane = glass.getContext('2d', { alpha: false });
const layer = document.createElement('canvas');
const ink = layer.getContext('2d');
const LIGHT = { '#f00': 0.67, '#0f0': -1.33, '#00f': -1.33 };
let coming = 0;
let parts = '';
async function behind(png) {
  const mine = ++coming;
  const img = new Image();
  img.src = `data:image/png;base64,${png}`;
  try { await img.decode(); } catch { return; }
  if (!S.open || mine !== coming) return;
  const [w, h] = [img.width, img.height];
  if (glass.width !== w || glass.height !== h) for (const c of [glass, layer]) Object.assign(c, { width: w, height: h });
  pane.globalCompositeOperation = 'source-over';
  pane.fillStyle = '#000';
  pane.fillRect(0, 0, w, h);
  pane.globalCompositeOperation = 'lighter';
  for (const [colour, dx] of Object.entries(LIGHT)) {
    ink.globalCompositeOperation = 'source-over';
    ink.filter = `blur(${(14 * w) / 1920}px)`;
    // A little larger than the frame: the blur would darken its edges.
    ink.drawImage(img, -4, -4, w + 8, h + 8);
    ink.filter = 'none';
    ink.globalCompositeOperation = 'multiply';
    ink.fillStyle = colour;
    ink.fillRect(0, 0, w, h);
    pane.globalAlpha = 0.67;
    pane.drawImage(layer, -2 + dx * (w / 320), -1, w + 4, h + 2); // a little larger: no edge without one of the three
  }
  pane.globalAlpha = 1;
  document.body.classList.add('glass');
}

function draw() {
  stage.hidden = !S.open;
  document.body.classList.toggle('open', S.open);
  if (!S.open) document.body.classList.remove('glass');
  if (!S.open) return;
  stage.className = S.tab === 1 ? 'wheel' : 'grid';
  const halves = [S.text.weapons, S.text.items].map((label, i) => {
    const h = el('half', label);
    h.classList.toggle('on', S.tab === i + 1);
    h.onclick = (e) => { e.stopPropagation(); go(i + 1); };
    return h;
  });
  stage.replaceChildren(...halves, mouse(), ...(S.tab === 1 ? wheel() : grid()));
}
function go(tab) {
  S.tab = tab;
  pull = [0, 0];
  post('tab', { tab });
  draw();
  aimed();
}

function fit() { stage.style.transform = `translate(-50%, -50%) scale(${innerHeight / 788})`; }
addEventListener('resize', fit);
fit();

addEventListener('message', ({ data: m }) => {
  if (m.photo) {
    parts = m.first ? m.photo : parts + m.photo;
    if (m.last && S.open) behind(parts);
    return;
  }
  if (m.text) S.text = m.text;
  if (m.keys) S.keys = m.keys;
  if (m.view) {
    S.view = m.view;
    // An empty list comes as {}.
    for (const box of [m.view.player, m.view.other]) if (box) for (const k of ['items', 'rooms']) box[k] = Object.values(box[k] ?? {});
  }
  if ('rounds' in m) S.rounds = m.rounds;
  if (m.open === true) {
    Object.assign(S, { open: true, tab: m.tab ?? 1 });
    place = HANDS; pull = [0, 0]; last = null; kind = 'all'; at = null; drag = null;
    turn = PLACES.map(() => 0);
    moved = false;
  } else if (m.open === false) { S.open = false; drop(); }
  // What came with the opening may be old: the pockets come a moment later, and say what is in the hand now.
  const still = S.open && !moved && (m.open || m.view);
  if (still) {
    place = HANDS;
    weapons().forEach((list, p) => { const i = list.findIndex((item) => item.held); if (i >= 0) { place = p; turn[p] = i; } });
  }
  if (m.switch && S.open) return go(S.tab === 1 ? 2 : 1);
  draw();
  if (still) aimed();
});

// The wheel takes how far the mouse was moved, not where the pointer is: that may be anywhere when it opens.
addEventListener('mousemove', (e) => {
  if (!S.open) return;
  // The first one only says where the pointer was put.
  const by = last ? [e.movementX || e.clientX - last[0], e.movementY || e.clientY - last[1]] : [0, 0];
  last = [e.clientX, e.clientY];
  if (S.tab === 1) {
    pull = [pull[0] + by[0], pull[1] + by[1]];
    const far = Math.hypot(...pull);
    if (far > 120) pull = pull.map((v) => (v / far) * 120);
    if (far < 40) return;
    moved = true;
    const next = Math.round(((Math.atan2(pull[0], -pull[1]) / Math.PI) * 4 + 8)) % 8;
    if (next !== place) { place = next; draw(); aimed(); }
  } else if (drag) {
    if (!drag.el && Math.hypot(e.clientX - drag.x, e.clientY - drag.y) > 6) {
      drag.el = el('lift');
      drag.el.append(drawing(drag.item.name));
      document.body.append(drag.el);
      drag.el.style.position = 'fixed';
    }
    if (drag.el) Object.assign(drag.el.style, { left: `${e.clientX - 30}px`, top: `${e.clientY - 30}px` });
  }
});
function drop() { drag?.el?.remove(); drag = null; }

addEventListener('contextmenu', (e) => e.preventDefault());
addEventListener('mousedown', (e) => {
  if (!S.open) return;
  moved = true;
  if (e.button === 2) return go(S.tab === 1 ? 2 : 1);
  if (S.tab === 1) {
    if (e.target.closest('.half')) return;
    const list = weapons()[place];
    if (list.length > 1) { turn[place] += 1; draw(); aimed(); } else if (e.button === 0) {
      post('take', { slot: place === HANDS ? 0 : list[0]?.slot });
    }
    return;
  }
  const tile = e.target.closest('.tile');
  if (!tile) return;
  at = { side: tile.dataset.side, slot: Number(tile.dataset.slot) };
  const item = itemAt(at);
  if (item && e.button === 0) {
    if (e.detail === 2 && item.usable && at.side === 'player') return post('act', { what: 'use', slot: item.slot });
    drag = { ...at, item, x: e.clientX, y: e.clientY };
  }
  draw();
});
addEventListener('mouseup', (e) => {
  const from = drag;
  const lifted = drag?.el;
  drop();
  if (!lifted) return;
  const tile = document.elementFromPoint(e.clientX, e.clientY)?.closest('.tile');
  if (!tile || (tile.dataset.side === from.side && Number(tile.dataset.slot) === from.slot)) return;
  at = { side: tile.dataset.side, slot: Number(tile.dataset.slot) };
  post('act', { what: 'move', from: from.side, fromSlot: from.slot, to: at.side, toSlot: at.slot, count: from.item.count });
});
