/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The page itself, in a browser without a window, on the made-up data of index.html?demo: keys and the mouse as a
// player uses them. `CHROME=path/to/chrome node tests/page.test.mjs` (Chrome or Edge).
import { mkdtempSync, rmSync, readFileSync, existsSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { spawn } from 'node:child_process';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const chrome = process.env.CHROME;
if (!chrome) { console.error('Set CHROME to a Chrome or Edge program.'); process.exit(2); }
const sleep = (ms) => new Promise((done) => setTimeout(done, ms));

const profile = mkdtempSync(join(tmpdir(), 'xelpage-'));
const browser = spawn(chrome, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
  '--no-first-run', '--autoplay-policy=no-user-gesture-required', '--mute-audio', '--window-size=1920,1080', 'about:blank'], { stdio: 'ignore' });
let socket;
try {
  let port;
  for (let i = 0; i < 100 && !port; i++) {
    await sleep(100);
    const file = join(profile, 'DevToolsActivePort');
    if (existsSync(file)) port = readFileSync(file, 'utf8').split('\n')[0];
  }
  if (!port) throw new Error('the browser never opened');
  const target = (await (await fetch(`http://127.0.0.1:${port}/json/list`)).json()).find((t) => t.type === 'page');
  socket = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise((done) => socket.addEventListener('open', done, { once: true }));
  let next = 0;
  const waiting = new Map();
  socket.addEventListener('message', ({ data }) => {
    const m = JSON.parse(data);
    if (waiting.has(m.id)) { waiting.get(m.id)(m); waiting.delete(m.id); }
  });
  const send = (method, params = {}) => new Promise((done, fail) => {
    const id = ++next;
    waiting.set(id, (m) => (m.error ? fail(new Error(`${method}: ${m.error.message}`)) : done(m.result)));
    socket.send(JSON.stringify({ id, method, params }));
  });
  const page = async (expression) => {
    const r = await send('Runtime.evaluate', { expression, returnByValue: true, awaitPromise: true });
    if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description ?? r.exceptionDetails.text);
    return r.result.value;
  };
  const KEY = { Enter: 13, ArrowDown: 40, ArrowUp: 38 };
  const key = async (name) => {
    await send('Input.dispatchKeyEvent', { type: 'keyDown', key: name, code: name, windowsVirtualKeyCode: KEY[name], text: name === 'Enter' ? '\r' : undefined });
    await send('Input.dispatchKeyEvent', { type: 'keyUp', key: name, code: name, windowsVirtualKeyCode: KEY[name] });
    await sleep(50);
  };
  const pointAt = async (selector) => {
    const [x, y] = await page(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y });
    await sleep(50);
  };
  // The citizen ids the page asked to play.
  const played = () => page(`window.demo.posts.filter(([route]) => route === 'characterSelect').map(([, body]) => body.citizenid)`);
  const people = async () => page(`window.demo.people.map((p) => p.citizenid)`);
  const open = async (screen) => {
    await send('Page.enable');
    await send('Page.navigate', { url: `${pathToFileURL(join(root, 'resources/xel_core/ui/index.html'))}?demo=${screen}&clean` });
    for (let i = 0; i < 50; i++) {
      await sleep(100);
      if (await page(`document.activeElement?.matches?.('#characters .row') === true`).catch(() => false)) return;
    }
    throw new Error('the list never had the focus');
  };

  let failed = 0;
  const cases = [
    ['Enter plays the chosen one', async (ids) => { await key('Enter'); return [ids[0]]; }],
    ['Down then Enter plays the next one, in one press', async (ids) => { await key('ArrowDown'); await key('Enter'); return [ids[1]]; }],
    ['Enter plays the one the mouse points at, not the one chosen before', async (ids) => {
      await pointAt('#characters .row[data-index="2"]'); await key('Enter'); return [ids[2]];
    }],
    ['Enter after the focus fell on nothing still plays the chosen one', async (ids) => {
      await page(`document.activeElement.blur(), document.body.focus(), 0`); await key('Enter'); return [ids[0]];
    }],
  ];
  for (const [name, run] of cases) {
    try {
      await open('characters');
      const ids = await people();
      const want = await run(ids);
      const got = await played();
      if (JSON.stringify(got) !== JSON.stringify(want)) throw new Error(`played ${JSON.stringify(got)}, wanted ${JSON.stringify(want)}`);
      console.log(`ok   ${name}`);
    } catch (e) {
      failed++;
      console.log(`FAIL ${name}: ${e.message}`);
    }
  }
  // A list that opened while the game was behind another window: the browser turns every request for the focus down, and
  // the keys come from the Luau side alone. They work at once all the same, and what they are on shows.
  try {
    const same = (got, want, what) => { if (JSON.stringify(got) !== JSON.stringify(want)) throw new Error(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };
    const behind = async (screen) => {
      const { identifier } = await send('Page.addScriptToEvaluateOnNewDocument', { source: `
        document.hasFocus = () => false;
        window.refused = true;
        const focus = HTMLElement.prototype.focus;
        HTMLElement.prototype.focus = function (...a) { if (!window.refused) focus.apply(this, a); };` });
      await send('Page.navigate', { url: `${pathToFileURL(join(root, 'resources/xel_core/ui/index.html'))}?demo=${screen}&clean` });
      await sleep(900);
      await send('Page.removeScriptToEvaluateOnNewDocument', { identifier });
      same(await page('document.activeElement === document.body'), true, 'the focus is on nothing');
    };
    const hand = async (message) => { await page(`UI.handlers.typed(${JSON.stringify(message)}), 0`); await sleep(60); };
    const on = () => page(`[...document.querySelectorAll('[data-at]')].map((el) => el.dataset.index ?? el.textContent)`);
    await behind('characters');
    const ids = await people();
    same(await on(), ['0'], 'where the keys are as it opens');
    await hand({ keys: ['down'] });
    same(await on(), ['1'], 'down');
    if (await page(`getComputedStyle(document.querySelector('[data-at]')).backgroundColor === getComputedStyle(document.querySelector('.row[data-index="2"]')).backgroundColor`)) throw new Error('nothing shows which row the keys are on');
    await hand({ keys: ['tab'] });
    same(await on(), ['2'], 'tab');
    await hand({ keys: ['up'] });
    await hand({ text: '\r' });
    same(await played(), [ids[1]], 'Enter plays that one');
    // The game is in front again: the focus is real, on the same row, and nothing is marked any more.
    await behind('characters');
    await hand({ keys: ['down'] });
    await page(`window.refused = false, window.dispatchEvent(new Event('focus')), 0`);
    await sleep(60);
    same([await on(), await page('document.activeElement.dataset.index')], [[], '1'], 'back in front');
    await key('ArrowUp');
    same(await page('document.activeElement.dataset.index'), '0', 'its own keys go on from there');
    // Let go of for a moment, to be taken again: a key that falls in there goes on from the same row.
    await open('characters');
    await key('ArrowDown');
    await page(`document.hasFocus = () => false, HTMLElement.prototype.focus = () => {}, document.activeElement.blur(), 0`);
    await hand({ keys: ['down'] });
    same(await on(), ['2'], 'a key while the focus is away');
    // It believes it has the keyboard, and no key comes by itself: what the Luau side hands over counts, once. After a key of its own it doesn't.
    await open('characters');
    await page('document.hasFocus = () => true, 0');
    await hand({ keys: ['down'] });
    same(await page('document.activeElement.dataset.index'), '0', 'its own key is waited for first');
    await sleep(300);
    same(await page('document.activeElement.dataset.index'), '1', 'none came');
    same(await page(`window.demo.posts.filter(([route]) => route === 'unfocused').length > 0`), true, 'the keyboard is asked for again');
    await hand({ keys: ['up'] });
    await key('ArrowUp');
    await sleep(350);
    same(await page('document.activeElement.dataset.index'), '0', 'its own and the same one handed over');
    await key('ArrowDown');
    await hand({ keys: ['down'] });
    await sleep(350);
    same(await page('document.activeElement.dataset.index'), '1', 'not twice');
    console.log('ok   opened behind another window: arrows, Tab and Enter work with the focus refused, and it lands on the same row later');
  } catch (e) { failed++; console.log(`FAIL opened behind another window: ${e.message}`); }
  cases.push([]);
  // A sound that goes on: played over and over with nothing shown, until it is told to stop, or nobody says it any more.
  try {
    await open('characters');
    await page(`(() => { const play = HTMLMediaElement.prototype.play; HTMLMediaElement.prototype.play = function () { window.heard = this; return play.call(this); }; })()`);
    const say = async (message, ms = 400) => { await page(`window.postMessage(${JSON.stringify({ action: 'sound', ...message })}, '*'), 0`); await sleep(ms); };
    const now = () => page(`window.heard ? { on: !window.heard.paused, at: window.heard.currentTime, long: window.heard.duration, loop: window.heard.loop, volume: window.heard.volume, file: window.heard.src.split('/').pop() } : null`);
    const want = (got, value, what) => { if (got !== value) throw new Error(`${what}: ${got} instead of ${value}`); };
    const before = await page('document.body.innerHTML');
    await say({ name: '../main', volume: 1 });
    want(await now(), null, 'only our files');
    await say({ name: 'ring', volume: 0.6 }, 900);
    let a = await now();
    want(a.on, true, 'it plays'); want(a.loop, true, 'over and over'); want(a.volume, 0.6, 'how loud'); want(a.file, 'ring.ogg', 'which');
    if (!(a.at > 0.2 && a.long > 0.5)) throw new Error(`it does not move on: ${JSON.stringify(a)}`);
    want(await page('document.body.innerHTML'), before, 'something shows');
    await say({ name: 'tone', volume: 0.2 });
    want((await now()).file, 'tone.ogg', 'the other');
    await say({});
    want((await now()).on, false, 'told to stop');
    await say({ name: 'ring', volume: 0.1 }, 4000);
    want((await now()).on, true, 'before five seconds');
    await sleep(1600);
    want((await now()).on, false, 'nobody says it any more');
    // Stopped before the file was there.
    await page(`window.postMessage({ action: 'sound', name: 'tone', volume: 1 }, '*'), window.postMessage({ action: 'sound' }, '*'), 0`);
    await sleep(500);
    want((await now()).on, false, 'stopped at once');
    console.log('ok   a sound that goes on: played with nothing shown, and it stops by itself');
  } catch (e) { failed++; console.log(`FAIL a sound that goes on: ${e.message}`); }
  cases.push([]);
  // Change look: a button, and Space, only where xel_character runs; it plays the one chosen and asks for a new look.
  // A new character makes their own face or takes a ready-made look: only what was chosen is offered, and an own face is
  // sent without the outfit of a ready-made one.
  try {
    const models = `{ m: [{ id: 'face', label: 'Your own face', model: 'f1', made: true }, { id: 'm_casual', label: 'Casual', model: 'a1' },
      { id: 'm_suit', label: 'Suit', model: 'a4' }], f: [{ id: 'fface', label: 'Your own face', model: 'f2', made: true }, { id: 'f_casual', label: 'Casual', model: 'b1' }] }`;
    const list = async (canLook) => {
      await open('characters');
      await page(`window.postMessage({ action: 'characters', open: true, max: 4, canDelete: true, canLook: ${canLook}, list: window.demo.people, models: ${models} }, '*'), 0`);
      await sleep(300);
      return page(`[...document.querySelectorAll('#characters button')].some((b) => /Change look/.test(b.textContent))`);
    };
    const space = async () => {
      await send('Input.dispatchKeyEvent', { type: 'keyDown', key: ' ', code: 'Space', windowsVirtualKeyCode: 32, text: ' ' });
      await send('Input.dispatchKeyEvent', { type: 'keyUp', key: ' ', code: 'Space', windowsVirtualKeyCode: 32 });
      await sleep(100);
    };
    const asked = () => page(`window.demo.posts.filter(([route]) => route === 'characterSelect').map(([, body]) => body)`);
    if (await list(false)) throw new Error('Change look without xel_character');
    await space();
    if ((await asked()).length) throw new Error(`Space played without xel_character: ${JSON.stringify(await asked())}`);
    if (!(await list(true))) throw new Error('no Change look with xel_character');
    const ids = await people();
    await space();
    const got = await asked();
    if (JSON.stringify(got) !== JSON.stringify([{ citizenid: ids[0], look: true }])) throw new Error(`asked ${JSON.stringify(got)}`);

    await list(true);
    await page(`document.querySelector('#characters .row[data-index="3"]').click(), 0`);
    await sleep(400);
    const form = () => page(`(() => {
      const label = (name) => [...document.querySelectorAll('#characters .field .label')].find((s) => s.textContent === name);
      const shown = (el) => { for (let e = el; e && e.id !== 'characters'; e = e.parentElement) if (e.hidden) return false; return !!el; };
      const style = label('Style');
      return { own: [...document.querySelectorAll('#characters .segment')].find((s) => s.textContent === 'Make my own')?.getAttribute('aria-checked'),
        hint: shown([...document.querySelectorAll('#characters p.aside')].find((p) => /right after/.test(p.textContent))),
        styles: shown(style) ? [...style.parentElement.querySelectorAll('.segment')].map((s) => s.textContent) : [],
        shows: window.demo.posts.filter(([route]) => route === 'characterLook').map(([, b]) => b.model).at(-1) };
    })()`);
    const choose = async (name) => { await page(`[...document.querySelectorAll('#characters .segment')].find((s) => s.textContent === ${JSON.stringify(name)}).click(), 0`); await sleep(300); };
    const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
    same(await form(), { own: 'true', hint: true, styles: [], shows: 'f1' }, 'a new character');
    await choose('Ready-made');
    same(await form(), { own: 'false', hint: false, styles: ['Casual', 'Suit'], shows: 'a1' }, 'ready-made');
    await choose('Make my own');
    same(await form(), { own: 'true', hint: true, styles: [], shows: 'f1' }, 'their own again');
    await page(`(() => {
      const fill = { 'First name': 'Lena', 'Last name': 'Park', Month: '5', Day: '12', Year: '1995', Nationality: 'Canadian' };
      for (const input of document.querySelectorAll('#characters input')) {
        const v = fill[input.getAttribute('aria-label')];
        if (v !== undefined) { input.value = v; input.dispatchEvent(new Event('input', { bubbles: true })); }
      }
      [...document.querySelectorAll('#characters button')].find((b) => /Create character/.test(b.textContent)).click();
    })(), 0`);
    await sleep(200);
    const made = await page(`window.demo.posts.filter(([route]) => route === 'characterCreate').map(([, body]) => body)`);
    same(made.map(({ model, preset, sex }) => ({ model, preset, sex })), [{ model: 'face', preset: undefined, sex: 'm' }], 'created');
    console.log('ok   Change look only with xel_character, and a new character makes their own face or takes one ready');
  } catch (e) {
    failed++;
    console.log(`FAIL Change look and the new character's look: ${e.message}`);
  }
  cases.push([]);
  // Names over the world: in the prompt's own hand, where the Luau side says, and nothing where it says 0.
  try {
    await open('characters');
    const at = await page(`(async () => {
      const post = (data) => window.postMessage(data, '*');
      post({ action: 'worldLabels', list: ['Furnace', 'Rock'] });
      post({ action: 'worldLabelsAt', at: [0.5, 0, 1, 0, 0, 0] });
      await new Promise((done) => setTimeout(done, 100));
      const [one, two] = document.querySelectorAll('#labels span');
      const r = one.getBoundingClientRect(), look = getComputedStyle(one), prompt = getComputedStyle(document.querySelector('#prompt') ?? one);
      const W = innerWidth, H = innerHeight;
      return { x: Math.round(r.x + r.width / 2) - Math.round(W / 2 + H / 4), bottom: Math.round(r.bottom) - Math.round(H / 2), text: one.textContent, shown: look.opacity, hidden: getComputedStyle(two).opacity,
        caps: one.className, font: look.fontFamily, upper: look.textTransform, colour: look.color, edge: look.textShadow !== 'none' };
    })()`);
    const want = { x: 0, text: 'Furnace', shown: '1', hidden: '0', caps: 'caps outlined', upper: 'uppercase', edge: true };
    for (const [k, v] of Object.entries(want)) if (at[k] !== v) throw new Error(`${k}: ${JSON.stringify(at[k])} instead of ${JSON.stringify(v)}`);
    if (Math.abs(at.bottom) > 4 || !/Barlow/.test(at.font)) throw new Error(JSON.stringify(at));
    console.log('ok   names over the world, in the hand of the prompt, where they are said to be');
    cases.push([]);
  } catch (e) {
    failed++;
    cases.push([]);
    console.log(`FAIL names over the world: ${e.message}`);
  }
  // Its own files measured, as client/page.luau asks once a visit: one missing or shorter is told back, a bigger one
  // (CRLF line ends) and names outside ui/ aren't.
  try {
    await open('characters');
    const bad = await page(`(async () => {
      const demoFetch = window.fetch;
      const sizes = { '/ui/main.js': 500, '/ui/main.css': 900, '/ui/index.html': 2000 };
      window.fetch = async (url, options) => {
        if (options?.method === 'POST') return demoFetch(url, options);
        if (!(url in sizes)) return { ok: false, arrayBuffer: async () => new ArrayBuffer(0) };
        return { ok: true, arrayBuffer: async () => new ArrayBuffer(sizes[url]) };
      };
      window.postMessage({ action: 'files', files: { 'ui/main.js': 1000, 'ui/main.css': 900, 'ui/index.html': 1500, 'ui/gone.js': 10, '../x': 5 } }, '*');
      for (let i = 0; i < 50 && !window.demo.posts.some(([route]) => route === 'files'); i++) await new Promise((done) => setTimeout(done, 20));
      return window.demo.posts.find(([route]) => route === 'files')?.[1].bad;
    })()`);
    const want = [{ file: 'ui/main.js', size: 500 }, { file: 'ui/gone.js', size: -1 }];
    if (JSON.stringify(bad) !== JSON.stringify(want)) throw new Error(`${JSON.stringify(bad)} instead of ${JSON.stringify(want)}`);
    console.log('ok   its own files measured: the short and the missing told back, nothing else');
  } catch (e) {
    failed++;
    console.log(`FAIL its own files measured: ${e.message}`);
  }
  cases.push([]);
  // The outfit line: what is dragged there is put on, what is dragged from there is taken off.
  try {
    const start = async (screen) => {
      await send('Page.navigate', { url: `${pathToFileURL(join(root, 'resources/xel_core/ui/index.html'))}?demo=${screen}&clean` });
      for (let i = 0; i < 50 && !(await page(`!!document.querySelector('.tray[data-side="player"] .tile')`).catch(() => false)); i++) await sleep(100);
    };
    const middle = (selector) => page(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    const mouse = (type, x, y) => send('Input.dispatchMouseEvent', { type, x, y, button: type === 'mouseMoved' ? undefined : 'left', buttons: type === 'mouseReleased' ? 0 : 1, clickCount: 1 });
    const drag = async (from, to) => {
      const a = await middle(from);
      const b = await middle(to);
      await mouse('mousePressed', ...a);
      for (const k of [0.3, 0.7, 1]) await mouse('mouseMoved', a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k);
      await mouse('mouseReleased', ...b);
      await sleep(120);
    };
    const same = (got, want, what) => { if (JSON.stringify(got) !== JSON.stringify(want)) throw new Error(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };
    const posts = () => page(`window.demo.posts.filter(([route]) => /^inventory(Use|Fold|Move|Drop)$/.test(route))`);
    const mine = (slot) => `.tile[data-side="player"][data-slot="${slot}"]`;
    const place = (slot) => `.worn [data-slot="${slot}"]`;
    const click = async (selector) => { const [x, y] = await middle(selector); await mouse('mousePressed', x, y); await mouse('mouseReleased', x, y); await sleep(120); };
    const shown = () => page(`!!document.querySelector('.worn') && document.querySelector('.worn').getClientRects().length > 0`);
    const full = () => page(`[...document.querySelectorAll('.worn .tile:not(.empty)')].map((e) => Number(e.dataset.slot))`);
    await start('outfit');
    same(await shown(), false, 'closed until asked for');
    if (process.env.SHOT) { const { data } = await send('Page.captureScreenshot', { format: 'png' }); (await import('node:fs')).writeFileSync(`${process.env.SHOT}-0.png`, data, 'base64'); }
    await click('.shirt');
    same(await shown(), true, 'opened by the shirt');
    same(await full(), [1, 6, 11], 'a hat, a watch and their clothes');
    if (process.env.SHOT) { const { data } = await send('Page.captureScreenshot', { format: 'png' }); (await import('node:fs')).writeFileSync(`${process.env.SHOT}-1.png`, data, 'base64'); }
    await drag(mine(16), place(5));
    same(await posts(), [['inventoryUse', { slot: 16 }]], 'glasses put on, wherever they are let go of');
    same(await full(), [1, 2, 6, 11], 'in their own place');
    await drag(place(1), mine(25));
    same((await posts()).at(-1), ['inventoryUse', { slot: 14 }], 'the hat taken off');
    same(await full(), [2, 6, 11], 'its place is empty');
    await drag(mine(3), place(1));
    same((await posts()).length, 2, 'water is not worn');
    same(await page(`!!document.querySelector('.details .error')`), true, 'and it says so');
    await drag(place(11), mine(25));
    same((await posts()).at(-1), ['inventoryFold', {}], 'the clothes folded');
    await click('.shirt');
    same(await shown(), false, 'closed by the shirt');
    await start('inventory&wear');
    await click('.shirt');
    same(await page(`[!!document.querySelector('.tray[data-side="player"] .worn'), !!document.querySelector('.tray[data-side="other"] .worn')]`), [true, false], 'with the pockets, whatever else is open');
    if (process.env.SHOT) { const { data } = await send('Page.captureScreenshot', { format: 'png' }); (await import('node:fs')).writeFileSync(`${process.env.SHOT}-2.png`, data, 'base64'); }
    same(await full(), [1, 6, 11], 'a hat, a watch and their clothes there too');
    // Without the mouse: up from the pockets into the line, page down closes it.
    const key = async (name) => { await send('Input.dispatchKeyEvent', { type: 'keyDown', key: name, code: name }); await send('Input.dispatchKeyEvent', { type: 'keyUp', key: name, code: name }); await sleep(80); };
    await page(`document.querySelector('.tile[data-side="player"][data-slot="1"]').focus()`);
    await key('ArrowUp');
    same(await page(`[document.activeElement.dataset.side, document.activeElement.dataset.slot]`), ['worn', '1'], 'up from the first row');
    await key('ArrowDown');
    same(await page(`document.activeElement.dataset.side`), 'player', 'and down again');
    await key('PageUp');
    await key('PageDown');
    same(await shown(), false, 'closed by page down');
    await start('inventory');
    same(await page(`document.querySelectorAll('.shirt, .worn').length`), 0, 'no shirt where nothing is worn');
    console.log('ok   the outfit line: put on, taken off, folded, refused');
  } catch (e) {
    failed++;
    console.log(`FAIL the outfit line: ${e.message}`);
  }
  cases.push([]);
  // An amount with a controller: A goes on from it, and never opens the platform's board (X does).
  try {
    await send('Page.navigate', { url: `${pathToFileURL(join(root, 'resources/xel_core/ui/index.html'))}?demo=inventory&clean` });
    await sleep(900);
    await page(`window.boards = 0, window.SixMPad = { openKeyboard: () => { window.boards++; } }, 0`);
    const press = async (key) => { await page(`UI.handlers.typed({ free: true, pad: true, keys: ['${key}'] }), 0`); await sleep(60); };
    const field = `document.querySelector('.stepper input')`;
    const [x, y] = await page(`(() => { const r = document.querySelector('.tray[data-side="player"] .count').closest('.tile').getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    for (const type of ['mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
    await sleep(60);
    await page(`document.querySelector('#inventory [data-action="drop"]').click(), 0`);
    await sleep(100);
    if (!(await page(`document.activeElement === ${field}`))) await page(`${field}.focus(), 0`);
    const was = Number(await page(`${field}.value`));
    await press('left');
    if (Number(await page(`${field}.value`)) !== was - 1) throw new Error(`left: ${await page(`${field}.value`)} after ${was}`);
    await press('accept');
    if (await page('window.boards')) throw new Error('A opens the board');
    if (await page(`document.activeElement === ${field}`)) throw new Error('A stays on the amount');
    await press('back');
    const shown = await page(`[...document.querySelectorAll('#inventory .acts [data-action]')].filter((b) => b.offsetParent).map((b) => b.dataset.action).join(' ')`);
    if (!/give.*drop.*destroy/.test(shown)) throw new Error(`with a controller only: ${shown}`);
    await page(`document.querySelector('#inventory [data-action="give"]').focus(), 0`);
    if (await page(`getComputedStyle(document.activeElement).outlineStyle`) === 'none') throw new Error('nothing shows which action is chosen');
    console.log('ok   an amount with a controller: left and right change it, A goes on and opens no board; what has no button of its own is there too');
  } catch (e) {
    failed++;
    console.log(`FAIL an amount with a controller: ${e.message}`);
  }
  cases.push([]);
  // The Map tab of /ui: a press is told at once, the list stays where it was scrolled to, Cancel takes it all back.
  try {
    await send('Page.navigate', { url: `${pathToFileURL(join(root, 'resources/xel_core/ui/index.html'))}?demo=edit&scene=map&clean` });
    for (let i = 0; i < 50 && !(await page(`!!document.querySelector('.blip-row')`).catch(() => false)); i++) await sleep(100);
    const click = async (selector) => {
      await page(`document.querySelector(${JSON.stringify(selector)}).scrollIntoView({ block: 'nearest' }), 0`);
      await pointAt(selector);
      const [x, y] = await page(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
      for (const type of ['mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
      await sleep(80);
    };
    const told = () => page(`window.demo.posts.filter(([route]) => route === 'editMap').at(-1)?.[1].map`);
    const saved = () => page(`window.demo.posts.filter(([route]) => route === 'editSave').at(-1)?.[1].ui?.map`);
    const same = (got, want, what) => { if (JSON.stringify(got) !== JSON.stringify(want)) throw new Error(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };
    await click('[data-key="city.banks:off"]');
    same(await told(), { kinds: { 'city.banks': 'off' } }, 'a kind off');
    await click('[data-key="city.banks:always"]');
    same(await told(), { kinds: {} }, 'as the server has it is no choice');
    await page(`document.querySelector('#edit .parts').style.maxHeight = '12rem', 0`);
    await click('[data-key="place.Garage"]');
    same(await page(`document.querySelector('[data-key="place.Garage"]').ariaChecked`), 'false', 'the switch');
    same(await told(), { kinds: { 'place.Garage': 'off' } }, 'a switch off');
    await click('[data-key="every:1:false"]');
    same(Object.values((await told()).kinds), ['off', 'off', 'off', 'off', 'off', 'off'], 'all of one group off');
    await click('[data-key="every:1:true"]');
    same(await told(), { kinds: {} }, 'and back');
    await click('[data-key="city.stores:always"]');
    await click('[data-key="done"]');
    same(await saved(), { kinds: { 'city.stores': 'always' } }, 'saved');
    await page(`window.postMessage({ action: 'edit', open: true, scene: 'map', map: [{ own: true, kinds: [{ key: 'place.A', label: 'A', now: 'on' }] }] }, '*'), 0`);
    await sleep(150);
    await click('[data-key="place.A"]');
    await click('[data-key="cancel"]');
    same((await told()).kinds['place.A'], undefined, 'taken back');
    await page(`window.postMessage({ action: 'edit', open: true, scene: 'map', map: [] }, '*'), 0`);
    await sleep(150);
    same(await page(`[...document.querySelectorAll('#edit .tabs button')].map((b) => b.ariaChecked)`), ['true', 'false'], 'no Map tab without blips');
    console.log('ok   the Map tab: told at once, one press for all, saved or taken back');
  } catch (e) {
    failed++;
    console.log(`FAIL the Map tab: ${e.message}`);
  }
  cases.push([]);
  // A tab of another resource in /ui (client/options.luau): its fields, told at once, reset, saved, or taken back.
  try {
    const click = async (selector) => {
      await page(`document.querySelector(${JSON.stringify(selector)}).scrollIntoView({ block: 'nearest' }), 0`);
      await pointAt(selector);
      const [x, y] = await page(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
      for (const type of ['mousePressed', 'mouseReleased']) await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
      await sleep(80);
    };
    const same = (got, want, what) => { if (JSON.stringify(got) !== JSON.stringify(want)) throw new Error(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };
    const told = () => page(`window.demo.posts.filter(([route]) => route === 'editOptions').at(-1)?.[1].options`);
    const saved = () => page(`window.demo.posts.filter(([route]) => route === 'editSave').at(-1)?.[1].ui?.options`);
    const fields = [{ id: 'size', label: 'Text size', kind: 'range', min: 70, max: 150, step: 10, now: 100, unit: '%' }, { id: 'tags', label: 'Staff tags', kind: 'check', now: true }];
    const openWith = async () => {
      await page(`window.postMessage({ action: 'edit', open: false }, '*'), 0`); // the case before may have left it open
      await sleep(150);
      await page(`window.postMessage({ action: 'edit', open: true, scene: 'inventory', map: [], options: [{ owner: 'xel_chat', title: 'Chat', fields: ${JSON.stringify(fields)} }] }, '*'), 0`);
      await sleep(150);
      await click('[data-key="tab:xel_chat"]');
    };
    await openWith();
    same(await page(`document.querySelector('#edit .options-tab output').textContent`), '100%', 'as the resource has it');
    await click('[data-key="xel_chat.size+"]');
    same(await told(), { xel_chat: { size: 110 } }, 'one step up');
    await click('[data-key="Staff tags"]');
    same(await told(), { xel_chat: { size: 110, tags: false } }, 'a switch off');
    await click('[data-key="reset"]');
    same(await told(), {}, 'reset');
    await click('[data-key="xel_chat.size−"]'); // the minus sign, as on the button
    await click('[data-key="done"]');
    same(await saved(), { xel_chat: { size: 90 } }, 'saved');
    await openWith();
    await click('[data-key="xel_chat.size+"]');
    same(await told(), {}, 'back to as the resource has it');
    await click('[data-key="cancel"]');
    same(await told(), { xel_chat: { size: 90 } }, 'taken back');
    console.log('ok   a tab of another resource: told at once, reset, saved or taken back');
  } catch (e) {
    failed++;
    console.log(`FAIL a tab of another resource: ${e.message}`);
  }
  cases.push([]);
  // The character screen: choices that come in several messages, those without a picture, and Random, which leaves them out.
  try {
    await send('Page.navigate', { url: pathToFileURL(join(root, 'resources/xel_character/ui/index.html')).href });
    await sleep(700);
    const says = (m) => page(`window.postMessage(${JSON.stringify(m)}, '*'), 0`);
    await page(`window.told = [], window.addEventListener('told', (e) => window.told.push(e.detail)), 0`);
    await says({ action: 'stock', parts: { top: 'aaaaaaa1|aaaaaaa2 aaaaaaa3' } });
    await says({ action: 'stock', parts: { top: 'bbbbbbb1 bbbbbbb2|bbbbbbb3' } });
    await says({ action: 'open', look: { top: 'aaaaaaa1' }, catalogue: [{ id: 'outfit', label: 'Outfit', icon: 'outfit', parts: [
      { id: 'top', label: 'Top', kind: 'tiles', common: 2, sheet: { src: 'sheets/m_top.webp', cols: 10, rows: 11, count: 2 } }] }] });
    await sleep(200);
    const tiles = await page(`[...document.querySelectorAll('#scroll .tile')].map((b) => [b.title, Boolean(b.querySelector('.thumb')), Boolean(b.querySelector('svg'))])`);
    const want = [['1', true, false], ['2', true, false], ['3', false, true], ['4', false, true]];
    if (JSON.stringify(tiles) !== JSON.stringify(want)) throw new Error(JSON.stringify(tiles));
    // What takes long to show is said as soon as it is on the page, what is under the mouse first.
    const seen = () => page(`window.told.filter((t) => t.name === 'seen').at(-1)?.body`);
    await sleep(200);
    if (JSON.stringify(await seen()) !== '{"part":"top","ids":["bbbbbbb1","bbbbbbb3"]}') throw new Error(`seen: ${JSON.stringify(await seen())}`);
    await page(`document.querySelectorAll('#scroll .tile')[3].dispatchEvent(new PointerEvent('pointerenter')), 0`);
    await sleep(300);
    if (JSON.stringify((await seen()).ids) !== '["bbbbbbb3","bbbbbbb1"]') throw new Error(`under the mouse: ${JSON.stringify(await seen())}`);
    for (let i = 0; i < 40; i++) await page(`document.getElementById('random').click(), 0`);
    const picked = await page(`window.told.filter((t) => t.name === 'change').map((t) => t.body.look.top)`);
    if (!picked.length || picked.some((id) => !/^a/.test(id))) throw new Error(`random: ${picked}`);
    await page(`document.querySelectorAll('#scroll .tile')[2].click(), 0`);
    if (await page(`window.told.at(-1).body.look.top`) !== 'bbbbbbb1') throw new Error('the third is not chosen');
    // Escape leaves without a change, once, and only where one may leave.
    const left = async () => { await page(`dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' })), dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', repeat: true })), 0`); return page(`window.told.filter((t) => t.name === 'leave').length`); };
    if (await left() !== 0) throw new Error('left without a face');
    await says({ action: 'open', leave: 'Leave', look: { top: 'aaaaaaa1' }, catalogue: [{ id: 'outfit', label: 'Outfit', icon: 'outfit', parts: [{ id: 'top', label: 'Top', kind: 'tiles', options: [{ id: 'a' }] }] }] });
    await sleep(100);
    if (await left() !== 1) throw new Error('Escape does not leave, or twice');
    console.log('ok   the character screen: choices in several messages, an icon without a picture, random among the usual ones');
  } catch (e) {
    failed++;
    console.log(`FAIL the character screen: ${e.message}`);
  }
  cases.push([]);
  // The character screen with a controller: the arrows go to the nearest button, A chooses, a row of steps is put on along the way.
  try {
    await send('Page.navigate', { url: pathToFileURL(join(root, 'resources/xel_character/ui/index.html')).href + '?demo' });
    await sleep(900);
    await page(`window.told = [], window.addEventListener('told', (e) => window.told.push(e.detail)), 0`);
    const pad = async (...names) => { for (const name of names) await page(`window.postMessage({ action: 'pad', name: '${name}' }, '*'), 0`), await sleep(40); };
    const at = () => page(`(() => { const e = document.querySelector('.under'); return e.closest('#rail') ? 'rail ' + e.dataset.id : e.closest('.steps') ? 'step ' + e.closest('.measure').firstChild.textContent + ' ' + e.dataset.id : e.closest('#scroll') ? 'tile ' + e.title : e.closest('#sheet') ? 'sheet ' + (e.id || e.textContent) : e.tagName; })()`);
    const look = () => page(`window.told.filter((t) => t.name === 'change').at(-1)?.body.look`);
    const is = async (want, what) => { const now = await at(); if (now !== want) throw new Error(`${what}: ${now} instead of ${want}`); };
    const before = await page(`getComputedStyle(document.querySelector('#scroll .tile')).outlineStyle`);
    if (before !== 'none') throw new Error('a mark without a controller');
    await pad('right'); await is('tile 5', 'the first press shows the one that is worn');
    await pad('right'); await is('tile 6', 'right');
    if (await page(`getComputedStyle(document.querySelector('.under')).outlineStyle`) !== 'solid') throw new Error('it is not seen');
    await pad('a'); if ((await look()).face !== 'o5') throw new Error(`A: ${JSON.stringify(await look())}`);
    await pad('x'); if ((await look()).face !== 'o4') throw new Error('X does not undo');
    await pad('b'); await is('rail face', 'B');
    await pad('down', 'down'); await is('rail hair', 'down in the categories');
    await pad('a'); await is('tile 3', 'into a category');
    await pad('rb', 'rb'); await is('step Weight o3', 'RB twice: the body');
    await pad('right'); await is('step Weight o4', 'along a row');
    if ((await look()).weight !== 'o4') throw new Error('not put on');
    await pad('down'); await is('step Muscle o4', 'the next row, where it is');
    await pad('lb'); await is('tile 6', 'LB: the beard');
    for (let i = 0; i < 14; i++) await pad('right');
    if (!(await at()).startsWith('sheet')) throw new Error(`the sheet can't be reached: ${await at()}`);
    for (let i = 0; i < 40; i++) await pad('down');
    await is('sheet done', 'the last button');
    await page(`window.dispatchEvent(new PointerEvent('pointermove')), 0`);
    if (await page(`'pad' in document.documentElement.dataset`)) throw new Error('the mouse leaves the mark');
    console.log('ok   the character screen with a controller: arrows, A, B, X, the shoulder buttons, rows of steps, down to Done');
  } catch (e) {
    failed++;
    console.log(`FAIL the character screen with a controller: ${e.message}`);
  }
  cases.push([]);
  // Badges: all of them belong to street people (common 0), and a server that keeps the police's for itself sends blanks.
  try {
    await send('Page.navigate', { url: pathToFileURL(join(root, 'resources/xel_character/ui/index.html')).href });
    await sleep(700);
    const says = (m) => page(`window.postMessage(${JSON.stringify(m)}, '*'), 0`);
    await page(`window.told = [], window.addEventListener('told', (e) => window.told.push(e.detail)), 0`);
    const gear = [{ id: 'vest', label: 'Vest', kind: 'tiles', none: true, side: 0, common: 2 }, { id: 'badge', label: 'Badge', kind: 'tiles', none: true, common: 0 }];
    const open = async (stock) => {
      await says({ action: 'stock', parts: stock });
      await says({ action: 'open', look: {}, catalogue: [{ id: 'gear', label: 'Gear', icon: 'gear', focus: 'body', random: false, parts: gear }] });
      await sleep(300);
      return page(`[...document.querySelectorAll('#tabs .chip')].map((b) => b.textContent)`);
    };
    const both = await open({ vest: 'aaaaaaa1|aaaaaaa2', badge: 'bbbbbbb1 bbbbbbb2|bbbbbbb3' });
    if (both.length !== 2) throw new Error(`the parts: ${both}`);
    await page(`document.querySelectorAll('#tabs .chip')[1].click(), 0`);
    await sleep(400);
    const seen = await page(`window.told.filter((t) => t.name === 'seen').at(-1)?.body`);
    if (JSON.stringify(seen) !== '{"part":"badge","ids":["bbbbbbb1","bbbbbbb3"]}') throw new Error(`nobody is brought: ${JSON.stringify(seen)}`);
    for (let i = 0; i < 20; i++) await page(`document.getElementById('random').click(), 0`);
    if (await page(`window.told.some((t) => t.name === 'change' && (t.body.look.vest || t.body.look.badge))`)) throw new Error('Random gives a vest or a badge');
    const drawn = await page(`['gear', 'mouth'].map((n) => typeof ICONS[n])`);
    if (drawn.some((x) => x !== 'string')) throw new Error(`icons: ${drawn}`);
    const left = await open({ vest: 'aaaaaaa1|', badge: '|' });
    if (left.length > 1 || await page(`document.querySelectorAll('#scroll .tile').length`) !== 2) throw new Error(`blanks are offered: ${left}`);
    console.log('ok   the character screen: a tab of street people\'s pieces only, left alone by Random, and what is not offered');
  } catch (e) {
    failed++;
    console.log(`FAIL the character screen's gear: ${e.message}`);
  }
  cases.push([]);
  // Its pictures are purple. Gray ones are the same with the colour taken out of the wall: where the sheet says it is, or what is purple.
  try {
    const says = (m) => page(`window.postMessage(${JSON.stringify(m)}, '*'), 0`);
    const opened = async (background) => {
      await says({ action: 'stock', parts: { top: 'aaaaaaa1|aaaaaaa2', tattooneck: 'ccccccc1' } });
      await says({ action: 'open', background, look: { top: 'aaaaaaa2', tattooneck: 'ccccccc1' }, catalogue: [{ id: 'outfit', label: 'Outfit', icon: 'outfit', parts: [
        { id: 'top', label: 'Top', kind: 'tiles', sheet: { src: 'sheets/m_top.webp', wall: 'sheets/walls/m_top.webp', cols: 10, rows: 14 } },
        { id: 'tattooneck', label: 'Neck', kind: 'tiles', sheet: { src: 'sheets/m_tattooneck.webp', cols: 10, rows: 8 } }] }] });
      await sleep(200);
      const of = () => page(`[...document.querySelectorAll('#scroll .thumb')].map((x) => [x.querySelector('.wall')?.style.maskImage ?? '', x.querySelector('.wall')?.style.maskPosition === x.style.backgroundPosition, x.classList.contains('keyed')])`);
      const top = await of(), count = await page(`document.getElementById('count').textContent`), shots = await page(`document.querySelectorAll('#chosen .shot .thumb').length`);
      await page(`document.querySelectorAll('#tabs .chip')[1].click(), 0`);
      return JSON.stringify([top, await of(), count, shots]);
    };
    const wall = 'url("sheets/walls/m_top.webp")', purple = await opened(), gray = await opened('gray');
    if (purple !== JSON.stringify([[['', false, false], ['', false, false]], [['', false, false]], '2 / 2', 2])) throw new Error(`purple: ${purple}`);
    if (gray !== JSON.stringify([[[wall, true, false], [wall, true, false]], [['', false, true]], '2 / 2', 2])) throw new Error(`gray: ${gray}`);
    // A second sheet goes on where the first one ends, up to what it has. '#part' is none of the page's files: it asks for it, once.
    await page(`window.asked = [], window.addEventListener('told', (e) => e.detail.name === 'picture' && window.asked.push(e.detail.body.part)), 0`);
    await says({ action: 'stock', parts: { tattooneck: 'ccccccc1|ccccccc2|ccccccc3|ccccccc4' } });
    await says({ action: 'open', look: { tattooneck: 'ccccccc3' }, catalogue: [{ id: 'tattoos', label: 'Tattoos', icon: 'tattoo', parts: [
      { id: 'tattooneck', label: 'Neck', kind: 'tiles', sheet: { src: 'sheets/m_tattooneck.webp', cols: 10, rows: 8, count: 2, more: { src: '#m_tattooneck', cols: 10, rows: 2, count: 1, from: 2 } } }] }] });
    await sleep(200);
    const four = () => page(`JSON.stringify([...document.querySelectorAll('#scroll .tile')].map((x) => x.querySelector('.thumb')).map((x) => x && [getComputedStyle(x).backgroundImage.replace(/^.*?(\\w+)\\.webp.*$/, '$1'), x.style.backgroundPosition]))`);
    const own = [['m_tattooneck', '0% 0%'], ['m_tattooneck', '11.1111% 0%']], before = await four();
    if (before !== JSON.stringify([...own, null, null])) throw new Error(`before the second sheet: ${before}`);
    await says({ action: 'picture', part: 'm_tattooneck', from: 5, size: 8, piece: 'BBBB' }); // out of turn: left aside
    await says({ action: 'picture', part: 'm_tattooneck', from: 1, size: 8, piece: 'AAAA' });
    if (await four() !== before) throw new Error('half a sheet is shown');
    await says({ action: 'picture', part: 'm_tattooneck', from: 5, size: 8, piece: 'BBBB' });
    await sleep(50);
    const both = await four(), asked = await page(`JSON.stringify(window.asked)`);
    if (both !== JSON.stringify([...own, ['url("data:image/avif;base64,AAAABBBB")', '0% 0%'], null])) throw new Error(`two sheets: ${both}`);
    if (asked !== '["m_tattooneck"]') throw new Error(`asked for: ${asked}`);
    console.log('ok   the character screen: purple and gray pictures, which one of how many, and a picture of what is chosen');
  } catch (e) {
    failed++;
    console.log(`FAIL the character screen's pictures: ${e.message}`);
  }
  cases.push([]);
  try {
    await open('characters');
    const left = async () => { await sleep(80); return page('document.getElementById("notes").getBoundingClientRect().left'); };
    const say = (m) => page(`(postMessage(${JSON.stringify(m)}, '*'), 0)`);
    const menu = (on) => page(`(document.getElementById('menu').hidden = ${!on}, 0)`);
    const home = await left();
    await say({ action: 'notify', text: 'One', ms: 1000 });
    await menu(true);
    const moved = await left();
    if (!(moved > home)) throw new Error('not out of the way of the menu');
    await menu(false);
    if (await left() !== moved) throw new Error('jumped back while it could still be read');
    await sleep(1400);
    if (await left() !== home) throw new Error('not back once it was gone');
    console.log('ok    a notice beside a menu stays where it is when the menu closes');
  } catch (e) {
    failed++;
    console.log(`FAIL  a notice beside a menu: ${e.message}`);
  }
  cases.push([]);
  // The pages of other resources with a controller: the platform says which button, client.luau hands it on as { pad }.
  const other = async (path) => {
    await send('Page.enable');
    await send('Page.navigate', { url: String(pathToFileURL(join(root, 'resources', path))) });
    for (let i = 0; i < 50 && !(await page(`document.readyState === 'complete' && location.href.includes(${JSON.stringify(path)})`).catch(() => false)); i++) await sleep(100);
    await page(`(window.posts = [], window.GetParentResourceName = () => 'x', window.fetch = (url, o) => { posts.push([url.split('/').pop(), JSON.parse(o?.body || '{}')]); return Promise.resolve({ json: () => ({}) }); }, 0)`);
  };
  const say = async (m) => { await page(`(postMessage(${JSON.stringify(m)}, '*'), 0)`); await sleep(60); };
  const eq = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
  for (const [name, run] of [
    ['the theory test: down twice and A gives the second answer, B at the end leaves', async () => {
      await other('xel_school/ui/index.html');
      await say({ question: { id: 9, n: 1, count: 3, text: 'What now?', answers: ['Stop', 'Go', 'Wait'], words: {} } });
      await say({ pad: 'a' });
      eq(await page('document.querySelectorAll(".answer:disabled").length'), 0, 'A with nothing chosen');
      await say({ pad: 'down' }); await say({ pad: 'down' }); await say({ pad: 'a' });
      eq(await page('posts'), [['answer', { id: 9, at: 2 }]], 'answered');
      await page('(dispatchEvent(new KeyboardEvent("keydown", { key: "Escape" })), 0)');
      eq(await page('posts.pop()[0]'), 'leave', 'Escape gives the test up');
      await say({ result: { right: 3, count: 3, passed: true, wrong: [], words: {} } }); await say({ pad: 'b' });
      eq(await page('posts.at(-1)[0]'), 'leave', 'B at the end');
    }],
    ['the papers: left and right turn them, B puts them back; those someone holds out take no button', async () => {
      await other('xel_id/ui/index.html');
      const card = { name: 'Ann Lee', fields: [], papers: [{ title: 'Driving' }, { title: 'Weapons' }] };
      await say({ card, mine: false }); await say({ pad: 'b' });
      eq(await page('posts'), [], 'held out by someone');
      await say({ card, mine: true });
      const first = await page('document.getElementById("cards").textContent');
      await say({ pad: 'right' });
      if (await page('document.getElementById("cards").textContent') === first) throw new Error('not turned');
      await say({ pad: 'left' });
      eq(await page('document.getElementById("cards").textContent'), first, 'and back');
      await say({ pad: 'b' });
      eq(await page('posts.map(p => p[0])'), ['close'], 'B');
    }],
    ['the casino: the caps on the buttons are those of what they hold', async () => {
      await other('xel_casino/ui/index.html');
      await say({ open: { game: 'slots', id: 1, title: 'Slots', words: {}, rows: [], setup: { bets: [1, 5], symbols: [], reels: [] } } });
      const caps = () => page('[...document.querySelectorAll(".act kbd")].filter(k => !k.hidden).map(k => k.textContent)');
      const before = await caps();
      if (!before.length) throw new Error('no caps at all');
      await say({ pad: 'left' });
      const now = await caps();
      if (now.some((c) => before.includes(c))) throw new Error(`${JSON.stringify(before)} then ${JSON.stringify(now)}`);
      await key('ArrowDown');
      eq(await caps(), before, 'back on the keyboard');
    }],
  ]) {
    try { await run(); console.log(`ok    with a controller, ${name}`); } catch (e) { failed++; console.log(`FAIL  with a controller, ${name}: ${e.message}`); }
    cases.push([]);
  }
  // The grid of xel_wheel: pockets, weapons and what they wear on the left, the bag they carry on the right.
  const thing = (slot, name, more) => ({ slot, name, label: name, count: 1, weight: 100, usable: true, ...more });
  const gun = (slot, name, weapon, weaponKind, more) => thing(slot, name, { weapon, weaponKind, ...more });
  const carried = [thing(1, 'water'), thing(1001, 'gloves', { wear: 'gloves', worn: true }), thing(1002, 'duffelbag'),
    gun(2001, 'pistol', 'aa', 'handguns', { held: true, drawn: true }), gun(2002, 'grenade', 'bb', 'thrown', { count: 4 })];
  const rooms = [{ name: 'wear', first: 1001, slots: 24 }, { name: 'weapons', first: 2001, slots: 14 }];
  const bagged = { label: 'Bag', slots: 24, weight: 100, maxWeight: 30000, items: [gun(1, 'rifle', 'cc', 'longGuns'), thing(2, 'bread')] };
  const words = { arms: 'Weapons', on: 'On me', all: 'All', pockets: 'Pockets', bag: 'Bag', wear: 'Clothes', food: 'Food', gear: 'Gear', care: 'Care', other: 'Other', stats: [], slots: [],
    use: 'Use', away: 'Put away', store: 'Put in', take: 'Take', drop: 'Drop', give: 'Give', kg: 'kg', weapons: 'Weapons', items: 'Items' };
  const wheel = async (more = {}, items = carried, places = rooms) => {
    await other('xel_wheel/ui/index.html');
    const view = { player: { label: 'Pockets', slots: 6, weight: 100, maxWeight: 5000, rooms: places, items }, other: bagged, carried: true, nearby: [], drop: true, ...more };
    await say({ open: true, tab: 2, view: JSON.stringify(view), first: true, last: true, text: words, keys: {}, rounds: { aa: { all: 18, clip: 6 }, bb: { all: 4 } } });
    await page('(posts.length = 0)');
  };
  const spot = (side, slot) => `.tile[data-side="${side}"][data-slot="${slot}"]`;
  const mouse = async (type, selector, more = {}) => {
    const [x, y] = await page(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
    await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1, ...more });
  };
  const click = async (selector, more) => { await mouse('mousePressed', selector, more); await mouse('mouseReleased', selector, more); await sleep(40); };
  const dragTo = async (from, to) => {
    await mouse('mouseMoved', from); await mouse('mousePressed', from); await mouse('mouseMoved', to, { buttons: 1 }); await mouse('mouseMoved', to, { buttons: 1 }); await mouse('mouseReleased', to); await sleep(40);
  };
  const doing = async (label) => { await page(`([...document.querySelectorAll('.acts span')].find((s) => s.textContent === ${JSON.stringify(label)}).click(), 0)`); await sleep(40); };
  const asked = () => page("posts.splice(0).filter(([route]) => !/^itemImage/.test(route))");
  const kinds = () => page('Object.fromEntries([...document.querySelectorAll(".kinds span")].map((s) => [s.childNodes[1].textContent, Number(s.querySelector("i").textContent)]))');
  const heads = () => page('[...document.querySelectorAll(".band")].map((b) => b.firstChild.textContent.trim())');
  for (const [name, run] of [
    ['the weapons they carry have a place of their own, with their rounds, and are counted', async () => {
      await wheel();
      eq(await heads(), ['Pockets', 'Weapons', 'On me', 'Bag'], 'the places');
      const all = await kinds(); eq([all.All, all.Weapons], [7, 3], 'how many');
      eq(await page(`[2001, 2002].map((n) => document.querySelector('.tile[data-side="player"][data-slot="' + n + '"] .foot').textContent)`), ['6 12', '4'], 'rounds and count');
      eq(await page('document.querySelectorAll(".tile.held").length'), 1, 'one in the hand');
      eq(await page(`document.querySelectorAll('${spot('other', 1)} .shot, ${spot('other', 1)} svg').length`), 1, 'the one in the bag');
    }],
    ['a weapon is used, put in the bag, taken out of it and dropped as anything else', async () => {
      await wheel();
      await click(spot('player', 2001)); await doing('Put away');
      eq(await asked(), [['act', { what: 'use', slot: 2001 }]], 'put away');
      await doing('Put in'); eq(await asked(), [['act', { what: 'move', from: 'player', fromSlot: 2001, to: 'other', toSlot: 0, count: 1 }]], 'into the bag');
      await click(spot('player', 2002)); await doing('−'); await doing('Drop');
      eq(await asked(), [['act', { what: 'drop', slot: 2002, count: 3 }]], 'three of four');
      await click(spot('other', 1)); await doing('Take');
      eq(await asked(), [['act', { what: 'move', from: 'other', fromSlot: 1, to: 'player', toSlot: 0, count: 1 }]], 'out of the bag');
      await dragTo(spot('player', 2002), spot('other', 9));
      eq(await asked(), [['act', { what: 'move', from: 'player', fromSlot: 2002, to: 'other', toSlot: 9, count: 4 }]], 'dragged there');
      await dragTo(spot('other', 1), spot('player', 1));
      eq(await asked(), [['act', { what: 'move', from: 'other', fromSlot: 1, to: 'player', toSlot: 0, count: 1 }]], 'dragged back, wherever it is let go');
    }],
    ['a drag between the pockets, the weapons and the clothes asks nothing', async () => {
      await wheel();
      await dragTo(spot('player', 2001), spot('player', 3)); await dragTo(spot('player', 1), spot('player', 2002)); await dragTo(spot('player', 2001), spot('player', 1001));
      eq(await asked(), [], 'nothing asked');
      await dragTo(spot('player', 1), spot('player', 3)); eq((await asked()).length, 1, 'within the pockets');
    }],
    ['with a boot open the weapons have the same place, and go there', async () => {
      await wheel({ other: { label: 'Boot', slots: 40, weight: 0, maxWeight: 9000, items: [] }, carried: undefined, bag: bagged });
      eq(await heads(), ['Pockets', 'Weapons', 'On me', 'Bag', 'Boot'], 'the places');
      await click(spot('player', 2001), { button: 'right' });
      eq(await asked(), [['act', { what: 'move', from: 'player', fromSlot: 2001, to: 'other', toSlot: 0, count: 1 }]], 'into the boot');
    }],
    ['many weapons and clothes: all of them there, further down, and it stays where it was scrolled', async () => {
      const many = [...carried, ...Array.from({ length: 12 }, (_, i) => gun(2003 + i, 'knife', 'dd', 'melee')), ...Array.from({ length: 9 }, (_, i) => thing(1003 + i, 'hat', { wear: `w${i}` }))];
      await wheel({}, many);
      eq(await page('document.querySelectorAll(\'.scroll[data-of="player"] > .tile:not(.none)\').length'), 25, 'all of them');
      await page('(document.querySelector(\'.scroll[data-of="player"]\').scrollTop = 60, 0)'); await sleep(60);
      await click(spot('player', 1));
      eq(await page('document.querySelector(\'.scroll[data-of="player"]\').scrollTop'), 60, 'after a click');
    }],
    ['no place for weapons on this server: none is shown', async () => {
      await wheel({}, carried.filter((i) => !i.weapon), rooms.slice(0, 1));
      eq(await heads(), ['Pockets', 'On me', 'Bag'], 'the places');
    }],
    ['a weapon that is gone leaves no empty place chosen, and the buttons keep clear of what the game writes at the bottom for a grenade in the hand', async () => {
      const lit = () => page("document.querySelectorAll('.tile.on').length");
      const low = () => page("document.querySelector('.acts').getBoundingClientRect().bottom / innerHeight");
      await wheel();
      await click(spot('player', 2001)); eq(await lit(), 1, 'chosen');
      await wheel({}, carried.filter((i) => i.slot !== 2001)); await click(spot('player', 2001)); eq(await lit(), 0, 'an empty place of the weapons');
      await click(spot('player', 5)); eq(await lit(), 1, 'an empty pocket');
      await wheel({}, carried.map((i) => ({ ...i, held: i.weaponKind === 'thrown' }))); await click(spot('player', 2001));
      if (!(await low() < 0.93)) throw new Error(`the buttons end at ${await low()} of the height`);
    }],
    ['somebody searched: what they carry and wear is there too, and what is put on them finds its own place', async () => {
      const theirs = { label: 'Pockets: Ann Lee', slots: 6, weight: 100, maxWeight: 5000, rooms, items: [thing(2, 'bread'), gun(2001, 'rifle', 'cc', 'longGuns'), thing(1001, 'hat', { wear: 'hat' })] };
      await wheel({ other: theirs, carried: undefined, bag: { ...bagged, items: [thing(2, 'bread')] } });
      eq(await heads(), ['Pockets', 'Weapons', 'On me', 'Bag', 'Pockets', 'Weapons', 'Clothes'], 'the places');
      await dragTo(spot('other', 2001), spot('player', 2)); await dragTo(spot('player', 2001), spot('other', 3)); await dragTo(spot('player', 1), spot('other', 2002)); await dragTo(spot('other', 2001), spot('other', 3));
      eq((await asked()).map(([, a]) => [a.from, a.fromSlot, a.to, a.toSlot]), [['other', 2001, 'player', 0], ['player', 2001, 'other', 0], ['player', 1, 'other', 0]], 'moved');
    }],
    ['a dashed frame says where it lands, and none is there where it can\'t', async () => {
      const framed = () => page("[...document.querySelectorAll('.over')].map((e) => [e.classList[0], e.dataset.side, e.dataset.zone ?? Number(e.dataset.slot)])");
      await wheel();
      await mouse('mouseMoved', spot('player', 1)); await mouse('mousePressed', spot('player', 1));
      await mouse('mouseMoved', spot('other', 9), { buttons: 1 }); eq(await framed(), [['tile', 'other', 9]], 'a free place');
      await mouse('mouseMoved', '.band[data-side="other"]', { buttons: 1 }); eq(await framed(), [['zone', 'other', 'pockets']], 'wherever there is room');
      await mouse('mouseMoved', spot('player', 2002), { buttons: 1 }); eq(await framed(), [], 'among the weapons');
      await mouse('mouseReleased', spot('player', 2002)); eq(await asked(), [], 'nothing asked');
      await mouse('mouseMoved', spot('other', 1)); await mouse('mousePressed', spot('other', 1));
      await mouse('mouseMoved', spot('player', 3), { buttons: 1 }); eq(await framed(), [['band', 'player', 'weapons']], 'a gun goes with the weapons');
      await mouse('mouseReleased', spot('other', 1)); eq(await framed(), [], 'let go');
    }],
    ['a large boot goes on further down: with the wheel, and near its edge while dragging', async () => {
      await wheel({ other: { label: 'Boot: Van', slots: 60, weight: 0, maxWeight: 9000, items: [thing(59, 'bread')] }, carried: undefined, bag: bagged });
      const top = () => page("document.querySelector('.scroll[data-of=\"other\"]').scrollTop");
      eq(await page("(() => { const p = document.querySelector('.scroll[data-of=\"other\"]'); return [p.classList.contains('down'), p.classList.contains('up')]; })()"), [true, false], 'the fading edge');
      const [x, y] = await page("(() => { const r = document.querySelector('.scroll[data-of=\"other\"]').getBoundingClientRect(); return [r.x + 60, r.bottom - 8]; })()");
      await send('Input.dispatchMouseEvent', { type: 'mouseWheel', x, y: y - 200, deltaX: 0, deltaY: 100 }); await sleep(300);
      const turned = await top(); if (!(turned > 0)) throw new Error('the wheel does nothing');
      await mouse('mouseMoved', spot('player', 1)); await mouse('mousePressed', spot('player', 1));
      await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x, y, button: 'left', buttons: 1 }); await sleep(3000);
      if (!(await top() > turned + 200)) throw new Error(`near the edge: ${turned}, then ${await top()}`);
      await dragTo(spot('player', 1), spot('other', 57)); eq((await asked()).at(-1)?.[1].toSlot, 57, 'let go in the last row');
      await page("([...document.querySelectorAll('.kinds span')].find((s) => s.textContent.startsWith('Weapons')).click(), 0)");
      await page("(document.querySelector('.scroll[data-of=\"other\"]').scrollTop = 0, 0)"); await sleep(60);
      await page("([...document.querySelectorAll('.kinds span')].find((s) => s.textContent.startsWith('Food')).click(), 0)"); await sleep(60);
      if (!(await top() > 200)) throw new Error('the only thing of a kind stays out of sight');
    }],
    ['no text is under 16 pixels on 1080 lines', async () => {
      await wheel({ other: { label: 'Boot', slots: 60, weight: 0, maxWeight: 9000, items: bagged.items }, carried: undefined, bag: bagged }); await click(spot('player', 2002));
      eq(await page(`[...document.querySelectorAll('#stage *')].filter((e) => [...e.childNodes].some((n) => n.nodeType === 3 && n.textContent.trim()) && parseFloat(getComputedStyle(e).fontSize) * scale() * 1080 / innerHeight < 16).map((e) => e.className)`), [], 'too small');
    }],
    ['a narrow window: the grid is there from end to end', async () => {
      await wheel();
      try {
        for (const [width, height] of [[1024, 768], [1280, 800], [1280, 720]]) {
          await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false }); await sleep(100);
          const out = await page(`[...document.querySelectorAll('.tile, .acts')].filter((e) => { const r = e.getBoundingClientRect(); return r.left < 0 || r.right > innerWidth || r.bottom > innerHeight; }).length`);
          eq(out, 0, `${width} x ${height}`);
        }
      } finally { await send('Emulation.clearDeviceMetricsOverride'); }
    }],
  ]) {
    try { await run(); console.log(`ok    the wheel's grid: ${name}`); } catch (e) { failed++; console.log(`FAIL  the wheel's grid: ${name}: ${e.message}`); }
    cases.push([]);
  }
  // The mouse on the wheel: hands' movements played again, and the place each one ends on. A stroke goes one of the eight ways, not quite
  // straight, in whole pixels, in few long moves (a fast hand, few pictures a second) or many short ones.
  const STROKES = {
    'a small one': { len: 30, step: 2, off: 5 }, 'a slow one': { len: 120, step: 1, off: 5 }, 'a fast one': { len: 200, step: 50, off: 6 },
    'a very fast one': { len: 400, step: 130, off: 6 }, 'a hand that shakes': { len: 140, step: 6, off: 6, shake: 3 },
  };
  const strokes = (kind, from, times = 25) => page(`(() => {
    const { len, step, off, shake = 0.7 } = ${JSON.stringify(STROKES[kind])};
    let seed = 7;
    const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
    const about = () => Math.sqrt(-2 * Math.log(rnd())) * Math.cos(2 * Math.PI * rnd());
    let at = [0, 0];
    const to = (x, y) => { at = [Math.round(x), Math.round(y)]; dispatchEvent(new MouseEvent('mousemove', { clientX: at[0], clientY: at[1] })); };
    const go = (deg, far, by, wild) => {
      const [x, y] = at, a = (deg * Math.PI) / 180;
      for (let d = by; d < far + by; d += by) { const n = Math.min(d, far); to(x + Math.sin(a) * n + about() * wild, y - Math.cos(a) * n + about() * wild); }
    };
    return Array.from({ length: 8 }, (_, way) => {
      let hits = 0;
      for (let i = 0; i < ${times}; i++) {
        dispatchEvent(new MessageEvent('message', { data: { open: true, tab: 1 } }));
        to(960, 540);
        if (${from === 'elsewhere'}) go(((way + 2 + (i % 5)) % 8) * 45, 150, 5, 0.7);
        go(way * 45 + about() * off, len, step, shake);
        hits += place === way;
      }
      return Math.round((hits / ${times}) * 100);
    });
  })()`);
  for (const [name, run] of [
    ['each of the eight places is as easy to reach, however the hand moves', async () => {
      await wheel({}, carried); await say({ open: true, tab: 1 });
      for (const kind of Object.keys(STROKES)) {
        for (const from of kind === 'a small one' ? ['the middle'] : ['the middle', 'elsewhere']) {
          const hits = await strokes(kind, from);
          if (process.env.VERBOSE) console.log(`      ${kind}, from ${from}: ${hits.join(' ')} %`);
          if (Math.min(...hits) < (kind === 'a slow one' && from === 'elsewhere' ? 70 : 88)) throw new Error(`${kind}, from ${from}: ${hits.join(' ')} % from the top, clockwise`);
        }
      }
    }],
    ['with the browser\'s own mouse too, and what is aimed at is told once', async () => {
      for (let way = 0; way < 8; way++) {
        await wheel({}, carried); await say({ open: true, tab: 1 }); await page('(posts.length = 0)');
        const a = (way * Math.PI) / 4;
        for (let d = 0; d <= 60; d += 6) await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: 500 + Math.sin(a) * d, y: 400 - Math.cos(a) * d });
        await sleep(40);
        eq(await page('place'), way, 'the place');
        if (way) eq((await asked()).filter(([route]) => route === 'aim').length, 1, 'told');
      }
    }],
    ['on a border it doesn\'t flicker, and a hand that stays leaves it where it is', async () => {
      await say({ open: true, tab: 1 });
      const changes = await page(`(() => {
        let n = 0, was, x = 500, y = 400;
        const to = (a, b) => { x = a; y = b; dispatchEvent(new MouseEvent('mousemove', { clientX: x, clientY: y })); if (place !== was) n++; was = place; };
        to(500, 400);
        const a = (22.5 * Math.PI) / 180;
        for (let d = 0; d <= 200; d += 5) to(500 + Math.round(Math.sin(a) * d), 400 - Math.round(Math.cos(a) * d));
        n = 0;
        for (let i = 0; i < 200; i++) to(x + (i % 2 ? 1 : -1), y + (i % 4 < 2 ? 1 : -1));
        return n;
      })()`);
      if (changes > 1) throw new Error(`${changes} changes`);
    }],
    ['the inventory\'s key: from the weapons to the items', async () => {
      await wheel({}, carried); await say({ open: true, tab: 1 }); await page('(posts.length = 0)');
      await say({ switch: true });
      eq(await asked(), [['tab', { tab: 2 }]], 'told'); eq((await heads()).length, 4, 'the grid');
    }],
    ['taking a part off a gun and folding the clothes are there, only when they can be done', async () => {
      const acts = () => page("[...document.querySelectorAll('.acts span')].map((s) => s.textContent)");
      const more = { ...words, partoff: 'Take a part off', fold: 'Fold my clothes' };
      await wheel({}, carried); await say({ text: more }); await click(spot('player', 2001));
      if ((await acts()).includes('Take a part off')) throw new Error('a plain gun');
      await wheel({ wear: [{ part: 'hat' }, { part: 'clothes' }] }, carried.map((i) => (i.slot === 2001 ? { ...i, partoff: true } : i))); await say({ text: more });
      await click(spot('player', 2001)); await doing('Take a part off'); await click(spot('player', 1001)); await doing('Fold my clothes');
      eq(await asked(), [['act', { what: 'partoff' }], ['act', { what: 'fold' }]], 'asked');
    }],
  ]) {
    try { await run(); console.log(`ok    the wheel: ${name}`); } catch (e) { failed++; console.log(`FAIL  the wheel: ${name}: ${e.message}`); }
    cases.push([]);
  }
  // The server's own pictures of items: drawn here, handed over in parts as client/images.luau does. In both skins of the page and on the wheel.
  const FILES = { water: 'water.png', bread: 'long.webp', lockpick: 'long.webp', rifle: 'long.webp', phone: 'broken.png', coffee: 'gone.png', rope: '../rope.png', bandage: 'https://example.com/b.png', radio: 'radio.svg' };
  const serve = (files) => page(`(() => {
    const draw = (w, h, kind) => {
      const c = document.createElement('canvas'); c.width = w; c.height = h;
      const g = c.getContext('2d'); g.fillStyle = '#ff2fd0'; g.beginPath(); g.roundRect(1, 1, w - 2, h - 2, h / 4); g.fill();
      g.fillStyle = '#20ff60'; g.fillRect(w / 4, h / 3, w / 2, h / 3);
      return c.toDataURL(kind).split(',')[1];
    };
    window.own = { files: ${JSON.stringify(files)}, log: [], data: { 'water.png': draw(256, 256, 'image/png'), 'long.webp': draw(400, 100, 'image/webp'), 'other.png': draw(64, 64, 'image/png'), 'broken.png': 'QUJD'.repeat(50) } };
    const before = window.fetch;
    window.fetch = async (url, options) => {
      const route = String(url).split('/').pop();
      if (!route.startsWith('itemImage')) return before(url, options);
      const body = JSON.parse(options.body), part = 1000;
      own.log.push([route, body]);
      const data = own.data[body.file];
      const answer = route === 'itemImages' ? { files: Object.fromEntries(Object.entries(own.files).filter(([name]) => body.names.includes(name))) }
        : route === 'itemImage' ? (data ? { text: data.slice((body.part - 1) * part, body.part * part), parts: Math.ceil(data.length / part) } : { text: false }) : { ok: true };
      return { ok: true, json: async () => answer };
    };
    OwnPictures.reset();
    return 0;
  })()`);
  const shot = async (name) => { if (process.env.SHOT) { const { data } = await send('Page.captureScreenshot', { format: 'png' }); writeFileSync(`${process.env.SHOT}-${name}.png`, data, 'base64'); } };
  // {own, ratio, url} of what is drawn for an item somewhere.
  const drawnFor = (within, name) => page(`(() => {
    const el = document.querySelector(${JSON.stringify(within)} + ' [data-item="${name}"]'); if (!el) return null;
    const look = getComputedStyle(el), url = /url\\("data:image\\/(\\w+);/.exec(look.backgroundImage)?.[1] ?? null;
    return { own: el.classList.contains('own'), long: Number(el.style.getPropertyValue('--long')) || null, url, fit: look.backgroundSize };
  })()`);
  const inventory = async (style) => {
    await send('Page.navigate', { url: `${pathToFileURL(join(root, 'resources/xel_core/ui/index.html'))}?demo=inventory&clean&style=${style}` });
    for (let i = 0; i < 50 && !(await page(`!!document.querySelector('.tray[data-side="player"] .tile .icon')`).catch(() => false)); i++) await sleep(100);
  };
  const WATER = { own: true, long: 1, url: 'png', fit: 'contain' };
  for (const [name, run] of [
    ...['game', 'glass'].map((style) => [`in the inventory, style ${style}: theirs show, the others are as they were`, async () => {
      await inventory(style);
      const others = `[...document.querySelectorAll('#inventory .tile .icon')].filter((e) => !['water', 'lockpick'].includes(e.dataset.item)).map((e) => e.outerHTML).join('')`;
      const was = await page(others);
      await serve(FILES); await sleep(500);
      eq(await drawnFor('#inventory .tile', 'water'), WATER, 'water');
      eq(await drawnFor('#inventory .tile', 'lockpick'), { own: true, long: 4, url: 'webp', fit: 'contain' }, 'a long one');
      eq(await page(`(() => { const e = document.querySelector('#inventory .tile [data-item="lockpick"]'), a = e.closest('.tile').getBoundingClientRect(), b = e.getBoundingClientRect(); return b.left >= a.left && b.right <= a.right; })()`), true, 'within its place');
      eq(await page(others) === was, true, 'the others untouched');
      const log = await page('own.log');
      const names = log.filter(([r]) => r === 'itemImages').flatMap(([, b]) => b.names);
      eq(names.length, new Set(names).size, 'each item asked about once');
      const parts = log.filter(([r]) => r === 'itemImage').map(([, b]) => `${b.file} ${b.part}`);
      eq(parts.length, new Set(parts).size, 'each part of a file asked for once');
      eq([...new Set(parts.map((p) => p.split(' ')[0]))].filter((f) => /\.\.|:|svg/.test(f)), [], 'nothing but names of files');
      eq(log.filter(([r]) => r === 'itemImageBad').map(([, b]) => b.file).sort(), ['broken.png', 'gone.png'].filter((f) => parts.some((p) => p.startsWith(f))), 'what is no good is told');
      // Opened again and drawn anew: nothing is asked again.
      await page(`(own.log.length = 0, window.postMessage({ action: 'items', list: [{ name: 'water', label: 'Water', by: 2 }] }, '*'), 0)`); await sleep(200);
      eq(await drawnFor('#news', 'water'), WATER, 'in the notice');
      eq(await page('own.log'), [], 'asked again');
      await page(`document.querySelector('#inventory [data-item="water"]').closest('.tile').click(), 0`); await sleep(100);
      if (!(await page(`!!document.querySelector('.portrait')`))) throw new Error(await page(`document.querySelector('.details')?.outerHTML.slice(0, 300) ?? 'no details'`));
      eq(await drawnFor('#inventory .portrait', 'water'), WATER, 'beside its name');
      const [x, y] = await page(`(() => { const r = document.querySelector('#inventory .tile [data-item="water"]').getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2]; })()`);
      await send('Input.dispatchMouseEvent', { type: 'mousePressed', x, y, button: 'left', buttons: 1, clickCount: 1 });
      for (const by of [20, 60]) await send('Input.dispatchMouseEvent', { type: 'mouseMoved', x: x + by, y: y + by, buttons: 1 });
      await sleep(80);
      eq(await drawnFor('.tile.lifted', 'water'), WATER, 'under the pointer');
      await shot(`inventory-${style}`);
      await send('Input.dispatchMouseEvent', { type: 'mouseReleased', x: x + 60, y: y + 60, button: 'left', clickCount: 1 });
      // Other pictures since: another file, then none.
      await page(`(own.files = { water: 'other.png' }, window.postMessage({ action: 'pictures', version: 2 }, '*'), 0)`); await sleep(300);
      eq(await page(`own.log.some(([r, b]) => r === 'itemImage' && b.file === 'other.png')`), true, 'the new file');
      await page(`(own.files = {}, window.postMessage({ action: 'pictures', version: 3 }, '*'), 0)`); await sleep(300);
      eq((await drawnFor('#inventory .tile', 'water')).own, false, 'back to the usual one');
      eq(await page(`document.querySelectorAll('.own').length`), 0, 'none left');
    }]),
    ...['game', 'glass'].map((style) => [`in a menu, style ${style}: only the rows of an item that has one`, async () => {
      await inventory(style); await serve(FILES);
      const menu = (items) => page(`(window.postMessage({ action: 'inventory', open: false }, '*'), window.postMessage(${JSON.stringify({ action: 'menu', open: true, id: 'shop', title: 'Shop', items })}, '*'), 0)`);
      await menu([{ label: 'Lemonade', right: '$2' }]); await sleep(100);
      eq(await page(`document.querySelectorAll('#menu .picture').length`), 0, 'no room kept without pictures');
      await menu([{ label: 'Water', right: '$2', item: 'water' }, { label: 'Long', right: '$9', item: 'rifle' }, { label: 'Lemonade', right: '$2' }, { label: 'Phone', icon: 'phone', item: 'phone' }]); await sleep(500);
      eq(await drawnFor('#menu', 'water'), WATER, 'water');
      eq((await drawnFor('#menu', 'rifle')).long, 4, 'a long one');
      eq((await drawnFor('#menu', 'phone')).own, false, 'a broken file leaves the icon');
      await shot(`menu-${style}`);
    }]),
    ['on the wheel and in its grid; a long one keeps its shape', async () => {
      await wheel(); await serve(FILES); await sleep(500);
      eq(await drawnFor(spot('player', 1), 'water'), WATER, 'water');
      eq(await drawnFor(spot('other', 1), 'rifle'), { own: true, long: 4, url: 'webp', fit: 'contain' }, 'the rifle');
      eq((await drawnFor(spot('player', 2001), 'pistol')).own, false, 'the pistol is as it was');
      const box = await page(`(() => { const t = document.querySelector('${spot('other', 1)}'), a = t.getBoundingClientRect(), b = t.querySelector('.own').getBoundingClientRect(); return { inside: b.left >= a.left && b.right <= a.right, wide: b.width / a.width }; })()`);
      if (!box.inside || box.wide < 0.6) throw new Error(JSON.stringify(box));
      eq(await page(`own.log.filter(([r, b]) => r === 'itemImage' && b.file === 'long.webp' && b.part === 1).length`), 1, 'two items, one file, asked for once');
      await shot('wheel-grid');
      const long = [gun(2001, 'pistol', 'aa', 'handguns'), gun(2002, 'rifle', 'cc', 'longGuns'), thing(1, 'water'), thing(2, 'bread')];
      const view = { player: { label: 'Pockets', slots: 6, weight: 100, maxWeight: 5000, rooms, items: long }, other: bagged, carried: true, nearby: [], drop: true };
      await say({ open: true, tab: 1, view: JSON.stringify(view), first: true, last: true, rounds: { aa: { all: 18, clip: 6 }, cc: { all: 30, clip: 30 } }, pictures: 5 }); await sleep(200);
      eq((await drawnFor('#stage', 'rifle')).own, true, 'on the wheel');
      await shot('wheel');
      await page('(own.log.length = 0)'); await say({ open: true, tab: 1, pictures: 5 }); await sleep(100);
      eq(await page('own.log.length'), 0, 'opened again');
      await say({ open: true, tab: 1, pictures: 6 }); await sleep(300);
      eq(await page(`own.log.some(([r]) => r === 'itemImages')`), true, 'others since: asked again');
    }],
  ]) {
    try { await run(); console.log(`ok    the server's own pictures: ${name}`); } catch (e) { failed++; console.log(`FAIL  the server's own pictures: ${name}: ${e.message}`); }
    cases.push([]);
  }
  console.log(`${cases.length - failed} passed, ${failed} failed`);
  process.exitCode = failed ? 1 : 0;
} finally {
  socket?.close();
  browser.kill();
  await sleep(300);
  try { rmSync(profile, { recursive: true, force: true }); } catch {}
}
