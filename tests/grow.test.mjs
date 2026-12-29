/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_grow: a seed in a pot, water, feed, stages, a harvest, a drying table, the buyer; the police, thieves, a crash,
// and the ways round it. `node tests/grow.test.mjs [part of a name]`
// On a platform build with server props (prop.place, prop.set), the objects and the game's own prompt on them are tested
// too; on build 196 and older, XEL's prompt, which those servers use.
import { test, finish, until, sleep, quoted } from './harness.mjs';
import { boot, play, useItem, usePlace } from './cars.mjs';

// Ripe in 6 seconds with water, thirsty in 2 of them, dry in 4; a drying table that takes 2 seconds.
const options = {
  ours: ['xel_core', 'xel_grow'],
  // Room for all of it in the pockets: what they take and what goes into a bag is pockets.test.mjs.
  config: 'Config.inventory.slots, Config.inventory.maxWeight = 30, 30000',
  settings: {
    xel_grow: t => t + `
Config.tick, Config.pause = 1, 0
Config.perPlayer = { plants = 3, stations = 1 }
Config.area = { radius = 25, most = 5 }
local w = Config.plants.weed
w.minutes, w.water, w.feed, w.dry, w.heal, w.ripeHours = 0.1, 36000, 36000, 3600, 0, 1
Config.stations.rack.minutes = 2 / 60
Config.ms = { plant = 300, harvest = 300, pull = 300, place = 300, load = 300, collect = 300 }
Config.care.water.ms, Config.care.feed.ms, Config.police.ms = 300, 300, 300
`,
  },
  probe: `
go("t_things", function() return json.encode(call("xel_grow", "things")) end)
go("t_place", function(w) return XEL.addPlace({ type = w[1], name = w[2], x = tonumber(w[3]), y = tonumber(w[4]), z = 10 }) ~= nil end)
go("t_props", function() return type(prop) == "table" and type(prop.set) == "function" end)
go("t_give", function(w)
	local n = 0
	for i = 1, tonumber(w[5]) do
		-- A mark of its own keeps each stack apart from the others.
		if XEL.getPlayer(tonumber(w[1])):addItem(w[2], tonumber(w[3]), { purity = tonumber(w[4]), lot = i > 1 and i or nil }) then n += 1 end
	end
	return n
end)
go("t_take", function(w) return XEL.getPlayer(tonumber(w[1])):removeItem(w[2], tonumber(w[3])) end)
go("t_items", function(w)
	local p = XEL.getPlayer(tonumber(w[1]))
	local out = {}
	for _, item in p:getInventory().items do
		if item.name == w[2] then table.insert(out, item.count .. "@" .. tostring(item.metadata and item.metadata.purity)) end
	end
	return table.concat(out, ",")
end)
`,
};
const s = await boot(options);
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const things = async () => Object.values(JSON.parse((await s.run('t_things', /t_things: (.*)/))[1]));
const items = async (p, name) => (await s.run(`t_items ${p.id} ${name}`, /t_items: (.*)/))[1];
const native = (await s.run('t_props', /t_props: (\w+)/))[1] === 'true';
console.log(native ? 'server props: the game\'s own prompt' : 'no server props: XEL\'s prompt');
const give = (p, name, n = 1) => s.run(`giveitem ${p.id} ${name} ${n}`, new RegExp(name.replace('_', '.'), 'i'));
// Fills the bar that came after `from`.
const bar = async (p, from, label) => {
  const e = await p.next('xel:ui:progress', a => !label || a[1].label === label, 5000, from);
  await sleep(e.args[1].ms + 60);
  p.emit('xel:ui:result', e.args[0], true);
  return e;
};
// Presses the key at the nearest object: the game's own prompt where there is one, else XEL's.
const press = async (p, t) => {
  p.ui = {};
  if (native && t?.prop) p.emit('sixm:prop', t.prop);
  else {
    await sleep(450); // the server looks at who stands where every 400 ms
    await until(`${p.name} to be offered a prompt`, () => p.events.filter(e => e.name === 'xel_grow:offer').at(-1)?.args[0]);
    p.emit('xel_grow:use');
  }
  return until(`${p.name} to see the menu`, () => p.ui.kind === 'menu' && p.ui);
};
const plantAt = async (p, at) => {
  p.move(at); await sleep(150);
  await give(p, 'weed_seed'); await give(p, 'grow_pot');
  const from = p.events.length;
  await useItem(p, 'weed_seed');
  await bar(p, from, 'Planting');
  await p.told(/Planted/, from);
};
const mine = async p => (await things()).filter(t => t.owner === p.data.citizenid);

