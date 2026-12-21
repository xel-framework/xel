/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_fuel: tanks, pumps and jerrycans, also beside xel_keys. `node tests/fuel.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, own, out, sit, getOut, useItem, bar, usePlace, held, engine } from './cars.mjs';

// 200 litres a kilometre: 50 metres are 10 litres. A new vehicle has 30 of 60.
const s = await boot({
  ours: ['xel_core', 'xel_fuel', 'xel_keys'],
  settings: { xel_fuel: t => t.replace('perKm = 1.5', 'perKm = 200').replace('fresh = 100', 'fresh = 50').replace('ms = 150', 'ms = 20').replace('ms = 6000', 'ms = 600').replace('gamePumps = false', 'gamePumps = true') },
  config: 'Config.paycheck.minutes = 0',
  probe: 'XEL.on("ready", function() XEL.addPlace({ type = "fuel", name = "pier", x = 0, y = 0, z = 10 }) XEL.addPlace({ type = "fuel", name = "far", x = 5000, y = 0, z = 10, data = { price = 1.5 } }) end)\ngo("t_street", function(w) return spawn_car(tonumber(w[1]), "3d45e1e69ec09232", { handoff = true }) end)\n',
});
const HOLD = 'xel_fuel:hold';
const bob = await play(s, 'bob', [0, 0, 10]), ann = await play(s, 'ann', [3, 0, 10]);
const car = await own(s, bob);
await out(s, bob, car);
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
// The car goes where its driver goes: their game says so, as a real one does.
const place = (p, x) => { p.move([x, 0, 10]); p.order({ do: 'object', id: car.object }); };
const drive = async (p, ...xs) => { for (const x of xs) { place(p, x); await sleep(1150); } };
const gauge = async (p = bob) => { const from = p.events.length; p.say('/fuel'); return Number((await p.told(/Fuel: \d+ of/, from)).match(/\d+/)[0]); };
const pump = async (p = bob) => { const from = p.events.length; await usePlace(p, 'fuel'); return from; };

await test('the way is measured by the server; being moved costs nothing', async () => {
  sit(bob, car); await sleep(2500);
  same(await gauge(), 30, 'new');
  await drive(bob, 50); same(await gauge(), 20, 'after 50 m');
  await drive(bob, 1050); same(await gauge(), 20, 'after being moved 1000 m');
  // Someone else who says they drive it too doesn't empty it.
  ann.move([1050, 0, 10]); sit(ann, car); await sleep(1200); ann.move([1070, 0, 10]); await sleep(1200); getOut(ann);
  same(await gauge(), 20, 'after a liar');
  ann.move([3, 0, 10]);
  // Nor do passengers, or a walk.
  sit(bob, car, 0); await sleep(1200); bob.move([1060, 0, 10]); await sleep(1200); same(await gauge(), 20, 'as a passenger');
  getOut(bob); await sleep(1200); bob.move([1050, 0, 10]); await sleep(1200); sit(bob, car); await sleep(1200); same(await gauge(), 20, 'on foot');
});

await test('low: a warning. Empty: the engine is held off', async () => {
  let from = bob.events.length;
  await drive(bob, 1110); await bob.told(/running low: 8 litres/, from);
  await drive(bob, 1160); await bob.told(/tank is empty/, from);
  await until('the engine off', () => held(bob, HOLD, from) === true);
  if (bob.events.slice(from).some(e => e.name === 'xel_keys:hold' && e.args[0])) throw new Error('held for want of a key');
  from = bob.events.length;
  getOut(bob); await until('it to be let go', () => held(bob, HOLD, from) === false && bob.events.slice(from).some(e => e.name === HOLD));
  from = bob.events.length;
  sit(bob, car); await until('off again', () => held(bob, HOLD, from) === true, 3000);
});

await test('the dashboard: fuel and the way gone, for everyone in it', async () => {
  const last = (p, key, from = 0) => p.events.slice(from).filter(e => e.name === 'xel:client:vehicle' && key in (e.args[0] ?? {})).at(-1)?.args[0][key];
  await until('an empty tank on his', () => last(bob, 'fuel') === 0, 3000);
  if (!(last(bob, 'odometer') >= 0.1)) throw new Error('the way: ' + last(bob, 'odometer'));
  ann.move([1160, 0, 10]); const from = ann.events.length; sit(ann, car, 0);
  await until('hers', () => last(ann, 'fuel', from) === 0 && last(ann, 'odometer', from) === last(bob, 'odometer'), 4000);
  getOut(ann); await until('nothing on foot', () => last(ann, 'fuel', from) === false && last(ann, 'odometer', from) === false, 4000);
  ann.move([3, 0, 10]);
  // Being moved isn't a way: 1000 metres were, above.
  if (last(bob, 'odometer') > 0.5) throw new Error('counted a teleport: ' + last(bob, 'odometer'));
});

await test('the level is kept: in the garage, and through a restart', async () => {
  getOut(bob); await sleep(1200);
  await s.run(`t_recall ${car.id}`, /in/); await out(s, bob, car);
  let from = bob.events.length;
  sit(bob, car); await until('off', () => held(bob, HOLD, from) === true, 4000);
  from = bob.events.length;
  await s.change('xel_fuel', t => t);
  await until('off after a restart', () => held(bob, HOLD, from) === true, 6000);
});

await test('a jerrycan by the road, on foot', async () => {
  getOut(bob); await sleep(1200);
  let from = bob.events.length;
  await s.run(`giveitem ${bob.id} jerrycan 2`, /jerrycan/i);
  bob.move([1200, 0, 10]); await sleep(200);
  await useItem(bob, 'jerrycan'); await bob.told(/no vehicle/, from);
  bob.move([1163, 0, 10]); await sleep(200);
  from = bob.events.length;
  await useItem(bob, 'jerrycan'); await bar(bob, from, { early: true }); await bob.told(/You stopped/, from);
  from = bob.events.length;
  await useItem(bob, 'jerrycan'); await bob.next('xel:ui:progress', () => true, 5000, from);
  await useItem(bob, 'jerrycan'); await bob.told(/filling it already/, from); // two at once
  await bar(bob, from); await bob.told(/15 litres more/, from);
  await until('one left', () => bob.data.items.jerrycan === 1);
  from = bob.events.length;
  sit(bob, car); await sleep(2300); same(await gauge(), 15, 'poured');
  if (held(bob, HOLD, from)) throw new Error('still held');
  // Given away during the bar: nothing is poured.
  from = bob.events.length;
  await useItem(bob, 'jerrycan'); await bob.next('xel:ui:progress', () => true, 5000, from);
  await s.run(`removeitem ${bob.id} jerrycan 1`, /jerrycan/i);
  await bar(bob, from); await bob.told(/no jerrycan any more/, from); same(await gauge(), 15, 'without a can');
});

await test('a pump: some litres, then full, paid by the litre', async () => {
  place(bob, 0); await sleep(1300); same(await gauge(), 15, 'on arrival');
  let cash = bob.data.money.cash, from = await pump();
  await bob.choose('^Fill up'); await bob.back(); await bob.choose('^Fill up'); await bob.shut();
  from = await pump(); await bob.choose('^Some'); await bob.fill(null); // the form cancelled: the menu again
  await bob.choose('^Some'); await bob.fill({ litres: 10 }); await bob.choose('cash'); await bar(bob, from); await bob.told(/10 litres for \$30/, from);
  await until('the money', () => bob.data.money.cash === cash - 30); same(await gauge(), 25, 'ten more');
  for (const litres of [-5, 0, 36, 1e9, 2.5, 'x', null]) { await pump(); await bob.choose('^Some'); await bob.fill({ litres }); await sleep(150); }
  same(bob.data.money.cash, cash - 30, 'after lies');
  // Driving off before the end.
  from = await pump(); await bob.choose('^Fill up: 35'); await bob.choose('cash'); await bob.next('xel:ui:progress', () => true, 5000, from);
  place(bob, 4); await bar(bob, from); await bob.told(/moved/, from);
  place(bob, 0); await sleep(1200);
  same(bob.data.money.cash, cash - 30, 'driving off'); 
  // Not enough money by the time it is full.
  from = await pump(); await bob.choose('^Fill up'); await bob.choose('cash'); await bob.next('xel:ui:progress', () => true, 5000, from);
  await s.run(`removemoney ${bob.id} cash ${bob.data.money.cash}`, /cash/);
  await bar(bob, from); await bob.told(/can't afford/, from);
  const level = await gauge(); if (level > 26) throw new Error('filled for nothing: ' + level);
  const bank = bob.data.money.bank;
  from = await pump(); await bob.choose('^Fill up'); await bob.choose('bank'); await bar(bob, from); await bob.told(/litres for/, from);
  await until('the bank', () => bob.data.money.bank < bank); if (await gauge() < 59) throw new Error('not full');
  from = await pump(); const ui = await until('the menu', () => bob.ui.def); if (!ui.items[0].disabled) throw new Error(JSON.stringify(ui.items));
  bob.ui = {};
});

await test('a pump: on foot a jerrycan, a passenger nothing, a price of its own', async () => {
  await sleep(700);
  let from = await pump(ann); const ui = await until('her menu', () => ann.ui.def);
  same(ui.items.length, 1, 'lines'); await ann.choose('jerrycan'); await ann.choose('cash'); await ann.told(/took a jerrycan/, from);
  await until('paid and had', () => ann.data.money.cash === 940 && ann.data.items.jerrycan === 1);
  sit(ann, car, 0); await sleep(300); from = await pump(ann); await ann.told(/at the wheel/, from); getOut(ann);
  await drive(bob, 50); place(bob, 5000); await sleep(1300);
  const far = bob.places.find(p => p.type === 'fuel' && p.x === 5000), bank = bob.data.money.bank;
  from = bob.events.length; await sleep(750); bob.ui = {}; bob.emit('xel:place:use', far.id);
  const menu = await until('the menu', () => bob.ui.def); if (!/\$1\.50 a litre/.test(menu.subtitle)) throw new Error(menu.subtitle);
  await bob.choose('^Some'); await bob.fill({ litres: 5 }); await bob.choose('bank'); await bar(bob, from); await bob.told(/5 litres for \$8/, from);
  await until('rounded up', () => bob.data.money.bank === bank - 8);
});

await test('leaving while the tank is filled costs nothing', async () => {
  const from = bob.events.length; await sleep(750); bob.ui = {};
  bob.emit('xel:place:use', bob.places.find(p => p.x === 5000).id);
  await bob.choose('^Some'); await bob.fill({ litres: 1 }); await bob.choose('bank'); await bob.next('xel:ui:progress', () => true, 5000, from);
  const bank = bob.data.money.bank;
  await bob.leave();
  const again = await s.join('bob', [5000, 0, 10]); await again.hello(); if (!again.data) await again.select(0);
  same(again.data.money.bank, bank, 'bank');
});

await test('a car of the street has a tank of its own, and anyone fills it', async () => {
  const cat = await play(s, 'cat', [0, 0, 10]);
  const object = Number((await s.run(`t_street ${cat.id}`, /t_street: (\d+)/))[1]);
  await sleep(400);
  sit(cat, { object }); await sleep(4200);
  const level = await gauge(cat);
  if (level < 12 || level > 54) throw new Error('level ' + level);
  await pump(cat); await cat.choose('^Fill up'); const from = cat.events.length; await cat.choose('^Pay in cash'); await bar(cat, from);
  await cat.told(/litres for/, from);
  if (await gauge(cat) < 59) throw new Error('not full'); // whole litres are sold
  getOut(cat);
});

await test('two resources hold one engine, and neither lets go for the other', () => engine(['xel_keys', 'xel_fuel'], `
local keys, fuel = R.xel_keys.net["xel_keys:hold"], R.xel_fuel.net["xel_fuel:hold"]
for _, pair in { { keys, fuel }, { fuel, keys } } do
	local a, b = pair[1], pair[2]
	a(true) b(true) frame() assert(off())
	b(false) frame() assert(off(), "the first still holds")
	b(true) frame() a(false) frame() assert(off(), "the second still holds")
	b(false) frame() assert(not off(), "free")
