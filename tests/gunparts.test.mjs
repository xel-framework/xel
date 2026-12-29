/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Parts on a gun: what goes on, what comes back, and that it stays with the gun. `node tests/gunparts.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, useItem, close } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_gunparts'],
  // Room for all of it in the pockets: what they take and what goes into a bag is pockets.test.mjs.
  config: 'Config.inventory.slots, Config.inventory.maxWeight = 30, 30000',
  settings: { xel_gunparts: t => t + '\nConfig.ms = 300\n' },
  probe: `
go("t_meta", function(w)
	local out = {}
	for _, item in XEL.getPlayer(tonumber(w[1])):getInventory().items do
		if item.name == w[2] then table.insert(out, table.concat(item.metadata.parts or { "bare" }, "+") .. "/" .. tostring(item.metadata.serial ~= nil)) end
	end
	table.sort(out)
	return table.concat(out, ",")
end)
go("t_shared", function(w)
	return if type(weapon_parts) == "function" then table.concat(weapon_parts(tonumber(w[1]), w[2]).parts, ",") else "nil"
end)`,
});
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]);
const K17 = '5875b5dc', REVOLVER = 'b0942fb7', BARE = '5595784f';
const hold = async (p, w) => { p.order({ do: 'hold', weapon: w }); await sleep(400); };
const on = async (p, gun) => (await s.run(`t_meta ${p.id} ${gun}`, /t_meta: (.*)/))[1].trim();
const has = (p, name) => p.data.items[name] ?? 0;
const told = async (p, pattern, act) => { await sleep(600); const from = p.events.length; await act(); return p.told(pattern, from); };
// Presses through the bar, when there is one.
const bars = p => { const take = p.take.bind(p); p.take = e => { take(e); if (e.name === 'xel:ui:progress') setTimeout(() => p.emit('xel:ui:result', e.args[0], true), e.args[1].ms + 60); }; };
bars(ann); bars(bob);

await test('ready: a gun and its parts', async () => {
  for (const [name, n] of [['pistol_k17', 1], ['revolver_38', 1], ['smg_vf5', 1], ['suppressor', 2], ['gunlight', 1], ['reddot', 1], ['holosight', 1]]) await s.run(`giveitem ${ann.id} ${name} ${n}`, /./);
  await until('the things', () => has(ann, 'holosight') === 1);
});

await test('a game that can\'t: said, and the part isn\'t used up', async () => {
  await hold(ann, K17);
  await told(ann, /can't do that yet/, () => useItem(ann, 'suppressor'));
  same(has(ann, 'suppressor'), 2, 'suppressors');
  for (const p of [ann, bob]) p.emit('xel_gunparts:able', true);
  await sleep(200);
});

await test('with nothing in the hand, or a gun it doesn\'t fit: said, and kept', async () => {
  await hold(ann, BARE);
  await told(ann, /Take the gun in your hand first/, () => useItem(ann, 'suppressor'));
  await hold(ann, REVOLVER);
  await told(ann, /Take the gun|doesn't fit/, () => useItem(ann, 'suppressor'));
  same(has(ann, 'suppressor'), 2, 'suppressors');
});

await test('it goes on the gun, and the gun keeps its serial', async () => {
  await hold(ann, K17);
  await told(ann, /Suppressor fitted/, () => useItem(ann, 'suppressor'));
  await told(ann, /Gun light fitted/, () => useItem(ann, 'gunlight'));
  same(await on(ann, 'pistol_k17'), 'gunlight+suppressor/true', 'the gun');
  same(has(ann, 'suppressor'), 1, 'suppressors'); same(has(ann, 'pistol_k17'), 1, 'guns');
  await told(ann, /one on it already/, () => useItem(ann, 'suppressor'));
  same(has(ann, 'suppressor'), 1, 'suppressors');
});

await test('one sight takes the place of the other, which comes back', async () => {
  await hold(ann, '9b877501');
  await told(ann, /Red dot sight fitted/, () => useItem(ann, 'reddot'));
  await told(ann, /Holographic sight fitted/, () => useItem(ann, 'holosight'));
  same(await on(ann, 'smg_vf5'), 'holosight/true', 'the gun'); same(has(ann, 'reddot'), 1, 'red dots'); same(has(ann, 'holosight'), 0, 'holographic ones');
});

await test('put away while the bar runs: nothing is fitted', async () => {
  await sleep(600);
  await useItem(ann, 'suppressor'); await sleep(100); await hold(ann, BARE); await sleep(700);
  same(await on(ann, 'smg_vf5'), 'holosight/true', 'the gun'); same(has(ann, 'suppressor'), 1, 'suppressors');
});

await test('the game is told what is on the gun, and nothing of one they don\'t have', async () => {
  const ask = async (p, hash) => { const id = 'g' + Math.floor(Math.random() * 1e6), from = p.events.length; p.emit('xel:cb:xel_gunparts', id, 'parts', hash); const e = await until('an answer', () => p.events.slice(from).find(e => e.name === 'xel:cbr:xel_gunparts' && e.args[0] === id)); return Object.values(e.args[2] ?? {}).length; };
  same(await ask(ann, K17), 2, 'parts');
  if (!/^nil/.test((await s.run(`t_shared ${ann.id} ${K17}`, /t_shared: (.*)/))[1])) same((await s.run(`t_shared ${ann.id} ${K17}`, /t_shared: (.*)/))[1].trim(), '7fdafdbc,a789560f', 'what the others are told');
  same(await ask(ann, REVOLVER), 0, 'of a gun with none'); same(await ask(bob, K17), 0, 'of somebody else\'s'); same(await ask(ann, 'zz'), 0, 'of nonsense');
});

await test('given away, the gun takes its parts along', async () => {
  ann.inventory = null; ann.emit('xel:inv:open'); await until('the pockets', () => ann.inventory?.player);
  const at = Object.values(ann.inventory.player.items).find(i => i.name === 'pistol_k17').slot;
  ann.emit('xel:inv:give', at, 1, bob.id);
  await until('given', () => has(bob, 'pistol_k17') === 1);
  same(await on(bob, 'pistol_k17'), 'gunlight+suppressor/true', 'the gun');
});

await test('taken off from the actions, it is back in the pockets', async () => {
  ann.emit('xel:inv:close');
  await hold(bob, K17);
  await sleep(600);
  bob.ui = {}; bob.emit('xel:actions');
  await until('the actions', () => bob.ui.kind === 'menu' && bob.ui);
  await bob.choose('Take a part off the gun');
  await until('which one', () => bob.ui.kind === 'menu' && /Which part/.test(bob.ui.def.title));
  const from = bob.events.length;
  await bob.choose('Suppressor');
  await bob.told(/Suppressor back in your pockets/, from);
  same(await on(bob, 'pistol_k17'), 'gunlight/true', 'the gun'); same(has(bob, 'suppressor'), 1, 'suppressors');
});

await test('from the pockets: the gun in the hand with parts on has a button, the others none', async () => {
  const gun = async () => { bob.inventory = null; await sleep(600); bob.emit('xel:inv:open'); return (await until('the pockets', () => bob.inventory?.player)).items.find(i => i.name === 'pistol_k17'); };
  let it = await gun();
  if (!it.drawn) { bob.emit('xel:inv:use', it.slot); await sleep(700); bob.emit('xel:inv:close'); await hold(bob, K17); it = await gun(); }
  if (it.drawn !== true || it.partoff !== true) throw new Error(JSON.stringify(it));
  if ((bob.inventory.player.items).some(i => i.name !== 'pistol_k17' && i.partoff)) throw new Error('on something else');
  await told(bob, /Flashlight back in your pockets|back in your pockets/, () => bob.emit('xel:inv:partoff'));
  same(await on(bob, 'pistol_k17'), 'bare/true', 'the gun');
  it = await gun(); if (it.partoff) throw new Error('still offered');
  bob.emit('xel:inv:close');
});

await s.remove();
finish();