// Their game says how high the ground is where something is put down: `ground`, or nothing, as an older platform.
const grower = async (...who) => {
  const p = await play(...who), take = p.take.bind(p);
  p.take = e => { take(e); if (e.name === 'xel:ask:xel_grow') p.emit('xel:ui:result', e.args[0], true, p.ground ?? null); };
  return p;
};
const ann = await grower(s, 'ann', [0, 0, 10]);
const bob = await grower(s, 'bob', [50, 0, 10]);
const cop = await grower(s, 'cop', [100, 0, 10]);
await s.run(`setjob ${cop.id} police 2`, /police/i);
await s.run(`t_duty ${cop.id}`, /t_duty/);

await test('a seed and a pot: a plant in front of them, with what they used gone', async () => {
  await plantAt(ann, [0, 0, 10]);
  const [t] = await mine(ann);
  same([t.kind, t.type, Math.round(t.y * 10) / 10, Math.round(t.z * 100) / 100, t.pending], ['plant', 'weed', 0.7, 9.08, null], 'the plant');
  same([await items(ann, 'weed_seed'), await items(ann, 'grow_pot')], ['', ''], 'seed and pot');
  if (native) same([typeof t.prop, t.prompt], ['number', 'Water the plant'], 'its object and its prompt');
});

await test('on a slope it stands on the ground, as high as their game says, within reach', async () => {
  const eli = await grower(s, 'eli', [0, -600, 10]);
  const got = [];
  for (const [x, ground] of [[0, 9.55], [60, 30], [120, 'x']]) {
    eli.ground = ground;
    await plantAt(eli, [x, -600, 10]);
    got.push(Math.round((await mine(eli)).find(t => Math.abs(t.x - x) < 5).z * 100) / 100);
  }
  await eli.leave();
  same(got, [9.55, 9.08, 9.08], 'heights');
});

await test('no pot, no plant; and nothing closer than the spacing to another', async () => {
  ann.move([0, -5, 10]); await sleep(150);
  let from = ann.events.length;
  await give(ann, 'weed_seed');
  await useItem(ann, 'weed_seed');
  await ann.told(/You need: Plant pot/, from);
  await give(ann, 'grow_pot');
  from = ann.events.length;
  ann.move([0, 0.5, 10]); await sleep(150);
  await useItem(ann, 'weed_seed');
  await ann.told(/Too close/, from);
  same((await mine(ann)).length, 1, 'plants');
});

await test('dry, it doesn\'t grow; watered and fed, it grows through its stages', async () => {
  ann.move([0, 0, 10]);
  let [t] = await mine(ann);
  await sleep(1500);
  [t] = await mine(ann);
  same(t.growth, 0, 'growth without water');
  const models = new Set([t.model]);
  await give(ann, 'grow_water'); await give(ann, 'grow_fertiliser');
  for (const [row, told] of [['Water it', /Watered/], ['Feed it', /Fed/]]) {
    const from = ann.events.length;
    await press(ann, t);
    await ann.choose(row);
    await bar(ann, from);
    await ann.told(told, from);
  }
  [t] = await mine(ann);
  if (t.water < 50 || t.feed < 50) throw new Error(`water ${t.water}, feed ${t.feed}`);
  await until('ripe', async () => { [t] = await mine(ann); models.add(t.model); return t.ripe; }, 9000);
  same(models.size >= 3, true, `${models.size} models seen`);
  same(t.words, 'Harvest the plant', 'the words');
  if (native) await until('the prompt on it', async () => (await mine(ann))[0].prompt === 'Harvest the plant');
});

