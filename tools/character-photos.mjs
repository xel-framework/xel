/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Takes the pictures of xel_character in the game itself: hair, faces, make-up, clothes and what is worn with them.
// docs/dev/character-photos.md says what it needs and how it goes. In short:
//
//   node tools/character-photos.mjs install <folder> --server <a test server's resources folder> --game <the game's program>
//   node tools/character-photos.mjs take <folder> <what…> [--again] [--view wristL] [--with legs=<hash>] [--without hair]
//   node tools/character-photos.mjs cut <folder> [what…] [--again] [--floor dark,blue]
//   node tools/character-photos.mjs sheets <folder> [what…] [--quality 43] [--into resources/xel_character]
//   node tools/character-photos.mjs remove <folder>
//
// <folder>: where the pictures are kept, outside of this repository. <what>: `all`, a part (`hat`), one of a body (`f:hat`),
// or some of them by number (`m:hair:12,170-173`). FFMPEG and LUAU name the programs if they aren't on the path.
import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { availableParallelism, tmpdir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Worker } from 'node:worker_threads';
import { hand, usual } from './character-photos/find.mjs';
import { Orders, Window, sleep } from './character-photos/game.mjs';
import { overview, putOn, tilesOf } from './character-photos/sheets.mjs';
import { saveShot } from './character-photos/tiles.mjs';
import { SIZE, VIEWS, camera, viewOf } from './character-photos/views.mjs';

const root = join(dirname(fileURLToPath(import.meta.url)), '..'), mine = join(root, 'tools/character-photos');
const FFMPEG = process.env.FFMPEG ?? 'ffmpeg', LUAU = process.env.LUAU ?? 'luau';
const NAMES = ['xel_photos', 'xel_photos_files'];
const stop = text => { console.error(text); process.exit(1); };

const options = {}, words = [];
for (let i = 2, all = process.argv; i < all.length; i++) {
  if (!all[i].startsWith('--')) words.push(all[i]);
  else if (all[i] === '--again') options.again = true;
  else if (['--server', '--game', '--view', '--with', '--without', '--floor', '--quality', '--into'].includes(all[i]) && all[i + 1]) options[all[i].slice(2)] = all[++i];
  else stop(`what is ${all[i]}?`);
}
const [command, folderArg, ...what] = words;
if (!['install', 'take', 'cut', 'sheets', 'remove'].includes(command) || !folderArg) stop(readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(4, 10).map(l => l.slice(5)).join('\n'));
const folder = resolve(folderArg), settings = join(folder, 'settings.json'), shots = join(folder, 'shots'), tiles = join(folder, 'tiles');
if (command !== 'install' && !existsSync(settings) && command !== 'cut' && command !== 'sheets') stop(`${folder} has no settings: "install" comes first`);
const saved = existsSync(settings) ? JSON.parse(readFileSync(settings, 'utf8')) : {};

// Everybody there is to photograph, from xel_character itself.
function everybody() {
  const read = name => readFileSync(join(root, 'resources/xel_character', name + '.luau'), 'utf8');
  const extra = [...(options.with?.split(',') ?? []).map(p => p.split('=')), ...(options.without?.split(',') ?? []).map(p => [p, null])];
  for (const [part, hash] of extra) if (!/^\w+$/.test(part) || hash !== null && !/^[0-9a-f]{8}$/.test(hash)) stop('--with takes part=hash, --without a part');
  const place = mkdtempSync(join(tmpdir(), 'xel-photos-')), script = join(place, 'people.luau');
  // Each file in a function of its own: together they have more locals than one may.
  const whole = ['config', 'looks', 'gear', 'kit', 'tattoos', 'pieces'].map(n => `do local run = function()\n${read(n)}\nend run() end`);
  writeFileSync(script, `${whole.join('\n')}\nExtra = { ${extra.map(([p, h]) => `${p} = ${h ? `"${h}"` : 'false'}`).join(', ')} }\n${readFileSync(join(mine, 'people.luau'), 'utf8')}`);
  const r = spawnSync(LUAU, [script], { encoding: 'utf8', maxBuffer: 1 << 26 });
  rmSync(place, { recursive: true, force: true });
  if (r.status !== 0) stop(`${LUAU}: ${r.stderr || r.stdout || r.error?.message}`);
  return r.stdout.trim().split(/\r?\n/).map(l => {
    const [sex, part, n, hash, model, view, floor, object, near, pieces] = l.split('\t');
    return { id: `${sex}_${part}_${n}`, sex, part, n: +n, hash, model, view: view === '-' ? viewOf(sex, part) : view, floor: floor === '-' ? undefined : floor, object: object === '-' ? undefined : object.split(' '), near: near === '-' ? undefined : near.split(' '), pieces: pieces.split(' ') };
  });
}
// `what` as a test of { sex, part, n }.
function chosen(list) {
  const tests = list.map(w => {
    const m = w.match(/^(?:([mf]):)?([a-z]+)(?::([\d,-]+))?$/);
    if (!m || m[2] !== 'all' && !VIEWS[viewOf('m', m[2])] && !VIEWS[viewOf('f', m[2])]) stop(`what is "${w}"? A part is one of: ${[...new Set([...Object.keys(VIEWS).filter(k => !/^(wrist|ring)[LRS]$|^front$/.test(k)), 'watch', 'bracelet', 'ring', 'nails'])].join(' ')}`);
    const some = m[3]?.split(',').map(r => r.split('-').map(Number));
    return p => (!m[1] || p.sex === m[1]) && (m[2] === 'all' || p.part === m[2]) && (!some || some.some(([a, b = a]) => p.n >= a && p.n <= b));
  });
  return p => tests.some(t => t(p));
}
const parse = name => { const m = name.match(/^([mf])_([a-z]+)_(\d+)\.\w+$/); return m && { id: name.replace(/\.\w+$/, ''), sex: m[1], part: m[2], n: +m[3] }; };
const kept = where => (existsSync(where) ? readdirSync(where) : []).map(parse).filter(Boolean).filter(chosen(what.length ? what : ['all'])).sort((a, b) => a.sex.localeCompare(b.sex) || a.part.localeCompare(b.part) || a.n - b.n);

