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
let last = null;
let moved = false; // since it opened: until then it stands on what is in the hand
let kind = 'all';
let at = null; // {side, slot} in the grid
let drag = null;
let amount = 0; // of the thing chosen, for what is done with it; 0: all of it
let asking = ''; // 'give': to whom; 'destroy': whether they mean it
let scrolled = {}; // how far down each side is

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
      t.append(el('fist'));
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
const kindOf = (item) => {
  if (item.wear) return 'wear';
  if (item.weaponKind) return 'arms';
  const of = itemKind(item);
  return Object.keys(KINDS_ON).find((k) => KINDS_ON[k].includes(of)) ?? 'other';
};
const upTo = (n, first = 1) => Array.from({ length: n }, (_, i) => first + i);

// Something is open beside them: a boot, a storage, a locker. Only the items then.
const boxed = () => Boolean(S.view?.other && !S.view.carried);
const bagSide = () => (boxed() ? S.view.bag && 'bag' : S.view?.carried && S.view.other && 'other');
const itemAt = (spot) => spot && S.view?.[spot.side]?.items.find((item) => item.slot === spot.slot);
const roomOf = (side, slot) => S.view[side].rooms.find((r) => slot >= r.first && slot < r.first + r.slots)?.name;
const many = (item) => (amount ? Math.min(amount, item.count) : item.count);
const act = (what, data) => { post('act', { what, ...data }); amount = 0; asking = ''; };
// To the other side: into what is open; out of it into the bag first, and what is worn or carried onto them.
function across(side, item) {
  const onThem = item.wear || item.weaponKind || !bagSide();
  const to = side === 'player' ? (boxed() ? 'other' : bagSide()) : boxed() && side === 'other' && !onThem ? 'bag' : boxed() && side === 'bag' ? 'other' : 'player';
  if (to) act('move', { from: side, fromSlot: item.slot, to, toSlot: 0, count: many(item) });
}

// The grid is drawn on 1920 x 1080. What they have on them is a column of two cells, as large as the wheel's; what they look into has the rest.
const GAP = 10;
const CELL = [188, 118];
const BAND = 42;
const HEAD = BAND + 8; // from a band to its cells
const APART = 18; // from cells to the next band
const LEFT = 57;
const RIGHT = 1863;
const TOP = 222;
const LOW = 858; // where the cells of the bag end
const FLOOR = 1018; // and those of the column
const COLUMN = 2 * CELL[0] + GAP;
const rowsHigh = (rows, h) => rows * (h + GAP) - GAP;

