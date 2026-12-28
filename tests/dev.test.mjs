/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The dev menu: who may open it, tests that scripts offer, errors, scripts turned from in the game, and a character put back
// exactly as it was. `node tests/dev.test.mjs [part of a name]`
import { mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { Server, test, finish, until, sleep, root } from './harness.mjs';

const s = new Server({ ours: ['xel_core', 'xel_emotes', 'xel_bag', 'xel_dev', 'xel_dev_list', 'xel_dev_tests'], config: 'Config.debug = true' });
const script = (name, code, more = '') => { const dir = join(s.dir, 'resources', name); mkdirSync(dir, { recursive: true }); writeFileSync(join(dir, 'resource.toml'), `description = "x"\nversion = "1.0.0"\nserver_scripts = ["server.luau"]\n${more}`); writeFileSync(join(dir, 'server.luau'), code); };
script('my_new', 'print("my_new is here")', 'autostart = false\n');
script('my_bad', 'local x = nil\nx.y = 1', 'autostart = false\n');
await s.start();
await s.line(/XEL .* ready/);
let ann, bob;
const menu = (p, title) => until(`${p.name} to see "${title}"`, () => p.ui.kind === 'menu' && p.ui.def.title === title && p.ui);
const rows = (ui) => ui.def.items.map(i => i.label);
const row = (ui, label) => ui.def.items.find(i => i.label === label);
const open = async (p) => { p.ui = {}; p.say('/dev'); return menu(p, 'Dev mode'); };
const list = (box) => Object.values(box?.items ?? {});
const slot = (box, name) => list(box).find(i => i.name === name)?.slot;
const pockets = async (p) => { p.emit('xel:inv:close'); p.inventory = null; await sleep(350); p.emit('xel:inv:open'); await until('the pockets', () => p.inventory?.player); return p.inventory; };
const told = async (p, pattern, act) => { const from = p.events.length; await act(); return p.told(pattern, from); };

await test('only for who may: not for a player, an admin or a moderator, however they ask', async () => {
  ann = await s.join('ann', [0, 0, 10]); await ann.hello(); await ann.create('Ann', 'Moss');
  bob = await s.join('bob', [1, 0, 10]); await bob.hello(); await bob.create('Bob', 'Moss');
  await s.run(`setgroup ${ann.id} owner`, /now in the group owner/);
  for (const group of ['user', 'mod', 'admin']) {
    await s.run(`setgroup ${bob.id} ${group}`, new RegExp('now in the group ' + group));
    for (const line of ['/dev', '/dev panel', '/dev restart xel_bag']) { bob.ui = {}; bob.say(line); await sleep(500); if (bob.ui.kind) throw new Error(group + ' got a menu with ' + line); }
    bob.emit('xel_dev:hello'); bob.emit('xel_dev:played', 'x'); bob.emit('xel:dev:hello');
    if (group === 'admin') { bob.say('/admin'); const ui = await menu(bob, 'Admin').catch(() => until('a menu', () => bob.ui.kind === 'menu' && bob.ui)); if (rows(ui).includes('Dev mode')) throw new Error('on the admin menu'); await bob.shut(); }
  }
  await s.run(`setgroup ${bob.id} user`, /now in the group user/);
  if (s.lines.some(l => /xel_bag .*restarted/.test(l))) throw new Error('it was restarted');
});

await test('on the admin menu and as /dev, for the owner', async () => {
  ann.ui = {}; ann.say('/admin'); const ui = await until('a menu', () => ann.ui.kind === 'menu' && ann.ui);
  if (!rows(ui).includes('Dev mode')) throw new Error(rows(ui).join(', '));
  const from = ann.events.length; await ann.choose('Dev mode');
  await ann.next('xel:client:run', a => a[0] === 'dev', 3000, from);
  const dev = await open(ann); if (dev.def.items.length !== 9) throw new Error(rows(dev).join(', ')); await ann.shut();
});

await test("tests of scripts: one's own file, loaded again, done or failed, and only with the menu's right", async () => {
  await open(ann); await ann.choose('^Tests$'); const ui = await menu(ann, 'Tests'); if (!rows(ui).includes('Bag: a full one')) throw new Error(rows(ui).join(', '));
  await told(ann, /Bag: a full one: done/, () => ann.choose('Bag: a full one')); if (!slot((await pockets(ann)).player, 'duffelbag')) throw new Error('no bag');
  writeFileSync(join(s.dir, 'resources/xel_dev_tests/tests.luau'), 'XEL.registerTest("It breaks", function() local x = nil x.y = 1 end)\nXEL.registerTest("It waits", "A while", function(p) XEL.wait(300) p:addMoney("cash", 7, "test") end)');
  await open(ann); await ann.choose('^Tests$'); await menu(ann, 'Tests'); await told(ann, /xel_dev_tests runs, without errors/, () => ann.choose('Load the tests again'));
  const again = await menu(ann, 'Tests'); if (!rows(again).includes('It breaks') || rows(again).includes('Bag: a full one')) throw new Error(rows(again).join(', '));
  await told(ann, /It breaks: .*attempt to index nil/, () => ann.choose('It breaks')); await menu(ann, 'Tests');
  const cash = ann.data.money.cash; await told(ann, /It waits: done/, () => ann.choose('It waits')); await until('the money', () => ann.data.money.cash === cash + 7); await ann.shut();
  // With a mistake in the file the old buttons stay, and it says so.
  writeFileSync(join(s.dir, 'resources/xel_dev_tests/tests.luau'), 'this is not luau');
  await open(ann); await ann.choose('^Tests$'); await menu(ann, 'Tests'); await told(ann, /The new xel_dev_tests has a mistake, so the old one goes on/, () => ann.choose('Load the tests again')); const still = await menu(ann, 'Tests'); if (!rows(still).includes('It breaks')) throw new Error('the old ones are gone'); await ann.shut();
});

await test('errors: on screen at once for who asked, in the list with what to do, and nobody else hears of them', async () => {
  let ui = await open(ann); if (row(ui, 'Errors').right !== '1') throw new Error('the one from before: ' + row(ui, 'Errors').right);
  await ann.choose('Tell me about errors'); ui = await menu(ann, 'Dev mode'); if (row(ui, 'Tell me about errors').right !== 'On') throw new Error('not switched on'); await ann.shut();
  const from = ann.events.length, his = bob.events.length;
  bob.emit('xel:bug:error', 'my_coffee', 'client.luau:3: <b>boom</b>', '1.0.0'); for (let i = 0; i < 5; i++) bob.emit('xel:bug:error', 'my_coffee', 'client.luau:3: <b>boom</b>', '1.0.0');
  await ann.next('xel_dev:feed', a => a[0] === 'error' && /my_coffee: client.luau:3/.test(a[1]), 3000, from); await sleep(400);
  if (ann.events.slice(from).filter(e => e.name === 'xel_dev:feed').length !== 1) throw new Error('told more than once');
  if (bob.events.slice(his).some(e => e.name === 'xel_dev:feed')) throw new Error('bob was told');
  await open(ann); await ann.choose('^Errors$'); ui = await menu(ann, 'Errors'); if (ui.def.items[0].label !== 'my_coffee' || ui.def.items[0].right !== '6x') throw new Error(JSON.stringify(ui.def.items[0]));
  await ann.choose('my_coffee'); await menu(ann, 'my_coffee'); await ann.choose('Forget it'); ui = await menu(ann, 'Errors'); if (rows(ui).includes('my_coffee')) throw new Error('still there'); await ann.shut();
  // Rubbish from a game stops nothing.
  for (const a of [[1, 2], ['x', { a: 1 }], ['a b', 'x'], ['x', 'y'.repeat(9000)], []]) bob.emit('xel:bug:error', ...a);
  for (let i = 0; i < 100; i++) bob.emit('xel:bug:error', 'flood', 'number ' + i);
  await sleep(500); ui = await open(ann); if (+row(ui, 'Errors').right > 34) throw new Error('flooded: ' + row(ui, 'Errors').right); await ann.shut();
});

await test('scripts: all that run are listed; a new one started, a broken one said to be, one restarted and stopped', async () => {
  await open(ann); await ann.choose('^Scripts$'); let ui = await menu(ann, 'Scripts'); for (const n of ['xel_core', 'xel_bag', 'xel_dev']) if (row(ui, n)?.right !== 'runs') throw new Error(n + ': ' + rows(ui).join(', '));
  await ann.choose("One that isn't here"); await told(ann, /my_new runs, without errors/, () => ann.fill({ name: 'my_new' }));
  await menu(ann, 'Scripts'); await ann.choose("One that isn't here"); await told(ann, /Letters, digits/, () => ann.fill({ name: 'my_new; stop xel_core' }));
  await menu(ann, 'Scripts'); await ann.choose("One that isn't here"); ann.events.length; const q = ann.events.length; await ann.fill({ name: 'my_bad' }); await ann.told(/my_bad doesn't run/, q);
  await menu(ann, 'Scripts'); await ann.choose('^xel_bag$'); await menu(ann, 'xel_bag'); await told(ann, /xel_bag runs, without errors/, () => ann.choose('^Restart$')); await menu(ann, 'xel_bag');
  await told(ann, /xel_bag is stopped/, () => ann.choose('^Stop$')); ui = await menu(ann, 'xel_bag'); if (!rows(ui).includes('Start')) throw new Error(rows(ui).join(', '));
  await told(ann, /xel_bag runs/, () => ann.choose('^Start$')); await menu(ann, 'xel_bag'); await ann.shut();
  if (s.lines.some(l => /xel_core .*stopped/.test(l))) throw new Error('the core was stopped');
});

// A word missing from Config.text shows as its key on the line, as "fillWheel" did in My character.
await test('every line of the menu has its words, in both languages', async () => {
  const dir = join(root, 'resources/xel_dev');
  const code = readdirSync(dir).filter(f => f.endsWith('.luau') && f !== 'config.luau' && f !== 'xel.luau').map(f => readFileSync(join(dir, f), 'utf8')).join('\n');
  const keys = new Set([...code.matchAll(/\bsay\("(\w+)"/g)].map(m => m[1]));
  const config = readFileSync(join(dir, 'config.luau'), 'utf8');
  for (const lang of ['en', 'fr']) {
    const block = config.match(new RegExp(`\\n\\t${lang} = \\{([\\s\\S]*?)\\n\\t\\},`))?.[1] ?? '';
    const missing = [...keys].filter(k => !new RegExp(`(^|[\\s{,])${k} = `).test(block));
    if (missing.length) throw new Error(`${lang}: ${missing.join(', ')}`);
  }
  await open(ann); await ann.choose('^My character$'); const ui = await menu(ann, 'My character');
  const raw = rows(ui).filter(l => /^[a-z]+[A-Z]\w*$/.test(l)); await ann.shut();
  if (raw.length) throw new Error('lines without words: ' + raw.join(', '));
});

await test('remembered and put back: pockets, bag, money, work, hunger, and nothing there twice', async () => {
  if (!slot((await pockets(ann)).player, 'duffelbag')) await s.run(`giveitem ${ann.id} duffelbag 1`, /./);
  await s.run(`giveitem ${ann.id} pistol 1`, /./); await s.run(`giveitem ${ann.id} knife 1`, /./);
  let inv = await pockets(ann); ann.emit('xel:inv:move', 'player', slot(inv.player, 'knife'), 'other', 0, 1); await until('the knife in the bag', () => slot(ann.inventory.other, 'knife')); inv = ann.inventory;
  const serial = list(inv.player).find(i => i.name === 'pistol').metadata?.serial, was = { pockets: JSON.stringify(list(inv.player)), bag: JSON.stringify(list(inv.other)), money: JSON.stringify(ann.data.money), job: ann.data.job.name, hunger: Math.round(ann.data.metadata.hunger) };
  await open(ann); await ann.choose('^My character$'); await menu(ann, 'My character'); await told(ann, /Remembered/, () => ann.choose('Remember me as I am')); await menu(ann, 'My character');
  await told(ann, /Given/, () => ann.choose('test kit')); await menu(ann, 'My character'); await ann.choose('Hungry'); await menu(ann, 'My character'); await ann.shut();
  await s.run(`setjob ${ann.id} police 2`, /./); await s.run(`addmoney ${ann.id} bank 5000`, /./);
  // The pistol to Bob, the whole bag onto the ground, the knife out of it and to Bob as well.
  inv = await pockets(ann); ann.emit('xel:inv:give', slot(inv.player, 'pistol'), 1, bob.id); await sleep(400);
  ann.emit('xel:inv:move', 'other', slot(ann.inventory.other, 'knife'), 'player', 0, 1); await sleep(400); inv = await pockets(ann);
  const knives = list(inv.player).filter(i => i.name === 'knife'); for (const k of knives) { ann.emit('xel:inv:give', k.slot, 1, bob.id); await sleep(300); }
  ann.emit('xel:inv:drop', slot((await pockets(ann)).player, 'duffelbag'), 1); await sleep(500);
  if (slot((await pockets(ann)).player, 'duffelbag') || !slot((await pockets(bob)).player, 'pistol')) throw new Error('the test before the test');
  let ui = await open(ann); if (!row(ui, 'My character').right) throw new Error('no word of what is remembered');
  await ann.choose('^My character$'); await menu(ann, 'My character'); await told(ann, /Everything is as it was/, () => ann.choose('Put everything back')); await menu(ann, 'My character'); await ann.shut();
  inv = await pockets(ann); await until('the bag', () => ann.inventory.other); inv = ann.inventory;
  const is = { pockets: JSON.stringify(list(inv.player)), bag: JSON.stringify(list(inv.other)), money: JSON.stringify(ann.data.money), job: ann.data.job.name, hunger: Math.round(ann.data.metadata.hunger) };
  if (JSON.stringify(is) !== JSON.stringify(was)) throw new Error(JSON.stringify([was, is], null, 1));
  const his = list((await pockets(bob)).player).filter(i => i.name === 'pistol'); if (his.some(i => i.metadata?.serial === serial)) throw new Error('the same pistol twice');
  bob.move([0, 0, 10]); await sleep(1200); if (bob.events.findLast(e => e.name === 'xel:client:drops')?.args[0]?.[0]) throw new Error('the bag still lies there');
});

await test('what is remembered outlives leaving and a restart, and only the dev menu can ask for it', async () => {
  await open(ann); await ann.choose('^My character$'); await menu(ann, 'My character'); await told(ann, /Remembered/, () => ann.choose('Remember me as I am')); await menu(ann, 'My character'); await ann.shut();
  const cash = ann.data.money.cash; await s.run(`addmoney ${ann.id} cash 100`, /./); await ann.leave(); ann = await s.join('ann', [0, 0, 10]); await ann.hello(); if (!ann.data) await ann.select(0);
  await open(ann); await ann.choose('^My character$'); await menu(ann, 'My character'); await told(ann, /as it was/, () => ann.choose('Put everything back')); await until('the money back', () => ann.data.money.cash === cash); await menu(ann, 'My character'); await ann.shut();
});

await test('a clip is played and the answer told; the panel goes on and off', async () => {
  const from = ann.events.length; await open(ann); await ann.choose('Try things out'); await menu(ann, 'Try things out'); await ann.choose('Clips of the game'); await menu(ann, 'Clips of the game'); await ann.choose('standing'); await until('the clips', () => ann.ui.kind === 'menu' && ann.ui.def.title.startsWith('Into the bag')); await ann.choose('chain_rh');
  const [dict, clip, how] = (await ann.next('xel_dev:play', () => true, 3000, from)).args; if (!/looting/.test(dict) || clip !== 'chain_rh' || how.once !== true) throw new Error(JSON.stringify([dict, clip, how]));
  await told(ann, /doesn't play it: no such clip/, async () => ann.emit('xel_dev:played', 'no such clip, or over already')); await until('its menu', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'chain_rh'); await ann.shut();
  // With the names of a clip, or their numbers.
  const typed = ann.events.length; ann.ui = {}; ann.say('/dev anim gameplay@interaction_ped@surrender@idle 0x71c21326');
  const said = (await ann.next('xel_dev:play', () => true, 3000, typed)).args; if (said[0] !== 'gameplay@interaction_ped@surrender@idle' || said[1] !== '0x71c21326') throw new Error(JSON.stringify(said));
  ann.emit('xel_dev:played'); await until('its menu', () => ann.ui.kind === 'menu' && ann.ui.def.title === '0x71c21326'); await ann.shut();
  const nobody = bob.events.length; bob.say('/dev anim a b'); await sleep(500); if (bob.events.slice(nobody).some(e => e.name === 'xel_dev:play')) throw new Error('bob may');
  const at = ann.events.length; ann.say('/dev panel'); await ann.next('xel_dev:panel', a => a[0] === true, 3000, at); const info = (await ann.next('xel_dev:server', () => true, 4000, at)).args[0]; if (info.players !== 2 || typeof info.lag !== 'number' || !info.job) throw new Error(JSON.stringify(info));
  ann.say('/dev panel'); await ann.next('xel_dev:panel', a => a[0] === false, 3000, at); const off = ann.events.length; await sleep(1500); if (ann.events.slice(off).some(e => e.name === 'xel_dev:server')) throw new Error('still sent');
});

await test('no script error of the dev menu itself', async () => {
  const bad = s.lines.filter(l => /\[xel_(dev|core|bag)\].*(error:|attempt to|stack)/i.test(l)); if (bad.length) throw new Error(bad.slice(0, 5).join('\n'));
});
await s.remove();
finish();