await test('a thief takes a ripe plant: the owner is told; the buds have a purity', async () => {
  const [t] = await mine(ann);
  bob.move([0.5, 0.5, 10]); await sleep(200);
  const from = bob.events.length, told = ann.events.length;
  const ui = await press(bob, t);
  same(ui.def.items.map(i => i.label), ['Harvest it'], 'what bob may do');
  await bob.choose('Harvest it');
  await bar(bob, from, 'Harvesting');
  await bob.told(/You harvest \d+ × Cannabis buds/, from);
  await ann.told(/Somebody harvested one of your plants/, told);
  same((await mine(ann)).length, 0, 'plants');
  const got = await items(bob, 'weed_bud');
  if (!/^\d+@\d+$/.test(got)) throw new Error('buds: ' + got);
  bob.move([50, 0, 10]);
});

await test('a drying table: buds laid out, weed of the same purity, the buyer pays by purity', async () => {
  const buds = await items(bob, 'weed_bud');
  const [count, purity] = buds.split('@').map(Number);
  await give(bob, 'grow_rack');
  let from = bob.events.length;
  await useItem(bob, 'grow_rack');
  await bar(bob, from);
  await bob.told(/Set up/, from);
  let [t] = await mine(bob);
  same([t.kind, t.words], ['station', 'Use the drying table'], 'the table');
  from = bob.events.length;
  await press(bob, t);
  await bob.choose('Lay out');
  await bob.fill({ count });
  await bar(bob, from);
  await bob.told(/Laid out/, from);
  same(await items(bob, 'weed_bud'), '', 'buds left');
  await until('dry', async () => ([t] = await mine(bob), t.ready), 5000);
  from = bob.events.length;
  await press(bob, t);
  await bob.choose('^Take');
  await bar(bob, from);
  await bob.told(new RegExp(`You take ${count * 2} × Weed`), from);
  same(await items(bob, 'weed'), `${count * 2}@${purity}`, 'weed');
  // The buyer: 30 for one at 100 %, a tenth more for its own effect (mellow), 30 % of it at 0 %, a little less for each one sold.
  await s.run(`t_place grow_buyer docks 200 0`, /t_place: true/);
  bob.move([200, 0, 10]);
  await usePlace(bob, 'grow_buyer');
  const ui = await until('the buyer', () => bob.ui.kind === 'menu' && bob.ui);
  const base = 30 * 1.1, share = (30 + 70 * purity / 100) / 100;
  let expect = 0;
  for (let i = 0; i < count * 2; i++) expect += base * share * Math.max(50, 100 - i) / 100;
  same(ui.def.items[0].right, '$' + Math.floor(expect + 0.001).toLocaleString('en-US'), 'the offer');
  const before = bob.data.money.dirty;
  await bob.choose('Sell everything');
  await bob.told(/Sold for/);
  same([await items(bob, 'weed'), bob.data.money.dirty - before], ['', Math.floor(expect + 0.001)], 'after the sale');
});

// Two ways round the prices and the purity that were open in 1.1.0.
await test('many small stacks bring what one big one does', async () => {
  const offer = async () => {
    await sleep(1100);
    bob.ui = {};
    await usePlace(bob, 'grow_buyer');
    const ui = await until('the buyer', () => bob.ui.kind === 'menu' && bob.ui);
    const sum = Number(ui.def.items[0].right.replace(/\D/g, ''));
    await bob.shut();
    return sum;
  };
  await s.run(`t_give ${bob.id} weed 40 80 1`, /t_give: 1/);
  const one = await offer();
  await s.run(`t_take ${bob.id} weed 40`, /t_take: true/);
  await s.run(`t_give ${bob.id} weed 4 80 10`, /t_give: 10/);
  const ten = await offer();
  if (one < 100 || Math.abs(one - ten) > 10) throw new Error(`one stack ${one}, ten stacks ${ten}`); // each stack is rounded down
  const before = bob.data.money.dirty;
  await sleep(1100); bob.ui = {};
  await usePlace(bob, 'grow_buyer');
  await bob.choose('Sell everything');
  await until('the money', () => Math.abs(bob.data.money.dirty - before - ten) <= 10); // the price comes back a little with time
  same(await items(bob, 'weed'), '', 'weed left');
});