const spotted = (cls, side, zone, style) => { const z = el(cls, undefined, style); Object.assign(z.dataset, { side, zone, slot: 0 }); return z; };
// The dark band over each place: how many things there are, and what they weigh.
function band(label, side, zone, used, most, weighed) {
  const b = spotted('band', side, zone);
  b.append(el('what', label));
  if (used !== undefined) b.append(el(most && used >= most ? 'many full' : 'many', most ? `${used} / ${most}` : used));
  if (weighed) {
    const { weight, maxWeight } = S.view[side];
    const load = weight / Math.max(1, maxWeight);
    b.append(el('kg', `${kilos(weight)} / ${kilos(maxWeight)} ${S.text.kg}`));
    b.style.setProperty('--n', Math.min(1, load));
    if (load >= 1) b.classList.add('full');
  }
  return b;
}
// Some places of the pockets or the bag, as cells of the wheel. What isn't of the kind asked for fades.
function cells(side, slots, w, h) {
  const by = new Map(S.view[side].items.map((item) => [item.slot, item]));
  const foot = Math.round(Math.max(24, h * 0.25));
  return slots.map((slot) => {
    const item = by.get(slot);
    // The weapons and clothes close up when one goes: its free place is then somewhere else, and isn't what was chosen.
    const on = at?.side === side && at.slot === slot && (item || !roomOf(side, slot));
    const t = el(`tile${item ? '' : ' none'}${on ? ' on' : ''}${item && kind !== 'all' && kindOf(item) !== kind ? ' faded' : ''}`, undefined, { width: w, height: h });
    Object.assign(t.dataset, { side, slot });
    if (!item) return t;
    t.append(drawing(item.name));
    if (item.held) t.classList.add('held'); // as on the wheel
    if (drag?.el && drag.side === side && drag.slot === slot) t.classList.add('source');
    const left = side === 'player' && S.rounds?.[item.weapon];
    if (left && left.clip !== undefined) t.append(shots(el('foot'), left));
    else if (left || item.count > 1) t.append(el('foot', left ? left.all : item.count));
    const banded = t.lastChild.className === 'foot';
    if (banded) t.classList.add('foot-on');
    if (!left && (item.drawn || item.worn)) t.append(el('tick', '✓'));
    for (const [k, v] of Object.entries({ '--w': w, '--foot': foot, '--art': Math.round((banded ? h - foot : h) * 0.74) })) t.style.setProperty(k, `${v}px`);
    return t;
  });
}
// Rows of cells, with bands between them or not. What there is no room for is further down: a bar beside it says so, with cells that
// fade at the edge, or the bands, which never leave.
function field(key, nodes, x, y, w, high, tall) {
  const more = tall > high;
  const banded = nodes[0]?.classList.contains('band');
  const bands = nodes.filter((n) => n.classList.contains('band'));
  const p = el(`field${more ? ' scroll' : ''}${more ? (bands.length ? ' bands' : ' fading') : ''}${banded ? ' banded' : ''}`, undefined,
    { left: x - 7, top: banded ? y : y - 7, width: w + (more ? 24 : 14), height: Math.min(high, tall) + (banded ? 7 : 14) });
  p.dataset.of = key;
  if (more) bands.forEach((b, i) => { b.style.bottom = `${(bands.length - 1 - i) * HEAD}px`; });
  p.append(...nodes);
  p.onscroll = () => { scrolled[key] = p.scrollTop; edges(p); };
  return p;
}
function edges(p) {
  p.classList.toggle('up', p.scrollTop > 2);
  p.classList.toggle('down', p.scrollTop < p.scrollHeight - p.clientHeight - 2);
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
    s.onclick = () => { kind = id === kind ? 'all' : id; draw(); toKind(); };
    kinds.append(s);
  }
  const out = [kinds];
  // Anywhere over a place is good to let something go. These lie under all the rest.
  const zone = (of, name, x, y, w, h) => out.splice(1, 0, spotted('zone', of, name, { left: x - 7, top: y - 7, width: w + 14, height: h + 14 }));
  const put = (node, x, y, w) => { Object.assign(node.style, { left: `${x}px`, top: `${y}px`, width: `${w}px` }); out.push(node); };

  const inside = (of) => S.view[of].items.filter((item) => !roomOf(of, item.slot)).length;
  // The weapons somebody carries, and what they wear: what is there comes first, then free places to the end of the row.
  const rooms = (of, names, cols, w, h, least = 1) => {
    const on = (name) => S.view[of].items.map((item) => item.slot).filter((slot) => roomOf(of, slot) === name).sort((a, b) => a - b);
    const counted = Object.keys(names).some((name) => on(name).length > cols); // then not all of it is in sight
    return Object.keys(names).flatMap((name) => S.view[of].rooms.filter((r) => r.name === name)).map((r) => {
      const has = on(r.name);
      const free = upTo(r.slots, r.first).filter((slot) => !has.includes(slot));
      const lines = Math.max(least, Math.ceil(has.length / cols));
      return { tall: HEAD + rowsHigh(lines, h), nodes: [band(names[r.name], of, r.name, counted ? has.length : undefined), ...cells(of, [...has, ...free].slice(0, lines * cols), w, h)] };
    });
  };

  // The pockets are few. On a server that has more, they are smaller, and go on further down when even that isn't enough.
  const apart = player.rooms.filter((r) => r.name === 'weapons' || r.name === 'wear').length;
  const slots = upTo(player.slots);
  const most = apart ? rowsHigh(3, CELL[1]) : FLOOR - TOP - HEAD;
  const large = rowsHigh(Math.ceil(slots.length / 2), CELL[1]) <= most;
  const [w, h, cols] = large ? [...CELL, 2] : [122, 86, 3];
  const tall = rowsHigh(Math.ceil(slots.length / cols), h);
  zone('player', 'pockets', LEFT, TOP, COLUMN, HEAD + Math.min(most, tall));
  put(band(T.pockets, 'player', 'pockets', inside('player'), player.slots, true), LEFT, TOP, COLUMN);
  out.push(field('pockets', cells('player', slots, w, h), LEFT, TOP + HEAD, COLUMN, most, tall));
  const mine = rooms('player', { weapons: T.arms, wear: T.on }, 2, ...CELL, apart > 1 ? 1 : 2);
  if (mine.length) {
    const from = TOP + HEAD + Math.min(most, tall) + APART;
    zone('player', 'on', LEFT, from, COLUMN, FLOOR - from);
    out.push(field('player', mine.flatMap((r) => r.nodes), LEFT, from, COLUMN, FLOOR - from, mine.reduce((sum, r) => sum + r.tall + APART, -APART)));
  }

  const container = (of, label, x, wide, across_, high) => {
    const theirs = S.view[of].rooms.length > 0; // somebody's pockets: with them, what they carry and wear
    const tile = theirs ? Math.min(high, 104) : high;
    const each = Math.floor(((wide + GAP) / across_ - GAP) * 100) / 100;
    const places = upTo(S.view[of].slots);
    const on = rooms(of, { weapons: T.arms, wear: T.wear }, across_, each, tile);
    zone(of, 'pockets', x, TOP, wide, LOW - TOP);
    put(band(label, of, 'pockets', inside(of), S.view[of].slots, true), x, TOP, wide);
    out.push(field(of, [...cells(of, places, each, tile), ...on.flatMap((r) => r.nodes)], x, TOP + HEAD, wide, LOW - TOP - HEAD,
      on.reduce((sum, r) => sum + APART + r.tall, rowsHigh(Math.ceil(places.length / across_), tile))));
  };
  const x = LEFT + COLUMN + 40;
  const wide = RIGHT - x;
  const alone = (of) => (S.view[of].slots <= 24 && !S.view[of].rooms.length ? [6, 139] : [7, 116]);
  const name = box && String(S.view.other.label ?? '').split(/\s*:\s/)[0]; // the whole of it is the title
  if (box && bag) {
    const seventh = (wide - 44 - 5 * GAP) / 7;
    const w2 = 3 * seventh + 2 * GAP;
    container(side, T.bag, x, w2, 3, 116);
    container('other', name, x + w2 + 44, wide - w2 - 44, 4, 116);
  } else if (box) container('other', name, x, wide, ...alone('other'));
  else if (bag) container(side, T.bag, x, wide, ...alone(side));
  else {
    put(band(T.bag, 'player', 'none'), x, TOP, wide);
    const none = el('nobag', undefined, { left: x, top: TOP + HEAD, width: wide, height: LOW - TOP - HEAD });
    none.append(icon('bag'), T.nobag);
    out.push(none);
  }

  const item = itemAt(at);
  if (item) {
    const under = el('under', undefined, { left: x, top: 900, width: wide });
    const about = el('name');
    const more = [`${kilos(item.weight)} ${T.kg}`, item.count > 1 ? `x${item.count}` : '', item.description].filter(Boolean).join(' · ');
    about.append(el('label', item.label), Object.assign(document.createElement('small'), { textContent: more }));
    const acts = el('acts');
    const add = (label, run, cls = '') => { const s = Object.assign(document.createElement('span'), { textContent: label, className: cls }); s.onclick = run; acts.append(s); };
    const set = (by) => () => { amount = Math.max(1, Math.min(item.count, many(item) + by)); draw(); };
    if (item.count > 1) { add('−', set(-1), 'step'); add(String(many(item)), () => { amount = 0; draw(); }, 'n'); add('+', set(1), 'step'); }
    const near = S.view.nearby;
    if (asking === 'give') near.forEach((who) => add(who.name, () => act('give', { slot: item.slot, count: many(item), to: who.id })));
    else {
      if (at.side !== 'player' || box || side) add(at.side === 'player' || (box && at.side === 'bag') ? T.store : T.take, () => across(at.side, item));
      if (at.side === 'player') {
        if (item.partoff) add(T.partoff, () => act('partoff'));
        if (item.wear && S.view.wear?.some((of) => of.part === 'clothes')) add(T.fold, () => act('fold'));
        if (item.usable) add(item.held ? T.away : item.worn ? T.off : item.wear ? T.put : T.use, () => act('use', { slot: item.slot }));
        if (near.length) add(T.give, () => { asking = 'give'; draw(); });
        if (S.view.drop) add(T.drop, () => act('drop', { slot: item.slot, count: many(item) }));
        else add(asking === 'destroy' ? T.sure : T.destroy, () => { if (asking === 'destroy') act('destroy', { slot: item.slot, count: many(item) }); else { asking = 'destroy'; draw(); } });
      }
    }
    under.append(about, acts);
    out.push(under);
  }
  return out;
}
// A kind was asked for: a place that shows nothing of it goes to the first there is.
function toKind() {
  if (kind === 'all') return;
  for (const p of stage.querySelectorAll('.scroll')) {
    const found = [...p.querySelectorAll('.tile:not(.none, .faded)')];
    const seen = (t) => t.offsetTop + t.offsetHeight / 2 > p.scrollTop && t.offsetTop + t.offsetHeight / 2 < p.scrollTop + p.clientHeight;
    if (found.length && !found.some(seen)) p.scrollTop = found[0].offsetTop - (p.classList.contains('banded') ? HEAD : 7);
  }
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
  document.body.classList.toggle('items', S.tab === 2);
  const halves = [S.text.weapons, S.text.items].map((label, i) => {
    const h = el('half', label);
    h.classList.toggle('on', S.tab === i + 1);
    h.onclick = (e) => { e.stopPropagation(); go(i + 1); };
    return h;
  });
  if (boxed()) stage.replaceChildren(el('title', S.view.other.label), ...grid());
  else stage.replaceChildren(...halves, S.pad ? key(label(S.keys.switch), 687, 40) : mouse(), ...(S.tab === 1 ? wheel() : grid()));
  for (const p of stage.querySelectorAll('.scroll')) {
    p.scrollTop = scrolled[p.dataset.of] ?? 0;
    edges(p);
  }
  // Under a name of two lines there is room for one more.
  const label_ = stage.querySelector('.under .label');
  if (label_?.offsetHeight > 50) label_.parentNode.classList.add('long');
  frame();
}
function go(tab) {
  S.tab = tab;
  Aim.reset();
  post('tab', { tab });
  draw();
  aimed();
}

