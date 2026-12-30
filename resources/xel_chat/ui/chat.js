/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The chat as it is drawn. The Luau side reads the keyboard and sends what to show; this page never takes
// the focus and sends nothing but `ready`.
'use strict';

// `init.locale` replaces these by key. {name} is filled in here.
const DEFAULT_STRINGS = {
  "placeholder_chat": "Say something to those nearby",
  "placeholder_command": "Type a command",
  "paste_again": "once more to paste",
  "copy_again": "once more to copy",
  "ooc": "OOC",
  "whisper_from": "From {name}",
  "whisper_to": "To {name}",
  "server": "Announcement"
};

// The skin without `theme.style`: the same as the other pages of the framework.
const DEFAULT_STYLE = 'game';
const KEEP = 100; // lines
const SUGGESTIONS = 6;
const KINDS = ['near', 'say', 'me', 'do', 'whisper', 'system', 'server'];

(() => {
  const log = document.getElementById('log');
  const entry = document.getElementById('entry');
  const typed = document.getElementById('typed');
  const [before, caret, after] = typed.children;
  const placeholder = document.getElementById('placeholder');
  const suggest = document.getElementById('suggest');

  let strings = { ...DEFAULT_STRINGS };
  let fade = 8000;
  let open = false;
  let command = false;
  let back = 0; // how many lines the log is scrolled up
  let shift = 0; // how far the typed text is pushed left
  const lines = []; // {el, born, timer}, the oldest first

  // ---------------------------------------------------------------- values from Luau

  const text = (value) => (value === null || value === undefined || typeof value === 'object' ? '' : String(value));
  // An empty table may arrive as {}: anything that isn't an array is an empty list.
  const list = (value) => (Array.isArray(value) ? value : []);
  const number = (value, fallback) => (Number.isFinite(Number(value ?? NaN)) ? Number(value) : fallback);
  const within = (value, low, high) => Math.max(low, Math.min(high, value));
  const t = (key, vars = {}) => strings[key].replace(/\{(\w+)\}/g, (all, name) => (Object.hasOwn(vars, name) ? vars[name] : all));

  function h(tag, className, ...children) {
    const el = document.createElement(tag);
    if (className) el.className = className;
    el.append(...children);
    return el;
  }

  // ---------------------------------------------------------------- colours and theme

  const HEX = /^#[0-9a-f]{6}$/i;
  const DARK = [24, 23, 32];
  const WHITE = [255, 255, 255];
  const css = (color) => `rgb(${color.map(Math.round).join(' ')})`;
  const mix = (a, b, share) => a.map((v, i) => v + (b[i] - v) * share);
  const rgb = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));
  const given = (color) => (list(color).length === 3 && color.every((v) => Number.isFinite(v)) ? color.map((v) => within(v, 0, 255)) : null);

  function contrast(a, b) {
    const [x, y] = [a, b].map((color) => {
      const [r, g, bl] = color.map((v) => (v / 255 <= 0.04045 ? v / 255 / 12.92 : ((v / 255 + 0.055) / 1.055) ** 2.4));
      return 0.2126 * r + 0.7152 * g + 0.0722 * bl + 0.05;
    });
    return Math.max(x, y) / Math.min(x, y);
  }

  // A script's colour, lightened as far as it takes to read on the dark behind a line.
  function readable(color) {
    for (let share = 0; share < 1; share += 0.1) if (contrast(mix(color, WHITE, share), DARK) >= 5) return css(mix(color, WHITE, share));
    return css(WHITE);
  }
  const textOn = (color) => (contrast(WHITE, color) >= contrast(DARK, color) ? WHITE : DARK);

  // The same fields as in the other pages; those a chat has no use for are ignored.
  function applyTheme(theme) {
    const root = document.documentElement;
    root.removeAttribute('style');
    root.dataset.style = ['game', 'glass'].includes(theme?.style) ? theme.style : DEFAULT_STYLE;
    const own = getComputedStyle(root);
    const pick = (name) => rgb([theme?.[name], own.getPropertyValue(`--${name}`).trim(), '#808080'].find((v) => HEX.test(v)));
    const set = (name, value) => root.style.setProperty(`--${name}`, value);
    const surface = pick('surface');
    let ink = pick('text');
    if (contrast(ink, surface) < 4.5) ink = textOn(surface);
    const accent = pick('accent');
    set('surface', css(surface));
    set('text', css(ink));
    set('accent', css(accent));
    set('on-accent', css(textOn(accent)));
    if (typeof theme?.glass === 'number' && theme.glass >= 0 && theme.glass <= 1) set('glass', theme.glass);
    if (typeof theme?.radius === 'number' && theme.radius >= 0 && theme.radius <= 40) set('radius', theme.radius);
    if (typeof theme?.font === 'string' && /^[\p{L}\p{N} ,'"_-]{1,200}$/u.test(theme.font)) set('font', `${theme.font}, ${own.getPropertyValue('--font').trim()}`);
  }

  // ---------------------------------------------------------------- lines

  function build(message) {
    const kind = KINDS.includes(message.kind) ? message.kind : 'system';
    const words = text(message.text);
    const author = text(message.author);
    const color = given(message.color);
    const name = (label) => {
      const el = h('b', 'name', label);
      if (color) el.style.color = readable(color);
      return el;
    };
    const parts = [];

    const tag = text(message.tag?.text);
    if (tag) {
      const el = h('span', 'tag', tag);
      if (message.tag.staff === true) el.classList.add('staff'); // a player may hide these (/ui), not the others
      const back = given(message.tag.color);
      if (back) { el.style.background = css(back); el.style.color = css(textOn(back)); }
      parts.push(el);
    }
    if (kind === 'say') parts.push(h('span', 'mark', t('ooc')));
    if (kind === 'server') parts.push(h('span', 'mark', t('server')));

    if (kind === 'me') parts.push(author ? name(author) : '', ' ', words);
    else if (kind === 'do') parts.push(words, ...(author ? [' ', h('small', '', `(${author})`)] : []));
    else if (kind === 'whisper') {
      const to = text(message.to);
      if (to || author) parts.push(name(to ? t('whisper_to', { name: to }) : t('whisper_from', { name: author })), ' ');
      parts.push(words);
    } else {
      if (author) parts.push(name(author), ' ');
      const said = h('span', '', words);
      if (color && !author) said.style.color = readable(color); // no name to colour: the words take it
      parts.push(said);
    }

    const el = h('div', 'line', h('div', 'fold', h('p', '', ...parts)));
    el.dataset.kind = kind;
    return el;
  }

  function addLine(message) {
    const line = { el: build(message), born: performance.now() };
    lines.push(line);
    log.append(line.el);
    while (lines.length > KEEP) {
      const old = lines.shift();
      clearTimeout(old.timer);
      old.el.remove();
    }
    if (open) { if (back) back += 1; } else expire(line);
    place();
  }

  // Closed, a line goes once it has been up for its time. Open, they all stay.
  function expire(line) {
    clearTimeout(line.timer);
    line.timer = setTimeout(() => { line.el.dataset.gone = ''; }, Math.max(0, line.born + fade - performance.now()));
  }

  // Keeps the right line at the bottom: the newest, or the one scrolled to.
  function place() {
    const top = (i) => lines[i].el.offsetTop + lines[i].el.offsetHeight - log.clientHeight;
    back = within(back, 0, Math.max(0, lines.length - 1));
    while (back > 0 && top(lines.length - back) <= 0) back -= 1; // already at the very first line
    log.scrollTop = lines.length ? top(lines.length - 1 - back) : 0;
    log.toggleAttribute('data-above', open && log.scrollTop > 1);
    log.toggleAttribute('data-below', open && back > 0);
  }

  // ---------------------------------------------------------------- the line being typed

  function type(message) {
    const letters = [...text(message.text)];
    const at = within(Math.round(number(message.caret, letters.length)), 0, letters.length);
    // The chosen part ends or begins at the caret.
    const from = within(Math.round(number(message.from, at)), 0, letters.length);
    const to = within(Math.round(number(message.to, at)), from, letters.length);
    const part = (start, end) => {
      const words = letters.slice(start, end).join('');
      const marked = start < to && end > from;
      const cut = [Math.max(start, from), Math.min(end, to)];
      if (!marked) return [words];
      return [letters.slice(start, cut[0]).join(''), h('mark', '', letters.slice(cut[0], cut[1]).join('')), letters.slice(cut[1], end).join('')];
    };
    before.replaceChildren(...part(0, at));
    after.replaceChildren(...part(at, letters.length));
    placeholder.hidden = letters.length > 0;
    caret.getAnimations().forEach((blink) => { blink.currentTime = 0; }); // solid while typing
    follow();
  }

  function follow() {
    const room = entry.clientWidth - 2 * typed.offsetLeft;
    const x = caret.offsetLeft;
    const ahead = room * 0.12;
    if (x - shift > room) shift = x - room + (after.textContent ? ahead : 0);
    if (x - shift < ahead) shift = x - ahead;
    shift = Math.max(0, Math.min(shift, typed.scrollWidth - room + 2));
    typed.style.transform = `translateX(${-shift}px)`;
  }

  // ---------------------------------------------------------------- messages

  const handlers = {
    init(message) {
      strings = { ...DEFAULT_STRINGS };
      for (const [key, value] of Object.entries(message.locale ?? {})) if (Object.hasOwn(strings, key) && typeof value === 'string') strings[key] = value;
      fade = within(number(message.fadeSeconds, 8), 1, 600) * 1000;
      applyTheme(message.theme);
      document.documentElement.style.setProperty('--safe', `${within(number(message.safeZone, 0), 0, 1) * 10}vh`);
      prompt();
      place();
    },
    line: addLine,
    // What the player chose in /ui: how big the chat is, how tall, how long lines stay, and whether staff tags show.
    options(message) {
      const root = document.documentElement;
      root.style.setProperty('--scale', String(within(number(message.size, 100), 50, 200) / 100));
      root.style.setProperty('--tall', String(within(number(message.height, 100), 20, 300) / 100));
      root.toggleAttribute('data-no-tags', message.tags === false);
      if (typeof message.fade === 'number' && Number.isFinite(message.fade)) {
        fade = within(message.fade, 1, 600) * 1000;
        if (!open) for (const line of lines) expire(line);
      }
      place();
    },
    open(message) {
      const was = open;
      open = message.open === true;
      command = message.command === true;
      document.documentElement.toggleAttribute('data-open', open);
      entry.hidden = !open;
      prompt();
      if (open && !was) {
        shift = 0;
        type({ text: '' });
        for (const line of lines) { clearTimeout(line.timer); delete line.el.dataset.gone; }
      }
      if (!open) {
        back = 0;
        showSuggestions({});
        for (const line of lines) expire(line);
      }
      place();
    },
    typing: type,
    suggest: showSuggestions,
    // The keyboard is ours for a moment, so that the browser takes the next Ctrl+V (a held one comes by itself).
    paste(message) {
      box.hidden = message.on !== true;
      if (box.hidden) { box.blur(); return; }
      copying = text(message.copy);
      box.value = copying;
      for (const ms of [0, 30, 100, 250]) setTimeout(() => { if (!box.hidden) { window.focus(); box.focus({ preventScroll: true }); if (copying) copy(); } }, ms);
      showSuggestions({ items: [copying ? { name: 'Ctrl+C', usage: t('copy_again') } : { name: 'Ctrl+V', usage: t('paste_again') }] });
    },
    scroll(message) {
      if (!open) return;
      back += Math.round(number(message.by, 0));
      place();
    },
    clear() {
      for (const line of lines.splice(0)) { clearTimeout(line.timer); line.el.remove(); }
      back = 0;
      place();
    },
  };

  const box = document.getElementById('paste');
  let copying = ''; // what goes in the clipboard; empty while pasting
  // The browser may want the keys pressed while it has them: then the second Ctrl+C does it.
  function copy() {
    box.select();
    let done = false;
    try { done = document.execCommand('copy'); } catch { /* not allowed without the keys */ }
    if (done) give('');
  }
  const give = (words) => {
    if (box.hidden) return;
    box.hidden = true;
    fetch('/pasted', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ text: String(words ?? '').slice(0, 1000) }) }).catch(() => {});
  };
  box.addEventListener('paste', (e) => { e.preventDefault(); give(e.clipboardData?.getData('text/plain')); });
  box.addEventListener('copy', () => setTimeout(() => give(''), 0));
  box.addEventListener('input', () => give(box.value)); // they went on typing instead
  box.addEventListener('keydown', (e) => { if (['Escape', 'Enter', 'Backspace'].includes(e.key)) { e.preventDefault(); give(''); } });

  function prompt() { placeholder.textContent = t(command ? 'placeholder_command' : 'placeholder_chat'); }

  function showSuggestions(message) {
    const items = list(message.items).slice(0, SUGGESTIONS);
    suggest.hidden = !open || items.length === 0;
    suggest.replaceChildren(...items.map((item, i) => {
      const row = h('div', 'row', h('p', '', h('b', '', text(item.name)), ' ', h('span', '', text(item.usage))));
      if (text(item.help)) row.append(h('small', '', text(item.help)));
      row.toggleAttribute('data-cur', i + 1 === message.at);
      return row;
    }));
    place();
  }

  function start() {
    applyTheme();
    window.addEventListener('message', ({ data }) => {
      if (data && typeof data === 'object' && Object.hasOwn(handlers, data.action)) handlers[data.action](data);
    });
    for (const [target, event] of [[window, 'resize'], [document.fonts, 'loadingdone']]) target.addEventListener(event, () => { place(); follow(); });
    fetch('/ready', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{}' }).catch(() => {});
  }

  // index.html?demo shows the page in an ordinary browser. The game never asks for it.
  document.addEventListener('DOMContentLoaded', () => {
    if (!new URLSearchParams(location.search).has('demo')) { start(); return; }
    const script = h('script');
    script.src = 'demo.js';
    script.onload = start;
    document.head.append(script);
  });
})();