await test('another stack put in the slot during the bar is not taken for the one picked', async () => {
  await s.run(`t_give ${bob.id} weed_bud 2 95 1`, /t_give: 1/);
  await s.run(`t_give ${bob.id} weed_bud 2 20 1`, /t_give: 1/);
  let [t] = await mine(bob);
  bob.move([t.x, t.y, t.z]); await sleep(300);
  bob.emit('xel:inv:open');
  const slots = await until('the pockets', () => { const l = bob.inventory?.player?.items.filter(i => i.name === 'weed_bud'); return l?.length === 2 && l; });
  const good = slots.find(i => i.metadata.purity === 95).slot, poor = slots.find(i => i.metadata.purity === 20).slot;
  let from = bob.events.length;
  await press(bob, t);
  await bob.choose('Lay out');
  await bob.choose('95');
  await bob.fill({ count: 2 });
  const e = await bob.next('xel:ui:progress', () => true, 5000, from);
  bob.emit('xel:inv:move', 'player', poor, 'player', good, 2); // the two change places
  await sleep(e.args[1].ms + 60);
  bob.emit('xel:ui:result', e.args[0], true);
  await sleep(1200);
  [t] = await mine(bob);
  if (t.batch) throw new Error('laid out: ' + JSON.stringify(t.batch));
  same((await items(bob, 'weed_bud')).split(',').sort(), ['2@20', '2@95'], 'the buds');
  bob.emit('xel:inv:close');
  await s.run(`t_take ${bob.id} weed_bud 4`, /t_take: true/);
});

await test('buds in the bag are laid out from there, and weed in it is sold', async () => {
  await give(bob, 'duffelbag');
  await s.run(`t_give ${bob.id} weed_bud 3 88 1`, /t_give: 1/);
  bob.emit('xel:inv:close'); bob.inventory = null; await sleep(350); bob.emit('xel:inv:open');
  const away = async (name, purity) => {
    const it = await until(name + ' and the bag', () => bob.inventory?.other && bob.inventory.player.items.find(i => i.name === name && (!purity || i.metadata?.purity === purity)));
    bob.emit('xel:inv:move', 'player', it.slot, 'other', 0, it.count);
    await until(name + ' in the bag', () => Object.values(bob.inventory.other.items).some(i => i.name === name) && !bob.inventory.player.items.some(i => i.slot === it.slot));
  };
  await away('weed_bud');
  let [t] = await mine(bob), from = bob.events.length;
  await press(bob, t);
  await bob.choose('Lay out');
  await bob.fill({ count: 3 });
  await bar(bob, from);
  await bob.told(/Laid out/, from);
  same(bob.data.items.weed_bud ?? 0, 0, 'buds left');
  await until('dry', async () => ([t] = await mine(bob), t.ready), 5000);
  from = bob.events.length;
  await press(bob, t);
  await bob.choose('^Take');
  await bar(bob, from);
  await until('the weed', () => bob.inventory?.player.items.some(i => i.name === 'weed'));
  await away('weed');
  bob.move([200, 0, 10]); await sleep(1100); bob.ui = {};
  const before = bob.data.money.dirty;
  await usePlace(bob, 'grow_buyer');
  await bob.choose('6 × Weed');
  await bob.told(/Sold for/, from);
  await until('sold', () => !bob.data.items.weed && bob.data.money.dirty > before);
  bob.emit('xel:inv:close');
  await s.run(`t_take ${bob.id} duffelbag 1`, /t_take: true/);
});

await test('the police seize a plant from their job menu, and keep a ripe one\'s buds', async () => {
  await plantAt(ann, [100, 3, 10]);
  let [t] = await mine(ann);
  await give(ann, 'grow_water');
  let from = ann.events.length;
  await press(ann, t); await ann.choose('Water it'); await bar(ann, from);
  await until('ripe', async () => ([t] = await mine(ann), t.ripe), 9000);
  cop.move([100, 3, 10]); await sleep(200);
  from = cop.events.length;
  const told = ann.events.length;
  cop.ui = {}; cop.emit('xel:jobmenu');
  await cop.choose('Seize a plant');
  await bar(cop, from, 'Seizing');
  await cop.told(/Seized\. \d+ × Cannabis buds as evidence/, from);
  await ann.told(/The police took/, told);
  same((await mine(ann)).length, 0, 'plants');
});

