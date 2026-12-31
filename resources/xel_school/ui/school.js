/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The test as the server runs it: one question at a time, then how it went. What is right is only said after the answer.
// {question: {...}}, {verdict: {right, chosen}}, {result: {...}}, {close: true}. Every word comes with them.
'use strict';
(() => {
  const tablet = document.getElementById('tablet'), screen = document.getElementById('screen');
  const str = (v) => (typeof v === 'string' || typeof v === 'number' ? String(v) : '');
  const list = (v) => (Array.isArray(v) ? v : []);
  const h = (tag, attrs, ...children) => {
    const el = document.createElement(tag);
    for (const [k, v] of Object.entries(attrs || {})) {
      if (v === null || v === undefined || v === false) continue;
      if (k === 'onclick') el.addEventListener('click', v); else if (k === 'style') el.style.cssText = v; else el.setAttribute(k, v === true ? '' : v);
    }
    el.append(...children.flat().filter((c) => c !== null && c !== undefined && c !== false));
    return el;
  };
  const draw = (box, shapes) => {
    const make = (tag, attrs, inner) => {
      const el = document.createElementNS('http://www.w3.org/2000/svg', tag);
      for (const [k, v] of Object.entries(attrs)) el.setAttribute(k, v);
      if (typeof inner === 'string') el.textContent = inner; else for (const s of inner || []) el.append(make(...s));
      return el;
    };
    return make('svg', { viewBox: box, 'aria-hidden': 'true' }, shapes);
  };
  const SIDE = [['path', { d: 'M6 44q0-12 12-14l14-2 14-15q4-4 10-4h24q6 0 11 4l17 15 12 3q8 2 8 11v6H6z', fill: '#f6c328' }],
    ['path', { d: 'M40 27l10-11q2-2 6-2h8v13zM69 14h12q4 0 7 3l11 10H69z', fill: '#22303a' }],
    ['circle', { cx: 32, cy: 48, r: 11, fill: '#15181b' }], ['circle', { cx: 100, cy: 48, r: 11, fill: '#15181b' }],
    ['circle', { cx: 32, cy: 48, r: 5, fill: '#b9c0c4' }], ['circle', { cx: 100, cy: 48, r: 5, fill: '#b9c0c4' }]];

  const post = (name, body) => {
    if (typeof GetParentResourceName !== 'function') return;
    fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body || {}) }).catch(() => {});
  };

  let q = null, verdict = null, result = null, marks = [], answered = false;

  const road = (n, count) => h('div', { class: 'road' }, Array.from({ length: count }, (_, i) => h('i', { class: marks[i] === true ? 'good' : marks[i] === false ? 'bad' : '' })),
    Object.assign(draw('0 0 132 62', SIDE), {}));
  const drive = (n, count) => { const car = screen.querySelector('.road svg'); if (car) car.style.left = `${6 + 88 * Math.min(1, n / count)}%`; };

  function answer(i) {
    if (!q || answered || i < 0 || i >= list(q.answers).length) return;
    answered = true;
    for (const b of screen.querySelectorAll('.answer')) b.disabled = true;
    post('answer', { id: q.id, at: i + 1 });
  }

  function drawQuestion() {
    const words = q.words || {}, picture = window.PICTURES && Object.hasOwn(PICTURES, str(q.picture)) ? PICTURES[q.picture] : PICTURES.four;
    screen.className = verdict ? 'told' : '';
    screen.replaceChildren(
      h('header', {}, h('h1', {}, str(words.title)), h('span', { class: 'count' }, str(words.count)), h('button', { class: 'leave', onclick: () => post('leave') }, str(words.leave))),
      h('div', { class: 'time' }, h('i', { style: `animation-duration:${Math.max(1, Number(q.seconds) || 30)}s` })),
      h('section', { class: 'ask' },
        h('div', { class: 'sign' }, draw('0 0 100 100', picture)),
        h('div', {}, h('h2', {}, str(q.text)),
          h('div', { class: 'answers' }, list(q.answers).slice(0, 5).map((a, i) => h('button', { class: 'answer', onclick: () => answer(i) }, h('b', {}, 'ABCDE'[i]), h('span', {}, str(a))))))),
      road(q.n, q.count));
    drive(q.n - 1, q.count);
  }
  function drawVerdict() {
    screen.classList.add('told');
    screen.querySelectorAll('.answer').forEach((b, i) => { b.disabled = true; if (i + 1 === verdict.right) b.classList.add('good'); else if (i + 1 === verdict.chosen) b.classList.add('bad'); });
    screen.querySelectorAll('.road i')[q.n - 1]?.classList.add(marks[q.n - 1] ? 'good' : 'bad');
    drive(q.n, q.count);
  }
  function drawResult() {
    const words = result.words || {}, wrong = list(result.wrong);
    screen.className = '';
    screen.replaceChildren(
      h('header', {}, h('h1', {}, str(words.title))),
      h('section', { class: 'end' },
        h('div', { class: result.passed ? 'score good' : 'score' }, h('strong', {}, `${Number(result.right) || 0}/${Number(result.count) || 0}`), h('span', {}, str(words.verdict))),
        h('div', { class: 'review' }, h('h2', {}, str(wrong.length ? words.review : words.perfect)),
          h('ul', {}, wrong.map((w) => h('li', {}, h('p', {}, str(w[0])), h('strong', {}, str(w[1]))))),
          h('button', { class: 'go', onclick: () => post('leave') }, str(words.done)))),
      road(result.count, result.count));
    drive(result.count, result.count);
  }

  addEventListener('message', (e) => {
    const m = e.data;
    if (!m || typeof m !== 'object') return;
    if (m.pad) return press({ up: 'arrowup', down: 'arrowdown', a: 'enter', b: 'escape' }[m.pad], true);
    if (m.question) {
      if (m.question.n === 1) marks = [];
      [q, verdict, result, answered] = [m.question, null, null, false]; tablet.hidden = false; drawQuestion();
    } else if (m.verdict && q) {
      verdict = m.verdict; marks[q.n - 1] = verdict.right === verdict.chosen; drawVerdict();
    } else if (m.result) {
      [result, q] = [m.result, null]; tablet.hidden = false; drawResult();
    } else if (m.close) { [q, verdict, result] = [null, null, null]; tablet.hidden = true; screen.replaceChildren(); }
  });
  // True when the key did something. A controller has no Enter of its own: it answers with what is lit.
  function press(k, pad) {
    if (tablet.hidden || !k) return false;
    if (q) {
      const i = 'abcde'.includes(k) && k.length === 1 ? 'abcde'.indexOf(k) : /^[1-5]$/.test(k) ? Number(k) - 1 : -1;
      if (i >= 0) { answer(i); return true; }
      const all = [...screen.querySelectorAll('.answer')], now = all.indexOf(document.activeElement);
      if (k === 'arrowdown' || k === 'arrowup') { all[(now + (k === 'arrowdown' ? 1 : all.length - (now < 0 ? 0 : 1))) % all.length]?.focus(); return true; }
      if (pad && k === 'enter' && now >= 0) { answer(now); return true; }
      if (!pad && k === 'escape') { post('leave'); return true; } // the test ends there
    } else if (result && (k === 'enter' || k === 'escape')) { post('leave'); return true; }
    return false;
  }
  addEventListener('keydown', (e) => { if (!e.repeat && press(e.key.toLowerCase())) e.preventDefault(); });
  post('ready');
})();