// The wheel is as high as the window, like the game's. The grid is wide: in a narrow window it is made smaller, so that both its ends are there.
const scale = () => (S.tab === 2 ? Math.min(innerHeight / 1080, innerWidth / 1865) : innerHeight / 788);
function fit() { stage.style.transform = `translate(-50%, -50%) scale(${scale()})`; }
addEventListener('resize', fit);
fit();
document.fonts.load('600 20px B'); // else the first opening is in another font for a moment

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
    if (S.view) S.view.wear = Object.values(S.view.wear ?? {});
    for (const box of [S.view?.player, S.view?.other, S.view?.bag]) if (box) for (const k of ['items', 'rooms']) box[k] = Object.values(box[k] ?? {});
    if (itemAt(at)?.name !== chosen) { amount = 0; asking = ''; }
    chosen = itemAt(at)?.name;
  }
  if ('rounds' in m) S.rounds = m.rounds;
  if (m.open === true) {
    Object.assign(S, { open: true, tab: m.tab ?? 1 });
    place = HANDS; Aim.reset(); last = null; at = null; drag = null; amount = 0; asking = ''; scrolled = {};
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
  const by = last ? [e.clientX - last[0], e.clientY - last[1]] : [0, 0];
  last = [e.clientX, e.clientY];
  if (S.tab === 1) {
    const next = Aim.move(...by, place);
    moved ||= Aim.sure;
    if (next !== place) { place = next; draw(); aimed(); }
  } else if (drag) {
    if (!drag.el && Math.hypot(e.clientX - drag.x, e.clientY - drag.y) > 6) {
      drag.el = el('lift', undefined, { transform: `scale(${scale()})` });
      drag.el.append(drawing(drag.item.name));
      if (drag.count > 1) drag.el.append(el('count', drag.count));
      document.body.append(drag.el);
      stage.querySelector(`.tile[data-side="${drag.side}"][data-slot="${drag.slot}"]`)?.classList.add('source');
      requestAnimationFrame(roll);
    }
    drag.now = [e.clientX, e.clientY];
    if (drag.el) Object.assign(drag.el.style, { left: `${e.clientX}px`, top: `${e.clientY}px` });
    frame();
  }
});
function drop() {
  drag?.el?.remove();
  drag = null;
  for (const e of stage.querySelectorAll('.source, .over')) e.classList.remove('source', 'over');
}

