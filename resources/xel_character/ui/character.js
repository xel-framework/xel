/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The screen where a character gets a face. It knows nothing of the game: the Luau side says what there is
// to choose, and hears what was chosen.
//
// To the page:    {action: 'open', catalogue, look, name, sub, strings, theme, background, ready}
//                 {action: 'stock', parts: {part: text}}   the choices, in as many messages as it takes, before 'open'; a part may come in several:
//                   'id;colour;tag;mark' one after the other with '|' between, 'id id id' for the colours of a style; a mark is
//                   its name, then the colours that don't have it
//                 {action: 'look', look, waiting}   what the character wears now; waiting: a part being made
//                 {action: 'note', text}   said above the button, for a few seconds
//                 {action: 'close'}
//                 {action: 'pad', name}   a controller's button: a b x lb rb up down left right
//                 {action: 'picture', part, from, size, piece}   a piece of the sheet '#part' (AVIF, base64), from character `from` on
//                 leave: the label of a way out without a change; pay: 'Pay {price}', in a shop, where parts have {price}
// From the page:  leave {}   change {look, part}   turn {by}   zoom {by}   focus {on, light, bare, side, part}   before {on}   done {look}
//                 picture {part}   the sheet '#part' is wanted
//
// catalogue: [{id, label, icon, focus, light, bare, parts: [{id, label, kind, none, side, options}]}]
//   bare: shown without hat, mask and glasses
//   light: shown in light clothes, for the skin to be seen    side: how far to turn them, in degrees
//   kind 'tiles': options {id, label, thumb, tag}    'tones': {id, color}    'steps': {id}, in order
//   common: only the first so many are picked at random, the others are slow to show (0: all of them)
//   An option of 'tiles' may have {all: [ids]}: the colours of one style, its own id first. And {mark, unmarked: [ids]}:
//   a word on the tile (the text mark_<mark>), but not while it is worn in one of these colours.
//   A part of kind 'tones' after a 'tiles' one is its colour. A part may have {sheet: {src, cols, rows}}: one
//   picture with all its thumbnails, and then each option {at}: which one is its own, from 0. {wall}: where its wall is.
//   {more: {src, cols, rows, from}}: a second one, for the options from number `from` on.
//   A src '#part' is no file: the page asks for it, once, and shows icons until it is there.
// look: {part id: option id}; a part left out wears nothing.
'use strict';

