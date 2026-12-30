/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// What lies on the ground, as real objects with the game's own prompt on them (a platform build after p11.201, played here by a
// stand-in for its `prop`): a press takes all of it, into the bag they carry as far as it goes, the rest into their
// pockets. `node tests/ground.test.mjs [part of a name]`
import { appendFileSync } from 'node:fs';
import { join } from 'node:path';
import { Server, test, finish, until, sleep } from './harness.mjs';

// The platform's prop.place, as xel_ground sees it: what is placed is written down (t_props), and t_press presses the
// game's prompt on one, for a player, as the platform does once it has checked they stand within 4 m.
const PROPS = `
local placed, last = {}, 0
prop = {
	place = function(spec) last = last + 1 placed[last] = spec return last end,
	set = function(id, change) if not placed[id] then return false end for k, v in pairs(change) do placed[id][k] = v end return true end,
	remove = function(id) local had = placed[id] ~= nil placed[id] = nil return had end,
}
RegisterCommand('t_props', function()
	local list = {}
	for id, spec in pairs(placed) do
		list[#list + 1] = { id = id, model = spec.model, words = spec.interact or false, tint = spec.tint, pile = spec.data and spec.data.pile or false }
	end
	print('t_props: ' .. (#list > 0 and json.encode(list) or '[]'))
end, false)
RegisterCommand('t_press', function(_, args)
	local id = tonumber(args[2])
	TriggerEvent('prop_interact', tonumber(args[1]), id, placed[id] and placed[id].data)
	print('t_press: ' .. tostring(id))
end, false)
`;

const TINTED = "\nregister_command('t_tint', function(_, w) XEL.thread(function() print('t_tint: ' .. tostring(XEL.getPlayer(tonumber(w[1])):addItem(w[2], 1, json.decode(w[3])))) end) end)\n";
const s = await new Server({
  ours: ['xel_core', 'xel_ground'],
  config: 'Config.debug = true',
  files: { 'xel_ground/config.lua': t => PROPS + t, 'xel_core/server/drops.luau': t => t + TINTED },
}).start();
await s.line(/XEL .* ready/);

const props = async () => JSON.parse((await s.run('t_props', /t_props: (.*)/))[1]);
const press = (p, prop) => s.run(`t_press ${p.id} ${prop.id}`, /t_press: /);
const piles = p => p.events.findLast(e => e.name === 'xel:client:drops')?.args[0] ?? [];
const list = box => Object.values(box?.items ?? {}); // an empty one comes as {}
const items = box => Object.fromEntries(list(box).map(i => [i.name, i.count]));
const slot = (box, name) => list(box).find(i => i.name === name)?.slot;
const open = async (p, label) => { p.emit('xel:inv:close'); p.inventory = null; await sleep(350); p.emit('xel:inv:open'); await until(`${p.name}'s pockets`, () => p.inventory?.player && (!label || p.inventory.other?.label === label)); return p.inventory; };
const drop = async (p, name, count) => { const inv = await open(p); p.emit('xel:inv:drop', slot(inv.player, name), count); await sleep(300); p.emit('xel:inv:close'); };
const arrive = async (name, first, at) => { const p = await s.join(name, at); await p.hello(); await p.create(first, 'Moss'); return p; };

const ann = await arrive('ann', 'Ann', [0, 0, 10]), bob = await arrive('bob', 'Bob', [1, 0, 10]), eve = await arrive('eve', 'Eve', [40, 0, 10]);

await test('a pile is a real object with the game\'s own prompt on it, and XEL\'s prompt is left out there', async () => {
  await s.run(`giveitem ${bob.id} weed 3`, /\+3 weed/);
  await s.run(`giveitem ${bob.id} water 1`, /\+1 water/);
  await drop(bob, 'weed', 3);
  await until('the weed', async () => (await props()).some(x => /Weed ×3/.test(x.words || '')));
  await drop(bob, 'water', 1);
  const there = await until('one object for both', async () => { const l = await props(); return l.length === 1 && /2 things/.test(l[0].words || '') && l; });
  if (!there[0].pile || !/^0x[0-9a-f]{16}$/.test(there[0].model)) throw new Error(JSON.stringify(there));
  await until('ann is told of it, without a prompt of XEL\'s', () => piles(ann)[0]?.native === true);
});

