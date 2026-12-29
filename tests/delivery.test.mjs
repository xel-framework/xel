/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_delivery: a round of parcels, and the ways to be paid without carrying one.
// `node tests/delivery.test.mjs [part of a name]`
import { appendFileSync, readFileSync } from 'node:fs';
import { Server, test, finish, until, sleep, root } from './harness.mjs';

const s = await new Server({
  ours: ['xel_core', 'xel_delivery'],
  config: `Config.debug = true
Config.start.money = { cash = 100, bank = 1000, dirty = 0 }`,
  files: {
    'xel_core/config/places.luau': () => `
Config.places = {
	{ type = "delivery", name = "depot", x = 0, y = 0, z = 10 },
	{ type = "bank", name = "a", label = "Bank A", x = 1000, y = 0, z = 10 },
	{ type = "shop", name = "b", label = "Shop B", x = 0, y = 1000, z = 10 },
	{ type = "garage", name = "c", label = "Garage C", x = -1000, y = 0, z = 10 },
	{ type = "atm", name = "near", label = "Too near", x = 50, y = 0, z = 10 },
	{ type = "shop", name = "twin", label = "Shop B", x = 0, y = 1020, z = 10 },
	{ type = "garage", name = "police", label = "Not for you", x = 0, y = -1000, z = 10, data = { job = "police" } },
	{ type = "office", name = "o", label = "Not a type", x = 0, y = -2000, z = 10 },
}`,
    'xel_delivery/server.luau': t => t + '\nregister_command("testcar", function(src) spawn_car(src, "3d45e1e69ec09232", { handoff = true }) end)\n',
    // A kilometre in two seconds is honest here.
    'xel_delivery/config.luau': t => t + `
Config.maxSpeed, Config.seconds, Config.perHour = 470, 1, 100
Config.base, Config.perKm, Config.deposit = 10, 40, 20
`,
  },
}).start();
const DEPOT = [0, 0, 10];
const place = { 'Bank A': [1000, 0, 10], 'Shop B': [0, 1000, 10], 'Garage C': [-1000, 0, 10] };
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const cash = p => p.data.money.cash, parcels = p => p.data.items.parcel ?? 0;
const play = async (name, at = DEPOT) => {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
};
const use = async p => {
  const depot = await until('the depot', () => p.places?.find(x => x.type === 'delivery'));
  await sleep(750);
  p.ui = {};
  p.emit('xel:place:use', depot.id);
};
const stops = p => Object.values(p.events.filter(e => e.name === 'xel_delivery:stops').at(-1)?.args[0] ?? []); // an empty list comes as {}
const take = async (p, had = 0) => {
  p.move(DEPOT); await sleep(150);
  await use(p);
  await p.choose('^3 parcels');
  await until('three parcels', () => parcels(p) === had + 3 && stops(p).length === 3);
};
const to = (p, label) => { const [x, y, z] = label === 'Shop B' ? [0, stops(p).find(q => q.label === label).y, 10] : place[label]; p.move([x + 1, y, z]); };
const bar = (p, from) => p.next('xel:ui:progress', l => /Handing/.test(l[1].label), 4000, from);
// Goes there after `ms`, hands over, and returns where the events began.
const deliver = async (p, label, ms = 2200) => {
  const from = p.events.length;
  await sleep(ms);
  to(p, label);
  const b = await bar(p, from);
  await sleep(1050);
  p.emit('xel:ui:result', b.args[0], true);
  return from;
};
const drop = async p => { p.ui = {}; p.say('/delivery'); await p.choose('^Give up'); await p.fill({}); await until('no round', () => parcels(p) === 0 && stops(p).length === 0); };

await s.line(/XEL .* ready/);
const ann = await play('ann'), bob = await play('bob');

await test('a round: the deposit, the parcels, three places far enough and open to all', async () => {
  await use(ann);
  const ui = await until('the offer', () => ann.ui.kind === 'menu' && ann.ui);
  same(ui.def.items.map(i => [i.label, i.right]), [['3 parcels', 'Deposit: $60']], 'the offer');
  await ann.choose('^3 parcels');
  await until('three parcels', () => parcels(ann) === 3);
  same(cash(ann), 40, 'cash');
  await until('the places', () => stops(ann).length === 3);
  same(stops(ann).map(x => x.label).sort(), ['Bank A', 'Garage C', 'Shop B'], 'places');
  if (bob.events.some(e => e.name === 'xel_delivery:stops' && e.args[0].length)) throw new Error('bob sees them');
});

await test('a parcel handed over pays by the distance, once', async () => {
  const from = await deliver(ann, 'Bank A');
  await ann.told(/Delivered: Bank A\. You get \$50/, from);
  await until('the money', () => cash(ann) === 40 + 50 + 20);
  same(parcels(ann), 2, 'parcels'); same(stops(ann).length, 2, 'places');
  // Standing there brings nothing more, nor does the same answer again.
  const b = ann.events.filter(e => e.name === 'xel:ui:progress').at(-1);
  for (let i = 0; i < 3; i++) ann.emit('xel:ui:result', b.args[0], true);
  await sleep(1500);
  same(cash(ann), 110, 'cash');
});

