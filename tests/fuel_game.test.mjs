/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_fuel with the game's own gauge as the tank (`native`), and the game's own pumps. The test player says what a real
// game would: its gauge, and what its wallet lost. `node tests/fuel_game.test.mjs`
import { spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync, rmSync } from 'node:fs';
import { test, finish, until, sleep, root } from './harness.mjs';
import { boot, play, own, out, sit, getOut, useItem, bar, held } from './cars.mjs';

// A new vehicle has 30 of 60 litres.
const s = await boot({
  ours: ['xel_core', 'xel_fuel'],
  settings: { xel_fuel: t => t.replace('fresh = 100', 'fresh = 50').replace('ms = 6000', 'ms = 600') },
  config: 'Config.paycheck.minutes = 0\nConfig.money.game = true',
  probe: 'go("t_street", function(w) return spawn_car(tonumber(w[1]), "3d45e1e69ec09232", { handoff = true }) end)\n'
    + 'go("t_tank", function(w) local n = entity_data.get(tonumber(w[1]), "tank") return n and math.round(n * 100) end)\n',
});
const HOLD = 'xel_fuel:hold', READ = 'xel_fuel:read';
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const bob = await play(s, 'bob', [0, 0, 10]), ann = await play(s, 'ann', [500, 0, 10]);
const car = await own(s, bob);
await out(s, bob, car);
const gauge = (p, share) => p.order({ do: 'gauge', share });
const tank = async (object = car.object) => Number((await s.run(`t_tank ${object}`, /t_tank: (\S+)/))[1]); // percent, for every game
const litres = async (p = bob) => { const from = p.events.length; p.say('/fuel'); return Number((await p.told(/Fuel: \d+ of/, from)).match(/\d+/)[0]); };
const pay = (p, dollars, what = 'Fuel') => p.emit('wallet:game', -dollars, 0, what);
// They read the car once it is paid: what a game would answer.
const read = async (p, from, share) => { const e = await p.next(READ, () => true, 4000, from); p.emit(READ, e.args[0], share); await sleep(300); };
const shown = (p, from = 0) => p.events.slice(from).filter(e => e.name === 'xel:client:vehicle' && 'fuel' in (e.args[0] ?? {})).map(e => e.args[0].fuel);

await test('the level it had goes on its gauge; from then on the gauge counts', async () => {
  gauge(bob, 0.67); sit(bob, car); // what the game gives a car it has just made
  await until('the level put', async () => await tank() === 50);
  await sleep(1200); same(await litres(), 30, 'while their game still says the old one');
  gauge(bob, 0.5); await sleep(2300); gauge(bob, 0.4);
  await until('24 litres', async () => await litres() === 24);
  same(await tank(), 50, 'nothing put while it burns');
  // The way isn't counted beside it.
  bob.move([90, 0, 10]); await sleep(1200); bob.move([180, 0, 10]); await sleep(1200); bob.move([0, 0, 10]); await sleep(1200);
  same(await litres(), 24, 'after 180 metres');
});

await test('the dashboard reads the car: no number from here', async () => {
  const of = shown(bob); if (of.at(-1) !== 'game') throw new Error(JSON.stringify(of));
  gauge(bob, null); // a game that says none any more
});

await test('a gauge that rises by itself is put back', async () => {
  gauge(bob, 0.95); await sleep(3000);
  same(await tank(), 50, 'not at once: the money of a pump may be on its way'); same(await litres(), 24, 'and it isn\'t believed');
  await until('put back', async () => await tank() === 40, 9000);
  gauge(bob, 0.4); await sleep(1500); same(await litres(), 24, 'afterwards');
});

await test('a pump of the game\'s: paid, read off the car, and kept', async () => {
  getOut(bob); await sleep(1200);
  let from = bob.events.length; const cash = bob.data.money.cash;
  pay(bob, 30); await read(bob, from, 1);
  await until('the money', () => bob.data.money.cash === cash - 30);
  await until('a full tank', async () => await tank() === 100);
  // Back at the wheel: their game says the old level for a moment, then the new one.
  sit(bob, car); await sleep(1500); same(await litres(), 60, 'back at the wheel'); gauge(bob, 1); await sleep(1500); gauge(bob, 0.5);
  await until('half', async () => await litres() === 30);
});

await test('at the wheel, in two parts, and no answer: what was paid says it', async () => {
  let from = bob.events.length;
  pay(bob, 5); await bob.next(READ, () => true, 4000, from); pay(bob, 5); // 10 of the 50 for a full tank: 12 litres
  await until('12 more', async () => await tank() === 70, 12000);
  gauge(bob, 0.7); await sleep(1200); same(await litres(), 42, 'litres');
});

await test('read before a drop went in: what was paid says it', async () => {
  gauge(bob, 0.3); await until('18', async () => await litres() === 18);
  const from = bob.events.length;
  pay(bob, 10); await read(bob, from, 0.3); await until('12 more', async () => await tank() === 50, 4000);
  gauge(bob, 0.5); await sleep(1200); same(await litres(), 30, 'litres');
});

await test('the row of the game\'s menu is ours: the price of the game, once, and the gauge full', async () => {
  gauge(bob, 0.4); await until('24', async () => await litres() === 24);
  let from = bob.events.length; const cash = bob.data.money.cash;
  bob.emit('xel_fuel:pump'); bob.emit('xel_fuel:pump'); // twice: one bar, one payment
  await bar(bob, from); await bob.told(/36 litres for \$30/, from);
  await until('the money', () => bob.data.money.cash === cash - 30); same(await tank(), 100, 'the gauge');
  gauge(bob, 1); await sleep(1300); same(await litres(), 60, 'litres');
  from = bob.events.length; bob.emit('xel_fuel:pump'); await bob.told(/no room/, from);
  from = ann.events.length; ann.emit('xel_fuel:pump'); await ann.told(/no vehicle/, from);
  same(bob.data.money.cash, cash - 30, 'paid once');
  gauge(bob, 0.5); await until('30', async () => await litres() === 30);
});