(() => {
  const $ = (id) => document.getElementById(id);
  const STRINGS = {
    all: 'All', none: 'None', undo: 'Undo', random: 'Random', before: 'Before', done: 'Done', random_this: 'Random {what}',
    turn: 'Turn', zoom: 'Zoom', drag: 'Drag', wheel: 'Wheel', shaping: 'Shaping the face', coloring: 'Putting the colour on', choose: 'Choose', step: '{n} of {max}',
    less: 'Less', more: 'More', variant: 'Colour', natural: 'Natural', tag_young: 'Young', tag_adult: 'Adult', tag_old: 'Older', mark_tuck: 'Tucks in', title: 'New character',
  };
  let s = STRINGS, stock = {}, catalogue = [], look = {}, first = {}, past = [], waiting = null;
  let cat = null, tab = null, tag = null, open = false, focus = null, extra, pay = null, ready = '', out = false, gray = false;

  const t = (key, vars = {}) => (s[key] ?? key).replace(/\{(\w+)\}/g, (all, name) => vars[name] ?? all);
  const list = (value) => (Array.isArray(value) ? value.filter((v) => v && typeof v === 'object') : []); // Luau's empty table is {}
  const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : null;
  function tell(name, body) {
    if (resource) fetch(`https://${resource}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) }).catch(() => {});
    else window.dispatchEvent(new CustomEvent('told', { detail: { name, body } }));
  }

  function h(tag_, props = {}, ...kids) {
    const el = document.createElement(tag_);
    for (const [k, v] of Object.entries(props)) {
      if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
      else if (v === true) el.setAttribute(k, '');
      else if (v !== false && v !== null && v !== undefined) el.setAttribute(k, v);
    }
    el.append(...kids.flat().filter((k) => k !== null && k !== undefined && k !== false));
    return el;
  }
  function icon(name) {
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    svg.setAttribute('viewBox', '0 0 24 24'); svg.setAttribute('class', 'icon'); svg.setAttribute('aria-hidden', 'true');
    const path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    path.setAttribute('d', ICONS[name] ?? ICONS.face); path.setAttribute('fill-rule', 'evenodd');
    svg.append(path);
    return svg;
  }
  const HEX = /^#[0-9a-f]{6}$/i;
  function painted(el, color) { el.style.setProperty('--c', HEX.test(color) ? color : '#777'); return el; } // never into the markup

  const mains = (c) => c.parts.filter((p, i) => !colourOf(c, i));
  const colourOf = (c, i) => c.parts[i].kind === 'tones' && i > 0 && c.parts[i - 1].kind === 'tiles';
  const colour = (c, part) => { const i = c.parts.indexOf(part) + 1; return c.parts[i] && colourOf(c, i) ? c.parts[i] : null; };
  const has = (o, id) => o.id === id || Boolean(o.all?.includes(id));
  const option = (part) => part.options.find((o) => has(o, look[part.id])) ?? null;
  const label = (part, o) => o.label || `${part.options.indexOf(o) + 1}`;

  // ---------------------------------------------------------------- changes

  function set(changes, part) {
    const next = { ...look };
    for (const [k, v] of Object.entries(changes)) { if (v === null) delete next[k]; else next[k] = v; }
    if (JSON.stringify(next) === JSON.stringify(look)) return;
    past.push(look);
    if (past.length > 60) past.shift();
    look = next;
    tell('change', { look, part });
    paint();
  }
  function undo() {
    if (!past.length) return;
    look = past.pop();
    tell('change', { look, part: null });
    paint();
  }
  // Someone plausible, not a circus: what can be left out mostly is.
  function random(cats) {
    const changes = {};
    for (const c of cats) for (const p of c.parts) {
      if (!p.options.length || p.random === false) continue;
      const those = p.common !== undefined ? p.options.filter((o) => o.at < p.common) : p.options; // the others take long to show
      if (!those.length) continue;
      const o = those[Math.floor(Math.random() * those.length)], ids = o.all ?? [o.id];
      changes[p.id] = p.none && Math.random() < 0.6 ? null : ids[Math.floor(Math.random() * ids.length)];
    }
    set(changes, null);
  }

  // ---------------------------------------------------------------- drawing

  function choice(part, o, extra) {
    const on = () => (o ? has(o, look[part.id]) : look[part.id] === undefined);
    const b = extra(h('button', { 'aria-pressed': 'false', title: o ? label(part, o) : t('none'), onclick: () => set({ [part.id]: o ? o.id : null }, part.id) }));
    b.sync = () => { b.setAttribute('aria-pressed', String(on())); b.toggleAttribute('data-waiting', Boolean(waiting === part.id && on())); };
    b.sync();
    return b;
  }
  function piece({ src, cols, rows, wall }, at) {
    const el = h('i', { class: 'thumb' });
    const size = `${cols * 100}% ${rows * 100}%`;
    const place = `${cols > 1 ? (at % cols) / (cols - 1) * 100 : 0}% ${rows > 1 ? Math.floor(at / cols) / (rows - 1) * 100 : 0}%`;
    const url = (file) => `url("${encodeURI(String(file))}")`;
    Object.assign(el.style, { backgroundSize: size, backgroundPosition: place });
    if (src.startsWith('#')) el.classList.add(`sheet-${src.slice(1)}`); // one rule for all of them: the picture is in it
    else el.style.backgroundImage = url(src);
    // The pictures are purple. For gray ones the colour is taken out of the wall: `wall` is a small picture of where it is;
    // without one, what is purple is the wall.
    if (gray && wall) {
      const over = h('i', { class: 'wall' });
      Object.assign(over.style, { maskImage: url(wall), maskSize: size, maskPosition: place });
      el.append(over);
    } else if (gray) el.classList.add('keyed');
    return el;
  }
  // The sheet an option's picture is on, and its place there: `more` goes on where the first one ends.
  const paged = (sheet, at) => (sheet.more && at >= sheet.more.from ? [sheet.more, at - sheet.more.from] : [sheet, at]);
  // What came after the pictures were taken has none yet, nor have the gaps.
  const pictured = (part, o) => {
    if (!part.sheet || !Number.isInteger(o?.at)) return false;
    const [sheet, at] = paged(part.sheet, o.at);
    return at < (sheet.count ?? Infinity) && !sheet.gaps?.includes(at) && here(sheet.src);
  };
  const sent = {}; // the sheets asked for, by part: the text so far, true once it is all there
  function here(src) {
    if (!src.startsWith('#')) return true;
    const part = src.slice(1);
    if (!(part in sent)) { sent[part] = ''; tell('picture', { part }); }
    return sent[part] === true;
  }
  function arrive({ part, from, size, piece: text }) {
    if (typeof sent[part] !== 'string' || !/^\w+$/.test(part) || !/^[\w+/=]+$/.test(text) || from !== sent[part].length + 1) return;
    sent[part] += text;
    if (sent[part].length < size) return;
    document.head.append(h('style', {}, `.sheet-${part} { background-image: url("data:image/avif;base64,${sent[part]}"); }`));
    sent[part] = true;
    if (open && tab?.sheet?.more?.src === `#${part}`) { const top = $('scroll').scrollTop; fill(null); $('scroll').scrollTop = top; }
  }
  const tile = (part, o) => marked(part, o, choice(part, o, (b) => {
    b.className = 'tile'; b.option = o;
    if (part.common !== undefined) b.addEventListener('pointerenter', () => seen(o, 80));
    if (pictured(part, o)) b.append(piece(...paged(part.sheet, o.at)));
    else if (o?.thumb) b.append(h('img', { src: o.thumb, alt: '', loading: 'lazy', draggable: 'false', onerror: (e) => e.target.replaceWith(icon(cat.icon)) }));
    else b.append(icon(o ? cat.icon : 'none'));
    b.append(h('span', { class: 'name' }, o ? label(part, o) : t('none')));
    return b;
  }));
  function marked(part, o, b) {
    if (!o?.mark) return b;
    const word = h('span', { class: 'mark' }, t(`mark_${o.mark}`)), sync = b.sync;
    b.append(word);
    b.sync = () => { sync(); word.hidden = Boolean(o.unmarked?.includes(has(o, look[part.id]) ? look[part.id] : o.id)); };
    b.sync();
    return b;
  }
  // The clothes only one person of the street has (from part.common on): the game brings that person first, which takes
  // seconds. So those on the screen are said before anything is chosen: under the mouse, the colours of what is worn, the rest.
  let looking = 0, said = '';
  function seen(under, wait = 200) {
    clearTimeout(looking);
    looking = setTimeout(() => {
      const ids = [];
      if (open && tab?.common !== undefined) {
        const rare = (o) => o && o.at >= tab.common, box = $('scroll').getBoundingClientRect();
        const worn = option(tab);
        if (rare(under)) ids.push(under.id);
        if (rare(worn)) ids.push(...(worn.all ?? [worn.id]).slice(0, 6));
        for (const b of document.querySelectorAll('#scroll .tile')) {
          const r = b.getBoundingClientRect();
          if (rare(b.option) && r.bottom > box.top && r.top < box.bottom) ids.push(b.option.id);
        }
      }
      const now = JSON.stringify([ids.length ? tab.id : '', ids]);
      if (now === said) return;
      said = now;
      tell('seen', { part: tab?.id, ids: [...new Set(ids)] });
    }, wait);
  }
  const tones = (part) => h('div', { class: 'tones' }, part.options.map((o) => choice(part, o, (b) => {
    b.className = 'tone'; painted(b, o.color); b.append(icon('check')); return b;
  })));

  function measure(part) {
    const value = h('span', { class: 'value' });
    const bars = part.options.map((o) => h('button', { 'aria-pressed': 'false', 'data-id': o.id }));
    const steps = h('div', { class: 'steps' }, bars);
    const pick = (e) => { const b = document.elementFromPoint(e.clientX, steps.getBoundingClientRect().top + 4)?.closest('.steps button'); if (b && steps.contains(b)) set({ [part.id]: b.dataset.id }, part.id); };
    let held = false;
    steps.addEventListener('pointerdown', (e) => { held = true; steps.setPointerCapture(e.pointerId); pick(e); });
    steps.addEventListener('pointermove', (e) => { if (held) pick(e); });
    for (const end of ['pointerup', 'pointercancel']) steps.addEventListener(end, () => { held = false; });
    steps.addEventListener('click', (e) => { if (e.detail === 0 && e.target.dataset.id) set({ [part.id]: e.target.dataset.id }, part.id); }); // the keyboard
    const el = h('div', { class: 'measure' }, h('span', {}, part.label), value, steps, part.bare ? null : h('div', { class: 'ends' }, h('span', {}, part.less || t('less')), h('span', {}, part.more || t('more'))));
    if (part.none) value.addEventListener('click', () => set({ [part.id]: null }, part.id)); // back to what weight and muscle make
    el.sync = () => {
      const at = part.options.findIndex((o) => o.id === look[part.id]);
      value.textContent = at < 0 ? t('natural') : t('step', { n: at + 1, max: part.options.length });
      bars.forEach((b, i) => { b.toggleAttribute('data-on', i < at); b.setAttribute('aria-pressed', String(i === at)); });
    };
    el.sync();
    return el;
  }

  function show(c, part) {
    const moved = c !== cat;
    cat = c;
    const ms = mains(c);
    const stepped = ms.length > 0 && ms.every((p) => p.kind === 'steps');
    tab = part && ms.includes(part) ? part : ms[0];
    tag = null;
    $('title').textContent = c.label;
    $('tabs').replaceChildren(...(stepped || ms.length < 2 ? [] : ms.map((p) => h('button', { class: 'chip', role: 'tab', 'aria-selected': String(p === tab), onclick: () => show(c, p) }, p.label))));
    const on = (!stepped && tab.focus) || c.focus || 'face';
    const now = `${on} ${Boolean(c.light)} ${Boolean(c.bare)} ${tab.side || 0} ${tab.id}`; // the part too: some show something of their own while they are chosen
    if (moved || now !== focus) tell('focus', { on, light: Boolean(c.light), bare: Boolean(c.bare), side: tab.side || 0, part: tab.id });
    focus = now;
    fill(stepped ? ms : null);
    extra = undefined;
    extras(stepped);
    for (const b of $('rail').children) b.setAttribute('aria-current', String(b.dataset.id === c.id));
    sync();
  }

  function fill(measures) {
    const box = $('scroll');
    box.scrollTop = 0;
    if (measures) {
      $('chips').replaceChildren();
      $('count').textContent = ''; $('count').dataset.all = '';
      box.replaceChildren(h('div', { class: 'measures' }, measures.map(measure)));
      return;
    }
    const tags = ['young', 'adult', 'old', ...new Set(tab.options.map((o) => o.tag))].filter((x, i, all) => x && all.indexOf(x) === i && tab.options.some((o) => o.tag === x));
    const shown = tab.options.filter((o) => !tag || o.tag === tag);
    $('chips').replaceChildren(...(tags.length < 2 ? [] : [null, ...tags].map((x) => h('button', { class: 'chip', 'aria-pressed': String(x === tag), onclick: () => { tag = x; fill(null); } },
      x ? t(`tag_${x}`) : t('all'), h('small', {}, String(x ? tab.options.filter((o) => o.tag === x).length : tab.options.length))))));
    $('count').dataset.all = String(shown.length);
    counted();
    box.replaceChildren(tab.kind === 'tones' ? tones(tab) : h('div', { class: 'tiles' }, tab.none ? tile(tab, null) : null, shown.map((o) => tile(tab, o))));
    const at = box.querySelector('[aria-pressed="true"]');
    if (at) box.scrollTop = Math.max(0, at.offsetTop - box.offsetTop - box.clientHeight / 2);
    seen();
  }

  // Which one it is, of how many: "81 / 173".
  function counted() {
    if (!tab || !$('count').dataset.all) return;
    const o = tab.kind === 'tiles' ? option(tab) : null;
    $('count').replaceChildren(...(o ? [label(tab, o), h('small', {}, ` / ${$('count').dataset.all}`)] : [$('count').dataset.all]));
  }

  // Under the tiles: the colours a hair or a beard can have, or those of the style that is worn.
  function extras(stepped) {
    const col = !stepped && tab && colour(cat, tab), o = !stepped && tab?.kind === 'tiles' ? option(tab) : null;
    const now = col ? col.id : o?.all?.length > 1 ? `${tab.id} ${o.id}` : null;
    if (now === extra) return;
    extra = now;
    $('extras').replaceChildren(...(col ? [h('div', { class: 'extra' }, h('h3', {}, col.label), tones(col))]
      : now ? [h('div', { class: 'extra' }, measure({ id: tab.id, label: t('variant'), options: o.all.map((id) => ({ id })), bare: true }))] : []));
  }

  function sync() {
    for (const el of document.querySelectorAll('#scroll button, #scroll .measure, #extras button, #extras .measure')) el.sync?.();
  }

  function paint() {
    if (tab?.common !== undefined) seen();
    if (cat) extras(mains(cat).every((p) => p.kind === 'steps'));
    sync();
    counted();
    for (const b of $('rail').children) {
      const c = catalogue.find((x) => x.id === b.dataset.id);
      b.toggleAttribute('data-changed', c.parts.some((p) => look[p.id] !== first[p.id]));
    }
    const line = (what, value, dot, go, shot) => h('li', {}, h('button', { onclick: go }, h('span', { class: 'what' }, what),
      h('span', { class: 'value' }, value, dot ? painted(h('i', { class: 'dot' }), dot) : null, shot ? h('span', { class: 'shot' }, shot) : null)));
    $('chosen').replaceChildren(...catalogue.flatMap((c) => {
      // Many small places, as tattoos: one line that counts them.
      if (c.short) { const n = c.parts.filter((p) => look[p.id] !== undefined).length; return [line(c.label, n ? String(n) : t('none'), null, () => show(c))]; }
      return mains(c).filter((p) => p.kind !== 'steps').map((p) => {
        const o = option(p), col = colour(c, p);
        return line(p.label, p.kind === 'tones' ? null : o ? label(p, o) : t('none'), o && (p.kind === 'tones' ? o.color : col && option(col)?.color), () => show(c, p), o && pictured(p, o) ? piece(...paged(p.sheet, o.at)) : null);
      });
    }));
    $('chosen').classList.toggle('long', $('chosen').children.length > 16);
    $('undo').disabled = !past.length;
    $('wait').hidden = !waiting;
    $('wait').textContent = t(/color$/.test(waiting ?? '') ? 'coloring' : 'shaping');
    $('done').disabled = Boolean(waiting);
    if (pay) {
      const total = catalogue.flatMap((c) => c.parts).reduce((sum, p) => sum + (p.price && look[p.id] !== undefined && look[p.id] !== first[p.id] ? p.price : 0), 0);
      const same = JSON.stringify(look) === JSON.stringify(first);
      $('done').textContent = total ? pay.replace('{price}', `$${total.toLocaleString('en-US')}`) : same ? ready : t('done');
      $('done').onclick = () => (same ? tell('leave', {}) : tell('done', { look }));
      $('leave').hidden = same || !out; // unchanged, the button above is the way out
    }
  }

  // ---------------------------------------------------------------- the character: turn, come closer

  $('scroll').addEventListener('scroll', () => seen(), { passive: true });
  const stage = $('stage');
  let turning = null, turned = 0, queued = false;
  stage.addEventListener('pointerdown', (e) => { turning = e.clientX; stage.setPointerCapture(e.pointerId); stage.classList.add('turning'); });
  stage.addEventListener('pointermove', (e) => {
    if (turning === null) return;
    turned += (e.clientX - turning) / window.innerHeight * 240; // degrees
    turning = e.clientX;
    if (!queued) { queued = true; setTimeout(() => { queued = false; tell('turn', { by: turned }); turned = 0; }, 33); }
  });
  for (const end of ['pointerup', 'pointercancel']) stage.addEventListener(end, () => { turning = null; stage.classList.remove('turning'); });
  stage.addEventListener('wheel', (e) => tell('zoom', { by: Math.sign(e.deltaY) }), { passive: true });

  function before(on) {
    if ($('creator').hasAttribute('data-before') === on) return;
    $('creator').toggleAttribute('data-before', on);
    $('before').toggleAttribute('data-held', on);
    tell('before', { on });
  }
  addEventListener('pointerup', () => before(false));
  addEventListener('blur', () => before(false));
  addEventListener('keydown', (e) => { if (open && e.ctrlKey && e.key.toLowerCase() === 'z') { e.preventDefault(); undo(); } });
  // The browser can have the keyboard and this page not, mostly the first time it shows: no key comes then, and hasFocus() may
  // say otherwise. The script asks for it again: once as the page opens (start), and while it is seen to be missing.
  setInterval(() => { if (open && !document.hasFocus()) tell('unfocused', {}); }, 500);
  // Escape is the way out without a change, where there is one: a new character has to have a face first.
  addEventListener('keydown', (e) => { if (open && e.key === 'Escape') { e.preventDefault(); if (out && !e.repeat) tell('leave', {}); } });

  // ---------------------------------------------------------------- a controller

  // The sheet at the right, the tray and the categories are buttons already: one of them is under the controller, and it moves to
  // the nearest one that way. In a row of steps it goes along them, each one put on at once.
  let under = null;
  function on(el) {
    document.documentElement.dataset.pad = '';
    under?.classList.remove('under');
    under = el;
    el.classList.add('under');
    el.focus({ preventScroll: true });
    el.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  }
  const shownButtons = () => [...document.querySelectorAll('#creator button')].filter((b) => !b.disabled && b.offsetParent && b.getBoundingClientRect().width > 0);
  const chosenIn = (box) => box.querySelector('[aria-pressed="true"], [aria-selected="true"], [aria-current="true"]') ?? box.querySelector('button:not([disabled])');
  function along(way) {
    const steps = under.closest('.steps');
    if (!steps || (way !== 'left' && way !== 'right')) return false;
    const bars = [...steps.children], at = bars.findIndex((b) => b.getAttribute('aria-pressed') === 'true');
    const next = at < 0 ? bars[0] : bars[at + (way === 'right' ? 1 : -1)];
    if (next) { next.click(); on(next); } else if (at === 0) steps.parentElement.querySelector('.value').click(); // to "natural", where there is one
    return true;
  }
  function towards(way) {
    if (along(way)) return;
    const from = under.getBoundingClientRect(), steps = under.closest('.steps'), panel = under.closest('#rail, #tray, #sheet'), side = way === 'left' || way === 'right', sign = way === 'right' || way === 'down' ? 1 : -1;
    const x = from.left + from.width / 2, y = from.top + from.height / 2;
    let best = null, least = Infinity;
    for (const b of shownButtons()) {
      if (b === under || (steps && steps.contains(b)) || (!side && b.closest('#rail, #tray, #sheet') !== panel)) continue; // up and down stay in it
      const r = b.getBoundingClientRect();
      const ahead = side ? (sign > 0 ? r.left - from.right : from.left - r.right) : (sign > 0 ? r.top - from.bottom : from.top - r.bottom);
      if (ahead < -4) continue;
      // How far beside the way it is: nothing where the two overlap.
      const beside = side ? Math.max(0, r.top - from.bottom, from.top - r.bottom) : Math.max(0, r.left - from.right, from.left - r.right);
      const middle = side ? Math.abs(r.top + r.height / 2 - y) : Math.abs(r.left + r.width / 2 - x);
      const far = Math.max(0, ahead) + beside * 4 + middle / 4;
      if (far < least) { least = far; best = b; }
    }
    if (!best) return;
    const row = best.closest('.steps');
    on(row && row !== steps ? chosenIn(row) : best);
  }
  function category(by) {
    const all = [...$('rail').children], at = all.findIndex((b) => b.dataset.id === cat.id);
    all[(at + by + all.length) % all.length].click();
    on(chosenIn($('scroll')) ?? $('rail').children[0]);
  }
  function button(name) {
    if (!shownButtons().includes(under)) under = document.activeElement?.closest?.('#creator button');
    if (name === 'lb' || name === 'rb') category(name === 'rb' ? 1 : -1);
    else if (name === 'x') undo();
    else if (!under || name === 'b') on(chosenIn(name === 'b' ? $('rail') : $('scroll')) ?? $('rail').children[0]); // the first press only shows where one is
    else if (name === 'a') {
      const at = under, place = [at.parentElement, [...at.parentElement.children].indexOf(at)];
      if (at.id === 'before') before(!$('creator').hasAttribute('data-before'));
      else at.click();
      if (at.closest('#rail')) on(chosenIn($('scroll')) ?? at);
      else if (open && !at.isConnected) on(place[0].isConnected && place[0].children[place[1]] || chosenIn($('scroll')));
    } else if (['up', 'down', 'left', 'right'].includes(name)) towards(name);
  }
  for (const how of ['pointermove', 'pointerdown']) addEventListener(how, () => { delete document.documentElement.dataset.pad; }, { passive: true });

  // ---------------------------------------------------------------- messages

  // One left out keeps its place, so that the others keep their picture.
  const unpack = (text) => text.split('|').map((x, at) => {
    const [ids, color, tag, marks] = x.split(';'), all = ids.split(' '), [mark, ...unmarked] = (marks ?? '').split(' ');
    return ids && { id: all[0], at, color: color || undefined, tag: tag || undefined, mark: mark || undefined, unmarked, all: all.length > 1 ? all : undefined };
  }).filter(Boolean);

  let noted = 0;
  function note(text) {
    clearTimeout(noted);
    $('note').textContent = text || ''; $('note').hidden = !text;
    if (text) noted = setTimeout(note, 5000);
  }

  function start(m) {
    note('');
    s = { ...STRINGS, ...(m.strings && typeof m.strings === 'object' ? m.strings : {}) };
    catalogue = list(m.catalogue).map((c) => ({ ...c, parts: list(c.parts).map((p) => ({ ...p, options: p.options ? list(p.options) : unpack(stock[p.id] ?? '') })).filter((p) => p.options.length) })).filter((c) => c.parts.length);
    stock = {};
    said = ''; look = { ...(m.look ?? {}) }; first = { ...look }; past = []; waiting = null; cat = null;
    gray = m.background === 'gray';
    for (const name of ['accent', 'surface']) if (HEX.test(m.theme?.[name])) document.documentElement.style.setProperty(`--${name}`, m.theme[name]);
    if (!catalogue.length) return;
    $('who').textContent = m.name || t('title');
    $('sub').textContent = m.sub || '';
    $('rail').replaceChildren(...catalogue.map((c) => h('button', { 'data-id': c.id, onclick: () => show(c) }, icon(c.icon), c.label)));
    $('tools').replaceChildren(
      h('button', { id: 'undo', onclick: undo }, icon('undo'), t('undo')),
      h('button', { id: 'random', title: t('random'), onclick: (e) => random(e.shiftKey && cat ? [cat] : catalogue.filter((c) => c.random !== false)) }, icon('dice'), t('random')),
      h('button', { id: 'before', onpointerdown: () => before(true) }, icon('before'), t('before')));
    $('done').textContent = m.ready || t('done');
    pay = m.pay || null; ready = m.ready || t('done'); out = Boolean(m.leave);
    $('done').onclick = () => tell('done', { look });
    $('leave').hidden = !m.leave; $('leave').textContent = m.leave || ''; $('leave').onclick = () => tell('leave', {});
    $('hints').replaceChildren(h('span', {}, t('turn'), h('b', {}, t('drag'))), h('span', {}, t('zoom'), h('b', {}, t('wheel'))));
    $('creator').hidden = false;
    open = true;
    under = null;
    show(catalogue[0]);
    paint();
    setTimeout(() => { if (open) tell('unfocused', {}); }, 400);
  }

  addEventListener('message', (e) => {
    const m = e.data;
    if (!m || typeof m !== 'object') return;
    if (m.action === 'open') start(m);
    else if (m.action === 'note' && open) note(m.text);
    else if (m.action === 'picture') arrive(m);
    else if (m.action === 'pad' && open) button(m.name);
    else if (m.action === 'stock') for (const [part, text] of Object.entries(m.parts)) stock[part] = part in stock ? `${stock[part]}|${text}` : text;
    else if (m.action === 'close') { open = false; before(false); $('creator').hidden = true; }
    else if (m.action === 'look' && open) {
      if (m.look && typeof m.look === 'object') look = { ...m.look };
      waiting = m.waiting || null;
      paint();
    }
  });

  if (!resource && new URLSearchParams(location.search).has('demo')) document.head.append(h('script', { src: 'demo.js' }));
})();