await test('pressed: all of it goes into the bag they carry, and the object goes', async () => {
  await s.run(`giveitem ${ann.id} duffelbag 1`, /\+1 duffelbag/);
  await open(ann, 'Duffel bag');
  const from = ann.events.length;
  await press(ann, (await props())[0]);
  await ann.told(/Into your bag/, from);
  const inv = await open(ann, 'Duffel bag');
  const bag = items(inv.other), pockets = items(inv.player);
  if (bag.weed !== 3 || bag.water !== 1 || pockets.weed) throw new Error(JSON.stringify({ bag, pockets }));
  await until('nothing lies there', async () => (await props()).length === 0 && Object.keys(piles(ann)).length === 0); // an empty list comes as {}
});

await test('without a bag, into the pockets', async () => {
  const had = items((await open(bob)).player).water ?? 0;
  await s.run(`giveitem ${ann.id} weed 2`, /\+2 weed/);
  await drop(ann, 'weed', 2); // ann carries the bag: it is what is in her pockets that goes down
  const [one] = await until('its object', async () => { const l = await props(); return l.length === 1 && l; });
  await press(bob, one);
  await until('bob has it', async () => (items((await open(bob)).player).weed ?? 0) === 2);
  if ((items(bob.inventory.player).water ?? 0) !== had) throw new Error('water');
  await until('nothing lies there', async () => (await props()).length === 0);
});

await test('pressed from too far, or for what is no longer there: nothing moves', async () => {
  await s.run(`giveitem ${bob.id} water 1`, /\+1 water/);
  await drop(bob, 'water', 1);
  const [one] = await until('its object', async () => { const l = await props(); return l.length === 1 && l; });
  const water = async p => items((await open(p)).player).water ?? 0;
  const eves = await water(eve), anns = await water(ann);
  const from = eve.events.length;
  await press(eve, one); // 40 m away: their game can't have said it
  await eve.told(/Too far away/, from);
  if ((await props()).length !== 1 || await water(eve) !== eves) throw new Error('it moved');
  await press(bob, one);
  await until('bob took it', async () => (await props()).length === 0);
  await press(ann, one); // gone already
  await press(ann, { id: 9999 });
  await sleep(500);
  if (await water(ann) !== anns) throw new Error('taken twice');
});

await test('a phone lies there in its own colour, whichever it is given', async () => {
  const lay = async (name, data) => {
    if (data) await s.run(`t_tint ${bob.id} ${name} ${JSON.stringify(data)}`, /t_tint: true/); else await s.run(`giveitem ${bob.id} ${name} 1`, /\+1/);
    await drop(bob, name, 1);
    const [one] = await until('its object', async () => { const l = await props(); return l.length === 1 && l; });
    await press(bob, one);
    await until('nothing lies there', async () => (await props()).length === 0);
    await open(bob); bob.emit('xel:inv:destroy', slot(bob.inventory.player, name), 1); await sleep(400);
    return one;
  };
  const same = (one, tint) => { if (one.tint !== tint) throw new Error(JSON.stringify(one)); };
  same(await lay('phone_blue', { tint: 19 }), 19);
  same(await lay('phone_blue'), 0); // the one of Config.tints
  for (const bad of [-1, 32, 1.5]) { const one = await lay('phone_blue', { tint: bad }); same(one, undefined); if (!one.words) throw new Error('its prompt went'); }
  same(await lay('water'), undefined);
});

await test('with interaction = "menus": objects without words, and XEL\'s prompt is there', async () => {
  appendFileSync(join(s.dir, 'resources/xel_core/config/config.luau'), '\nConfig.interaction = "menus"\n');
  const at = s.lines.length;
  await s.run('restart xel_core'); await s.line(/XEL .* ready/, 10000, at);
  for (const p of [ann, bob, eve]) { p.data = null; p.characters = null; p.ui = {}; await p.hello(); if (!p.data) await p.select(0); }
  await sleep(300);
  await s.run(`giveitem ${bob.id} weed 1`, /\+1 weed/);
  await drop(bob, 'weed', 1);
  const [one] = await until('its object', async () => { const l = await props(); return l.length === 1 && l; });
  if (one.words) throw new Error('words: ' + one.words);
  await until('XEL\'s prompt', () => piles(ann).length === 1 && !piles(ann)[0].native);
});

await test('no script error', async () => {
  const bad = s.errors();
  if (bad.length) throw new Error(bad.slice(0, 4).join('\n'));
});
await s.remove();
finish();
