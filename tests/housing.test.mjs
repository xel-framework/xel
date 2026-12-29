/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_housing: made by the staff, bought once, keys, doors, storage, inside, flats, a shop's till, sold, a restart; and lies.
// `node tests/housing.test.mjs`
import { appendFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { Server, test, finish, until, sleep } from './harness.mjs';

const PROBE = `
register_command("t_props", function() XEL.thread(function()
	local list = {}
	for _, p in Housing.all do table.insert(list, { id = p.id, name = p.name, owner = p.owner, keys = #p.keys, till = p.till, turn = p.turn, parent = p.parent, price = p.price, doors = #p.doors }) end
	table.sort(list, function(a, b) return a.id < b.id end)
	print("t_props: " .. json.encode(list))
end) end)
register_command("t_zone", function(_, w) local p = player(tonumber(w[1])) print("t_zone: " .. tostring(p and p.zone)) end)
register_command("t_world", function(_, w) set_zone(tonumber(w[1]), tonumber(w[2])) print("t_world: done") end)
register_command("t_sale", function(_, w) emit("xel:sale", { type = w[1], total = tonumber(w[2]), x = tonumber(w[3]), y = 0, z = 10 }) print("t_sale: done") end)
register_command("t_opens", function(_, w) print("t_opens: " .. tostring(call("xel_housing", "opens", w[1], tonumber(w[2])))) end)
register_command("t_door", function(_, w) Housing.all[tonumber(w[1])].doors = { tonumber(w[2]) } print("t_door: done") end)
local really, locked = call, {}
call = function(to, what, ...)
	if to == "xel_doors" and what == "setDoor" then
		table.insert(locked, tostring((...)) .. "=" .. tostring((select(2, ...))))
		return true
	end
	return really(to, what, ...)
end
register_command("t_locked", function() print("t_locked: [" .. table.concat(locked, " ") .. "]") table.clear(locked) end)
register_command("t_own", function(_, w) local p, who = Housing.all[tonumber(w[1])], tonumber(w[2]) XEL.thread(function() p.owner = who > 0 and XEL.getPlayer(who).citizenid or nil Housing.save(p) print("t_own: done") end) end)
register_command("t_cars", function(_, w) XEL.thread(function() print("t_cars: " .. json.encode(XEL.getPlayer(tonumber(w[1])):getVehicles())) end) end)
register_command("t_put", function(_, w) XEL.thread(function() print("t_put: " .. tostring(XEL.call("inventory.add", w[1], "water", 1))) end) end)
register_command("t_phone", function(_, w) XEL.thread(function() print("t_phone: " .. json.encode(Housing.phone(XEL.getPlayer(tonumber(w[1])), w[2]))) end) end)
register_command("t_paid", function(_, w) Housing.all[tonumber(w[1])].paid = tonumber(w[2]) print("t_paid: done") end)
register_command("t_inside", function(_, w) local p = Housing.all[tonumber(w[1])] p.points.inside = { x = tonumber(w[2]), y = 0, z = 10 } Housing.save(p) print("t_inside: done") end)
register_command("t_names", function() XEL.zones.names = function() return { "docks", "yard" } end print("t_names: done") end)
register_command("t_yard", function(_, w)
	local p = Housing.all[tonumber(w[1])]
	XEL.zones.named = function(name, o) return XEL.zones.sphere({ name = name, at = { x = 840, y = 0, z = 10 }, x = 840, y = 0, z = 10, radius = 15, onEnter = o and o.onEnter }) end
	p.zone = "yard" Housing.follow_zone(p) print("t_yard: done")
end)
register_command("t_clear", function(_, w) XEL.thread(function() print("t_clear: " .. tostring(XEL.call("inventory.clear", w[1]))) end) end)
`;
const s = new Server({ ours: ['xel_core', 'xel_housing'], config: 'Config.paycheck.minutes = 0' });
writeFileSync(join(s.dir, 'server.toml'), 'empty_world = true\n');
appendFileSync(join(s.dir, 'resources/xel_housing/staff.luau'), PROBE);
await s.start(); await s.line(/XEL .* ready/);

const same = (a, b, what) => { if (String(a) !== String(b)) throw new Error(`${what}: ${a} instead of ${b}`); };
const play = async (name, at) => {
  const p = await s.join(name, at); await p.hello(); await p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
  const take = p.take.bind(p); p.take = e => { take(e); if (e.name === 'xel_housing:near') p.near = Object.values(e.args[0]); if (e.name === 'xel_housing:signs') p.signs = Object.values(e.args[0]); if (e.name === 'xel_housing:marks') p.marks = Object.values(e.args[0]); };
  p.emit('xel_housing:hello'); return p;
};
const props = async () => JSON.parse((await s.run('t_props', /t_props: (.*)/))[1]);
const prop = async id => (await props()).find(p => p.id === id);
const zone = async p => Number((await s.run(`t_zone ${p.id}`, /t_zone: (\d+)/))[1]);
const answer = (p, value) => { const id = p.ui.id; p.ui = {}; p.emit('xel:ui:result', id, value); };
const menu = p => until(p.name + "'s menu", () => p.ui.kind === 'menu' && p.ui.def, 4000);
const form = p => until(p.name + "'s form", () => p.ui.kind === 'dialog' && p.ui.def, 4000);
const pick = async (p, label) => {
  const m = await menu(p), i = Object.values(m.items).findIndex(x => label.test(x.label));
  if (i < 0) throw new Error(`no line ${label} in ${JSON.stringify(m.items).slice(0, 500)}`);
  answer(p, i + 1);
};
const fill = async (p, values) => { await form(p); answer(p, values); };
const shut = async p => { for (let i = 0; i < 4 && p.ui.kind; i++) { answer(p, null); await sleep(250); } };
const press = async (p, id, point = 'entry') => { await shut(p); await sleep(450); const from = p.events.length; p.emit('xel_housing:use', id, point); return from; };
const text = p => (p.near ?? []).map(d => d.text).join('; ');
const make = async (p, kind, name, price) => { p.say('/property'); await pick(p, /Make one here/); await pick(p, kind); await fill(p, { name, price }); await menu(p); return (await props()).at(-1).id; };

const ann = await play('ann', [0, 0, 10]), bob = await play('bob', [0, 1, 10]), cat = await play('cat', [0, 1, 10]);
await s.run(`setgroup ${ann.id} admin`, /admin/);
for (const p of [bob, cat]) await s.run(`setmoney ${p.id} bank 500000`, /500/);
let house;

await test('/property: staff only', async () => {
  const from = bob.events.length; bob.say('/property'); await sleep(500);
  if (bob.ui.kind || bob.events.slice(from).some(e => e.name === 'xel:ui:menu')) throw new Error('opened');
});

await test('a house is made: everyone at its door may buy it, and sees it on the map', async () => {
  house = await make(ann, /^House/, 'Palm 1', 100000); await shut(ann);
  await until('the prompt', () => /Palm 1: for sale/.test(text(bob)), 4000);
  await until('the mark', () => bob.marks?.some(m => m.label === 'For sale: Palm 1'), 7000);
});

await test('two buyers at once: one gets it, the other keeps their money', async () => {
  await press(bob, house); await press(cat, house);
  await pick(bob, /^Buy/); await pick(cat, /^Buy/); await pick(bob, /bank/); await pick(cat, /bank/);
  await form(bob); await form(cat); answer(bob, {}); answer(cat, {});
  const p = await until('sold', async () => { const x = await prop(house); return x.owner && x; }, 4000); await sleep(800);
  const money = [bob.data.money.bank, cat.data.money.bank].sort((a, b) => a - b);
  same(money, '400000,500000', 'their money'); same(p.owner, (bob.data.money.bank === 400000 ? bob : cat).data.citizenid, 'the owner');
});

const owner = bob.data.money.bank === 400000 ? bob : cat, other = owner === bob ? cat : bob;

await test('only the owner has its storage; a lie about the point opens nothing', async () => {
  ann.move([5, 0, 10]); await sleep(400);
  ann.say('/property'); await pick(ann, /^Palm 1/); await pick(ann, /Put down here: Storage/); await menu(ann); await shut(ann);
  await press(owner, house, 'stash'); await sleep(400);
  if (owner.events.some(e => /inventory/.test(e.name) && JSON.stringify(e.args).includes('Palm 1'))) throw new Error('opened from the door');
  for (const p of [owner, other]) p.move([5, 0, 10]);
  await until('the prompt', () => /storage/.test(text(owner)), 4000); same(/storage/.test(text(other)), false, 'the other one is offered it');
  let from = await press(other, house, 'stash'); await sleep(500);
  if (JSON.stringify(other.events.slice(from).map(e => e.args)).includes('Palm 1')) throw new Error('a stranger opened it');
  from = await press(owner, house, 'stash');
  await until('open', () => JSON.stringify(owner.events.slice(from).map(e => e.args)).includes('Palm 1'), 4000);
  for (const p of [owner, other]) p.move([0, 1, 10]); await sleep(400);
});

await test('a key given and taken back', async () => {
  await press(owner, house); await pick(owner, /^Keys/); await pick(owner, /Give a key/);
  await other.told(/You have a key of Palm 1/).catch(() => ann.told(/You have a key of Palm 1/));
  same((await prop(house)).keys, 1, 'keys');
  await until('listed', async () => Object.values((await menu(owner)).items).length === 2, 3000);
  await pick(owner, /Dale/); await until('taken back', async () => (await prop(house)).keys === 0, 3000); await shut(owner);
});

await test('its doors open for the owner, not for others', async () => {
  await s.run(`t_door ${house} 7`, /t_door: done/);
  same((await s.run(`t_opens ${owner.data.citizenid} 7`, /t_opens: (\w+)/))[1], true, 'the owner');
  same((await s.run(`t_opens ${other.data.citizenid} 7`, /t_opens: (\w+)/))[1], false, 'another');
  same((await s.run(`t_opens ${owner.data.citizenid} 8`, /t_opens: (\w+)/))[1], false, 'another door');
});

await test('its inside: a world of its own, someone let in, and out again', async () => {
  ann.move([50, 0, 10]); await sleep(400); ann.say('/property'); await pick(ann, /^Palm 1/); await pick(ann, /Put down here: Inside/); await menu(ann); await shut(ann);
  await press(owner, house); await pick(owner, /^Go in/); await until('in', async () => await zone(owner) === 70000 + house, 4000);
  owner.move([50, 0, 10]); await until('the way out', () => /Go out/.test(text(owner)), 4000); same(await zone(other), 0, 'the other one');
  // Someone rings, and is let in.
  await press(other, house); await pick(other, /^Ring/); await form(owner); answer(owner, {}); await until('let in', async () => await zone(other) === 70000 + house, 4000);
  other.move([50, 0, 10]); await sleep(400); await press(other, house, 'inside'); await until('out', async () => await zone(other) === 0, 4000); other.move([0, 1, 10]);
  await press(owner, house, 'inside'); await until('out', async () => await zone(owner) === 0, 4000); owner.move([0, 1, 10]); await sleep(400);
});

await test('sold back: never with something left in it, and at half its price', async () => {
  const turn = (await prop(house)).turn, stash = `property:${house}:${turn}`; await s.run(`t_put ${stash}`, /t_put: (.*)/);
  let from = await press(owner, house); await pick(owner, /back to the city/); await owner.told(/Empty its storage/, from); await shut(owner);
  await s.run(`t_clear ${stash}`, /t_clear: true/);
  await press(owner, house); await pick(owner, /back to the city/); await form(owner); answer(owner, {});
  await until('paid', () => owner.data.money.bank === 450000, 4000); const p = await prop(house); same(p.owner, undefined, 'the owner'); same(p.turn, turn + 1, 'its storage changes');
});

await test('sold to a player: paid, its doors locked, those inside without a key put out, an empty wardrobe', async () => {
  const locked = async () => (await s.run('t_locked', /t_locked: \[(.*)\]/))[1];
  await press(owner, house); await pick(owner, /^Buy/); await pick(owner, /bank/); await form(owner); answer(owner, {}); await until('bought', async () => (await prop(house)).owner, 4000);
  await locked();
  ann.move([5, 0, 10]); await sleep(400); ann.say('/property'); await pick(ann, /^Palm 1/); await pick(ann, /Put down here: Wardrobe/); await menu(ann); await shut(ann);
  owner.move([5, 0, 10]); await until('the wardrobe', () => /wardrobe/.test(text(owner)), 4000);
  let from = await press(owner, house, 'wardrobe'); await until('open', () => JSON.stringify(owner.events.slice(from).map(e => e.args)).includes('Wardrobe: Palm 1'), 4000);
  const wardrobe = `property:${house}:${(await prop(house)).turn}:wardrobe`; await s.run(`t_put ${wardrobe}`, /t_put: (.*)/); owner.move([0, 1, 10]); await sleep(400);
  from = await press(owner, house); await pick(owner, /someone near/); await owner.told(/Empty its storage/, from); await shut(owner);
  await s.run(`t_clear ${wardrobe}`, /t_clear: true/);
  // Someone of theirs is inside when it is sold.
  const guest = ann; guest.move([0, 1, 10]); await sleep(400); await press(owner, house); await pick(owner, /^Go in/); await until('in', async () => await zone(owner) === 70000 + house, 4000);
  owner.move([50, 0, 10]); await press(guest, house); await pick(guest, /^Ring/); await form(owner); answer(owner, {}); await until('let in', async () => await zone(guest) === 70000 + house, 4000);
  guest.move([50, 0, 10]); await sleep(400); await press(owner, house, 'inside'); await until('out', async () => await zone(owner) === 0, 4000); owner.move([0, 1, 10]); await sleep(400);
  const before = [owner.data.money.bank, other.data.money.bank];
  await press(owner, house); await pick(owner, /someone near/); await fill(owner, { price: 1000 }); await form(other); answer(other, {});
  await until('theirs', async () => (await prop(house)).owner === other.data.citizenid, 4000); await sleep(500);
  same([owner.data.money.bank, other.data.money.bank], [before[0] + 1000, before[1] - 1000], 'their money'); same(await locked(), '7=true', 'its doors');
  await until('put out', async () => await zone(guest) === 0, 4000);
});

await test('taken by the staff: its owner is put out, its doors locked, the next one has another storage', async () => {
  const turn = (await prop(house)).turn; await press(other, house); await pick(other, /^Go in/); await until('in', async () => await zone(other) === 70000 + house, 4000); other.move([50, 0, 10]);
  ann.move([0, 1, 10]); await sleep(400); ann.say('/property'); await pick(ann, /^Palm 1/); await pick(ann, /^Owner/); await form(ann); answer(ann, {});
  await until('taken', async () => !(await prop(house)).owner, 4000); await until('put out', async () => await zone(other) === 0, 4000); await shut(ann);
  same((await prop(house)).turn, turn + 1, 'its storage'); same((await s.run('t_locked', /t_locked: \[(.*)\]/))[1], '7=true', 'its doors'); other.move([0, 1, 10]);
  // Back to its first owner, for what comes next.
  await sleep(400); ann.move([0, 0, 10]);
});

await test('its garage: a car comes out ahead of the one who asks, and goes back in; a weapon locker takes weapons only', async () => {
  const id = await make(ann, /^House/, 'Garage 1', 1000); await shut(ann);
  ann.say('/property'); await pick(ann, /^Garage 1/); await pick(ann, /Put down here: Garage/); await menu(ann); await pick(ann, /Put down here: Weapon locker/); await menu(ann); await shut(ann);
  const [x, y, z] = [0, 0, 10];
  await s.run(`t_own ${id} ${ann.id}`, /t_own: done/);
  await s.run(`givevehicle ${ann.id} tulip`, /tulip/i);
  ann.move([x, y, z]); await sleep(400);
  await press(ann, id, 'garage'); await pick(ann, /Tulip/i);
  const out = async () => JSON.parse((await s.run(`t_cars ${ann.id}`, /t_cars: (.*)/))[1]);
  await until('the car out', async () => (await out())[0]?.state === 'out', 5000);
  await press(ann, id, 'garage'); await pick(ann, /Put away: Tulip/i);
  await until('the car in', async () => (await out())[0]?.garage === `property-${id}`, 5000);
  let from = await press(ann, id, 'locker'); await until('the locker', () => JSON.stringify(ann.events.slice(from).map(e => e.args)).includes('Weapon locker: Garage 1'), 4000);
  await shut(ann); await s.run(`t_own ${id} 0`, /t_own: done/);
});

await test('a shop: its owner has a part of each sale, once', async () => {
  ann.move([200, 0, 10]); owner.move([200, 1, 10]); await sleep(400);
  const store = await make(ann, /^Convenience store/, 'Corner', 50000); await shut(ann);
  await s.run('t_sale shop 100 205', /t_sale: done/); same((await prop(store)).till, 0, 'nobody owns it');
  await press(owner, store); await pick(owner, /^Buy/); await pick(owner, /bank/); await form(owner); answer(owner, {}); await until('bought', async () => (await prop(store)).owner, 4000);
  for (const sale of ['shop 50 205', 'shop 2 205', 'shop 1 205', 'shop 3 205', 'shop 44 205', 'shop 100 900', 'clothing 100 205', 'shop -50 205']) await s.run(`t_sale ${sale}`, /t_sale: done/);
  same((await prop(store)).till, 25, 'its till');
  const cash = owner.data.money.cash; await press(owner, store); await pick(owner, /till/); await until('paid', () => owner.data.money.cash === cash + 25, 4000);
  await pick(owner, /till/); await owner.told(/till is empty/); same(owner.data.money.cash, cash + 25, 'paid twice'); await shut(owner);
});

await test('a building: flats bought one by one, each with its own storage and world', async () => {
  ann.move([400, 0, 10]); await sleep(400);
  const block = await make(ann, /^Building/, 'Tower', 30000); await pick(ann, /Add flats/); await fill(ann, { count: 3, price: 30000 }); await menu(ann);
  await pick(ann, /Put down here: Inside/); await menu(ann); await shut(ann);
  const flats = (await props()).filter(p => p.parent === block); same(flats.length, 3, 'flats');
  for (const [p, flat] of [[owner, 0], [other, 1]]) {
    p.move([400, 1, 10]); await sleep(400); await press(p, block); await pick(p, new RegExp(`Tower ${flat + 1}`)); await pick(p, /^Buy/); await pick(p, /bank/); await form(p); answer(p, {});
    await until('bought', async () => (await prop(flats[flat].id)).owner === p.data.citizenid, 4000);
    await press(p, block); await pick(p, new RegExp(`Tower ${flat + 1}`)); await pick(p, /^Go in/); await until('in', async () => await zone(p) === 70000 + flats[flat].id, 4000);
  }
  if (await zone(owner) === await zone(other)) throw new Error('the same world');
});

await test('from the world of a flat nothing outside can be used', async () => {
  ann.move([440, 0, 10]); await sleep(400); const extra = await make(ann, /^Hangar/, 'Hangar 9', 10); await shut(ann);
  const flat = (await props()).find(p => p.owner === owner.data.citizenid && p.parent);
  owner.move([440, 1, 10]); await sleep(1500); same(await zone(owner), 70000 + flat.id, 'still in the flat');
  await press(owner, extra); await sleep(400); if (owner.ui.kind) throw new Error('from another world');
  owner.move([600, 1, 10]);
  // 80 metres from its inside: they were taken away, and are in everyone's world again.
  await until('back', async () => await zone(owner) === 0, 4000);
});

await test('three at most, and nothing for someone who is down', async () => {
  const mine = async () => (await props()).filter(p => p.owner === owner.data.citizenid).length;
  const hangar = (await props()).find(p => p.name === 'Hangar 9').id;
  owner.move([440, 1, 10]); await until('its prompt', () => /Hangar/.test(text(owner)), 4000);
  owner.order({ do: 'died', weapon: '362c337e' }); await until('down', () => owner.data.metadata.isDead); await until('no prompt', () => !/Hangar/.test(text(owner)), 4000);
  await press(owner, hangar); await sleep(400); if (owner.ui.kind === 'menu') throw new Error('a menu while down');
  await s.run(`revive ${owner.id}`); await until('up', () => !owner.data.metadata.isDead); owner.move([440, 1, 10]); await sleep(500);
  same(await mine(), 2, 'before');
  await press(owner, hangar); await pick(owner, /^Buy/); await pick(owner, /bank/); await form(owner); answer(owner, {}); await until('bought', async () => await mine() === 3, 4000);
  await make(ann, /^Hangar/, 'Hangar 10', 10); await shut(ann); const last = (await props()).at(-1).id;
  const bank = owner.data.money.bank, from = await press(owner, last); await pick(owner, /^Buy/); await owner.told(/own 3 properties/, from); same(owner.data.money.bank, bank, 'paid');
});

await test('a private area: a stranger is told, its owner too and not each time, and those with a right to it are not', async () => {
  ann.move([800, 0, 10]); await sleep(400); const area = await make(ann, /^Private area/, 'The yard', 10); await shut(ann);
  let from = owner.events.length;
  await s.run(`t_yard ${area}`, /t_yard: done/);
  owner.move([840, 0, 10]); await sleep(1300);
  const told = (p, at) => p.events.slice(at).filter(e => e.name === 'xel:ui:notify').map(e => e.args[0].text).join('; ');
  if (/yard/.test(told(owner, from))) throw new Error('nobody owns it yet');
  await s.run(`t_own ${area} ${owner.id}`, /t_own: done/);
  owner.move([800, 0, 10]); await sleep(1300); owner.move([840, 0, 10]); await sleep(1300);
  if (/yard/.test(told(owner, from))) throw new Error('its owner is no stranger');
  from = owner.events.length; const at = ann.events.length;
  ann.move([840, 0, 10]); await until('told', () => /Private property: The yard/.test(told(ann, at)) && /Somebody is at The yard/.test(told(owner, from)), 4000);
  ann.move([800, 0, 10]); await sleep(1300); ann.move([840, 0, 10]); await until('told again', () => told(ann, at).match(/Private/g).length === 2, 4000);
  same(told(owner, from).match(/Somebody/g).length, 1, 'the owner, in five minutes');
  await s.run(`t_own ${area} 0`, /t_own: done/); ann.move([400, 0, 10]); owner.move([440, 1, 10]); await sleep(400);
});

await test('the phone: what is theirs, what is for sale, and the way to those only', async () => {
  const app = async (p, go = '') => JSON.parse((await s.run(`t_phone ${p.id} ${go}`, /t_phone: (.*)/))[1]);
  const all = await props(), mine = all.filter(p => p.owner === owner.data.citizenid), texts = a => Object.values(a.rows).map(r => r.text ?? r).join('; ');
  const a = await app(owner); for (const p of mine) if (!texts(a).includes(p.name)) throw new Error(`${p.name} isn't in ${texts(a)}`);
  if (!/For sale: Hangar 10/.test(texts(a)) || !new RegExp(`${mine.length} yours`).test(a.under)) throw new Error(JSON.stringify(a));
  if (!(await app(owner, mine[0].id)).route) throw new Error('no way to their own'); await sleep(600);
  if ((await app(other, mine.find(p => !p.parent).id)).route) throw new Error("the way to somebody else's"); await sleep(600);
  const r = (await app(owner, 'nearest')).route; same(Math.round(r.x), 440, 'the nearest for sale');
});

await test("a property's zone is chosen among those drawn", async () => {
  ann.move([440, 1, 10]); await sleep(400); ann.say('/property'); await pick(ann, /^Hangar 10/); const from = ann.events.length; await pick(ann, /^Zone/); await ann.told(/Draw a zone first/, from); await shut(ann);
  await s.run('t_names', /t_names: done/);
  ann.say('/property'); await pick(ann, /^Hangar 10/); await pick(ann, /^Zone/); await pick(ann, /^docks/); await menu(ann); await shut(ann);
  ann.say('/property'); await pick(ann, /^Hangar 10/); await pick(ann, /^Zone/); const m = await menu(ann);
  if (!/No zone.*docks.*Chosen/.test(Object.values(m.items).map(i => `${i.label} ${i.right ?? ''}`).join('; '))) throw new Error(JSON.stringify(m.items));
  await pick(ann, /^No zone/); await menu(ann); await shut(ann);
});

await test('leaving the game in there: back at the door the next time, in the world of everyone', async () => {
  const flat = (await props()).find(p => p.owner === other.data.citizenid && p.parent); same(await zone(other), 70000 + flat.id, 'in it');
  other.move([400, 0, 10]); await sleep(300); const key = other.key, name = other.name; await other.leave(); await sleep(600);
  const again = await s.join(name, [400, 0, 10], key); await again.hello(); if (!again.data) await again.select(0);
  await until('loaded', () => again.data?.citizenid, 6000); await sleep(1500);
  same(await zone(again), 0, 'their world');
});

await test('someone in a world of another script is left there', async () => {
  for (const world of [1003, 700001]) { await s.run(`t_world ${ann.id} ${world}`, /t_world: done/); await sleep(1600); same(await zone(ann), world, 'their world'); }
  await s.run(`t_world ${ann.id} 0`, /t_world: done/);
});

await test('sold between friends for a fortune: the city gives no more than half of its own price', async () => {
  ann.move([1200, 0, 10]); owner.move([1200, 1, 10]); await sleep(400);
  const id = await make(ann, /^House/, 'Friends', 1000); await shut(ann);
  await s.run(`t_own ${id} ${owner.id}`, /t_own: done/); await s.run(`t_paid ${id} 400000`, /t_paid: done/);
  const bank = owner.data.money.bank; await press(owner, id);
  const line = Object.values((await menu(owner)).items).find(i => /back to the city/.test(i.label)); same(line.right, '$500', 'what it says');
  await pick(owner, /back to the city/); await form(owner); answer(owner, {}); await until('sold', async () => !(await prop(id)).owner, 4000); await sleep(400);
  same(owner.data.money.bank, bank + 500, 'what it gives');
});

await test('an inside far away: they stay in it while their game gets there; removed with someone in it, they are at its door', async () => {
  const id = (await props()).find(p => p.name === 'Friends').id; await s.run(`t_own ${id} ${owner.id}`, /t_own: done/);
  ann.move([2500, 0, 10]); await sleep(400); await s.run(`t_inside ${id} 2500`, /t_inside: done/);
  await press(owner, id); await pick(owner, /^Go in/); await until('in', async () => await zone(owner) === 70000 + id, 4000);
  await sleep(3500); same(await zone(owner), 70000 + id, 'on the way'); owner.move([2500, 0, 10]); await until('the way out', () => /Go out/.test(text(owner)), 4000);
  // This script starts again: they are still in there, and can go out.
  await s.run('restart xel_housing', /xel_housing/); await sleep(3500); owner.emit('xel_housing:hello'); await until('the way out again', () => /Go out/.test(text(owner)), 5000); same(await zone(owner), 70000 + id, 'after a restart');
  ann.move([1200, 0, 10]); await sleep(400); ann.say('/property'); await pick(ann, /^Friends/); await pick(ann, /^Remove it/); await form(ann); answer(ann, {});
  await until('out', async () => await zone(owner) === 0, 4000); await shut(ann);
});

await test('a ready-made inside: chosen in a menu, each flat alone in it, its storage in there, and out by its real door', async () => {
  const reads = async (what, yes = true) => same(Object.values((await menu(ann)).items).some(x => what.test(x.label)), yes, `the line ${what}`);
  for (const p of [ann, owner]) p.move([1700, 0, 10]); await sleep(400);
  const id = await make(ann, /^Building/, 'Ready', 1000); await pick(ann, /Choose a ready-made inside/); await pick(ann, /^Motel room/); await menu(ann);
  await reads(/Inside: Motel room/); await reads(/Choose a ready-made inside/, false);
  await pick(ann, /^Add flats/); await fill(ann, { count: 2, price: 1000 }); await menu(ann); await shut(ann);
  const [one, two] = (await props()).filter(p => p.parent === id); await s.run(`t_own ${one.id} ${owner.id}`, /t_own: done/); await s.run(`t_own ${two.id} ${ann.id}`, /t_own: done/);
  const [x, y, z] = [-6793.2, 143.43, 15.32];
  for (const [who, flat] of [[owner, one], [ann, two]]) {
    await press(who, id); await pick(who, new RegExp(`^${flat.name}`)); await pick(who, /^Go in/);
    await until('in', async () => await zone(who) === 70000 + flat.id, 4000); who.move([x, y, z]); await until('the way out', () => /Go out/.test(text(who)), 4000);
  }
  // Its real door: only once they are there, and only for who is in one.
  owner.emit('xel_housing:out'); await until('out by the door', async () => await zone(owner) === 0, 4000); same(await zone(ann), 70000 + two.id, 'the other flat');
  owner.emit('xel_housing:out'); await sleep(300); same(await zone(owner), 0, 'someone who is in none');
  // Taken away: its storage goes with it, and who is in there is at the door.
  ann.say('/property'); await pick(ann, /^Ready/); await reads(/Storage: choose it to take it away/); await pick(ann, /^Inside: Motel room/); await menu(ann);
  await reads(/Storage: choose it to take it away/, false); await reads(/Choose a ready-made inside/); await reads(/Put down here: Inside/); await shut(ann);
  await until('put out', async () => await zone(ann) === 0, 4000);
});

await test('a key taken back while the storage is open: it closes', async () => {
  ann.move([1300, 0, 10]); owner.move([1300, 1, 10]); await sleep(400);
  const id = await make(ann, /^House/, 'Shared', 1000); await pick(ann, /Put down here: Storage/); await menu(ann); await shut(ann);
  await s.run(`t_own ${id} ${ann.id}`, /t_own: done/); await press(ann, id); await pick(ann, /^Keys/); await pick(ann, /Give a key/); await until('given', async () => (await prop(id)).keys === 1, 3000);
  const from = await press(owner, id, 'stash'); await until('open', () => owner.events.slice(from).some(e => e.name === 'xel:client:inventory' && e.args[0].open), 4000);
  await pick(ann, /Dale/); await until('closed', () => owner.events.slice(from).some(e => e.name === 'xel:client:inventory' && e.args[0].open === false), 4000); await shut(ann);
});

await test('a sign: it stands while it is for sale, one buys at it and no longer at the door', async () => {
  ann.move([1500, 0, 10]); owner.move([1500, 0, 10]); await sleep(400);
  const id = await make(ann, /^House/, 'Signed', 1000); await until('at the door', () => /Signed: for sale/.test(text(owner)), 4000);
  await pick(ann, /for sale sign here/); same(Object.values((await menu(ann)).items)[0].label, 'Small, on a post', 'the first proposed to a house');
  await pick(ann, /Small, on a post/); await until('the sign', () => owner.signs?.some(x => x.id === id), 4000); await shut(ann);
  const sign = owner.signs.find(x => x.id === id), far = Math.hypot(sign.x - 1500, sign.y); if (Math.abs(far - 1.5) > 0.1) throw new Error(`put down at ${far} m`);
  const points = () => (owner.near ?? []).filter(d => d.id === id).map(d => d.point).join(); await until('the point moved', () => points() === 'sign' && /Buy Signed \(\$1,000\)/.test(text(owner)), 4000);
  // From too far, nothing.
  owner.move([1520, 0, 10]); await sleep(400); await press(owner, id, 'sign'); await sleep(400); if (owner.ui.kind === 'menu') throw new Error('from 20 m');
  // Too near another one.
  await make(ann, /^House/, 'Beside', 1000); const from = ann.events.length; await pick(ann, /for sale sign here/); await pick(ann, /Small, on a post/); await ann.told(/Another sign is too close/, from); await pick(ann, /^Remove it/); await form(ann); answer(ann, {}); await shut(ann);
  for (const p of (await props()).filter(p => p.owner === owner.data.citizenid)) await s.run(`t_own ${p.id} 0`, /t_own: done/);
  owner.move([sign.x, sign.y, 10]); await sleep(400);
  const bank = owner.data.money.bank; await press(owner, id, 'sign'); await pick(owner, /bank/); await form(owner); answer(owner, {});
  await until('bought', async () => (await prop(id)).owner === owner.data.citizenid, 4000); await sleep(400); same(owner.data.money.bank, bank - 1000, 'paid');
  await until('the sign gone', () => !owner.signs.some(x => x.id === id) && points() === 'entry', 4000);
  await press(owner, id, 'sign'); await sleep(400); if (owner.ui.kind === 'menu') throw new Error('its sign still answers');
  await s.run(`t_own ${id} 0`, /t_own: done/); await until('back', () => owner.signs.some(x => x.id === id), 4000);
  ann.say('/property'); await pick(ann, /^Signed/); await pick(ann, /^For sale sign/); await menu(ann); await shut(ann); await until('taken away', () => !owner.signs.some(x => x.id === id) && points() === 'entry', 4000);
});

await test("a building's sign: the flats left, and gone with the last", async () => {
  ann.move([1700, 0, 10]); owner.move([1700, 0, 10]); await sleep(400);
  const block = await make(ann, /^Building/, 'Block', 100); await pick(ann, /for sale sign here/); same(Object.values((await menu(ann)).items)[0].label, 'Medium, low', 'the first proposed to a building'); await pick(ann, /Medium/); await menu(ann);
  if (owner.signs.some(x => x.id === block)) throw new Error('nothing is for sale in it yet');
  await pick(ann, /Add flats/); await fill(ann, { count: 2, price: 100 }); await menu(ann); await shut(ann); await until('the sign', () => owner.signs.some(x => x.id === block), 4000);
  const flats = (await props()).filter(p => p.parent === block); await s.run(`t_own ${flats[0].id} ${ann.id}`, /t_own: done/); await sleep(1200);
  await press(owner, block, 'sign'); const m = await menu(owner); same(Object.values(m.items).map(i => i.label).join(), 'Block 2', 'what it offers'); await shut(owner);
  await s.run(`t_own ${flats[1].id} ${ann.id}`, /t_own: done/); await until('gone', () => !owner.signs.some(x => x.id === block), 4000);
});

await test('a restart keeps everything', async () => {
  const before = JSON.stringify(await props()); await sleep(500); await s.run('restart xel_housing', /xel_housing/); await sleep(2500);
  same(JSON.stringify(await props()), before, 'the properties');
});

await test('nothing went wrong on the way', () => { if (s.errors().length) throw new Error(s.errors().join('\n')); });
await s.remove();
finish();