function install() {
  const server = resolve(options.server ?? saved.server ?? stop('--server: the resources folder of a test server')), game = options.game ?? saved.game ?? stop('--game: the name of the game\'s program, as in the Task Manager (name.exe)');
  if (!existsSync(join(server, 'xel_core'))) stop(`no xel_core in ${server}: is it the resources folder of a server with XEL?`);
  mkdirSync(folder, { recursive: true });
  for (const name of NAMES) cpSync(join(mine, 'server', name), join(server, name), { recursive: true });
  cpSync(join(root, 'resources/xel_core/sdk/xel.luau'), join(server, 'xel_photos/xel.luau'));
  writeFileSync(settings, JSON.stringify({ server, game }, null, 2) + '\n');
  console.log(`In the server's window: refresh, start ${NAMES[1]}, start ${NAMES[0]}. Be in the game, alone and in the city, then: take ${folderArg} <what>`);
}
function remove() {
  for (const name of NAMES) rmSync(join(saved.server, name), { recursive: true, force: true });
  console.log('Taken off the server. Its window still has them until: stop xel_photos, stop xel_photos_files, refresh');
}

// The top corners show the wall, plain: no menu, message or console before it. An arm may be in one of them.
function clear(f) {
  const corner = x0 => {
    const v = [[], [], []];
    for (let y = 24; y < 80; y += 4) for (let x = x0; x < x0 + 36; x += 4) for (let c = 0; c < 3; c++) v[c].push(f[(y * SIZE + x) * 3 + c]);
    const m = v.map(a => a.sort((p, q) => p - q)[a.length >> 1]), spread = v.map((a, c) => (a.at(-3) - a[2]) / (m[c] + .01));
    return m[2] > m[1] * 1.2 && m[0] > m[1] * 1.03 && Math.max(...spread) < .5;
  };
  return corner(4) || corner(SIZE - 40);
}
const difference = (a, b) => {
  let sum = 0, n = 0;
  for (let y = 40; y < SIZE - 20; y += 4) for (let x = 60; x < SIZE - 60; x += 4, n++) { const i = (y * SIZE + x) * 3 + 1; sum += Math.min(1, Math.abs(Math.log(.05 + a[i]) - Math.log(.05 + b[i]))); }
  return sum / n;
};
const apart = (a, b) => a.reduce((s, v, k) => s + Math.min(1, Math.abs(v - b[k])), 0) / a.length; // of two glances (game.mjs)
const level = eye => eye.glance(eye.last).reduce((s, v, _, all) => s + v / all.length, 0); // how light it is
// The first moments of somebody who has just come in. That is when hair is as it should be: a little later the wind has it over
// their face. The game shows them up to a second before it says that they are there, or after.
async function arrival(eye) {
  await sleep(1000);
  const raw = [...eye.frames], seen = raw.map(r => eye.glance(r)), change = seen.map((g, i) => i ? apart(g, seen[i - 1]) : 0), most = Math.max(...change);
  // The last great change: the one before them goes first, at times.
  const at = change.findLastIndex(c => c > most * .6);
  return most < .015 ? [] : [1, 2, 3, 5, 8, 12, 16].map(k => raw[at + k]).filter(Boolean).map(r => eye.frame(r));
}
const WHY = { nobody: 'nobody is in the game, or they aren\'t in the city yet', company: 'somebody else is on the server: the weather and the time would change for them too', silent: 'the server doesn\'t answer: are xel_photos and xel_photos_files started?', left: 'the player left' };
// A bag on the back of somebody who faces another way.
function turned(object, by) {
  if (!object) return;
  const [model, x, y, z, rx, ry, rz] = object.map((v, i) => i ? Number(v) : v), a = by * Math.PI / 180;
  return { model, x: x * Math.cos(a) - y * Math.sin(a), y: x * Math.sin(a) + y * Math.cos(a), z, rx, ry, rz: rz + by };
}
const SEVERAL = new Set(['face', 'brows', 'beard', 'blush', 'lips', 'liner', 'shadow']); // people blink