await test('lies: a claim without money, too much for a dollar, from afar, another purchase', async () => {
  gauge(bob, 0.2); await until('12', async () => await litres() === 12);
  bob.emit(READ, car.object, 1); ann.emit(READ, car.object, 1); await sleep(400); same(await litres(), 12, 'nothing paid');
  let from = bob.events.length;
  pay(bob, 1); await read(bob, from, 1); same(await litres(), 17, 'a dollar'); // four times what it buys, no more
  gauge(bob, 0.28); await sleep(1300);
  for (const share of ['x', null, -3, 1e9]) { from = bob.events.length; pay(bob, 1); await read(bob, from, share); }
  const now = await litres(); if (now > 26) throw new Error('nonsense: ' + now);
  from = ann.events.length; pay(ann, 40); await sleep(500); if (ann.events.slice(from).some(e => e.name === READ)) throw new Error('asked from 500 metres');
  from = bob.events.length; pay(bob, 40, 'Game'); await sleep(500); if (bob.events.slice(from).some(e => e.name === READ)) throw new Error('asked for a shop');
});

await test('empty: the engine is held off; a jerrycan goes on the gauge', async () => {
  gauge(bob, await tank() / 100); await sleep(1300); // what was put, taken
  let from = bob.events.length;
  gauge(bob, 0.0004); await bob.told(/tank is empty/, from); await until('the engine off', () => held(bob, HOLD, from) === true);
  await s.run(`giveitem ${bob.id} jerrycan 1`, /jerrycan/i);
  from = bob.events.length; await useItem(bob, 'jerrycan'); await bar(bob, from); await bob.told(/15 litres more/, from);
  await until('on the car', async () => await tank() === 25); await until('free', () => held(bob, HOLD, from) === false && bob.events.slice(from).some(e => e.name === HOLD));
  gauge(bob, 0.25); await sleep(1200); same(await litres(), 15, 'litres');
});

await test('the garage and a restart: the same level, on a new car', async () => {
  getOut(bob); await sleep(1500);
  await s.run(`t_recall ${car.id}`, /in/); const old = car.object; await out(s, bob, car); if (car.object === old) throw new Error('the same car');
  gauge(bob, 0.67); sit(bob, car); await until('put on the new one', async () => await tank() === 25, 5000);
  gauge(bob, 0.25); await sleep(1500);
  gauge(bob, 0.15); await sleep(1500); await s.change('xel_fuel', t => t); await sleep(1500);
  same(await litres(), 9, 'after a restart');
  getOut(bob);
});

await test('a car of the street has what the game gave it', async () => {
  const object = Number((await s.run(`t_street ${ann.id}`, /t_street: (\d+)/))[1]);
  gauge(ann, 0.8); sit(ann, { object }); await sleep(4500); same(await litres(ann), 48, 'litres'); getOut(ann);
});

await test('`native = false`: the way again, and the number on the dashboard', async () => {
  await s.change('xel_fuel', t => t.replace('native = true', 'native = false').replace('perKm = 1.5', 'perKm = 200'));
  gauge(bob, 0.9); const from = bob.events.length;
  bob.move([0, 0, 10]); sit(bob, car); await sleep(2500); same(await litres(), 9, 'the gauge isn\'t asked');
  bob.move([20, 0, 10]); await until('4 litres for 20 metres', async () => await litres() === 5, 4000);
  await until('the number', () => typeof shown(bob, from).at(-1) === 'number', 3000);
});

await test('the car is read once its gauge stops rising; one that never rises is no answer', () => {
  if (!process.env.LUAU) return console.log('      LUAU is not set: the client script was not run.');
  const host = `
local net, sent, queue, levels = {}, {}, {}, { 0.3, 0.3, 0.3, 0.3, 0.3, 0.3, 0.5, 0.8, 1, 1, 1, 1, 1 }
XEL = { changeGameMenu = function() end }
local function run(car, net, on, set_timeout)
${readFileSync(root + '/resources/xel_fuel/client.luau', 'utf8')}
end
run({ engine = function() return true end, fuel = function(id) assert(id == 7) return #levels > 1 and table.remove(levels, 1) or levels[1] end },
	{ on = function(e, fn) net[e] = fn end, emit = function(...) table.insert(sent, { ... }) end }, function() end, function(_, fn) table.insert(queue, fn) end)
net["xel_fuel:read"](7)
for _ = 1, 60 do local fn = table.remove(queue, 1) if fn then fn() end end
assert(#sent == 1 and sent[1][1] == "xel_fuel:read" and sent[1][2] == 7 and sent[1][3] == 1, "one answer, the last level")
levels = { 0.4 }
net["xel_fuel:read"](7)
for _ = 1, 60 do local fn = table.remove(queue, 1) if fn then fn() end end
assert(#sent == 2 and sent[2][2] == 7 and sent[2][3] == nil, "it never rose: no level")
net["xel_fuel:read"]("x") assert(#queue == 0)
`;
  const file = `${process.env.TEMP || '/tmp'}/xelfuel-${process.pid}.luau`;
  writeFileSync(file, host); const r = spawnSync(process.env.LUAU, [file], { encoding: 'utf8' }); rmSync(file, { force: true });
  if (r.status || r.stderr) throw new Error(r.stdout + r.stderr);
});

await test('not a word of complaint', async () => { const bad = [...s.errors(), ...s.lines.filter(l => /not saved|can't be/.test(l))]; if (bad.length) throw new Error(bad.join('\n')); });
await s.remove();
finish();
