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
const KINDS_ON = { food: ['food', 'drink'], care: ['care'], gear: ['gear'], other: ['other', 'weapon'] };

let S = { open: false, tab: 1, view: null, text: null, keys: {}, rounds: null };
let place = HANDS; // aimed at on the wheel
let turn = PLACES.map(() => 0); // which of the weapons of a place is in front
let pull = [0, 0]; // where the mouse was moved to, from the middle
let last = null;
let kind = 'all';
let at = null; // {side, slot} in the grid
let drag = null;

ICONS.fist = 'M5 8a2 2 0 0 1 4-.6A2 2 0 0 1 12.6 7a2 2 0 0 1 3.5.7A2 2 0 0 1 19 9.5V15a6 6 0 0 1-6 6h-2.5A6.5 6.5 0 0 1 4 14.5V12a2 2 0 0 1 1-1.7zM6 12.2h7.2v2H6z';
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
// The line the places stand on. It isn't seen through them.
function ring() {
  const line = shape('svg', { viewBox: '0 0 1400 788', class: 'ring' });
  const holes = shape('mask', { id: 'holes' });
  holes.append(shape('rect', { width: 1400, height: 788, fill: '#fff' }), ...PLACES.map(([x, y]) => shape('rect', { x: x - 69, y: y - 44, width: 138, height: 88 })));
  line.append(holes, shape('circle', { cx: 700, cy: 384, r: 202, mask: 'url(#holes)' }));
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
      t.append(icon('fist'));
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
      } else if (item.count > 1) t.append(Object.assign(document.createElement('b'), { textContent: item.count }));
    }
    nodes.push(t);
  });
  const mid = el('name mid', name);
  mid.append(Object.assign(document.createElement('small'), { textContent: sub }));
  return [...nodes, mid];
}

const kilos = (g) => (g / 1000).toLocaleString(document.documentElement.lang || undefined, { maximumFractionDigits: 1 });
function box(side, x, y, w, h, cols, size, only) {
  const inv = S.view[side];
  const by = new Map(inv.items.map((item) => [item.slot, item]));
  const slots = only ? inv.items.filter(only).map((item) => item.slot) : Array.from({ length: inv.slots }, (_, i) => i + 1);
  return slots.map((slot, i) => {
    const item = by.get(slot);
    const on = at?.side === side && at.slot === slot;
    const t = el(`tile${item ? '' : ' none'}${on ? ' on' : ''}`, undefined,
      { left: x + (i % cols) * (w + 8), top: y + Math.floor(i / cols) * (h + 8), width: w, height: h });
    t.style.setProperty('--art', `${size}px`);
    t.dataset.side = side;
    t.dataset.slot = slot;
    if (item) {
      t.append(drawing(item.name));
      if (item.drawn || item.worn) t.append(el('tick', '✓'));
      else t.append(Object.assign(document.createElement('b'), { textContent: item.count }));
    }
    return t;
  });
}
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
  const n = (side) => `${S.view[side].items.length} / ${S.view[side].slots}`;
  const kinds = el('kinds');
  for (const [id, label, count] of [['all', T.pockets, n('player')], bagged() ? ['bag', T.bag, n('other')] : null,
    ...Object.keys(KINDS_ON).map((k) => [k, T[k]])].filter(Boolean)) {
    const s = Object.assign(document.createElement('span'), { textContent: label, className: id === kind ? 'on' : '' });
    if (count) s.append(Object.assign(document.createElement('i'), { textContent: count }));
    s.onclick = () => { kind = id; at = null; draw(); };
    kinds.append(s);
  }
  const out = [kinds];
  let foot;
  if (kind === 'bag' && bagged()) {
    // Small enough for the most rows either of them has.
    const cols = { player: Math.max(4, Math.ceil(S.view.player.slots / 6)), other: Math.max(4, Math.ceil(S.view.other.slots / 6)) };
    const w1 = Math.min(101, Math.floor(1160 / (cols.player + cols.other)) - 8);
    const h = Math.round(w1 * 0.64);
    const size = Math.min(40, h - 12);
    const wide = (side) => cols[side] * (w1 + 8) - 8;
    const left = Math.round((1400 - wide('player') - wide('other') - 52) / 2);
    for (const [side, x, label] of [['player', left, T.pockets], ['other', left + wide('player') + 52, T.bag]]) {
      const w = wide(side);
      const head = el('box', `${label} `, { left: x, top: 164 });
      head.append(Object.assign(document.createElement('i'), { textContent: n(side) }));
      out.push(head, ...gauge(side, x + w - 220, 160, 220), ...box(side, x, 202, w1, h, cols[side], size));
    }
    foot = [left, 640];
  } else {
    const only = KINDS_ON[kind] && ((item) => KINDS_ON[kind].includes(itemKind(item)));
    const rows = only ? 5 : Math.max(5, Math.ceil(S.view.player.slots / 6));
    const h = Math.min(77, Math.floor(425 / rows) - 8);
    out.push(...box('player', 320, 168, 120, h, 6, Math.min(46, h - 14), only), ...gauge('player', 830, 606, 250));
    foot = [320, 603];
  }
  const item = itemAt(at);
  if (item) {
    const name = el('name', item.label, { left: foot[0], top: foot[1] });
    name.append(Object.assign(document.createElement('small'), { textContent: `${kilos(item.weight)} ${T.kg}${item.count > 1 ? ` · ${item.count}` : ''}` }));
    const acts = el('acts');
    const add = (label, run) => { const s = Object.assign(document.createElement('span'), { textContent: label }); s.onclick = run; acts.append(s); };
    if (at.side === 'player') {
      if (S.view.drop) add(T.drop, () => post('act', { what: 'drop', slot: item.slot, count: item.count }));
      if (item.usable) add(item.held ? T.away : T.use, () => post('act', { what: 'use', slot: item.slot }));
    }
    out.push(name, acts);
  }
  return out;
}

function draw() {
  stage.hidden = !S.open;
  document.body.classList.toggle('open', S.open);
  if (!S.open) return;
  stage.className = S.tab === 1 ? 'wheel' : 'grid';
  const halves = [S.text.weapons, S.text.items].map((label, i) => {
    const h = el('half', label);
    h.classList.toggle('on', S.tab === i + 1);
    h.onclick = (e) => { e.stopPropagation(); go(i + 1); };
    return h;
  });
  stage.replaceChildren(...halves, el('key big', String(S.keys.switch ?? '')), ...(S.tab === 1 ? wheel() : grid()));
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
  if (m.text) S.text = m.text;
  if (m.keys) S.keys = m.keys;
  if (m.view) S.view = m.view;
  if ('rounds' in m) S.rounds = m.rounds;
  if (m.open === true) {
    Object.assign(S, { open: true, tab: m.tab ?? 1 });
    place = HANDS; pull = [0, 0]; last = null; kind = 'all'; at = null; drag = null;
    turn = PLACES.map(() => 0);
    const all = weapons();
    all.forEach((list, p) => { const i = list.findIndex((item) => item.held); if (i >= 0) { place = p; turn[p] = i; } });
  } else if (m.open === false) { S.open = false; drop(); }
  if (m.switch && S.open) return go(S.tab === 1 ? 2 : 1);
  draw();
  if (S.open && m.open) aimed();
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
  if (S.tab === 1) {
    if (e.target.closest('.half')) return;
    const list = weapons()[place];
    if (list.length > 1) { turn[place] += e.button === 2 ? -1 : 1; draw(); aimed(); } else if (e.button === 0) {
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
