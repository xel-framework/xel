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
const drawing = (name) => OwnPictures.draw(name, () => itemShot(name) ?? (itemArt(name) ? art(itemArt(name)) : icon(itemIcon(name))));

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
let amount = 0; // of the thing chosen, for what is done with it; 0: all of it
let asking = ''; // 'give': to whom; 'destroy': whether they mean it
let scrolled = {}; // how far down each side is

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
      // As they come. A third, from before there was a limit, waits behind.
      out[two.find((p) => !out[p].length) ?? two[1]].push(item);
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

// What is in the magazine, then the rest.
function shots(on, left) {
  const rest = left.all - (left.clip ?? 0);
  on.append(left.clip === undefined ? '' : `${left.clip} `, Object.assign(document.createElement('i'), { textContent: rest, className: left.all ? '' : 'out' }));
  return on;
}

function wheel() {
  const all = weapons();
  const nodes = [ring()];
  let name = S.text.empty;
  let sub = S.text.slots[place];
  let held = false;
  const inHand = all.flat().find((item) => item.held);
  PLACES.forEach(([x, y], p) => {
    const item = all[p].length ? front(all[p], p) : null;
    const on = p === place;
    const t = el(`tile${on ? ' on' : ''}`, undefined, { left: x - 69, top: y - 44, width: 138, height: 88 });
    t.style.setProperty('--art', '54px');
    t.style.setProperty('--w', '138px');
    const ready = p === HANDS ? !inHand : item?.held;
    if (ready) t.classList.add('held');
    if (on && ready) held = true;
    if (p === HANDS) {
      t.append(art('fist'));
      if (on) { name = S.text.none; sub = inHand ? S.text.away : S.text.hand; }
    } else if (item) {
      t.append(drawing(item.name));
      if (item.weaponKind === 'handguns') t.classList.add('hand');
      const left = S.rounds?.[item.weapon];
      if (left) {
        t.classList.add('foot-on');
        t.append(shots(el('foot'), left));
      } else if (item.worn) t.append(el('tick', '✓'));
      if (on) {
        name = Object.values(S.stats?.[item.name] ?? [])[0] ?? item.label;
        if (all[p].length > 1) nodes.push(el('of', `${all[p].indexOf(item) + 1} / ${all[p].length}`, { left: x - 70, top: y + 50 }));
      } else if (item.count > 1 && !left) t.append(Object.assign(document.createElement('b'), { textContent: item.count }));
    }
    nodes.push(t);
  });
  const mid = el(`name mid${held ? ' ready' : ''}`, name);
  mid.append(Object.assign(document.createElement('small'), { textContent: sub }));
  const item = all[place].length ? front(all[place], place) : null;
  return [...nodes, mid, ...quick(), ...(item ? card(item) : [])];
}

// The two things at hand, where the game's wheel has its own: something to eat, and something to drink.
const key = (name, x, y) => el('key', name, { left: x, top: y });
const ARROWS = { left: '◀', right: '▶', down: '▼', up: '▲' };
const label = (k) => ARROWS[k] ?? String(k ?? '').toUpperCase();
const handy = (what) => S.view?.player.items.find((item) => item.usable && !item.weapon && !item.wear && itemKind(item) === what);
function quick() {
  return ['food', 'drink'].flatMap((what, i) => {
    const item = handy(what);
    const t = el(`tile foot-on small${item ? '' : ' gone'}`, undefined, { left: 27 + i * 90, top: 652, width: 79, height: 78 });
    t.style.setProperty('--art', '46px');
    t.style.setProperty('--w', '79px');
    const glyph = what === 'drink' ? 'water' : 'food';
    t.append(item ? drawing(item.name) : icon(glyph));
    const foot = el('foot', `${item?.count ?? 0} `);
    const sign = icon(glyph);
    sign.classList.add('sign', what);
    foot.append(sign);
    t.append(foot);
    return S.keys[what] ? [t, key(label(S.keys[what]), 56 + i * 90, 745)] : [t];
  });
}
// The figures of a gun, as the game gives them: out of ten.
function card(item) {
  const out = [];
  const [model, ...stats] = Object.values(S.stats?.[item.name] ?? []);
  if (model) {
    const c = el('card', undefined, { left: 1062, top: 489, width: 314 });
    const top = el('head', model);
    top.append(Object.assign(document.createElement('small'), { textContent: S.text.slots[place] }));
    c.append(top);
    S.text.stats.forEach((of, i) => {
      const line = el('stat', of);
      line.append(Object.assign(document.createElement('i'), { textContent: stats[i].toFixed(1) }));
      const bar = el('bar');
      bar.style.setProperty('--n', stats[i] / 10);
      line.append(bar);
      c.append(line);
    });
    out.push(c);
  }
  if (S.view.drop && S.keys.drop) {
    const let_ = el('letgo', S.text.let);
    let_.append(el('key wide', label(S.keys.drop)));
    out.push(let_);
  }
  return out;
}