await test('a plant left dry dies, and anyone may clear it', async () => {
  await s.change('xel_grow', t => t + '\nConfig.plants.weed.dry = 90000\n');
  await plantAt(ann, [0, 20, 10]);
  let [t] = await mine(ann);
  await until('dead', async () => ([t] = await mine(ann), t.dead), 6000);
  same(t.words, 'Clear the dead plant', 'words');
  bob.move([0, 20.5, 10]); await sleep(200);
  const from = bob.events.length;
  await press(bob, t);
  await bob.choose('Pull it out');
  await bar(bob, from);
  await bob.told(/Gone/, from);
  same((await mine(ann)).length, 0, 'plants');
  await s.change('xel_grow', t => t.replace('Config.plants.weed.dry = 90000', ''));
  bob.move([50, 0, 10]);
});

await test('limits: three plants each, five in an area', async () => {
  for (let i = 0; i < 3; i++) await plantAt(ann, [300 + i * 3, 0, 10]);
  let from = ann.events.length;
  ann.move([320, 0, 10]); await sleep(150);
  await give(ann, 'weed_seed'); await give(ann, 'grow_pot');
  await useItem(ann, 'weed_seed');
  await ann.told(/You have 3 already/, from);
  for (let i = 0; i < 2; i++) await plantAt(bob, [300 + i * 3, 5, 10]);
  from = bob.events.length;
  bob.move([310, 5, 10]); await sleep(150);
  await give(bob, 'weed_seed'); await give(bob, 'grow_pot');
  await useItem(bob, 'weed_seed');
  await bob.told(/too many plants around here/, from);
});

await test('ways round it: from far away, a made-up object, someone else\'s menu, pressing twice', async () => {
  const [t] = await mine(ann);
  // Far away: no prompt, and a press does nothing.
  bob.move([0, -200, 10]); await sleep(600);
  bob.ui = {};
  bob.emit('xel_grow:use');
  if (t.prop) bob.emit('sixm:prop', t.prop);
  bob.emit('sixm:prop', 999999);
  await sleep(600);
  same(bob.ui.kind, undefined, 'a menu from afar');
  // Not his: no pulling out, and an index sent for a line he doesn't have does nothing.
  bob.move([t.x, t.y - 0.5, 10]); await sleep(300);
  const ui = await press(bob, t);
  same(ui.def.items.some(i => /Pull/.test(i.label)), false, 'pull for bob');
  bob.emit('xel:ui:result', ui.id, 5);
  await sleep(500);
  same((await things()).some(x => x.id === t.id), true, 'still there');
  // Two waterings at once: one item, one watering.
  await give(ann, 'grow_water');
  ann.move([t.x, t.y - 0.5, 10]); await sleep(300);
  const from = ann.events.length;
  const menu = await press(ann, t);
  const row = menu.def.items.findIndex(i => i.label === 'Water it') + 1;
  for (let i = 0; i < 3; i++) ann.emit('xel:ui:result', menu.id, row);
  await bar(ann, from);
  await ann.told(/Watered/, from);
  await sleep(500);
  same(ann.events.slice(from).filter(e => e.name === 'xel:ui:progress').length, 1, 'bars');
});