async function take() {
  if (!what.length) stop('take what? For example: f:hat, m:hair:170-173, all');
  if (options.view && !VIEWS[options.view]?.m) stop(`--view is one of: ${Object.keys(VIEWS).join(' ')}`);
  const people = everybody(), wanted = people.filter(chosen(what)).filter(p => options.again || !existsSync(join(shots, p.id + '.shot')));
  const list = Object.values(Object.groupBy(wanted, p => `${p.sex} ${p.part} ${p.view}`)).flat(); // the camera moves as little as it can
  if (!list.length) return console.log('Nothing to take: they are there already (--again takes them anew).');
  mkdirSync(shots, { recursive: true });
  const orders = new Orders(join(saved.server, NAMES[1])), hello = await orders.give({ finish: true }, 8000);
  if (hello.state !== 'finished') stop(WHY[hello.state] ?? hello.state);
  const eye = await Window.open(FFMPEG, saved.game, list.some(p => p.part === 'hair') ? 44 : 24), began = Date.now(), missing = [];
  let view = null, empty = null, bad = 0, taken = 0, off = false;
  process.once('SIGINT', () => { off = true; console.log('stopping…'); });
  const ask = (p, name) => orders.give({ weather: 'clear', time: '16:30', heading: VIEWS[name][p.sex].turn, camera: camera(VIEWS[name][p.sex]), model: p.model, pieces: p.pieces, near: p.near, object: turned(p.object, VIEWS[name][p.sex].turn) });
  try {
    for (const p of list) {
      if (off) break;
      const name = options.view ?? p.view, at = VIEWS[name][p.sex], place = `${p.sex} ${name}`;
      const other = people.find(o => o.sex === p.sex && o.part === p.part && o.n !== p.n) ?? p; // so that one sees when they are there
      if (view !== place) {
        view = place;
        const a = await orders.give({ weather: 'clear', time: '16:30', camera: camera(at), settle: 1000 });
        if (a.state !== 'ready') { console.log(WHY[a.state] ?? `${a.state} ${a.note ?? ''}`); break; }
        // The wall comes in a moment after it was put there.
        const end = Date.now() + 20000;
        while (!clear(eye.frame(eye.last)) && Date.now() < end) await sleep(500);
        if (Date.now() >= end) { console.log('The wall is nowhere to be seen: is a menu or a message over the game?'); break; }
        // The game's eye gets used to it little by little. A wall taken too soon is darker than behind somebody, and isn't known again.
        for (let last = level(eye), still = 0; still < 3 && Date.now() < end + 10000;) {
          await sleep(500);
          const now = level(eye);
          still = Math.abs(now - last) < .006 ? still + 1 : 0;
          last = now;
        }
        empty = eye.frame(eye.last);
        await ask(other, name);
        await sleep(3000); // their clothes come in
      }
      let why = '';
      for (let go = 1; go <= 3 && !off; go++) {
        if (go > 1) { await ask(other, name); await sleep(900 * go); }
        const before = eye.frame(eye.last), a = await ask(p, name);
        if (a.state !== 'ready') { why = WHY[a.state] ?? `${a.state} ${a.note ?? ''}`; if (WHY[a.state]) await sleep(4000); continue; }
        if (p.part === 'hair') {
          const frames = (await arrival(eye)).filter(clear);
          if (frames.length < 3) { why = 'nobody new was seen, or something is before the wall'; continue; }
          saveShot(join(shots, p.id + '.shot'), { sex: p.sex, part: p.part, n: p.n, hash: p.hash, view: name }, [empty, ...frames]);
          why = '';
          rmSync(join(tiles, p.id + '.tile'), { force: true });
          break;
        }
        await sleep(1000);
        if (difference(before, eye.frame(eye.last)) < .05) await sleep(1300); // perhaps not there yet, perhaps much like the other
        await sleep(p.object ? 1800 : 330); // an object comes in later than a person
        const step = SEVERAL.has(p.part) ? 5 : 3, raw = eye.frames.slice(-(step * 4 + 1)).filter((_, i) => i % step === 0).slice(SEVERAL.has(p.part) ? 0 : -3), frames = raw.map(r => eye.frame(r));
        if (frames.filter(clear).length < 2) { why = 'something is before the wall: a menu, a message?'; await sleep(800 * go); continue; }
        const about = { sex: p.sex, part: p.part, n: p.n, hash: p.hash, view: name, floor: p.floor };
        if (at.show) {
          const where = frames.map(f => hand(f, at, { empty, gloves: name === 'gloves', right: name.endsWith('R') })), i = where.findLastIndex(Boolean);
          if (i < 0) { why = 'no hand to be seen'; continue; }
          saveShot(join(shots, p.id + '.shot'), { ...about, zoom: where[i] }, [empty, eye.frame(raw[i], where[i])]);
        } else saveShot(join(shots, p.id + '.shot'), about, [empty, ...frames.filter(clear)]);
        why = '';
        rmSync(join(tiles, p.id + '.tile'), { force: true });
        break;
      }
      if (off && why) break;
      if (why) { missing.push(`${p.id}: ${why}`); bad++; } else { taken++; bad = 0; }
      if (process.stdout.isTTY) process.stdout.write(`\r${taken} of ${list.length} `);
      if (bad >= 8) { console.log('\neight in a row failed: stopped'); break; }
    }
  } finally {
    eye.close();
    await orders.give({ finish: true }, 5000);
  }
  console.log(`\n${taken} taken in ${Math.round((Date.now() - began) / 1000)} s${missing.length ? `, ${missing.length} not:\n  ${missing.join('\n  ')}` : ''}\nThe player has the game back, and the weather and the time are as they were. Next: cut ${folderArg}`);
}