const kilos = (g) => (g / 1000).toLocaleString(document.documentElement.lang || undefined, { maximumFractionDigits: 1 });
// Some slots of the pockets or the bag, side by side. What isn't of the kind asked for fades.
function tiles(side, slots, x, y, w, h, cols) {
  const by = new Map(S.view[side].items.map((item) => [item.slot, item]));
  return slots.map((slot, i) => {
    const item = by.get(slot);
    // The weapons and clothes close up when one goes: its free place is then somewhere else, and isn't what was chosen.
    const on = at?.side === side && at.slot === slot && (item || side !== 'player' || !roomOf(slot));
    const t = el(`tile${item ? '' : ' none'}${on ? ' on' : ''}${item && kind !== 'all' && kindOf(item) !== kind ? ' faded' : ''}`, undefined,
      { left: x + (i % cols) * (w + GAP), top: y + Math.floor(i / cols) * (h + GAP), width: w, height: h });
    t.style.setProperty('--art', `${Math.min(52, h - 16)}px`);
    t.style.setProperty('--w', `${w}px`);
    t.dataset.side = side;
    t.dataset.slot = slot;
    if (item) {
      t.append(drawing(item.name));
      const left = side === 'player' && S.rounds?.[item.weapon];
      if (item.held) t.classList.add('held'); // as on the wheel
      if (left && left.clip !== undefined) t.append(shots(document.createElement('b'), left));
      else if (left) t.append(Object.assign(document.createElement('b'), { textContent: left.all }));
      else if (item.drawn || item.worn) t.append(el('tick', '✓'));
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

// Something is open beside them: a boot, a storage, a locker. Only the items then.
const boxed = () => Boolean(S.view?.other && !S.view.carried);
const bagSide = () => (boxed() ? S.view.bag && 'bag' : S.view?.carried && S.view.other && 'other');
const itemAt = (spot) => spot && S.view?.[spot.side]?.items.find((item) => item.slot === spot.slot);
const roomOf = (slot) => S.view.player.rooms.find((r) => slot >= r.first && slot < r.first + r.slots)?.name;
const many = (item) => (amount ? Math.min(amount, item.count) : item.count);
const act = (what, data) => { post('act', { what, ...data }); amount = 0; asking = ''; };
// To the other side: into what is open; out of it into the bag first, and what is worn or carried onto them.
function across(side, item) {
  const onThem = item.wear || item.weaponKind || !bagSide();
  const to = side === 'player' ? (boxed() ? 'other' : bagSide()) : boxed() && side === 'other' && !onThem ? 'bag' : boxed() && side === 'bag' ? 'other' : 'player';
  if (to) act('move', { from: side, fromSlot: item.slot, to, toSlot: 0, count: many(item) });
}

function grid() {
  if (!S.view) return [];
  const T = S.text;
  const { player } = S.view;
  const box = boxed();
  const side = bagSide();
  const bag = side && S.view[side];
  const all = [...player.items, ...(bag?.items ?? []), ...(box ? S.view.other.items : [])];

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
  const TOP = 206;
  const LOW = 590;
  // Anywhere in a column is a place to let something go.
  const column = (of, x, w) => { const z = el('zone', undefined, { left: x - 14, top: TOP - 48, width: w + 28, height: LOW - TOP + 58 }); z.dataset.side = of; z.dataset.slot = 0; out.push(z); };
  const head = (label, x, y, w, inv, used, most) => {
    const h = el('box', `${label} `, { left: x, top: y, maxWidth: w });
    if (most) h.append(Object.assign(document.createElement('i'), { textContent: `${used} / ${most}` }));
    out.push(h);
    if (inv) out.push(...gauge(inv, x + w - 130, y - 4, 130));
  };

  // Many things: they go on further down.
  const pane = (of, x, y, w, h) => {
    const p = el('scroll', undefined, { left: x - 4, top: y - 4, width: w + 16, height: h + 8 });
    p.dataset.of = of;
    p.onscroll = () => { scrolled[of] = p.scrollTop; };
    out.push(p);
    return p;
  };

  const [x1, w1] = box && bag ? [70, 324] : [152, 352];
  const [x2, w2] = box ? [440, 390] : [560, 688];
  const [x3, w3] = bag ? [876, 454] : [560, 688];

  // On them, under the pockets: the weapons they carry, then what they wear and the bag. What is there comes first, then free places to
  // the end of the row.
  const names = { weapons: T.arms, wear: T.on };
  const mine = Object.keys(names).flatMap((name) => player.rooms.filter((r) => r.name === name)).map((r, _, both) => {
    const has = player.items.map((item) => item.slot).filter((slot) => roomOf(slot) === r.name).sort((a, b) => a - b);
    const free = upTo(r.slots, r.first).filter((slot) => !has.includes(slot));
    const lines = Math.max(both.length > 1 ? 1 : 2, Math.ceil(has.length / 4));
    return { label: names[r.name], slots: [...has, ...free].slice(0, lines * 4), lines };
  });
  const under = mine.reduce((sum, r) => sum + r.lines, 0);

  // The pockets, few and large; more of them, on a server that has more, get smaller in the same place.
  column('player', x1, w1);
  const n = player.slots;
  const cols = n <= 6 ? 3 : 5;
  const rows = Math.ceil(n / cols);
  const tall = Math.min(box || under > 2 ? 66 : 84, Math.floor((mine.length ? 184 : 400) / rows) - GAP);
  head(T.pockets, x1, TOP - 38, w1, 'player', player.items.filter((item) => item.slot <= n).length, n);
  out.push(...tiles('player', upTo(n), x1, TOP, Math.floor((w1 + GAP) / cols) - GAP, tall, cols));

  if (mine.length) {
    const HEAD = 40;
    const LEAST = 46;
    const from = TOP + rows * (tall + GAP);
    const each = Math.min(62, Math.floor((LOW + GAP - from - mine.length * HEAD) / under) - GAP);
    const more = each < LEAST && pane('player', x1, from, w1, LOW - from);
    const x = more ? 4 : x1;
    let y = more ? 4 : from;
    for (const { label, slots, lines } of mine) {
      const made = [el('box', label, { left: x, top: y + HEAD - 34, maxWidth: w1 }),
        ...tiles('player', slots, x, y + HEAD, Math.floor((w1 + GAP) / 4) - GAP, Math.max(LEAST, each), 4)];
      if (more) more.append(...made); else out.push(...made);
      y += HEAD + lines * (Math.max(LEAST, each) + GAP);
    }
  }

  // Many places: as many as fit, and the rest further down.
  const room = (of, label, x, w, across_) => {
    const inv = S.view[of];
    const lines = Math.ceil(inv.slots / across_);
    const h = Math.max(54, Math.min(88, Math.floor((LOW + GAP - TOP) / lines) - GAP));
    column(of, x, w);
    head(label, x, TOP - 38, w, of, inv.items.length, inv.slots);
    const wide = Math.floor((w + GAP) / across_) - GAP;
    if (lines * (h + GAP) - GAP <= LOW - TOP) return out.push(...tiles(of, upTo(inv.slots), x, TOP, wide, h, across_));
    pane(of, x, TOP, w, LOW - TOP).append(...tiles(of, upTo(inv.slots), 4, 4, wide, h, across_));
  };
  if (bag) room(side, T.bag, x2, w2, box ? 4 : bag.slots <= 24 ? 6 : 8);
  else if (!box) {
    head(T.bag, x2, TOP - 38, w2);
    const none = el('nobag', undefined, { left: x2, top: TOP, width: w2, height: 376 });
    none.append(icon('bag'), T.nobag);
    out.push(none);
  }
  if (box) room('other', S.view.other.label, x3, w3, bag ? 5 : 7);

  const item = itemAt(at);
  if (item) {
    const name = el('name', item.label, { left: x1, top: 622, maxWidth: 560 });
    const more = [`${kilos(item.weight)} ${T.kg}`, item.count > 1 ? `x${item.count}` : '', item.description].filter(Boolean).join(' · ');
    name.append(Object.assign(document.createElement('small'), { textContent: more }));
    // With something to throw in the hand, the game writes how to let go of it down there.
    const acts = el(player.items.some((i) => i.held && i.weaponKind === 'thrown') ? 'acts higher' : 'acts');
    const add = (label, run, cls = '') => { const s = Object.assign(document.createElement('span'), { textContent: label, className: cls }); s.onclick = run; acts.append(s); };
    const set = (by) => () => { amount = Math.max(1, Math.min(item.count, many(item) + by)); draw(); };
    if (item.count > 1) { add('−', set(-1), 'step'); add(String(many(item)), () => { amount = 0; draw(); }, 'step'); add('+', set(1), 'step'); }
    const near = S.view.nearby;
    if (asking === 'give') near.forEach((who) => add(who.name, () => act('give', { slot: item.slot, count: many(item), to: who.id })));
    else {
      if (at.side !== 'player' || box || side) add(at.side === 'player' || (box && at.side === 'bag') ? T.store : T.take, () => across(at.side, item));
      if (at.side === 'player') {
        if (item.usable) add(item.held ? T.away : item.worn ? T.off : item.wear ? T.put : T.use, () => act('use', { slot: item.slot }));
        if (near.length) add(T.give, () => { asking = 'give'; draw(); });
        if (S.view.drop) add(T.drop, () => act('drop', { slot: item.slot, count: many(item) }));
        else add(asking === 'destroy' ? T.sure : T.destroy, () => { if (asking === 'destroy') act('destroy', { slot: item.slot, count: many(item) }); else { asking = 'destroy'; draw(); } });
      }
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

function draw() {
  stage.hidden = !S.open;
  document.body.classList.toggle('open', S.open);
  document.body.classList.toggle('glass', S.glass);
  if (!S.open) return;
  if (boxed()) S.tab = 2;
  fit();
  stage.className = S.tab === 1 ? 'wheel' : boxed() ? 'grid boxed' : 'grid';
  const halves = [S.text.weapons, S.text.items].map((label, i) => {
    const h = el('half', label);
    h.classList.toggle('on', S.tab === i + 1);
    h.onclick = (e) => { e.stopPropagation(); go(i + 1); };
    return h;
  });
  if (boxed()) stage.replaceChildren(el('title', S.view.other.label), ...grid());
  else stage.replaceChildren(...halves, S.pad ? key(label(S.keys.switch), 687, 40) : mouse(), ...(S.tab === 1 ? wheel() : grid()));
  for (const down of stage.querySelectorAll('.scroll')) down.scrollTop = scrolled[down.dataset.of] ?? 0;
}
function go(tab) {
  S.tab = tab;
  pull = [0, 0];
  post('tab', { tab });
  draw();
  aimed();
}

// The wheel is as high as the window, like the game's. The grid is wide: in a narrow window it is made smaller, so that both its ends are there.
function fit() { stage.style.transform = `translate(-50%, -50%) scale(${Math.min(innerHeight / 788, S.tab === 2 ? innerWidth / 1360 : Infinity)})`; }
addEventListener('resize', fit);
fit();

let note = null;
let told = ''; // the parts of what is open, until the last one
let chosen; // the name of what stood where they chose
addEventListener('message', ({ data: m }) => {
  if (m.notice) {
    note?.remove();
    note = el('notice', m.notice);
    note.dataset.kind = m.kind ?? '';
    document.body.append(note);
    setTimeout((one) => one.remove(), 3500, note);
    return;
  }
  if (m.text) S.text = m.text;
  if (m.keys) Object.assign(S, { keys: m.keys, pad: m.pad === true });
  if (m.stats) S.stats = m.stats;
  if (m.pictures && m.pictures !== S.pictures) {
    if (S.pictures) OwnPictures.reset();
    S.pictures = m.pictures;
  }
  if ('glass' in m) S.glass = m.glass;
  if (m.view) {
    told = m.first ? m.view : told + m.view;
    if (!m.last) return;
    S.view = JSON.parse(told);
    // An empty list comes as {}.
    if (S.view) S.view.nearby = Object.values(S.view.nearby ?? {});
    for (const box of [S.view?.player, S.view?.other, S.view?.bag]) if (box) for (const k of ['items', 'rooms']) box[k] = Object.values(box[k] ?? {});
    if (itemAt(at)?.name !== chosen) { amount = 0; asking = ''; }
    chosen = itemAt(at)?.name;
  }
  if ('rounds' in m) S.rounds = m.rounds;
  if (m.open === true) {
    Object.assign(S, { open: true, tab: m.tab ?? 1 });
    place = HANDS; pull = [0, 0]; last = null; at = null; drag = null; amount = 0; asking = ''; scrolled = {};
    kind = boxed() && S.view.other.only === 'weapons' ? 'arms' : 'all';
    turn = PLACES.map(() => 0);
    moved = false;
  } else if (m.open === false) { S.open = false; drop(); note?.remove(); }
  // What came with the opening may be old: the pockets come a moment later, and say what is in the hand now.
  const still = S.open && !moved && (m.open || m.view);
  if (still) {
    place = HANDS;
    weapons().forEach((list, p) => { const i = list.findIndex((item) => item.held); if (i >= 0) { place = p; turn[p] = i; } });
  }
  if ('place' in m && S.open && S.tab === 1) {
    moved = true;
    place = m.place;
    draw();
    return aimed();
  }
  if (m.pressed && S.open && S.tab === 1) {
    const item = m.pressed === 'drop' ? front(weapons()[place], place) : handy(m.pressed);
    if (item) act(m.pressed === 'drop' ? 'drop' : 'use', { slot: item.slot, count: item.count });
    return;
  }
  if (m.switch && S.open && !boxed()) return go(S.tab === 1 ? 2 : 1);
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
  if (e.button === 2 && !boxed()) return go(S.tab === 1 ? 2 : 1);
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
  const spot = { side: tile.dataset.side, slot: Number(tile.dataset.slot) };
  if (at?.side !== spot.side || at.slot !== spot.slot) { amount = 0; asking = ''; }
  at = spot;
  const item = itemAt(at);
  chosen = item?.name;
  if (item && boxed() && (e.button === 2 || e.detail === 2)) return across(at.side, item);
  if (item && e.button === 0) {
    if (e.detail === 2) return at.side === 'player' && item.usable ? act('use', { slot: item.slot }) : across(at.side, item);
    drag = { ...at, item, count: many(item), x: e.clientX, y: e.clientY };
  }
  draw();
});
// How many of it, with the wheel of the mouse over what was chosen.
addEventListener('wheel', (e) => {
  const item = S.open && S.tab === 2 && itemAt(at);
  const on = e.target.closest('.tile');
  if (!item || item.count < 2 || !on?.classList.contains('on')) return;
  e.preventDefault();
  amount = Math.max(1, Math.min(item.count, many(item) + (e.deltaY < 0 ? 1 : -1)));
  draw();
}, { passive: false });
addEventListener('mouseup', (e) => {
  const from = drag;
  const lifted = drag?.el;
  drop();
  if (!lifted) return;
  const there = document.elementsFromPoint(e.clientX, e.clientY).find((x) => x.matches('.tile, .zone'));
  if (!there) return;
  const to = there.dataset.side;
  let slot = Number(there.dataset.slot);
  // From the pockets to the weapons or the clothes, or back: each has its own places, and there is nothing to ask.
  if (to === from.side && (slot === from.slot || !slot || (to === 'player' && roomOf(slot) !== roomOf(from.slot)))) return;
  // What is worn or carried has its own places on them: found by the server, wherever it is let go.
  if (to === 'player' && to !== from.side && (from.item.wear || from.item.weaponKind || slot > S.view.player.slots)) slot = 0;
  at = slot ? { side: to, slot } : null;
  act('move', { from: from.side, fromSlot: from.slot, to, toSlot: slot, count: from.count });
});