await test('there in no time: the deposit and no pay, also for someone who waits there', async () => {
  const mark = ann.events.length;
  to(ann, 'Garage C');
  const b = await bar(ann, mark);
  await sleep(4500); // long enough for an honest drive
  ann.emit('xel:ui:result', b.args[0], true);
  await ann.told(/Nobody drives that fast/, mark);
  await until('the deposit', () => cash(ann) === 130);
});

await test('from a car, from too far, in no time, or walking away: nothing handed over', async () => {
  await sleep(2500);
  ann.say('/testcar');
  const car = await until('a car', () => [...ann.objects.values()].find(o => o.owner === ann.id));
  ann.order({ do: 'seat', object: car.id, seat: -1, model: car.model });
  await sleep(200);
  let from = ann.events.length;
  to(ann, 'Shop B');
  await sleep(1500);
  if (ann.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('handed over from a car');
  ann.order({ do: 'seat', object: 0 });
  let b = await bar(ann, from);
  ann.emit('xel:ui:result', b.args[0], true); // at once
  await ann.told(/You keep the parcel/, from);
  same(parcels(ann), 1, 'parcels');
  from = ann.events.length;
  await sleep(1500);
  if (ann.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('asked again without stepping off');
  ann.move([30, 1000, 10]); await sleep(1300);
  to(ann, 'Shop B');
  b = await bar(ann, from);
  ann.move([30, 1000, 10]);
  await sleep(1100);
  ann.emit('xel:ui:result', b.args[0], true);
  await sleep(400);
  same([parcels(ann), cash(ann)], [1, 130], 'parcels and cash');
});

await test('the last one ends the round', async () => {
  const from = await deliver(ann, 'Shop B', 0);
  await ann.told(/That was the last one/, from);
  // From C, 1.41 km: 10 + 56.
  await until('the money', () => cash(ann) >= 130 + 66 + 20);
  same(parcels(ann), 0, 'parcels'); same(stops(ann).length, 0, 'places');
  ann.say('/delivery'); await ann.told(/You have no round/, from);
});

await test('brought back: the deposit of what is still there, once; a parcel given away isn\'t', async () => {
  await take(bob);
  same(cash(bob), 40, 'cash');
  ann.move(DEPOT); await sleep(200);
  bob.emit('xel:inv:open');
  const slot = (await until('his parcels', () => bob.inventory?.player.items.find(i => i.name === 'parcel'))).slot;
  bob.emit('xel:inv:give', slot, 1, ann.id);
  await until('ann to have one', () => parcels(ann) === 1);
  bob.emit('xel:inv:close');
  await use(bob);
  const ui = await until('the menu', () => bob.ui.kind === 'menu' && bob.ui);
  for (let i = 0; i < 4; i++) bob.emit('xel:ui:result', ui.id, 1);
  await until('two deposits', () => cash(bob) === 80);
  await sleep(300);
  same([cash(bob), parcels(bob), stops(bob).length], [80, 0, 0], 'afterwards');
  // It's worth nothing to ann: not in a round of her own either.
  // Four parcels are more than her pockets take: the last goes into a bag, and is brought back from there.
  await s.run(`giveitem ${ann.id} duffelbag`, /duffelbag/);
  const before = cash(ann);
  await take(ann, 1);
  await use(ann);
  await ann.choose('Bring the parcels back');
  await until('her deposit', () => cash(ann) === before);
  same(parcels(ann), 1, 'parcels');
});

await test('giving up, from anywhere, costs the deposit', async () => {
  await take(bob);
  const before = cash(bob);
  bob.move([500, 500, 10]); await sleep(200);
  bob.say('/delivery');
  const ui = await until('the list', () => bob.ui.kind === 'menu' && bob.ui);
  if (!ui.def.items.some(i => i.label === 'Bank A' && /707 m to the south-east/.test(i.description))) throw new Error(JSON.stringify(ui.def.items));
  await drop(bob);
  same(cash(bob), before, 'cash');
});

await test('thrown away: nothing to hand over', async () => {
  await take(bob);
  await s.run(`removeitem ${bob.id} parcel 3`);
  await until('none', () => parcels(bob) === 0);
  const before = cash(bob) + bob.data.money.bank, from = await deliver(bob, 'Bank A');
  await bob.told(/no parcel of this round/, from);
  same(cash(bob) + bob.data.money.bank, before, 'money');
  await drop(bob);
});

await test('the bank pays the deposit when the pockets can\'t, and gets the pay', async () => {
  await s.run(`setmoney ${bob.id} cash 59`);
  await s.run(`setmoney ${bob.id} bank 1000`);
  await take(bob);
  same([cash(bob), bob.data.money.bank], [59, 940], 'cash and bank');
  await deliver(bob, 'Garage C');
  await until('the pay', () => bob.data.money.bank === 940 + 50 + 20);
  await drop(bob);
  await s.run(`setmoney ${bob.id} bank 0`);
  bob.move(DEPOT);
  const from = bob.events.length;
  await use(bob); await bob.choose('^3 parcels');
  await bob.told(/can't afford the deposit/, from);
  same([cash(bob), parcels(bob), stops(bob).length], [59, 0, 0], 'afterwards');
  bob.say('/delivery'); await bob.told(/You have no round/, from);
});

await test('down, logged out, the resource and the core restarted: the round goes on', async () => {
  await s.run(`setmoney ${bob.id} cash 100`);
  await take(bob);
  bob.order({ do: 'died', weapon: '362c337e' });
  await until('bob down', () => bob.data.metadata.isDead);
  let from = bob.events.length;
  to(bob, 'Bank A'); await sleep(1500);
  if (bob.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('handed over lying down');
  bob.move([500, 0, 10]);
  await s.run(`revive ${bob.id}`);
  await until('bob up', () => !bob.data.metadata.isDead);
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await sleep(1100);
  from = bob.events.length;
  await bob.select();
  await bob.next('xel_delivery:stops', l => l[0].length === 3, 4000, from);
  await deliver(bob, 'Bank A');
  await until('the pay', () => cash(bob) === 40 + 50 + 20);
  from = bob.events.length;
  await s.run('restart xel_delivery', /xel_delivery/);
  await bob.next('xel_delivery:stops', l => l[0].length === 2, 5000, from);
  await sleep(1200);
  await deliver(bob, 'Shop B');
  await until('the pay', () => cash(bob) >= 110 + 60);
  same(parcels(bob), 1, 'parcels');
  const n = s.lines.length, had = cash(bob);
  await s.run('restart xel_core');
  await s.line(/XEL .* ready/, 10000, n);
  bob.data = null; bob.characters = null; from = bob.events.length;
  bob.emit('xel:hello:player', false);
  await bob.next('xel_delivery:stops', l => l[0].length === 1 && l[0][0].label === 'Garage C', 8000, from);
  await until('bob to go on', () => bob.data);
  await deliver(bob, 'Garage C');
  await bob.told(/That was the last one/, from);
  if (cash(bob) < had + 80) throw new Error('not paid: ' + cash(bob));
  const { get, close } = await s.disk();
  await sleep(500);
  const row = get(`SELECT metadata FROM xel_characters WHERE firstname = 'Bob'`);
  close();
  if (JSON.parse(row.metadata).xel_delivery) throw new Error('kept for ever');
});

await test('leaving in the middle of handing over', async () => {
  await take(bob);
  const before = cash(bob), from = bob.events.length;
  await sleep(2200);
  to(bob, 'Bank A');
  const b = await bar(bob, from);
  await sleep(1050);
  bob.emit('xel:ui:result', b.args[0], true);
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await sleep(1100);
  await bob.select();
  await until('the places', () => stops(bob).length >= 2);
  await sleep(300);
  // Either it was handed over and paid, or neither.
  const paid = cash(bob) === before + 70 && parcels(bob) === 2 && stops(bob).length === 2;
  const not = cash(bob) === before && parcels(bob) === 3 && stops(bob).length === 3;
  if (!paid && !not) throw new Error(JSON.stringify([before, cash(bob), parcels(bob), stops(bob).length]));
  bob.move([500, 500, 10]);
  await drop(bob);
});

await test('no room for the pay: the parcel stays with them', async () => {
  await take(bob);
  const max = Number(readFileSync(root + '/resources/xel_core/config/config.luau', 'utf8').match(/\bmax = (\d+)/)[1]);
  await s.run(`setmoney ${bob.id} cash ${max}`);
  await until('full', () => cash(bob) === max);
  const from = await deliver(bob, 'Bank A');
  await bob.told(/can't hold that much money/, from);
  await until('the parcel', () => parcels(bob) === 3);
  same([cash(bob), stops(bob).length], [max, 3], 'cash and places');
  await s.run(`setmoney ${bob.id} cash 100`);
  bob.move([500, 500, 10]);
  await drop(bob);
});

await test('too late, and rounds an hour', async () => {
  appendFileSync(s.dir + '/resources/xel_delivery/config.luau', '\nConfig.minutes, Config.perHour = 0.05, 1\n');
  await s.run('restart xel_delivery', /xel_delivery/);
  await sleep(1200);
  const from = bob.events.length;
  await take(bob);
  const before = cash(bob);
  await bob.told(/You took too long/, from);
  await until('nothing left', () => parcels(bob) === 0 && stops(bob).length === 0);
  same(cash(bob), before, 'cash');
  await use(bob);
  await bob.told(/enough for now/, from);
});

await test('rubbish from a player\'s game, and no script error', async () => {
  for (const junk of [null, -1, 'x', {}, [], true]) bob.emit('xel_delivery:hello', junk, junk);
  await sleep(400);
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