await test('a crash: plants come back where they were; a harvest marked but not finished is settled by its receipt', async () => {
  for (let i = (await mine(ann)).length; i < 2; i++) await plantAt(ann, [400 + i * 3, 0, 10]);
  const before = await mine(ann);
  await s.crash();
  // As if the server died in the middle of two harvests: one whose items had come, one whose hadn't.
  const db = await s.disk('xel_grow');
  const rows = db.all('SELECT id, data FROM xel_grow');
  const mark = (row, op) => { const d = JSON.parse(row.data); d.claim = { op, by: ann.data.citizenid, at: 0, after: { delete: true } }; db.run(`UPDATE xel_grow SET data = ${quoted(JSON.stringify(d))} WHERE id = ${Number(row.id)}`); };
  const mineRows = rows.filter(r => JSON.parse(r.data).owner === ann.data.citizenid);
  mark(mineRows[0], 'done-op');
  mark(mineRows[1], 'lost-op');
  db.close();
  const core = await s.disk();
  const c = core.get(`SELECT metadata FROM xel_characters WHERE citizenid = ${quoted(ann.data.citizenid)}`);
  const meta = JSON.parse(c.metadata); meta.xel_grow = { ops: ['done-op'] };
  core.run(`UPDATE xel_characters SET metadata = ${quoted(JSON.stringify(meta))} WHERE citizenid = ${quoted(ann.data.citizenid)}`);
  core.close();
  await s.start(); await s.line(/XEL .* ready/);
  await until('settled', async () => {
    const now = await things();
    return !now.some(t => t.claim) && now.filter(t => t.owner === ann.data.citizenid).length === before.length - 1;
  }, 10000);
  const now = (await things()).filter(t => t.owner === ann.data.citizenid);
  same(now.some(t => t.id === mineRows[0].id), false, 'the one with its receipt is done');
  same(now.some(t => t.id === mineRows[1].id), true, 'the one without is back');
  same(now.map(t => [t.x, t.y]), before.filter(t => t.id !== mineRows[0].id).map(t => [t.x, t.y]), 'where they are');
});

await test('the time the server is off doesn\'t count: nothing grows or dries out meanwhile', async () => {
  const cal = await grower(s, 'cal', [600, 0, 10]);
  await plantAt(cal, [600, 0, 10]);
  let t = (await mine(cal)).find(x => x.x === 600);
  await give(cal, 'grow_water');
  const from = cal.events.length;
  await press(cal, t); await cal.choose('Water it'); await bar(cal, from);
  const before = (await mine(cal)).find(x => x.x === 600);
  await s.run('stop xel_grow', /xel_grow.*stopped/i);
  await s.crash();
  await sleep(5000);
  await s.start(); await s.line(/XEL .* ready/);
  await until('xel_grow', async () => (await mine(cal)).some(x => x.x === 600), 8000);
  t = (await mine(cal)).find(x => x.x === 600);
  // Five seconds off would have grown it most of the way, and dried it out.
  if (t.growth > before.growth + 0.3 || t.water < before.water - 30) throw new Error(`before ${before.growth} ${before.water}, after ${t.growth} ${t.water}`);
});

await test('Config.interaction = "menus": no prompt of the game on the objects, XEL\'s instead', async () => {
  const m = await boot({ ...options, config: 'Config.interaction = "menus"\n' });
  try {
    const dan = await play(m, 'dan', [0, 0, 10]);
    await m.run(`giveitem ${dan.id} weed_seed 1`, /seed/i); await m.run(`giveitem ${dan.id} grow_pot 1`, /pot/i);
    const from = dan.events.length;
    await useItem(dan, 'weed_seed');
    await bar(dan, from, 'Planting');
    await dan.told(/Planted/, from);
    await dan.next('xel_grow:offer', a => a[0] === 'Water the plant', 5000, from);
    const [t] = Object.values(JSON.parse((await m.run('t_things', /t_things: (.*)/))[1]));
    same(t.prompt, false, 'the game\'s prompt on it');
    if (native) same(typeof t.prop, 'number', 'its object');
    dan.ui = {}; dan.emit('xel_grow:use');
    await until('the menu', () => dan.ui.kind === 'menu' && dan.ui.def.title === 'Cannabis plant');
    await dan.shut();
    // The actions menu too, for everyone: the same menu of the object.
    dan.ui = {}; dan.emit('xel:actions');
    await dan.choose('The plant or station here');
    await until('the menu from F5', () => dan.ui.kind === 'menu' && dan.ui.def.title === 'Cannabis plant');
  } finally { await m.remove(); }
});

if (s.errors().length) console.log(s.errors().join('\n'));
await s.remove();
finish();
