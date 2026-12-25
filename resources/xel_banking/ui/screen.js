/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The page on a cash machine's screen.
// To the page:    {wait}   {open: {words, name, id, bank, cash, limit, transfer, away}}   {answer: {bank, cash, done, error, ...}, to}   {pad}   {close}
// From the page:  ready   move {a: way, b: amount}   find {a: id}   send {a: id, b: amount}   history   leave
(() => {
  'use strict';
  const root = document.getElementById('screen');
  const resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'xel_banking';
  const tell = (name, data) => fetch(`https://${resource}/${name}`, { method: 'POST', body: JSON.stringify(data || {}) }).catch(() => {});
  const h = (tag, set, ...inside) => {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(set || {})) {
      if (k.startsWith('on')) e[k] = v; else if (v === true) e.setAttribute(k, ''); else if (v !== false && v != null) e.setAttribute(k, v);
    }
    e.append(...inside.filter((x) => x != null));
    return e;
  };
  const money = (n) => `$${(Number(n) || 0).toLocaleString('en-US')}`;
  const num = (v) => (Number.isFinite(Number(v)) ? Number(v) : 0);
  const PAGE = 10; // movements on one screen

  let me = null; // what the server said of them
  let scene = null, choices = [], at = 0, typed = '', note = '', bad = false, busy = false, to = null, moves = [], first = 0;
  const t = (key) => String(me?.words?.[key] ?? '');

  // Eight places beside the machine's buttons: 0 to 3 down the left, 4 to 7 down the right.
  function draw(top, list) {
    choices = [];
    const places = list.map((c, i) => {
      if (!c) return null;
      const off = Boolean(c.off) || busy;
      const n = choices.push({ i, off, go: c.go }) - 1;
      return h('button', { class: `choice ${i < 4 ? 'l' : 'r'} r${i % 4}`, disabled: off, onclick: () => press(n), onmousemove: () => aim(n) },
        h('span', {}, c.label, c.under ? h('small', {}, c.under) : null));
    });
    root.replaceChildren(h('header', {}, h('b', {}, t('bank')), h('span', {}, me ? me.name : '')), top, ...places.filter(Boolean));
    if (!choices[at] || choices[at].off) at = Math.max(0, choices.findIndex((c) => !c.off));
    aim(at);
  }
  function aim(n) {
    at = n;
    root.querySelectorAll('.choice').forEach((e, i) => e.classList.toggle('at', i === n));
  }
  function press(n) {
    const c = choices[n];
    if (c && !c.off && !busy) c.go();
  }
  const show = (what, start) => { scene = what; at = start ?? 0; note = ''; bad = false; scenes[what](); };
  const line = () => h('p', { class: `note${bad ? ' bad' : ''}` }, note);
  const back = { go: () => show(scene === 'amount' && to ? 'who' : 'home'), get label() { return t('back'); } };
  const ask = (name, a, b) => { busy = true; tell(name, { a, b }); scenes[scene](); };
  const cap = (n) => Math.min(n, me.limit || Infinity);

  let way = 'withdraw';
  const field = (value) => h('div', { class: 'field' }, h('span', {}, value), h('i', {}));
  const scenes = {
    home() {
      draw(h('div', { class: 'top' }, h('p', {}, t('balance')), h('div', { class: 'sum' }, money(me.bank)), line()), [
        { label: t('withdraw'), off: me.bank < 1, go: () => { way = 'withdraw'; show('sums'); } },
        { label: t('deposit'), under: `${t('cash')} ${money(me.cash)}`, off: me.cash < 1, go: () => { way = 'deposit'; show('sums'); } },
        me.transfer ? { label: t('transfer'), off: me.bank < 1, go: () => { to = null; typed = ''; show('who'); } } : null,
        null,
        { label: t('history'), go: () => { moves = null; first = 0; show('history'); ask('history'); } },
        null, null,
        { label: t('leave'), go: leave },
      ]);
    },
    sums() {
      const have = way === 'withdraw' ? me.bank : me.cash, most = cap(have);
      const sum = (n) => ({ label: money(n), off: n > most, go: () => ask('move', way, n) });
      const all = most > 0 ? { label: way === 'deposit' && most === have ? t('all') : t('most'), under: money(most), go: () => ask('move', way, most) } : null;
      draw(h('div', { class: 'top' }, h('p', {}, t(way === 'withdraw' ? 'balance' : 'cash')), h('div', { class: 'sum' }, money(have)), line()),
        [sum(20), sum(50), sum(100), sum(500), sum(1000), all, { label: t('other'), off: most < 1, go: () => { to = null; typed = ''; show('amount'); } }, back]);
    },
    amount() {
      const most = to ? me.bank : cap(way === 'withdraw' ? me.bank : me.cash), n = num(typed);
      draw(h('div', { class: 'top' }, h('p', {}, to ? `${t('to')} ${to.name}` : t(way)), field(money(n)), line()),
        [null, null, null, null, null, null, { label: t('confirm'), off: n < 1 || n > most, go: () => (to ? ask('send', to.id, n) : ask('move', way, n)) }, back]);
    },
    who() {
      draw(h('div', { class: 'top' }, h('p', {}, t('account')), field(typed), line(), h('p', {}, `${t('mine')} ${me.id}`)),
        [null, null, null, null, null, null, { label: t('next'), off: !typed, go: () => ask('find', typed) }, { ...back, label: t('back'), go: () => show('home') }]);
    },
    history() {
      const items = moves || [];
      draw(h('ul', { class: 'moves' }, ...(items.length ? items.slice(first, first + PAGE).map((m) => h('li', {}, h('span', {}, String(m.label ?? '')), h('time', {}, String(m.description ?? '')),
        h('b', { class: String(m.right).startsWith('+') ? 'in' : null }, String(m.right ?? ''))))
        : [h('li', {}, h('span', {}, moves ? note || t('nothing') : t('wait')))])),
      [null, null, null, items.length > PAGE ? { label: t('more'), go: () => { first = first + PAGE < items.length ? first + PAGE : 0; scenes.history(); } } : null, null, null, null, back]);
    },
    bye() {
      draw(h('div', { class: 'top' }, h('div', { class: 'sum' }, t('bye')), h('p', { class: 'note' }, me.away ? t('away') : '')), []);
    },
  };
  function leave() { show('bye'); tell('leave'); }

  const typing = () => scene === 'amount' || scene === 'who';
  // The row of digits gives other signs without Shift on some keyboards, the French one among them: the key counts.
  const ROW = '&é"\'(-è_çà';
  const digit = (e) => {
    if (/^[a-zA-Z0-9]$/.test(e.key) || e.key.length !== 1) return e.key;
    const n = /^(?:Digit|Numpad)([0-9])$/.exec(e.code || '');
    return n ? n[1] : ROW.includes(e.key) ? String((ROW.indexOf(e.key) + 1) % 10) : e.key;
  };
  // Typing: digits for a sum, letters too for an account.
  function type(key) {
    if (busy) return false;
    if (scene !== 'amount' && scene !== 'who') return false;
    if (key === 'Backspace') typed = typed.slice(0, -1);
    else if (scene === 'amount' && /^[0-9]$/.test(key) && typed.length < 9) typed = String(num(typed + key) || '');
    else if (scene === 'who' && /^[a-zA-Z0-9]$/.test(key) && typed.length < 20) typed += key.toUpperCase();
    else return false;
    note = '';
    scenes[scene]();
    aim(Math.max(0, choices.findIndex((c) => !c.off)));
    return true;
  }
  // The nearest choice that way, in the two columns.
  function step(dx, dy) {
    const here = choices[at];
    if (!here) return;
    const col = (c) => (c.i < 4 ? 0 : 1), row = (c) => c.i % 4;
    let best = -1, far = Infinity;
    choices.forEach((c, n) => {
      if (c.off || n === at) return;
      const x = (col(c) - col(here)) * dx, y = (row(c) - row(here)) * dy;
      if (dx ? x <= 0 : y <= 0 || col(c) !== col(here)) return;
      const d = dx ? Math.abs(row(c) - row(here)) : y;
      if (d < far) { far = d; best = n; }
    });
    if (best >= 0) aim(best);
  }
  const goBack = () => {
    if (busy || !me || scene === 'bye') return;
    if (scene === 'home') return leave();
    const last = choices.find((c) => c.i === 7);
    if (last) last.go();
  };
  const KEYS = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0] };
  addEventListener('keydown', (e) => {
    if (!me || root.hidden) return;
    e.preventDefault();
    if (KEYS[e.key]) step(...KEYS[e.key]);
    else if (e.key === 'Enter' || (e.key === 'Shift' && !e.repeat && !typing())) press(at); // Shift and R: the game's own keys, shown beside the screen
    else if (e.key === 'Escape' || (e.key.toLowerCase() === 'r' && scene !== 'who')) goBack();
    else type(digit(e));
  });
  // A controller has no digits: up and down change the sum by what is easy to reach.
  const PADS = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };
  function pad(name) {
    if (!me || root.hidden) return;
    if (name === 'a') return press(at);
    if (name === 'b') return goBack();
    if (scene === 'amount' && !busy && (name === 'up' || name === 'down')) {
      const n = num(typed), by = n >= 1000 ? 500 : n >= 100 ? 50 : 10;
      typed = String(Math.max(0, name === 'up' ? n + by : n - by) || '');
      scenes.amount();
      return;
    }
    if (PADS[name]) step(...PADS[name]);
  }

  function answered(name, m) {
    busy = false;
    if (Number.isFinite(m.bank)) me.bank = m.bank;
    if (Number.isFinite(m.cash)) me.cash = m.cash;
    if (scene === 'bye') return;
    const text = String(m.error ?? (m.done ?? (m.items || m.to ? '' : t('failed'))));
    if (name === 'history') moves = Array.isArray(m.items) ? m.items : [];
    if (name === 'find' && m.to) { to = { id: String(m.to), name: String(m.name ?? '') }; typed = ''; return show('amount'); }
    if (m.done) { to = null; show('home'); }
    note = text; bad = !m.done && Boolean(text);
    scenes[scene]();
  }

  addEventListener('message', ({ data: m }) => {
    if (!m || typeof m !== 'object') return;
    if (m.close) { root.hidden = true; me = null; scene = null; busy = false; root.replaceChildren(); }
    else if (m.wait) { me = null; busy = false; root.replaceChildren(); root.hidden = false; }
    else if (m.open) { me = m.open; me.bank = num(me.bank); me.cash = num(me.cash); busy = false; to = null; typed = ''; root.hidden = false; show('home'); }
    else if (m.answer && me) answered(m.to, m.answer);
    else if (m.pad) pad(m.pad);
  });
  tell('ready');
})();