end
keys(true) fuel(true) frame() seat(false) frame() seat(true) frame() assert(not off(), "another car is another matter")
fuel(true) frame() assert(off())
`));

// The game's own pumps (gamePumps): their game says where one is; the menu opens only there, and only near them.
await test("the game's own pumps: a pump's menu where their game found one, none away from it", async () => {
  ann.move([200, 50, 10]); await sleep(1300);
  ann.ui = {}; ann.emit('xel_fuel:pump', 202, 50, 10);
  const ui = await until('her menu at the pump', () => ann.ui.def);
  same(ui.title, 'Petrol station', 'title');
  if (!ui.items.some(i => /jerrycan/i.test(i.label))) throw new Error(JSON.stringify(ui.items));
  await ann.shut();
  for (const at of [[260, 50, 10], ['x', null, 5], [1e9, 50, 10]]) { ann.ui = {}; ann.emit('xel_fuel:pump', ...at); }
  await sleep(1200);
  if (ann.ui.def) throw new Error('a menu away from the pump: ' + JSON.stringify(ann.ui.def));
});

await test('not a word of complaint', async () => { const bad = [...s.errors(), ...s.lines.filter(l => /not saved|can't be/.test(l))]; if (bad.length) throw new Error(bad.join('\n')); });
await s.remove();
finish();