// Where what is dragged would go if it was let go here: {to, slot, zone}, slot 0 for wherever there is room. Nothing where it can't.
function landing(x, y) {
  const there = document.elementsFromPoint(x, y).find((e) => e.matches('.tile, .band, .zone'));
  if (!there || there.dataset.zone === 'none') return null;
  const { side, item } = drag;
  const to = there.dataset.side;
  let slot = Number(there.dataset.slot);
  // From the pockets to the weapons or the clothes, or back: each has its own places, and there is nothing to ask.
  if (to === side && (slot === drag.slot || !slot || roomOf(to, slot) !== roomOf(side, drag.slot))) return null;
  // What is worn or carried has its own places on somebody: found by the server, wherever it is let go.
  const { rooms } = S.view[to];
  const own = item.wear ? 'wear' : item.weaponKind ? 'weapons' : '';
  if (rooms.length && to !== side && (own || roomOf(to, slot))) slot = 0;
  return { to, slot, zone: rooms.some((r) => r.name === own) ? own : 'pockets' };
}
// The dashed frame on it.
function frame() {
  const to = drag?.el && drag.now && landing(...drag.now);
  const at_ = to && `[data-side="${to.to}"]`;
  const on = to && stage.querySelector(to.slot ? `.tile${at_}[data-slot="${to.slot}"]` : `${to.zone === 'pockets' ? '.zone' : '.band'}${at_}[data-zone="${to.zone}"]`);
  for (const e of stage.querySelectorAll('.over')) if (e !== on) e.classList.remove('over');
  on?.classList.add('over');
}
// Held a moment near the edge of a place that goes on: it scrolls that way, faster closer to it.
const EDGE = 60;
let rolling = null; // {p, since, last}
function roll(time) {
  if (!drag?.el) { rolling = null; return; }
  requestAnimationFrame(roll);
  const [x, y] = drag.now;
  let by = 0;
  const p = [...stage.querySelectorAll('.scroll')].find((s) => {
    const r = s.getBoundingClientRect();
    const near = EDGE * scale();
    if (x < r.left || x > r.right || y < r.top || y > r.bottom + near / 2) return false;
    by = y < r.top + near ? (y - r.top) / near - 1 : Math.max(0, 1 - (r.bottom - y) / near);
    return by !== 0;
  });
  if (!p) { rolling = null; return; }
  if (rolling?.of !== p.dataset.of) rolling = { of: p.dataset.of, since: time, last: time };
  if (time - rolling.since > 250) {
    p.scrollTop += Math.max(-1, Math.min(1, by)) * Math.min(100, time - rolling.last) * 0.9;
    frame();
  }
  rolling.last = time;
}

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
  const item = S.open && S.tab === 2 && !drag?.el && itemAt(at); // while dragging, it scrolls
  const on = e.target.closest('.tile');
  if (!item || item.count < 2 || !on?.classList.contains('on')) return;
  e.preventDefault();
  amount = Math.max(1, Math.min(item.count, many(item) + (e.deltaY < 0 ? 1 : -1)));
  draw();
}, { passive: false });
addEventListener('mouseup', (e) => {
  const from = drag;
  const to = drag?.el && landing(e.clientX, e.clientY);
  drop();
  if (!to) return;
  at = to.slot ? { side: to.to, slot: to.slot } : null;
  act('move', { from: from.side, fromSlot: from.slot, to: to.to, toSlot: to.slot, count: from.count });
});
