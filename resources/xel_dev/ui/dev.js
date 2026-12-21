// Draws what client.luau sends: the panel, and the lines that come and go.
'use strict';

const el = (id) => document.getElementById(id);
const h = (tag, text, ...children) => { const e = document.createElement(tag); if (text !== null) e.textContent = text; e.append(...children); return e; };
const list = (v) => (Array.isArray(v) ? v : []);
const LINES = 7;

window.addEventListener('message', ({ data }) => {
  if (!data || typeof data !== 'object') return;
  if ('panel' in data) el('panel').hidden = data.panel !== true;
  if (data.rows) el('rows').replaceChildren(...list(data.rows).flatMap(([name, value]) => [h('dt', String(name)), h('dd', String(value))]));
  if (data.server) {
    el('server').replaceChildren(...list(data.server).map(([name, value, bad]) => {
      const i = h('i', String(value));
      if (bad) i.className = 'bad';
      return h('span', `${name} `, i);
    }));
  }
  if (data.feed) {
    const line = h('li', null, h('time', new Date().toTimeString().slice(0, 8)), String(data.feed.text ?? ''));
    line.dataset.kind = String(data.feed.kind ?? '');
    el('feed').append(line);
    while (el('feed').children.length > LINES) el('feed').firstChild.remove();
    setTimeout(() => line.remove(), data.feed.kind === 'error' ? 20000 : 9000);
  }
});

// To look at it in an ordinary browser: index.html?demo
if (new URLSearchParams(location.search).has('demo')) {
  document.body.style.background = '#4a6f8a';
  const say = (d) => window.postMessage(d, '*');
  say({ panel: true });
  say({ rows: [['x y z', '1200.00  -350.00  12.00'], ['heading', '184°'], ['speed', '13.9 m/s  50 km/h'], ['vehicle', '006fb8715d528cae  92%'], ['hand', 'pistol'], ['work', 'police 2 (off)'], ['place', 'garage #28, 14 m'], ['near', '#3 Marcus Webb, #7 Ana Ruiz'], ['zone', '0']],
    server: [['players', '12'], ['ping', '38 ms'], ['late', '4 ms'], ['fps', '71'], ['errors', '2', true]] });
  say({ feed: { kind: 'event', text: 'Marcus Webb: cash -35 = 465 (Rope)' } });
  say({ feed: { kind: 'event', text: 'Ana Ruiz: place garage #28' } });
  say({ feed: { kind: 'error', text: "my_coffee: server.luau:14: attempt to index nil with 'label'" } });
} else {
  fetch('/ready', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}' }).catch(() => {});
}
