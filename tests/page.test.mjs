// The page itself, in a browser without a window, on the made-up data of index.html?demo: keys and the mouse as a
// player uses them. `CHROME=path/to/chrome node tests/page.test.mjs` (Chrome or Edge).
import { mkdtempSync, rmSync, readFileSync, existsSync } from 'node:fs';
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
  '--no-first-run', '--window-size=1920,1080', 'about:blank'], { stdio: 'ignore' });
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
  console.log(`${cases.length - failed} passed, ${failed} failed`);
  process.exitCode = failed ? 1 : 0;
} finally {
  socket?.close();
  browser.kill();
  await sleep(300);
  try { rmSync(profile, { recursive: true, force: true }); } catch {}
}
