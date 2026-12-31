/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The server's own pictures of items (docs/xel_core/configuration/items.md). The Luau side says which file an item has and
// gives it in parts, as base64; each file is asked for once, when an item that has it is first drawn. Until it is there, and
// when it is no good, the item has its usual picture. The page of xel_wheel has a copy of this file.
'use strict';

const OwnPictures = (() => {
  const FILE = /^[\w-][\w.-]{0,75}\.(png|webp)$/i;
  const BASE64 = /^[A-Za-z0-9+/]+={0,2}$/;
  const PARTS = 16; // the most a file comes in
  const AT_ONCE = 4; // files on their way at the same time
  const NAMES = 100; // items asked about in one go

  let files = new Map(); // item -> its file, '' when it has none
  let pictures = new Map(); // file -> {cls, long}, or null: on its way, or no good
  let unasked = new Set(); // items
  let queue = []; // files
  let busy = 0;
  let turn = 0; // answers to what was asked before `reset` are old
  let made = 0;
  const usual = new WeakMap(); // element -> how to draw the item's usual picture
  const rules = document.head.appendChild(document.createElement('style'));

  async function ask(route, body) {
    try {
      return (await (await fetch(`/${route}`, { method: 'POST', body: JSON.stringify(body) })).json()) ?? {};
    } catch {
      return {};
    }
  }

  // The item's own picture if it is there, else the one `plain` draws, which gives way when the other comes.
  function draw(name, plain) {
    const own = pictures.get(files.get(name));
    let el;
    if (own) {
      el = document.createElement('span');
      el.className = `icon shot own ${own.cls}`;
      el.setAttribute('aria-hidden', 'true');
      el.style.setProperty('--long', own.long); // how much wider than high, as in items.js
    } else el = plain();
    el.dataset.item = name;
    usual.set(el, plain);
    if (name && !files.has(name) && !unasked.has(name)) {
      if (!unasked.size) setTimeout(askNames, 0);
      unasked.add(name);
    }
    return el;
  }

  function redraw(fits) {
    for (const el of document.querySelectorAll('[data-item]')) {
      if (usual.has(el) && fits(el.dataset.item)) el.replaceWith(draw(el.dataset.item, usual.get(el)));
    }
  }

  async function askNames() {
    const all = [...unasked];
    const now = turn;
    unasked = new Set();
    for (const name of all) files.set(name, '');
    for (let i = 0; i < all.length; i += NAMES) {
      const names = all.slice(i, i + NAMES);
      const answer = await ask('itemImages', { names });
      if (now !== turn) return;
      for (const name of names) {
        const file = Object.hasOwn(answer.files ?? {}, name) ? answer.files[name] : '';
        if (typeof file !== 'string' || !FILE.test(file) || file.includes('..')) continue;
        files.set(name, file);
        if (pictures.has(file)) { if (pictures.get(file)) redraw((of) => of === name); } else {
          pictures.set(file, null);
          queue.push(file);
        }
      }
      next();
    }
  }

  function next() {
    while (busy < AT_ONCE && queue.length) {
      busy++;
      load(queue.shift()).finally(() => { busy--; next(); });
    }
  }

  async function load(file) {
    const now = turn;
    let data = '';
    for (let part = 1, parts = 1; part <= parts; part++) {
      const answer = await ask('itemImage', { file, part });
      if (now !== turn) return;
      if (answer.text === false) return void ask('itemImageBad', { file }); // the server has it, this game doesn't
      if (typeof answer.text !== 'string' || !(answer.parts <= PARTS)) return;
      data += answer.text;
      parts = answer.parts;
    }
    const image = new Image();
    let good = BASE64.test(data);
    if (good) {
      image.src = `data:image/${file.toLowerCase().endsWith('.png') ? 'png' : 'webp'};base64,${data}`;
      good = await image.decode().then(() => image.naturalWidth > 0, () => false);
    }
    if (now !== turn) return;
    if (!good) return void ask('itemImageBad', { file });
    // One rule for each file: every tile that shows it shares the same picture.
    const cls = `own-${++made}`;
    rules.sheet.insertRule(`.shot.${cls} { background: url("${image.src}") center / contain no-repeat; }`, rules.sheet.cssRules.length);
    pictures.set(file, { cls, long: Math.min(6, Math.max(1, image.naturalWidth / image.naturalHeight)) });
    redraw((name) => files.get(name) === file);
  }

  // Other pictures, or other items that have one: all is asked again.
  function reset() {
    turn++;
    files = new Map();
    pictures = new Map();
    unasked = new Set();
    queue = [];
    while (rules.sheet.cssRules.length) rules.sheet.deleteRule(0);
    redraw(() => true);
  }

  return { draw, reset };
})();
