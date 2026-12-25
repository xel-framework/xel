/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The core, on a real server with real connections. `node tests/core.test.mjs [part of a name]`
import { copyFileSync, mkdirSync, readFileSync, symlinkSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { Server, test, finish, until, sleep, root } from './harness.mjs';

const CONFIG = `
Config.debug = true
Config.death.seconds = 2
Config.start.money = { cash = 500, bank = 2500, dirty = 0 }
`;
const s = await new Server({ ours: ['xel_core'], config: CONFIG }).start();
const sum = p => p.data.money.cash + p.data.money.bank;
let ann, bob;

await test('starts clean and opens its database', async () => {
  await s.line(/XEL .* ready/);
  if (s.errors().length) throw new Error(s.errors().join('\n'));
});

await test('a new player sees an empty character list, alone in their own world', async () => {
  ann = await s.join('ann');
  await ann.hello();
  if (ann.characters.max !== 3 || Object.keys(ann.characters.list).length) throw new Error(JSON.stringify(ann.characters));
  if (!ann.characters.models.m.length || !/^[0-9a-f]+$/.test(ann.characters.models.m[0].model)) throw new Error('models');
});

await test('refuses impossible characters', async () => {
  for (const [bad, why] of [
    [{ firstname: 'A' }, /name/i], [{ firstname: 'R2D2' }, /name/i], [{ firstname: '<b>x' }, /name/i], [{ firstname: 'Ann-' }, /name/i],
    [{ dob: '1990-02-30' }, /birth/i], [{ dob: '2020-01-01' }, /birth/i], [{ dob: 'x' }, /birth/i],
    [{ sex: 'q' }, /field/i], [{ model: 'nope' }, /look/i], [{ nationality: '' }, /nationality/i],
  ]) {
    const from = ann.events.length;
    ann.emit('xel:char:create', { firstname: 'Ann', lastname: 'Dale', dob: '1990-05-17', sex: 'f', nationality: 'French', model: 'casual', ...bad });
    const e = await ann.next('xel:client:charactersError', () => true, 4000, from);
    if (!why.test(e.args[0])) throw new Error(JSON.stringify(bad) + ' -> ' + e.args[0]);
    await sleep(1050);
  }
});

await test('creates a character with starting money and items', async () => {
  await ann.create('Anne-Zoé', "O'Dale", { sex: 'f' });
  const d = ann.data;
  if (d.fullname !== "Anne-Zoé O'Dale" || d.money.cash !== 500 || d.money.bank !== 2500 || d.items.water !== 2 || d.job.name !== 'unemployed') throw new Error(JSON.stringify(d));
  if (d.license || d.key) throw new Error('the key leaked');
  bob = await s.join('bob', [2, 0, 10]);
  await bob.hello();
  await bob.create('Bob', 'Reyes');
});

await test('money: add, take, refuse, and nothing below zero', async () => {
  await s.run(`addmoney ${ann.id} bank 1000`, /\+\$1,000 bank/);
  await until('the new balance', () => ann.data.money.bank === 3500);
  await s.run(`removemoney ${ann.id} bank 999999`, /Not enough money/);
  await s.run(`addmoney ${ann.id} gold 5`, /No such account/);
  await s.run(`addmoney ${ann.id} bank -5`, /must be a whole number/);
  await s.run(`addmoney ${ann.id} bank 1.5`, /must be a whole number/);
  await s.run(`addmoney ${ann.id} bank nan`, /must be a whole number/);
  await s.run(`addmoney ${ann.id} bank 9999999999999`, /hold more|valid amount/);
  if (ann.data.money.bank !== 3500) throw new Error('changed');
});

await test('cash changes hands only within reach, all or nothing', async () => {
  const before = sum(ann) + sum(bob);
  ann.say(`/givecash ${bob.id} 120`);
  await until('bob to have it', () => bob.data.money.cash === 620);
  if (ann.data.money.cash !== 380) throw new Error('ann ' + ann.data.money.cash);
  await sleep(1100);
  let from = ann.events.length;
  ann.say(`/givecash ${bob.id} 99999`);
  await ann.told(/Not enough money/, from);
  bob.move([200, 0, 10]);
  await sleep(1200);
  from = ann.events.length;
  ann.say(`/givecash ${bob.id} 10`);
  await ann.told(/Too far/, from);
  bob.move([2, 0, 10]);
  if (sum(ann) + sum(bob) !== before) throw new Error('money appeared or vanished');
});

await test('players cannot use staff commands or send server events', async () => {
  let from = ann.events.length;
  ann.say(`/addmoney ${ann.id} bank 1000000`);
  await ann.told(/not allowed/i, from);
  ann.emit('xel:rpc', 'x', '1', 'money.add', ann.data.citizenid, 'bank', 1000000, 'hack');
  ann.emit('xel:playerUpdated', ann.id, 'group', 'owner');
  ann.emit('xel:placeUsed', ann.id, { type: 'bank' });
  await sleep(300);
  if (ann.data.money.bank !== 3500) throw new Error('it worked!');
});

await test('staff groups: permissions, and nobody above their own', async () => {
  await s.run(`setgroup ${ann.id} admin`, /now in the group admin/);
  await until('ann is admin', () => ann.data.group === 'admin');
  let from = ann.events.length;
  ann.say(`/setgroup ${ann.id} owner`);
  await ann.told(/isn't for you/, from);
  ann.say(`/setjob ${bob.id} police 2`);
  await until("bob's job", () => bob.data.job.name === 'police' && bob.data.job.grade.label === 'Sergeant');
  from = ann.events.length;
  ann.say(`/setjob ${bob.id} police 99`);
  await ann.told(/grade doesn't exist/, from);
  await s.run(`setgroup ${ann.id} user`, /now in the group user/);
});

await test('/noclip: staff only, on and off in turn, in the staff log; a stop by itself is logged once', async () => {
  const sent = from => ann.events.slice(from).filter(e => e.name === 'xel:body:noclip').map(e => e.args[0]);
  let from = ann.events.length, line = s.lines.length;
  ann.say('/noclip');
  await ann.told(/not allowed/i, from);
  // A game can't write in the staff log by saying noclip stopped.
  ann.emit('xel:body:noclipStopped', 'stuck');
  await sleep(300);
  if (sent(from).length || s.lines.slice(line).some(l => /noclip/.test(l))) throw new Error('a player reached noclip');
  await s.run('noclip', /Only in the game/);
  await s.run(`setgroup ${ann.id} admin`, /now in the group admin/);
  await until('ann is admin', () => ann.data.group === 'admin');
  from = ann.events.length; line = s.lines.length;
  ann.say('/noclip');
  const on = (await ann.next('xel:body:noclip', () => true, 8000, from)).args;
  if (on[0] !== true || on[1].speeds.normal !== 12 || on[1].speeds.fast !== 36 || !/W A S D/.test(on[1].words.on) || !on[1].words.stuck) throw new Error(JSON.stringify(on));
  await s.line(/\[staff\] #\d+ .+: noclip on$/, 8000, line);
  // Their game stopped it by itself: one line, whatever it sends after, and the next /noclip turns it on again.
  line = s.lines.length;
  ann.emit('xel:body:noclipStopped', 'stuck');
  await s.line(/\[staff\] #\d+ .+: noclip off by itself \(stuck\)/, 8000, line);
  ann.emit('xel:body:noclipStopped', 'stuck');
  ann.emit('xel:body:noclipStopped', 'lost');
  await sleep(300);
  if (s.lines.slice(line).filter(l => /noclip off by itself/.test(l)).length !== 1) throw new Error('logged again');
  from = ann.events.length;
  ann.say('/noclip');
  await until('on again', () => sent(from).length === 1);
  ann.say('/noclip');
  await until('off', () => sent(from).length === 2);
  if (JSON.stringify(sent(from)) !== '[true,false]') throw new Error(JSON.stringify(sent(from)));
  await s.line(/: noclip off$/, 8000, line);
  // Something it doesn't know, while on: nothing.
  ann.say('/noclip');
  await until('on', () => sent(from).length === 3);
  line = s.lines.length;
  ann.emit('xel:body:noclipStopped', 'whatever');
  await sleep(300);
  if (s.lines.slice(line).some(l => /noclip/.test(l))) throw new Error('rubbish logged');
  ann.say('/noclip');
  await until('off', () => sent(from).length === 4);
  await s.run(`setgroup ${ann.id} user`, /now in the group user/);
});

await test('/tpcoords: to the height given, else to the ground, and nowhere with rubbish', async () => {
  const went = (from) => ann.events.slice(from).filter(e => e.name === 'xel:body:teleport' || e.name === 'xel:body:ground').map(e => [e.name.slice(9), e.args[0].x, e.args[0].y, e.args[0].z]);
  let from = ann.events.length;
  ann.say('/tpcoords 5 5');
  await ann.told(/not allowed/i, from);
  await s.run(`setgroup ${ann.id} mod`, /now in the group mod/);
  await until('ann is staff', () => ann.data.group === 'mod');
  for (const [line, want] of [
    ['1200 -350', ['ground', 1200, -350, 0]],
    ['1200.5,-350', ['ground', 1200.5, -350, 0]],
    ['1200, -350, 12', ['teleport', 1200, -350, 12]],
    ['x = 1200.00, y = -350.00, z = 0.00', ['teleport', 1200, -350, 0]],
    ['X: 1,200, Y: -350', ['ground', 1200, -350, 0]],
    ['1,200 -2,188', ['ground', 1200, -2188, 0]],
    ['vector3(1200.0, -350.0, 12.0)', ['teleport', 1200, -350, 12]],
  ]) {
    from = ann.events.length;
    ann.say('/tpcoords ' + line);
    await until(line, () => went(from).length);
    if (JSON.stringify(went(from)) !== JSON.stringify([want])) throw new Error(`${line}: ${JSON.stringify(went(from))}`);
    await ann.told(/went to 1200/, from);
  }
  for (const line of ['1200', '1 2 3 4', 'here there', '1 2 high', '999999 5', 'nan nan', 'X: 1200', 'X: 1200, Y: north']) {
    from = ann.events.length;
    ann.say('/tpcoords ' + line);
    await ann.told(/two or three numbers/, from);
    if (went(from).length) throw new Error(line + ' went ' + JSON.stringify(went(from)));
  }
  // The same in /admin, Me.
  from = ann.events.length;
  ann.say('/admin');
  await ann.choose('Me');
  await ann.choose('Go to coordinates');
  await ann.fill({ place: '40, -30' });
  await until('the menu takes them there', () => went(from).length);
  if (JSON.stringify(went(from)) !== JSON.stringify([['ground', 40, -30, 0]])) throw new Error(JSON.stringify(went(from)));
  await ann.shut();
  await s.run(`setgroup ${ann.id} user`, /now in the group user/);
});

await test('inventory: stacking, splitting, weight, slots', async () => {
  await s.run(`giveitem ${ann.id} water 3`, /\+3 water/);
  await until('5 waters', () => ann.data.items.water === 5);
  await s.run(`giveitem ${ann.id} nothing 1`, /No such item/);
  await s.run(`giveitem ${ann.id} sledgehammer 20`, /Too heavy/);
  ann.emit('xel:inv:open');
  await until('the inventory', () => ann.inventory);
  const water = ann.inventory.player.items.find(i => i.name === 'water');
  ann.emit('xel:inv:move', 'player', water.slot, 'player', 20, 2);
  await until('a split stack', () => ann.inventory.player.items.filter(i => i.name === 'water').length === 2);
  ann.emit('xel:inv:move', 'player', 20, 'player', water.slot, 2);
  await until('one stack again', () => ann.inventory.player.items.filter(i => i.name === 'water').length === 1);
  for (const bad of [['player', water.slot, 'player', 999, 1], ['player', water.slot, 'player', 5, -3], ['player', water.slot, 'player', 5, 1e9], ['player', water.slot, 'other', 1, 1], ['player', 77, 'player', 5, 1], ['player', water.slot, 'player', 1.5, 1], [null, null, null, null, null], ['player', {}, 'player', [], 'x']]) ann.emit('xel:inv:move', ...bad);
  await sleep(300);
  if (ann.data.items.water !== 5) throw new Error('water: ' + ann.data.items.water);
});

await test('inventory: using, giving, destroying', async () => {
  const slot = name => ann.inventory.player.items.find(i => i.name === name)?.slot;
  ann.emit('xel:inv:use', slot('water'));
  await until('one less', () => ann.data.items.water === 4);
  ann.emit('xel:inv:give', slot('water'), 3, bob.id);
  await until('bob has them', () => bob.data.items.water === 5 && ann.data.items.water === 1);
  ann.emit('xel:inv:give', slot('water'), 50, bob.id);
  ann.emit('xel:inv:give', slot('water'), 1, ann.id);
  ann.emit('xel:inv:give', slot('water'), 1, 4242);
  ann.emit('xel:inv:destroy', slot('bread'), 1);
  await until('bread gone', () => ann.data.items.bread === 1);
  await sleep(200);
  if (ann.data.items.water !== 1 || bob.data.items.water !== 5) throw new Error('duplicated');
  ann.emit('xel:inv:close');
});

await test('dropping: on the ground, onto the same pile, picked up by whoever stands there', async () => {
  const piles = p => p.events.findLast(e => e.name === 'xel:client:drops')?.args[0] ?? [];
  const slot = (p, name, side = 'player') => p.inventory?.[side]?.items.find(i => i.name === name)?.slot;
  const all = name => (ann.data.items[name] ?? 0) + (bob.data.items[name] ?? 0);
  await s.run(`giveitem ${ann.id} rope 3`, /\+3 rope/);
  await s.run(`giveitem ${ann.id} scrap 1`, /\+1 scrap/);
  ann.emit('xel:inv:open');
  await until('the ropes', () => slot(ann, 'rope') && ann.inventory.drop === true);
  ann.emit('xel:inv:drop', slot(ann, 'rope'), 1);
  await until('bob sees it', () => piles(bob).length === 1 && /Rope$/.test(piles(bob)[0].prompt));
  ann.emit('xel:inv:drop', slot(ann, 'rope'), 1);
  await until('two on one pile', () => piles(bob).length === 1 && /×2/.test(piles(bob)[0].prompt));
  // One kind of thing: straight into the pockets, and only once. Two connections: either may be first.
  const id = piles(bob)[0].id;
  bob.emit('xel:drop:take', id);
  ann.emit('xel:drop:take', id);
  await until('one of them has both', () => (bob.data.items.rope === 2 || ann.data.items.rope === 3) && !piles(ann).length && !piles(bob).length);
  await sleep(500);
  if (all('rope') !== 3) throw new Error('ropes: ' + all('rope'));
  // Several: all of it at once, into the pockets (no bag), and nothing to look through.
  ann.emit('xel:inv:drop', slot(ann, 'rope'), 1);
  ann.emit('xel:inv:drop', slot(ann, 'scrap'), 1);
  await until('two things', () => /Pick up 2 things/.test(piles(bob)[0]?.prompt));
  const ropes = bob.data.items.rope ?? 0;
  bob.emit('xel:drop:take', piles(bob)[0].id);
  await until('nothing left', () => !piles(bob).length && bob.data.items.scrap === 1 && bob.data.items.rope === ropes + 1);
  if (bob.inventory?.other) throw new Error('the pile was opened');
  // Nothing that isn't there.
  for (const bad of [[77, 1], [slot(ann, 'phone'), 5], [slot(ann, 'phone'), -1], ['x', 1], [null, null]]) ann.emit('xel:inv:drop', ...bad);
  for (const bad of [999, -1, 'x', null, id]) bob.emit('xel:drop:take', bad);
  await sleep(500);
  if (piles(bob).length || all('rope') !== 3 || ann.data.items.phone !== 1) throw new Error('something moved');
  ann.emit('xel:inv:close');
  bob.emit('xel:inv:close');
});

await test('weapons: given by item, and worthless without it', async () => {
  await s.run(`giveitem ${ann.id} pistol 1`, /\+1 pistol/);
  ann.emit('xel:inv:open');
  const gun = await until('the pistol', () => ann.inventory?.player.items.find(i => i.name === 'pistol'));
  if (!gun.metadata?.serial) throw new Error('no serial number');
  await sleep(600); // using things is limited to twice a second
  const from = ann.events.length;
  ann.emit('xel:inv:use', gun.slot);
  const e = await ann.next('weapons:apply', () => true, 4000, from);
  if (e.args[0] !== '362c337e') throw new Error(e.args[0]);
  const shot = bob.events.length;
  ann.order({ do: 'hit', target: bob.id, weapon: '362c337e' });
  await bob.next('impact', () => true, 4000, shot);
  const before = bob.events.length;
  ann.order({ do: 'hit', target: bob.id, weapon: '13a8dc79' });
  await ann.told(/isn't in your pockets/);
  await sleep(300);
  if (bob.events.slice(before).some(x => x.event === 'impact')) throw new Error('the rifle hit anyway');
});

await test('a weapon picked up in the world is taken off: one XEL has no item for, one it has; the own one stays', async () => {
  const taken = (from, hash) => ann.events.slice(from).some(e => (e.name === 'xel:body:disarm' && Array.isArray(e.args[0]) && e.args[0].includes(hash))
    || (e.name === 'xel:body:putaway' && e.args[0] === hash));
  // A police officer's gun, taken in a fight: no item of this server is that weapon.
  let from = ann.events.length;
  ann.order({ do: 'hold', weapon: '1b06d571' });
  await until('the gun taken off', () => taken(from, '1b06d571'));
  await ann.told(/Only weapons in your pockets/, from);
  // Picked again in the wheel: taken off again, and only once in a while.
  await sleep(2000);
  const again = ann.events.slice(from).filter(e => e.name === 'xel:body:disarm').length;
  if (again < 2 || again > 3) throw new Error(`taken off ${again} times in 2 s`);
  // A rifle off the ground: XEL has an item for it, but she has none, and never had. The sweeps after she came in
  // (2, 4, 9 s) are long done: they marked it as never given, and that mark has to hold. Out of the hand and the wheel,
  // with the same word as the gun, never the one about pockets it left.
  await sleep(4000); // past the 5 s between two words
  from = ann.events.length;
  ann.order({ do: 'hold', weapon: '13a8dc79' });
  await until('the rifle taken off', () => taken(from, '13a8dc79'));
  await ann.told(/Only weapons in your pockets/, from);
  if (ann.events.slice(from).some(e => e.name === 'xel:body:putaway')) throw new Error('only put away: it stays in the wheel');
  if (ann.events.slice(from).some(e => /isn't in your pockets any more/.test(JSON.stringify(e.args)))) throw new Error('told it left her pockets');
  // Her own pistol, in the pockets, stays in her hand.
  from = ann.events.length;
  ann.order({ do: 'hold', weapon: '362c337e' });
  await sleep(1500);
  if (taken(from, '362c337e')) throw new Error('her own pistol was taken off');
  ann.order({ do: 'hold', weapon: '5595784f' });
});

await test('going down, waiting, the hospital bill', async () => {
  const bank = bob.data.money.bank;
  bob.order({ do: 'died', killer: ann.id, weapon: '362c337e' });
  await bob.next('xel:client:death', a => a[0].visible, 4000, 0);
  await until('bob is down', () => bob.data.metadata.isDead === true);
  bob.emit('xel:respawn');
  await sleep(400);
  if (bob.data.money.bank !== bank) throw new Error('charged too early');
  await sleep(3000);
  const from = bob.events.length;
  bob.emit('xel:respawn');
  await bob.next('xel:body:revive', () => true, 4000, from);
  await until('the bill', () => bob.data.money.bank === bank - 500);
  bob.order({ do: 'respawned' });
  await until('bob is up', () => bob.data.metadata.isDead === false);
});

await test('places: put down in game, used within reach only', async () => {
  await s.run(`setgroup ${ann.id} admin`, /admin/);
  let from = ann.events.length;
  ann.say('/place add bank central Central bank');
  await ann.told(/No resource uses the type/, from);
  from = ann.events.length;
  ann.say('/place help');
  await ann.told(/Types:/, from);
  ann.say('/place');
  const menu = await until('the menu of places', () => ann.ui.kind === 'menu' && ann.ui);
  ann.emit('xel:ui:result', menu.id, false); ann.ui = {};
  ann.say('/setspawn');
  await ann.told(/new characters start here/, from);
});

await test('vehicles: owned, taken out, driven, put away', async () => {
  await s.run(`givevehicle ${ann.id} zzzz`, /No vehicle is called "zzzz"\. The names/);
  await s.run(`givevehicle ${ann.id} coquet`, /No vehicle is called "coquet"\. Close to it: coquette, coquette/);
  await s.run(`givevehicle ${ann.id} 3d45e1e69ec09232 Tulip`, /owns Tulip, plate ([A-Z0-9 ]+) \(number 1\)/);
  await s.run(`givevehicle ${ann.id} Thrax`, /owns Thrax, plate .* \(number 2\)/);
  await s.run(`givevehicle ${ann.id} coquette_4 Sunday car`, /owns Sunday car, plate .* \(number 3\)/);
  await sleep(200);
  const db = await s.disk();
  const models = db.all('SELECT model FROM xel_vehicles ORDER BY id').map(r => r.model);
  db.close();
  if (models.join() !== '3d45e1e69ec09232,98616824b640027a,96f79e5e3405b7e9') throw new Error(models.join());
});

await test('leaving and coming back keeps everything', async () => {
  const old = structuredClone(bob.data);
  bob.move([2.5, 1, 10]);
  await sleep(5300);
  await bob.leave();
  bob = await s.join('bob', [900, 900, 10]);
  await bob.hello();
  if (bob.characters.list.length !== 1 || bob.characters.list[0].fullname !== 'Bob Reyes') throw new Error(JSON.stringify(bob.characters.list));
  const from = bob.events.length;
  await bob.select();
  for (const key of ['money', 'items', 'job', 'citizenid']) {
    if (JSON.stringify(bob.data[key]) !== JSON.stringify(old[key])) throw new Error(`${key}: ${JSON.stringify(bob.data[key])} was ${JSON.stringify(old[key])}`);
  }
  const spawn = bob.events.slice(from).find(e => e.name === 'xel:client:spawn');
  if (Math.abs(spawn.args[0].position.x - 2.5) > 0.1) throw new Error('spawns at ' + JSON.stringify(spawn.args[0]));
  bob.move([2, 0, 10]);
});

await test('their own screen is kept for them, cleaned', async () => {
  bob.emit('xel:ui:save', { layout: 'belt', at: { pockets: [0.2, 0.5, 9], evil: [0, 0, 1] }, show: { money: 'never', status: 'x' }, status: { colours: { hunger: 'red' } }, big: 'x'.repeat(5000),
    map: { kinds: { 'place.Garage': 'off', 'place.Café': 'always', bad: 'maybe' }, nearest: false, more: 1 } });
  await sleep(500);
  await bob.leave();
  bob = await s.join('bob', [2, 0, 10]);
  await bob.hello();
  const ui = bob.events.findLast(e => e.name === 'xel:client:init').args[0].ui;
  if (JSON.stringify([ui?.layout, ui?.at, ui?.show, ui?.status, ui?.big]) !== JSON.stringify(['belt', { pockets: [0.2, 0.5, 1.5] }, { money: 'never' }, undefined, undefined])) throw new Error(JSON.stringify(ui));
  if (JSON.stringify(Object.entries(ui?.map?.kinds ?? {}).sort()) !== JSON.stringify([['place.Café', 'always'], ['place.Garage', 'off']]) || ui.map.nearest !== false || 'more' in ui.map) throw new Error(JSON.stringify(ui?.map));
  await bob.select();
  bob.move([2, 0, 10]);
  const from = bob.events.length;
  bob.say('/blips');
  await until('/blips opens the Map tab', () => bob.events.slice(from).some(e => e.name === 'xel:client:edit' && e.args[0] === 'map'));
});

await test("nobody plays or deletes another player's character", async () => {
  const eve = await s.join('eve');
  await eve.hello();
  eve.emit('xel:char:select', ann.data.citizenid);
  eve.emit('xel:char:delete', ann.data.citizenid);
  eve.emit('xel:char:select', { x: 1 });
  eve.emit('xel:char:create', 'x');
  eve.emit('xel:inv:open');
  eve.emit('xel:respawn');
  await sleep(400);
  if (eve.data) throw new Error('eve plays ' + eve.data.fullname);
  await eve.leave();
});

await test('back to the characters and in again; slots are limited', async () => {
  ann.say('/logout');
  await until('the list', () => ann.characters && !ann.data, 30000);
  await ann.create('Second', 'One');
  ann.say('/logout');
  await until('the list', () => ann.characters?.list.length === 2 && !ann.data, 30000);
  await sleep(1100);
  await ann.create('Third', 'One');
  ann.say('/logout');
  await until('the list', () => ann.characters?.list.length === 3 && !ann.data, 30000);
  await sleep(1100);
  const from = ann.events.length;
  ann.emit('xel:char:create', { firstname: 'Fourth', lastname: 'One', dob: '1990-05-17', sex: 'm', nationality: 'American', model: 'casual' });
  await ann.next('xel:client:charactersError', a => /free slot/.test(a[0]), 4000, from);
  ann.emit('xel:char:delete', ann.characters.list[2].citizenid);
  await until('two left', () => ann.characters?.list.length === 2, 30000);
  await ann.select(0);
  if (ann.data.fullname !== "Anne-Zoé O'Dale") throw new Error(ann.data.fullname);
});

await test('restart xel_core: everyone goes on as the character they were', async () => {
  const before = JSON.stringify(ann.data.money), who = ann.data.citizenid;
  const at = s.lines.length;
  ann.data = null;
  await s.run('restart xel_core');
  await s.line(/XEL .* ready/, 10000, at);
  ann.characters = null;
  ann.emit('xel:hello:player', false);
  bob.data = null; bob.characters = null;
  bob.emit('xel:hello:player', false);
  await until('ann to go on', () => ann.data);
  await until('bob to go on', () => bob.data);
  if (ann.data.citizenid !== who || JSON.stringify(ann.data.money) !== before) throw new Error(JSON.stringify(ann.data));
});

await test('a clean stop and start keeps everything', async () => {
  const money = JSON.stringify([ann.data.money, bob.data.money]);
  await s.run(`addmoney ${ann.id} cash 1`);
  await s.stop();
  await s.start();
  await s.line(/XEL .* ready/);
  ann = await s.join('ann'); await ann.hello(); await ann.select(0);
  bob = await s.join('bob', [2, 0, 10]); await bob.hello(); await bob.select(0);
  ann.data.money.cash -= 1;
  if (JSON.stringify([ann.data.money, bob.data.money]) !== money) throw new Error(JSON.stringify([ann.data.money, bob.data.money]) + ' was ' + money);
});

await test('no script error in all of this', async () => {
  if (s.errors().length) throw new Error(s.errors().slice(0, 12).join('\n      '));
});
await s.remove();

await test('the server is killed in mid-trade: no money appears or vanishes', async () => {
  const t = await new Server({ ours: ['xel_core'], config: CONFIG + '\nConfig.start.money = { cash = 10000, bank = 0, dirty = 0 }' }).start();
  try {
    await t.line(/XEL .* ready/);
    const list = [];
    for (let i = 0; i < 8; i++) {
      const p = await t.join('p' + i, [i * 0.3, 0, 10]);
      await p.hello();
      await p.create('Trader', 'Number' + 'abcdefgh'[i]);
      list.push(p);
    }
    await sleep(300);
    const names = list.map(p => p.name);
    for (let round = 0; round < 3; round++) {
      const players = round === 0 ? list : [];
      if (round) for (const n of names) {
        const p = await t.join(n, [names.indexOf(n) * 0.3, 0, 10]);
        await p.hello(); await p.select(0); players.push(p);
      }
      const total = players.reduce((a, p) => a + p.data.money.cash, 0);
      if (total !== 80000) throw new Error(`round ${round}: ${total} instead of 80000`);
      await sleep(200);
      for (let i = 0; i < players.length; i++) players[i].say(`/givecash ${players[(i + 3) % 8].id} ${100 + i * 7}`);
      await sleep(15 + round * 12);
      await t.crash();
      await t.start();
      await t.line(/XEL .* ready/);
    }
  } finally { await t.remove(); }
});

await test('one setting puts the whole server in French', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_banking', 'xel_jobs'], config: 'Config.locale = "fr"', files: { 'xel_core/config/items.luau': t => t.replace('label = "Bread"', 'label = "Baguette"') } }).start();
  try {
    await t.line(/XEL .* ready/);
    const p = await t.join('zoe');
    await p.hello();
    const casual = p.characters.models.m.find(m => m.id === 'casual').label;
    if (casual !== 'Décontracté') throw new Error(casual);
    await p.create('Zoé', 'Dale');
    await t.run(`setgroup ${p.id} admin`, /est maintenant dans le groupe admin/);
    p.emit('xel:inv:open');
    const items = await until('the inventory', () => p.inventory?.player.items);
    const names = items.map(i => i.label).sort().join(',');
    if (names !== 'Baguette,Carte d\'identité,Eau,Téléphone') throw new Error(names);
    if (p.data.job.label !== 'Sans emploi') throw new Error(p.data.job.label);
    // Every item and job of the config has its French words, or is the same word in both.
    const read = f => readFileSync(new URL(`../resources/xel_core/${f}`, import.meta.url), 'utf8');
    const same = ['Burger', 'Chips', 'Donut', 'Empanada', 'Hot dog', 'Cola', 'Orange', 'Radio', 'Bandage', 'Revolver', 'Police', 'Ambulance', 'Taxi', 'Cadet', 'Lieutenant'];
    const said = new Set([...read('locales/fr.luau').matchAll(/\["([^"]+)"\] =/g)].map(m => m[1]).concat(same));
    const left = ['items', 'guns', 'jobs'].flatMap(f => [...read(`config/${f}.luau`).matchAll(/(?:label|description) = "([^"]+)"/g)].map(m => m[1])).filter(w => !said.has(w));
    if (left.length) throw new Error('no French for: ' + left.join(', '));
    p.say('/place add bank central');
    await until('the place', () => p.places?.length === 1);
    if (p.places[0].label !== 'Banque' || !/compte/i.test(p.places[0].prompt)) throw new Error(JSON.stringify(p.places[0]));
    await sleep(750);
    p.emit('xel:place:use', p.places[0].id);
    await p.choose('Dépos|Déposer|Verser');
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('a config from before a setting existed still works', async () => {
  const t = await new Server({ ours: ['xel_core'], config: 'Config.keys = { interact = "e" }\nConfig.hud, Config.pad, Config.death = nil, nil, nil' }).start();
  try {
    await t.line(/XEL .* ready/);
    const p = await t.join('old');
    const from = p.events.length;
    await p.hello();
    const init = p.events.slice(from).find(e => e.name === 'xel:client:init').args[0];
    if (init.keys.inventory !== 'i' || init.keys.interact !== 'e' || init.hudMode !== 'auto' || init.death !== true || init.pad.interact !== 'right') throw new Error(JSON.stringify({ ...init, locale: 0 }));
  } finally { await t.remove(); }
});

await test('menus: one step back, all closed at once, and scripts that know nothing of it', async () => {
  const more = `
XEL.registerCommand("once", {}, function(ctx)
	if ctx.player:menu({ title = "First", items = { { label = "On" } } }) then
		local v, item, back = ctx.player:menu({ title = "Second", items = { { label = "x" } } })
		ctx.reply(\`once {tostring(v)} {tostring(item)} {tostring(back)}\`)
	end
end)
XEL.registerCommand("must", {}, function(ctx)
	local n, v = 0, nil
	repeat
		n += 1
		v = ctx.player:menu({ title = "Must", hold = true, items = { { label = "Yes" } } })
	until v
	ctx.reply("must " .. n)
end)
XEL.registerCommand("long", {}, function(ctx)
	local items = {}
	for i = 1, 130 do items[i] = { label = "Row " .. i } end
	while true do
		local v = ctx.player:menu({ title = "Long", items = items })
		if not v then return ctx.reply("long over") end
		ctx.player:menu({ title = "Of " .. v, items = { { label = "x" } } })
	end
end)
XEL.registerCommand("test", {}, function(ctx)
	local closed = 0
	for n = 1, 4 do
		if not ctx.player:menu({ title = "Question " .. n, back = false, items = { { label = "x" } } }) then closed += 1 end
	end
	ctx.reply("test " .. closed)
end)
XEL.registerCommand("called", {}, function(ctx)
	ctx.player:menu({ title = "One", items = { { label = "On" } } }, function(v)
		ctx.player:menu({ title = "Two", back = false, items = { { label = "On" } } }, function(w)
			ctx.player:menu({ title = "Three", near = { x = 1, y = 2, z = 3 }, reach = 9, items = { { label = "On" } } }, function(x)
				ctx.reply("called " .. tostring(x))
			end)
		end)
	end)
end)
`;
  const t = await new Server({ ours: ['xel_core', 'xel_template'], files: { 'xel_template/server.luau': s => s + more } }).start();
  try {
    await t.line(/XEL .* ready/);
    await t.run('start xel_template', /xel_template .*started/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    const shown = title => until(title, () => a.ui.kind === 'menu' && a.ui.def.title === title && a.ui);
    const say = async (title, value) => { const ui = await shown(title); a.ui = {}; a.emit('xel:ui:result', ui.id, value); return ui.def; };
    a.say('/once');
    if ((await say('First', 1)).back !== false) throw new Error('a way back from the first');
    if ((await say('Second', 'back')).back !== true) throw new Error('none from the second');
    await a.told(/^once nil nil true$/);
    a.say('/once'); await say('First', 1); await say('Second', false);
    await a.told(/^once nil nil false$/);
    // One that insists is asked again each time, and never spins by itself.
    a.say('/must');
    if (!(await say('Must', false)).hold) throw new Error('not held');
    await say('Must', 'back'); await say('Must', 1);
    await a.told(/^must 3$/);
    // A list in pages: back on the page and the row one came from.
    a.say('/long');
    await say('Long', 61);
    const page = (await shown('Long')).def;
    if (page.back || page.items[1].label !== 'Row 61') throw new Error('pages: ' + JSON.stringify([page.back, page.items[1]]));
    await say('Long', 11); // row 70, after the way to the first page
    await say('Of 70', 'back');
    const again = await say('Long', 1);
    if (again.items[again.at - 1].label !== 'Row 70') throw new Error('lost its place: ' + again.at);
    await say('Long', 5); await say('Of 5', false);
    await a.told(/^long over$/);
    if (a.ui.id) throw new Error('shown again after it was closed');
    // Questions in a row: closing one closes no other.
    a.say('/test');
    for (const [n, value] of [[1, 1], [2, 1], [3, false], [4, false]]) if ((await say('Question ' + n, value)).back) throw new Error('back to a question');
    await a.told(/^test 2$/);
    // With functions instead of waiting.
    a.say('/called');
    await say('One', 1);
    if ((await say('Two', 1)).back !== false) throw new Error('back = false');
    const three = await say('Three', false);
    if (!three.back || three.near.z !== 3 || three.reach !== 9) throw new Error(JSON.stringify(three));
    await a.told(/^called nil$/);
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

// What lies on the ground, as real objects: made by the platform (prop.place, since build 197), and by a map file in one of
// the six small resources beside xel_ground where it can't, tested with the platform's `prop` hidden from xel_ground.
// `lies()`: the objects there now, {model}. `first`: Lua put before xel_ground's settings.
const dropped = async (first, lies) => {
  const g = new Server({ ours: ['xel_core', 'xel_ground'], files: { 'xel_ground/config.lua': t => first + t } });
  const in_ = (...p) => join(g.dir, 'resources', ...p);
  for (let n = 1; n <= 6; n++) symlinkSync(in_('xel_ground/slots', String(n)), in_('xel_ground_' + n), 'junction'); // as tools/install.mjs does
  await g.start();
  try {
    await g.line(/XEL .* ready/);
    const eve = await g.join('eve');
    await eve.hello();
    await eve.create('Eve', 'Stone');
    const models = readFileSync(in_('xel_ground/config.lua'), 'utf8');
    const of = name => '0x' + models.match(new RegExp(`\\t${name} = '(\\w+)'`))[1];
    const boxes = [...models.match(/Config.boxes = \{(.*)\}/)[1].matchAll(/'(\w+)'/g)].map(m => '0x' + m[1]);
    const slot = name => eve.inventory?.player?.items.find(i => i.name === name)?.slot;
    eve.emit('xel:inv:open');
    await until('the pockets', () => slot('water') && slot('phone'));
    eve.emit('xel:inv:drop', slot('water'), 1);
    await until('the bottle', async () => { const [one, two] = await lies(g, in_); return !two && one?.model === of('water'); });
    eve.emit('xel:inv:drop', slot('phone'), 1);
    await until('a box for the two', async () => { const [one, two] = await lies(g, in_); return one && !two && boxes.includes(one.model); });
    // The key takes both back at once.
    eve.emit('xel:drop:take', eve.events.findLast(e => e.name === 'xel:client:drops').args[0][0].id);
    await until('nothing there', async () => (await lies(g, in_)).length === 0 && slot('water') && slot('phone'));
    if (g.errors().length) throw new Error(g.errors().join('\n'));
    return g.lines.filter(l => /xel_ground_\d .*(started|restarted)/.test(l)).length;
  } finally { await g.remove(); }
};
// Passes everything on to the platform, and says what it took: an object it refused isn't there.
const PROPS = `
local real, there = prop, {}
prop = setmetatable({
	place = function(spec) local id = real.place(spec) if type(id) == 'number' then there[id] = spec.model end return id end,
	remove = function(id) local gone = real.remove(id) if gone then there[id] = nil end return gone end,
}, { __index = real })
RegisterCommand('t_there', function()
	local list = {}
	for _, model in pairs(there) do list[#list + 1] = { model = model } end
	print('t_there: ' .. (#list > 0 and json.encode(list) or '[]'))
end, false)
`;

await test('what is dropped has an object on the ground: itself, a box for several, nothing once it is taken', async () => {
  const slots = await dropped(PROPS, async g => JSON.parse((await g.run('t_there', /t_there: (.*)/))[1]));
  if (slots) throw new Error('a small resource ran as well: everything twice');
});

await test('the same without prop.place (before build 197): the small resources beside xel_ground', async () => {
  const slots = await dropped('prop = nil\n', (g, in_) => {
    // The last the server said of each of the six, and what is in the files of those that run.
    const runs = n => /\bstarted|restarted/.test(g.lines.findLast(l => l.includes(`xel_ground_${n} `)) ?? '');
    return [1, 2, 3, 4, 5, 6].filter(runs).flatMap(n => {
      try { return JSON.parse(readFileSync(in_('xel_ground/slots', String(n), 'maps/pile.map.json'), 'utf8')).objects; } catch { return []; } // half written: so read once for each look
    });
  });
  if (!slots) throw new Error('none of them ran');
});

await test('a place\'s radius has to make sense', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_banking'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    a.say('/place add bank central');
    await until('the bank', () => a.places?.length === 1);
    const from = a.events.length;
    a.say(`/place set ${a.places[0].id} radius big`);
    await a.told(/radius isn't valid/, from);
  } finally { await t.remove(); }
});

await test('the game\'s own cash machines: the menu opens only near where the player stands', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_banking'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a', [0, 0, 10]);
    await a.hello();
    await a.create('Ann', 'Dale');
    a.emit('xel_banking:atm', 400, 400, 10); // a machine far from them: nothing
    a.emit('xel_banking:atm', 'x', 0, 10); // not a place: nothing
    await sleep(1000);
    if (a.ui?.kind === 'menu') throw new Error('opened from afar: ' + JSON.stringify(a.ui.def));
    a.emit('xel_banking:atm', 1, 0, 10);
    const ui = await until('the cash machine', () => a.ui?.kind === 'menu' && a.ui);
    const labels = ui.def.items.map(i => i.label);
    if (labels.join() !== 'Deposit,Withdraw') throw new Error(labels.join());
  } finally { await t.remove(); }
});

await test('the page on a cash machine: their own money, near the machine, within the limits; a transfer says who first', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_banking'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a', [0, 0, 10]), b = await t.join('b', [0, 0, 10]);
    await a.hello(); const ann = await a.create('Ann', 'Dale');
    await b.hello(); const bob = await b.create('Bob', 'Moss');
    await t.run(`addmoney ${a.id} bank 9000`, /./);
    let n = 0;
    const at = { x: 1, y: 0, z: 10 };
    const ask = async (name, ...more) => { await sleep(1100); const id = `s${++n}`, from = a.events.length; a.emit('xel:cb:xel_banking', id, name, ...more); return (await a.next('xel:cbr:xel_banking', x => x[0] === id, 5000, from)).args[2]; };
    const is = (got, want, what) => { if (JSON.stringify(got) !== JSON.stringify(want)) throw new Error(`${what}: ${JSON.stringify(got)} instead of ${JSON.stringify(want)}`); };
    const s = await ask('screen', at);
    is([s.name, s.limit, s.transfer, s.words.withdraw], ['Ann Dale', 2000, true, 'Withdraw'], 'the page');
    const { bank, cash, id: mine } = s;
    for (const [what, ...bad] of [['from afar', { x: 400, y: 400, z: 10 }, 'withdraw', 10], ['nowhere', 'x', 'withdraw', 10], ['no such way', at, 'dirty', 10], ['less than nothing', at, 'withdraw', -5], ['no number', at, 'withdraw', 'x']])
      if (await ask('screenMove', ...bad)) throw new Error(`${what}: answered`);
    if (!(await ask('screenMove', at, 'withdraw', 2001)).error) throw new Error('over the limit');
    let r = await ask('screenMove', at, 'withdraw', 300);
    is([Boolean(r.done), r.bank, r.cash], [true, bank - 300, cash + 300], 'withdrawn');
    r = await ask('screenMove', at, 'deposit', 100);
    is([Boolean(r.done), r.bank, r.cash], [true, bank - 200, cash + 200], 'put back');
    if (!(await ask('screenFind', at, mine)).error) throw new Error('to themselves');
    if (!(await ask('screenFind', at, 'NOBODY')).error) throw new Error('to nobody');
    const other = await (async () => { const from = b.events.length; b.emit('xel:cb:xel_banking', 'o', 'screen', at); return (await b.next('xel:cbr:xel_banking', x => x[0] === 'o', 5000, from)).args[2]; })();
    r = await ask('screenFind', at, other.id.toLowerCase());
    is([r.to, r.name], [other.id, 'Bob Moss'], 'who');
    if (!(await ask('screenSend', at, other.id, 1e6)).error) throw new Error('more than they have');
    r = await ask('screenSend', at, other.id, 40);
    is([Boolean(r.done), r.bank], [true, bank - 240], 'sent');
    r = await ask('screenHistory', at);
    if (!Object.values(r.items).some(m => m.right === '$-40' || m.right === '-$40')) throw new Error(JSON.stringify(r.items));
  } finally { await t.remove(); }
});

await test('the bank\'s app in the phone: their own last movements in words, not at every ask, and none when it is off', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_banking'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a', [0, 0, 10]), b = await t.join('b', [0, 0, 10]);
    await a.hello(); await a.create('Ann', 'Dale');
    await b.hello(); await b.create('Bob', 'Moss');
    await t.run(`addmoney ${a.id} bank 250`, /./);
    await t.run(`addmoney ${b.id} bank 777`, /./);
    const ask = async (who, id, ...more) => { const from = who.events.length; who.emit('xel:cb:xel_banking', id, 'movements', ...more); return (await who.next('xel:cbr:xel_banking', x => x[0] === id, 5000, from)).args; };
    const [, ok, list] = await ask(a, 'p1', b.id, 200); // someone else's number and a longer list: not read
    const rows = Object.values(list ?? {});
    if (!ok || !rows.length || rows.length > 11) throw new Error(JSON.stringify([ok, list]));
    if (!rows.some(r => r.right === '+$250')) throw new Error('not theirs: ' + JSON.stringify(rows));
    if (rows.some(r => r.right === '+$777')) throw new Error('somebody else\'s: ' + JSON.stringify(rows));
    if (!rows.every(r => r.label && r.description)) throw new Error('no words: ' + JSON.stringify(rows));
    const again = await ask(a, 'p2');
    if (again[2]) throw new Error('answered twice in a second');
    writeFileSync(t.dir + '/resources/xel_banking/config.luau', readFileSync(t.dir + '/resources/xel_banking/config.luau', 'utf8') + '\nConfig.phoneApp = false\n');
    await t.run('restart xel_banking', /xel_banking/);
    await sleep(2500);
    const off = await ask(a, 'p3');
    if (off[2]) throw new Error('answered with the app off');
  } finally { await t.remove(); }
});

await test('/place alone: each job its checklist, what is missing everywhere, pairs, the icon and the marker', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_jobs', 'xel_garage', 'xel_society'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    const top = () => until('the places menu', () => a.ui.kind === 'menu' && a.ui.def.title === 'Places' && a.ui);
    const row = (ui, label) => ui.def.items.find(i => i.label === label);
    a.say('/place');
    let ui = await top();
    const police = row(ui, 'Police');
    if (!police || police.right !== '0/4' || police.icon !== 'alert' || !/Duty/.test(police.description)) throw new Error(JSON.stringify(ui.def.items));
    if (!row(ui, 'Garages & vehicles') || !/^What/.test(ui.def.items[0].label)) throw new Error(ui.def.items.map(i => i.label).join());
    if (row(ui, 'Unemployed')) throw new Error('a job without points');
    // The checklist of the police: duty missing; put one here, the job is filled in, with its own icon and no marker.
    await a.choose('^Police$');
    ui = await until('the checklist', () => a.ui.kind === 'menu' && a.ui.def.title === 'Police' && a.ui);
    const want = { Duty: 'MISSING', Armoury: 'MISSING', Office: 'MISSING', 'Service vehicles': 'MISSING', Garage: '0' };
    for (const [label, right] of Object.entries(want)) if (row(ui, label)?.right !== right) throw new Error(`${label}: ${JSON.stringify(ui.def.items)}`);
    if (!/on or off duty/.test(row(ui, 'Duty').description) || row(ui, 'Garage').icon) throw new Error(JSON.stringify(ui.def.items));
    await a.choose('^Duty$'); await a.choose('^Put one here');
    const form = await until('the form', () => a.ui.kind === 'dialog' && a.ui);
    if (form.def.fields.some(f => f.name === 'job')) throw new Error('asked about the job');
    for (const name of ['mapicon', 'colour', 'marker', 'markerColour', 'markerSize']) if (!form.def.fields.some(f => f.name === name)) throw new Error(`no ${name}`);
    const kinds = form.def.fields.find(f => f.name === 'marker').options.map(o => o.label);
    if (!/not seen/.test(kinds.find(k => /Pink/.test(k)))) throw new Error(kinds.join());
    if (form.def.fields[0].name !== 'label' || form.def.fields[0].label !== 'Name on the map' || form.def.fields[0].default !== 'Duty') throw new Error(JSON.stringify(form.def.fields[0]));
    await a.fill({ label: 'Front desk', name: '1', mapicon: 'blip_location_police_station', colour: 'red', marker: 'none' });
    const duty = await until('the duty place', () => a.places?.find(p => p.type === 'duty'));
    if (duty.label !== 'Front desk' || duty.job !== 'police' || duty.icon !== 'blip_location_police_station' || duty.colour !== 'red' || duty.marker !== false || duty.blip !== true) throw new Error(JSON.stringify(duty));
    ui = await until('the list of that type', () => a.ui.kind === 'menu' && a.ui.def.title === 'Duty' && a.ui.def.items.length === 2 && a.ui);
    // Its name on the map, from its own menu.
    await a.choose('^Front desk$'); await a.choose('^Name on the map: Front desk$'); await a.fill({ label: 'Police HQ' });
    await until('the new name on the map', () => a.places.find(p => p.id === duty.id)?.label === 'Police HQ');
    await a.back(); await a.back('Duty');
    ui = await until('duty placed', () => a.ui.kind === 'menu' && a.ui.def.title === 'Police' && /^1 · \d+ m$/.test(row(a.ui, 'Duty')?.right ?? '') && a.ui);
    if (row(ui, 'Duty').icon !== 'check') throw new Error('no check mark');
    // Its own garage, then where its vehicles appear, with its name.
    await a.choose('^Garage$'); await a.choose('^Put one here');
    await a.fill({ name: 'pd', mapicon: 'none' });
    await a.choose('^Here$');
    await t.line(/place \d+: vehiclespawn "pd"/);
    // One more spot, then done; its menu says two and takes a third. The name is the garage's, whoever else has that number.
    await a.choose('^One more here$');
    await t.line(/place \d+: vehiclespawn "pd-2"/);
    await a.choose("^That's all$");
    const garage = await until('the garage', () => a.places.find(p => p.type === 'garage'));
    if (garage.job !== 'police' || garage.blip !== false) throw new Error(JSON.stringify(garage));
    await a.back('Garage');
    ui = await until('the spawn in the checklist', () => a.ui.kind === 'menu' && a.ui.def.title === 'Police' && /^2/.test(row(a.ui, 'Where vehicles appear')?.right ?? '') && a.ui);
    await a.shut();
    // What's missing, everywhere: picking one puts it here.
    a.say('/place');
    await top(); await a.choose('^What');
    ui = await until('the missing list', () => a.ui.kind === 'menu' && /^What/.test(a.ui.def.title) && a.ui);
    const labels = ui.def.items.map(i => i.label);
    for (const label of ['Police: Armoury', 'Police: Office', 'Ambulance: Duty', 'Garages & vehicles: Impound']) if (!labels.includes(label)) throw new Error(labels.join());
    if (labels.includes('Police: Duty')) throw new Error('duty is there');
    await a.choose('^Police: Armoury$'); await a.fill({ name: 'a' });
    await until('the armoury', () => a.places.some(p => p.type === 'armoury' && p.job === 'police'));
    await a.choose('^Police: Office$'); await a.fill({ name: 'o' });
    await until('the office', () => a.places.some(p => p.type === 'office' && p.job === 'police'));
    // The service vehicles, then where they appear: led there.
    await a.choose('^Police: Service vehicles$'); await a.fill({ name: 'f' });
    await a.choose('^Here$');
    await t.line(/place \d+: vehiclespawn "f"/);
    await a.choose("^That's all$");
    await until('the fleet', () => a.places.some(p => p.type === 'fleet' && p.job === 'police'));
    await a.back();
    ui = await until('police complete', () => a.ui.kind === 'menu' && a.ui.def.title === 'Places' && row(a.ui, 'Police')?.right === '5/5' && a.ui); // and where the vehicles of its garage and fleet appear
    if (row(ui, 'Police').icon !== 'check') throw new Error('no check mark');
    await a.shut();
    // The settings stay commands: off the map, back on it with its own icon.
    await t.run(`place set ${duty.id} blip none`, /./);
    await until('off the map', () => a.places.find(p => p.id === duty.id)?.blip === false);
    await t.run(`place set ${duty.id} blip`, /./);
    await until('back on the map', () => a.places.find(p => p.id === duty.id)?.blip === true);
    // The icon of one place, typed in: a name of the list, a code even unnamed, anything else refused.
    const icon = async (text) => {
      a.say('/place');
      await top(); await a.choose('^All places'); await a.choose('^Police HQ$'); await a.choose('^Map icon'); await a.choose('^Type a name');
      await a.fill({ icon: text });
    };
    await icon('blip_marker_star');
    await until('the named icon', () => a.places.find(p => p.id === duty.id)?.icon === 'blip_marker_star');
    await a.shut();
    await icon('0x6bfa7a8b');
    await until('the code', () => a.places.find(p => p.id === duty.id)?.icon === '0x6BFA7A8B');
    await a.shut();
    await icon('blip_no_such_thing');
    await a.told(/isn't an icon.*blips/);
    if (a.places.find(p => p.id === duty.id).icon !== '0x6BFA7A8B') throw new Error('changed after all');
    await a.shut();
    await t.run('place list duty', /duty 1 "Police HQ"/);
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test("/place: the city's shops, all of a kind at once, beside what is there, and away again", async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_shops', 'xel_banking', 'xel_fuel', 'xel_clothing', 'xel_character', 'xel_repair'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a', [-6534, -189, 10]);
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    // One put down by hand at a real store, and a gun shop there: only the first counts.
    a.say('/place add shop mine Mine');
    await until('the one by hand', () => a.places?.some(p => p.label === 'Mine'));
    a.say('/place');
    await a.choose("^The city's shops$"); await a.choose('^Stores$');
    const ui = await until('the kind', () => a.ui.kind === 'menu' && a.ui.def.title === 'Stores' && a.ui);
    const want = Number(ui.def.items[0].label.match(/\d+/)[0]);
    if (want < 60 || !ui.def.items[1].disabled) throw new Error(JSON.stringify(ui.def.items));
    await a.choose('^Put down the'); await a.fill({});
    await until('the stores', () => a.places.filter(p => p.type === 'shop').length === want + 1);
    await a.shut();
    // All the others from the console: everything reaches the player, and the database.
    const kinds = ['bank', 'clothes', 'barber', 'tattoo', 'guns', 'jeweller', 'pawn', 'electronics', 'fuel', 'repair'];
    let all = want + 1;
    for (const kind of kinds) all += Number((await t.run(`place city ${kind}`, new RegExp(`(\\d+) places put down \\(${kind}\\)`)))[1]);
    if (all < 270) throw new Error(`only ${all}`);
    await until('all of them', () => a.places.length === all, 8000);
    await t.run('place city store', /\b0 places put down/);
    if (a.places.filter(p => p.icon === 'blip_store_gun' && !p.ped).length < 20) throw new Error('no gun shops, or someone in their door');
    await sleep(1500);
    await t.run('restart xel_core', /XEL .* ready: \d+ places/);
    if (!t.lines.some(l => l.includes(`ready: ${all} places`))) throw new Error('not all kept: ' + t.lines.filter(l => /ready:/.test(l)).join());
    await t.run('place city store remove', new RegExp(`\\b${want} places removed`));
    await t.run('place list shop', /shop mine "Mine"/);
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('/place: someone standing there or nobody, their model or one at random, and where they stand', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_shops'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    a.say('/place add shop corner Corner');
    const shop = await until('the shop', () => a.places?.find(p => p.type === 'shop'));
    if (!/^[0-9a-f]{16}$/.test(shop.ped) || shop.pedAt) throw new Error('its type has someone: ' + JSON.stringify(shop));
    const mine = () => a.places.find(p => p.id === shop.id);
    const settings = async (values, check) => {
      a.say('/place');
      await a.choose('^All places'); await a.choose('^Corner$'); await a.choose('^Change its settings');
      const form = await a.fill(values);
      if (check) check(form.def.fields);
      await a.shut();
    };
    await settings({ people: 'none' }, (fields) => {
      for (const name of ['people', 'pedModel']) if (!fields.some(f => f.name === name)) throw new Error(`no ${name}`);
      if (fields.find(f => f.name === 'people').default !== '') throw new Error('not as usual at first');
    });
    await until('nobody', () => mine().ped === undefined);
    await settings({ people: 'yes', pedModel: '' });
    await until('someone at random', () => /^[0-9a-f]{16}$/.test(mine().ped ?? ''));
    const random = mine().ped;
    await t.run(`place set ${shop.id} ped random`, /ped = random/);
    await sleep(400);
    if (mine().ped !== random) throw new Error('another one at random each time');
    await settings({ people: 'yes', pedModel: 's_m_x_aa_shopkeepercarsales_00' });
    await until('that model', () => mine().ped === '6e1532fdbd31239d');
    let from = a.events.length;
    await settings({ people: 'yes', pedModel: 'nobody_at_all' });
    await a.told(/No person of that name/, from);
    if (mine().ped !== '6e1532fdbd31239d') throw new Error('changed after all');
    // Where they stand: here, facing my way; too far from the point is refused; back on the point.
    const stand = async (at, choice) => {
      a.move(at); await sleep(500);
      a.say('/place');
      await a.choose('^All places'); await a.choose('^Corner$'); await a.choose('^Where they stand'); await a.choose(choice);
      await until('the menu of the place', () => a.ui.kind === 'menu' && a.ui.def.title === 'Corner');
      await a.shut();
    };
    await stand([3, 1, 10], '^Here');
    await until('their own spot', () => mine().pedAt && Math.abs(mine().pedAt.x - 3) < 0.5 && Math.abs(mine().pedAt.y - 1) < 0.5);
    from = a.events.length;
    await stand([100, 0, 10], '^Here');
    await a.told(/isn't a valid place/, from);
    if (Math.abs(mine().pedAt.x - 3) > 0.5) throw new Error('too far, yet moved');
    await t.run(`place set ${shop.id} pedAt 5`, /valid/);
    if (Math.abs(mine().pedAt.x - 3) > 0.5) throw new Error('typed in');
    await stand([0, 0, 10], '^Back on the point');
    await until('on the point', () => mine().pedAt === undefined);
    // Nobody there yet: someone at random stands where I put them.
    await t.run(`place set ${shop.id} ped none`, /ped = none/);
    await until('nobody', () => mine().ped === undefined);
    await stand([2, 0, 10], '^Here');
    await until('someone, aside', () => /^[0-9a-f]{16}$/.test(mine().ped ?? '') && mine().pedAt);
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('/place: a place duplicated here, again and again with the menu open, with all its settings', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_shops'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    a.say('/place add shop corner Corner');
    const shop = await until('the shop', () => a.places?.find(p => p.type === 'shop'));
    await t.run(`place set ${shop.id} stock hardware`, /stock = hardware/);
    await t.run(`place set ${shop.id} colour red`, /colour = red/);
    await t.run(`place set ${shop.id} ped random`, /ped = random/);
    a.move([2, 0, 10]); await sleep(500);
    a.say('/place');
    await a.choose('^All places'); await a.choose('^Corner$'); await a.choose('^Where they stand'); await a.choose('^Here');
    await until('their own spot', () => a.places.find(p => p.id === shop.id).pedAt);
    const original = a.places.find(p => p.id === shop.id);
    for (const [i, x] of [[1, 50], [2, 120]]) {
      a.move([x, 0, 10]); await sleep(500);
      await a.choose('^Duplicate here');
      const copy = await until(`copy ${i}`, () => a.places.length === i + 1 && a.places.find(p => p.id !== shop.id && Math.abs(p.x - x) < 0.5));
      if (copy.label !== 'Corner' || copy.colour !== 'red' || !/^[0-9a-f]{16}$/.test(copy.ped ?? '') || Math.abs(copy.pedAt.x - (x + 2)) > 0.5) throw new Error(JSON.stringify(copy));
      await until('the menu stays open', () => a.ui.kind === 'menu' && a.ui.def.title === 'Corner');
    }
    await a.shut();
    await t.run('place list shop', /shop 2 "Corner"/);
    // Saved: names as for one put down, the next free number; the settings of the type too.
    const rows = await until('the copies on the disk', async () => {
      const disk = await t.disk();
      const list = disk.all("SELECT name, data FROM xel_places WHERE type = 'shop' ORDER BY id");
      disk.close();
      return list.length === 3 && list;
    });
    if (rows[1].name !== '1' || rows[2].name !== '2' || !rows.every(r => /"stock":"hardware"/.test(r.data) && /"ped":"random"/.test(r.data))) throw new Error(JSON.stringify(rows));
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('/zone: drawn by walking, followed by scripts, in and out once each, kept through restarts', async () => {
  // Without the platform's chat, as beside xel_chat: that one has a /zone of its own, for worlds.
  const t = new Server({ ours: ['xel_core'], stocks: ['weapons'] });
  const d = t.dir + '/resources/zz_probe';
  mkdirSync(d);
  copyFileSync(root + '/resources/xel_core/sdk/xel.luau', d + '/xel.luau');
  writeFileSync(d + '/resource.toml', 'server_scripts = ["xel.luau", "probe.luau"]\n');
  writeFileSync(d + '/probe.luau', `
    local zone = XEL.zones.named("Harbour", {
      onEnter = function(p, z) print("ENTER " .. z.name .. " " .. p.firstname) end,
      onLeave = function(p, z, why) print("LEAVE " .. z.name .. " " .. p.firstname .. " " .. why) end,
    })
    register_command("z_now", function() XEL.thread(function()
      local names = {}
      for _, p in zone:players() do table.insert(names, p.firstname) end
      print("NOW " .. tostring(zone.kind) .. " [" .. table.concat(names, ",") .. "] of [" .. table.concat(XEL.zones.names(), ",") .. "]")
    end) end)`);
  await t.start();
  try {
    await t.line(/XEL .* ready/);
    let a = await t.join('a'), b = await t.join('b', [50, 0, 10]);
    for (const [p, name] of [[a, 'Ann'], [b, 'Bob']]) { await p.hello(); await p.create(name, 'Dale'); }
    await t.run(`setgroup ${a.id} admin`, /admin/);
    const menu = (title, check = () => true) => until(`the menu ${title}`, () => a.ui.kind === 'menu' && a.ui.def.title === title && check(a.ui.def) && a.ui.def);
    const row = (def, label) => def.items.find(i => i.label === label);
    const zone = () => a.events.filter(e => e.name === 'xel:client:zone').at(-1)?.args[0];
    const walk = async at => { a.move(at); await sleep(300); };
    const count = pattern => t.lines.filter(l => pattern.test(l)).length;
    // An L, a corner at a time. What would cross is refused, and the last corner can be taken back.
    a.say('/zone');
    await a.choose('^Draw a new zone'); await a.choose('^Any shape');
    let def = await menu('Any shape');
    if (!row(def, 'Save it').disabled || !row(def, 'Undo the last corner').disabled) throw new Error(JSON.stringify(def.items));
    let n = 0;
    const corner = async at => { await walk(at); await a.choose('^Put a corner here'); n++; return menu('Any shape', d => row(d, 'Put a corner here').right === String(n)); };
    await corner([0, 0, 10]); await corner([20, 0, 10]); await corner([20, 10, 11]);
    if (zone().points.length !== 3) throw new Error('not seen at once: ' + JSON.stringify(zone()));
    const from = a.events.length;
    await walk([10, -5, 10]); await a.choose('^Put a corner here'); await a.told(/cross or touch/, from);
    def = await menu('Any shape');
    if (row(def, 'Put a corner here').right !== '3') throw new Error('a crossing side was kept');
    await corner([5, 5, 10]);
    await a.choose('^Undo the last'); n--;
    await menu('Any shape', d => row(d, 'Put a corner here').right === '3');
    if (zone().points.length !== 3) throw new Error('the corner taken back is still shown');
    await corner([10, 10, 10]); await corner([10, 20, 10]); await corner([0, 20, 10]);
    await a.choose('^Height'); await a.fill({ below: 1, above: 3 });
    def = await menu('Any shape', d => row(d, 'Height').right === '-1 / +3 m');
    if (!/6 corners, 20 × 20 m, 5 m high/.test(row(def, 'Save it').description)) throw new Error(JSON.stringify(def.items));
    // Closed by accident: nothing left on the ground, the drawing waits.
    await a.shut();
    await until('the marks gone', () => zone() === false);
    a.say('/zone'); await a.choose('^Go on drawing');
    await menu('Any shape', d => row(d, 'Put a corner here').right === '6');
    // A name scripts can't write is refused, and the drawing stays.
    await a.choose('^Save it'); await a.fill({ name: 'the harbour!' });
    await a.told(/plain letters/); await menu('Any shape');
    await a.choose('^Save it'); await a.fill({ name: 'Harbour' });
    await menu('Zones', d => row(d, 'harbour') && !row(d, 'Go on drawing'));
    await a.shut();
    if (zone() !== false) throw new Error('marks left after it was saved');
    // Ann stands on its corner: in, once, though the script was there before the zone. Bob walks in and out.
    await t.line(/ENTER harbour Ann/);
    b.move([15, 5, 10]); await t.line(/ENTER harbour Bob/);
    await t.run('z_now', /NOW poly \[Ann,Bob\] of \[harbour\]/);
    await sleep(1600);
    if (count(/ENTER/) !== 2 || count(/LEAVE/)) throw new Error(t.lines.filter(l => /ENTER|LEAVE/.test(l)).join());
    b.move([15, 15, 10]); await t.line(/LEAVE harbour Bob moved/); // the missing corner of the L
    b.move([5, 15, 20]); await sleep(1100); // over its top
    b.move([5, 15, 10]); await until('Bob in again', () => count(/ENTER harbour Bob/) === 2);
    b.say('/logout'); await t.line(/LEAVE harbour Bob left/);
    if (count(/ENTER harbour Bob/) !== 2 || count(/LEAVE harbour Bob/) !== 2) throw new Error('not once each');
    // Shown, moved, and drawn again as another kind: scripts and the marks follow.
    a.say('/zone show harbour'); await until('it shown', () => zone()?.points?.length === 6);
    await walk([110, 110, 10]); await t.line(/LEAVE harbour Ann moved/);
    a.say('/zone'); await a.choose('^harbour$'); await a.choose('^Move it here');
    await until('Ann in it again', () => count(/ENTER harbour Ann/) === 2);
    await until('the marks moved', () => zone().points.some(p => Math.abs(p.x - 100) < 0.01 && Math.abs(p.y - 100) < 0.01));
    await a.choose('^Draw it again'); await a.choose('^Sphere');
    await a.choose('^The centre is here'); await walk([110, 130, 10]); await a.choose('^The edge is here');
    await menu('Sphere', d => row(d, 'Radius in metres').right === '20 m');
    await a.choose('^Save it');
    await menu('harbour', d => /^Sphere, 20 m/.test(d.items[0].description));
    await t.run('z_now', /NOW sphere \[Ann\]/);
    // A box beside it, whose name is taken, then not.
    await a.back('harbour'); await a.choose('^Draw a new zone'); await a.choose('^Rectangle');
    await a.choose('^Put a corner here'); await walk([140, 150, 10]); await a.choose('^Put a corner here');
    def = await menu('Rectangle', d => row(d, 'Put a corner here').right === '2');
    if (!row(def, 'Put a corner here').disabled || zone().points.length !== 4) throw new Error(JSON.stringify(def.items));
    await a.choose('^Save it'); await a.fill({ name: 'HARBOUR' }); await a.told(/Another zone has that name/);
    await a.choose('^Save it'); await a.fill({ name: 'yard' });
    await menu('Zones', d => row(d, 'yard')); await a.shut();
    await t.run('zone rename yard harbour', /Another zone has that name/);
    await t.run('zone rename yard depot', /zone yard is now depot/);
    await t.run('zone list', /2 zones/);
    // The core alone starts again, then the whole server, with Ann inside.
    await walk([110, 120, 10]); await until('Ann back in it', () => count(/ENTER harbour Ann/) === count(/LEAVE harbour Ann/) + 1);
    await t.run('restart xel_core', /XEL .* ready/);
    a.data = null; a.characters = null; a.emit('xel:hello:player', false); await until('Ann to go on', () => a.data);
    await until('Ann in it again', () => count(/ENTER harbour Ann/) === count(/LEAVE harbour Ann/) + 1);
    await t.run('z_now', /NOW sphere \[Ann\] of \[depot,harbour\]/);
    await sleep(1100);
    if (count(/ENTER harbour Ann/) !== count(/LEAVE harbour Ann/) + 1) throw new Error('in and out are not in pairs');
    if (t.errors().length) throw new Error(t.errors().join('\n'));
    await t.stop(); await t.start(); await t.line(/XEL .* ready/);
    a = await t.join('a', [110, 125, 10]); await a.hello(); await a.select(0);
    await t.line(/ENTER harbour Ann/);
    await t.run('z_now', /NOW sphere \[Ann\] of \[depot,harbour\]/);
    // Renamed or removed: nobody is in what has no such name.
    await t.run('zone rename harbour quay', /zone harbour is now quay/); await t.line(/LEAVE harbour Ann moved/);
    await t.run('zone rename quay harbour', /now harbour/); await until('Ann in it again', () => count(/ENTER harbour Ann/) === 2);
    await t.run('zone remove harbour', /zone harbour removed/); await until('Ann out', () => count(/LEAVE harbour Ann/) === 2);
    await t.run('z_now', /NOW nil \[\] of \[depot\]/);
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('a job without duty: always on duty, /duty says so, and /place asks no duty point for it', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_jobs'], files: { 'xel_core/config/jobs.luau': j => j.replace('label = "Taxi",', 'label = "Taxi",\n\t\tduty = false,') } }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    await t.run(`setjob ${a.id} taxi 0`, /./);
    await until('a taxi driver on duty', () => a.data.job.name === 'taxi' && a.data.job.onDuty === true);
    const from = a.events.length;
    a.say('/duty');
    await a.told(/has no duty/, from);
    await sleep(300);
    if (a.data.job.onDuty !== true) throw new Error('went off duty');
    // The police still go on and off duty.
    await t.run(`setjob ${a.id} police 0`, /./);
    await until('police, off duty', () => a.data.job.name === 'police' && a.data.job.onDuty === false);
    a.say('/duty');
    await until('on duty', () => a.data.job.onDuty === true);
    a.say('/place');
    const ui = await until('the places menu', () => a.ui.kind === 'menu' && a.ui.def.title === 'Places' && a.ui);
    if (ui.def.items.some(i => i.label === 'Taxi')) throw new Error('a duty point asked for the taxi: ' + ui.def.items.map(i => i.label).join());
    if (!ui.def.items.some(i => i.label === 'Police' && /Duty/.test(i.description ?? ''))) throw new Error(JSON.stringify(ui.def.items));
    await a.choose('^What');
    const missing = await until('the missing list', () => a.ui.kind === 'menu' && /^What/.test(a.ui.def.title) && a.ui);
    const labels = missing.def.items.map(i => i.label);
    if (labels.includes('Taxi: Duty') || !labels.includes('Police: Duty')) throw new Error(labels.join());
    await a.shut();
    // Back in the job: on duty again, whatever it was in the other.
    await t.run(`setjob ${a.id} taxi 0`, /./);
    await until('taxi again', () => a.data.job.name === 'taxi' && a.data.job.onDuty === true);
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('the job dealer becomes cardealer in the database; its checklist has the showroom, which picks its garage', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_garage', 'xel_shops', 'xel_society'] }).start();
  try {
    await t.line(/XEL .* ready/);
    let a = await t.join('a');
    await a.hello();
    await a.create('Ann', 'Dale');
    await t.run(`setgroup ${a.id} admin`, /admin/);
    if (!t.base) {
      // A database of before: schema 4, with the old name.
      await t.stop();
      const { DatabaseSync } = await import('node:sqlite');
      const db = new DatabaseSync(t.dir + '/data/db/xel_core.db');
      db.exec(`UPDATE xel_characters SET job = 'dealer', job_grade = 1;
        DELETE FROM xel_societies WHERE name IN ('dealer', 'cardealer');
        INSERT INTO xel_societies(name, balance) VALUES ('dealer', 700);
        INSERT INTO xel_places(type, name, label, x, y, z, heading, data, created_at) VALUES ('office', 'cars', '', 5, 5, 10, 0, '{"job":"dealer"}', 0);
        INSERT INTO xel_places(type, name, label, x, y, z, heading, data, created_at) VALUES ('dealerdelivery', 'docks', 'Docks delivery', 40, 5, 10, 0, '{}', 0);
        INSERT INTO xel_places(type, name, label, x, y, z, heading, data, created_at) VALUES ('garage', 'south', '', 60, 5, 10, 0, '{}', 0);
        INSERT INTO xel_places(type, name, label, x, y, z, heading, data, created_at) VALUES ('dealerdelivery', 'south', '', 65, 5, 10, 0, '{}', 0);
        INSERT INTO xel_places(type, name, label, x, y, z, heading, data, created_at) VALUES ('garage', '1', '', 300, 5, 10, 0, '{"job":"police"}', 0);
        INSERT INTO xel_places(type, name, label, x, y, z, heading, data, created_at) VALUES ('dealerdelivery', '1', '', 20, 5, 10, 0, '{}', 0);
        INSERT INTO xel_places(type, name, label, x, y, z, heading, data, created_at) VALUES ('vehiclespawn', '1', '', 24, 5, 10, 0, '{}', 0);
        INSERT INTO xel_vehicles(plate, citizenid, model, label, garage, state, created_at) SELECT 'OLD 1', citizenid, '3d45e1e69ec09232', 'Tulip', '1', 'stored', 0 FROM xel_characters LIMIT 1;
        INSERT INTO xel_vehicles(plate, citizenid, model, label, garage, state, created_at) SELECT 'OLD 2', citizenid, '3d45e1e69ec09232', 'Tulip', 'south', 'stored', 0 FROM xel_characters LIMIT 1;
        DROP TABLE xel_zones;
        UPDATE xel_meta SET value = '4' WHERE key = 'schema';`);
      db.close();
      await t.start();
      await t.line(/now at schema 5/);
      await t.line(/now at schema 6/);
      await t.line(/now at schema 7/);
      await t.line(/XEL .* ready/);
      const disk = await t.disk();
      // Delivery points are garages, none removed. One with an unrelated garage's name (names are counters) gets the
      // next free one; its vehicles follow, and so does its spawn spot, nearer to it than to that garage.
      const kept = disk.all("SELECT type, name, x FROM xel_places WHERE type IN ('garage', 'dealerdelivery', 'vehiclespawn') ORDER BY x");
      const want = [['garage', '3', 20], ['vehiclespawn', '3', 24], ['garage', 'docks', 40], ['garage', 'south', 60], ['garage', '2', 65], ['garage', '1', 300]];
      if (JSON.stringify(kept.map(r => [r.type, r.name, r.x])) !== JSON.stringify(want)) throw new Error(JSON.stringify(kept));
      const cars = disk.all("SELECT plate, garage FROM xel_vehicles WHERE plate LIKE 'OLD %' ORDER BY plate").map(r => r.garage).join();
      if (cars !== '3,2') throw new Error(cars);
      const job = disk.get("SELECT job FROM xel_characters").job;
      const money = disk.all("SELECT name, balance FROM xel_societies WHERE name IN ('dealer', 'cardealer')");
      const office = disk.get("SELECT data FROM xel_places WHERE name = 'cars'").data;
      disk.close();
      if (job !== 'cardealer' || money.length !== 1 || money[0].name !== 'cardealer' || money[0].balance !== 700 || !/"cardealer"/.test(office)) throw new Error(JSON.stringify({ job, money, office }));
      a = await t.join('a'); await a.hello(); await a.select(0);
      if (a.data.job.name !== 'cardealer') throw new Error(JSON.stringify(a.data.job));
    }
    a.say('/place add garage harbour Harbour garage');
    await t.line(/place \d+: garage "Harbour garage"/);
    a.say('/place');
    await until('the places menu', () => a.ui.kind === 'menu' && a.ui.def.title === 'Places' && a.ui);
    await a.choose('^Car dealer$');
    let ui = await until('its checklist', () => a.ui.kind === 'menu' && a.ui.def.title === 'Car dealer' && a.ui);
    if (ui.def.items.find(i => i.label === 'Car dealer — showroom')?.right !== 'MISSING') throw new Error(JSON.stringify(ui.def.items));
    if (ui.def.items.some(i => /delivery/i.test(i.label))) throw new Error('a delivery point: ' + JSON.stringify(ui.def.items));
    await a.choose('^Car dealer — showroom$'); await a.choose('^Put one here');
    const form = await until('the form', () => a.ui.kind === 'dialog' && a.ui);
    if (form.def.fields.some(f => f.name === 'job')) throw new Error('asked about the job');
    // Its garage: a choice of those there are.
    const pick = form.def.fields.find(f => f.name === 'garage');
    if (pick?.type !== 'select' || !pick.options.some(o => o.value === 'harbour' && o.label === 'Harbour garage (harbour)')) throw new Error(JSON.stringify(pick));
    await a.fill({ name: 'north', garage: 'harbour' });
    const shop = await until('the showroom', () => a.places.find(p => p.type === 'dealership'));
    await t.run('place list dealership', /dealership north /);
    // The spot its vehicles are shown at comes next; no delivery point.
    await until('the next one', () => a.ui.kind === 'menu' && a.ui.def.title === 'Where vehicles are shown' && a.ui);
    if (!a.ui.def.items.some(i => /later/i.test(i.label))) throw new Error(JSON.stringify(a.ui.def.items));
    await a.choose('[Ll]ater');
    ui = await until('its checklist again', () => a.ui.kind === 'menu' && a.ui.def.title !== 'Where vehicles are shown' && a.ui);
    if (a.ui.kind === 'menu' && /delivery/i.test(a.ui.def.title)) throw new Error('asked for a delivery point');
    if (shop.job || shop.seen) throw new Error('only for the job: ' + JSON.stringify(shop));
    // Who sees its icon: with a job, that job only, unless everyone; or staff only.
    const b = await t.join('b', [4, 0, 10]); await b.hello(); await b.create('Bob', 'Dale');
    const seen = (p) => p.places?.find(x => x.id === shop.id);
    await t.run(`place set ${shop.id} job cardealer`, /./);
    await until('job only', () => seen(b)?.job === 'cardealer' && !seen(b).seen && seen(b).blip === true);
    await t.run(`place set ${shop.id} seen everyone`, /./);
    await until('everyone', () => seen(b)?.seen === 'everyone');
    await t.run(`place set ${shop.id} seen staff`, /./);
    await until('staff only', () => seen(b)?.blip === false && seen(a)?.blip === true && seen(a)?.seen === 'everyone');
    await t.run(`place set ${shop.id} seen`, /./); await t.run(`place set ${shop.id} job`, /./);
    await a.back();
    ui = await until('the showroom there', () => a.ui.kind === 'menu' && a.ui.def.title === 'Car dealer' && /^1/.test(a.ui.def.items.find(i => i.label === 'Car dealer — showroom')?.right ?? '') && a.ui);
    if (ui.def.items.some(i => /delivery/i.test(i.label))) throw new Error(JSON.stringify(ui.def.items));
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('a broken page or loading screen in a game: one line each in the console, with the name, and rubbish says nothing', async () => {
  const t = await new Server({ ours: ['xel_core', 'xel_loading'] }).start();
  try {
    await t.line(/XEL .* ready/);
    const a = await t.join('ann');
    await a.hello();
    const from = t.lines.length;
    a.emit('xel:page:failed');
    await t.line(/xel_core: its page did not load in #\d+ ann's game .*resources\/xel_core\/ui/, 8000, from);
    a.emit('xel:page:files', [{ file: 'ui/blips.webp', size: 1000 }, { file: '../server.toml', size: 1 }, { file: 'ui/main.css', size: 99999999 }, 'x']);
    await t.line(/resources\/xel_core\/ui\/blips\.webp reached #\d+ ann's game with 1000 bytes instead of \d+/, 8000, from);
    a.emit('xel_loading:gaveUp', 'page', 90);
    await t.line(/xel_loading: #\d+ ann waited 90 s on the loading screen .*resources\/xel_core\/ui/, 8000, from);
    a.emit('xel:page:failed');
    a.emit('xel:page:files', [{ file: 'ui/main.js', size: 1 }]);
    a.emit('xel_loading:gaveUp', '<b>', 1e9);
    await sleep(1500);
    const said = t.lines.slice(from).filter(l => /did not load|reached #|waited .* on the loading/.test(l));
    if (said.length !== 3) throw new Error(said.join('\n'));
    { const bad = t.lines.slice(from).filter(l => /server\.toml|main\.(css|js) |<b>/.test(l)); if (bad.length) throw new Error('rubbish said: ' + bad.join('\n')); }
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
});

await test('A database that can\'t be opened: who joins is told at the door, in the server\'s language', async () => {
  const t = await new Server({ ours: ['xel_core'], files: { 'xel_core/server/schema.luau': f => f + '\nCore.migrate = function() return false end\n' }, config: 'Config.locale = "fr"' }).start();
  try {
    await t.line(/nobody can play until this is fixed/);
    const why = await t.join('zoe').then(() => 'let in', e => e.message);
    if (!/ne peut pas lire sa sauvegarde/.test(why)) throw new Error(why);
  } finally { await t.remove(); }
});

await test('The platform\'s save, car, peds, chat beside xel_chat and bug beside xel_bug: stopped at start, said in the console; kept with stockOff = false', async () => {
  const state = async (t) => {
    const from = t.lines.length;
    t.process.stdin.write('resources\n');
    await t.line(/resources in/, 8000, from);
    await sleep(300);
    const out = {};
    for (const l of t.lines.slice(from)) {
      const m = l.match(/^\s*(?:\S+ )?\s*([\w-]+)(?: [\d.]+)?: (running|stopped)/);
      if (m) out[m[1]] = m[2];
    }
    return out;
  };
  // A panel that never ran preparer.cmd: all of them run, beside xel_chat and xel_bug.
  let t = await new Server({ ours: ['xel_core', 'xel_chat', 'xel_bug'], stocks: ['save', 'car', 'peds', 'chat', 'bug', 'weapons'] }).start();
  try {
    await t.line(/XEL .* ready/);
    await t.line(/xel_core stopped the platform's save, car, peds, chat, bug \(save: it puts players back.*Config\.stockOff = false/);
    const s = await until('the five stopped', async () => { const s = await state(t); return s.save === 'stopped' && s.car === 'stopped' && s.peds === 'stopped' && s.chat === 'stopped' && s.bug === 'stopped' && s; });
    if (s.weapons !== 'running' || s.xel_chat !== 'running') throw new Error(JSON.stringify(s));
    if (t.errors().length) throw new Error(t.errors().join('\n'));
  } finally { await t.remove(); }
  // Without xel_chat the platform's chat stays: commands need a chat.
  t = await new Server({ ours: ['xel_core'], stocks: ['save', 'chat', 'weapons'] }).start();
  try {
    await t.line(/xel_core stopped the platform's save \(/);
    await sleep(1000);
    const s = await state(t);
    if (s.save !== 'stopped' || s.chat !== 'running') throw new Error(JSON.stringify(s));
  } finally { await t.remove(); }
  // Kept on purpose: said once, loudly, and left running.
  t = await new Server({ ours: ['xel_core'], stocks: ['save', 'car', 'weapons'], config: 'Config.stockOff = false' }).start();
  try {
    await t.line(/XEL .* ready/);
    await t.line(/WARNING, the platform's save is running .*skips making a character.*autostart = false/);
    await t.line(/WARNING, the platform's car is running/);
    await sleep(11000);
    if (t.lines.filter(l => /WARNING, the platform's save/.test(l)).length !== 1) throw new Error('said more than once');
    const s = await state(t);
    if (s.save !== 'running' || s.car !== 'running') throw new Error(JSON.stringify(s));
  } finally { await t.remove(); }
});

finish();