async function cut() {
  mkdirSync(tiles, { recursive: true });
  const all = kept(shots).filter(s => options.again || options.floor || !existsSync(join(tiles, s.id + '.tile')));
  const jobs = all.map(s => ({ from: join(shots, s.id + '.shot'), to: join(tiles, s.id + '.tile') }));
  const like = {};
  for (const sex of new Set(all.filter(s => s.part === 'hair').map(s => s.sex))) {
    const sheet = tilesOf(FFMPEG, resolve(options.into ?? join(root, 'resources/xel_character')), sex, 'hair');
    if (sheet) like[sex] = usual(sheet.filter((_, i) => i % 3 === 0)); // a third of them says enough
  }
  const wrong = [], n = Math.min(jobs.length, Math.max(1, Math.min(8, availableParallelism() >> 1)));
  await Promise.all(Array.from({ length: n }, (_, k) => new Promise((done, failed) => {
    const w = new Worker(join(mine, 'tiles.mjs'), { workerData: { tiles: jobs.filter((_, i) => i % n === k), like, floor: options.floor } });
    w.on('message', m => { if (m.error) wrong.push(`${m.to}: ${m.error}`); });
    w.on('error', failed);
    w.on('exit', done);
  })));
  console.log(`${jobs.length - wrong.length} tiles made`);
  if (wrong.length) console.log(wrong.join('\n'));
  const look = join(folder, 'look');
  mkdirSync(look, { recursive: true });
  for (const [name, list] of Object.entries(Object.groupBy(kept(tiles), t => `${t.sex}_${t.part}`))) {
    if (!all.some(s => `${s.sex}_${s.part}` === name)) continue;
    overview(FFMPEG, join(look, name + '.png'), list.map(t => join(tiles, t.id + '.tile')));
    console.log(`  look/${name}.png: ${numbers(list.map(t => t.n))}`);
  }
}
// 1, 2, 3, 7 -> 1-3, 7
const numbers = list => list.reduce((r, n) => { const l = r.at(-1); if (l && l[1] === n - 1) l[1] = n; else r.push([n, n]); return r; }, []).map(([a, b]) => a === b ? a : `${a}-${b}`).join(', ');

function sheets() {
  const into = resolve(options.into ?? join(root, 'resources/xel_character')), quality = Number(options.quality ?? 43);
  for (const [name, list] of Object.entries(Object.groupBy(kept(tiles), t => `${t.sex}_${t.part}`))) {
    const [sex, part] = name.split('_'), { changed, all } = putOn(FFMPEG, into, sex, part, Object.fromEntries(list.map(t => [t.n, join(tiles, t.id + '.tile')])), quality);
    console.log(`${name}: ${numbers(list.map(t => t.n))}${all ? '' : ' (the others stay, packed again)'}${changed ? ', sheets.luau changed' : ''}`);
  }
  console.log('Then: node tests/page.test.mjs, which also says when the resource has become too big to send.');
}

await { install, take, cut, sheets, remove }[command]();
