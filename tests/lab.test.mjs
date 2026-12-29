/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_grow's chemistry and mixing: a batch cooked in steps, signs read right or wrong or let go, a mixer that adds and
// turns effects, identical products that stack, the buyer's price, and the ways round it. `node tests/lab.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, useItem, usePlace } from './cars.mjs';

// A coke batch of 12 seconds: steps at 2.4, 6 and 9.6 s, each open 3 s. A mix of 1 second.
const s = await boot({
  ours: ['xel_core', 'xel_grow'],
  // Room for all of it in the pockets: what they take and what goes into a bag is pockets.test.mjs.
  config: 'Config.inventory.slots, Config.inventory.maxWeight = 30, 30000',
  settings: {
    xel_grow: t => t + `
Config.tick, Config.pause = 1, 0
Config.recipes.coke.minutes = 0.2
Config.lab.window, Config.lab.ms = 0.05, 200
Config.stations.mixer.minutes = 1 / 60
Config.ms = { plant = 300, harvest = 300, pull = 300, place = 300, load = 300, collect = 300 }
`,
  },
  probe: `
go("t_things", function() return json.encode(call("xel_grow", "things")) end)
go("t_place", function(w) return XEL.addPlace({ type = w[1], name = w[2], x = tonumber(w[3]), y = tonumber(w[4]), z = 10 }) ~= nil end)
go("t_items", function(w)
	local p = XEL.getPlayer(tonumber(w[1]))
	local out = {}
	for _, item in p:getInventory().items do
		if item.name == w[2] then
			local m = item.metadata or {}
			table.insert(out, item.count .. "@" .. tostring(m.purity) .. "@" .. tostring(m.mix) .. "@" .. tostring(m.effects))
		end
	end
	return table.concat(out, "|")
end)
go("t_preview", function(w) local mix, value = call("xel_grow", "mixPreview", w[1], w[2] ~= "-" and w[2] or nil, w[3]) return tostring(mix) .. " " .. tostring(value) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const things = async () => Object.values(JSON.parse((await s.run('t_things', /t_things: (.*)/))[1]));
const items = async (p, name) => (await s.run(`t_items ${p.id} ${name}`, /t_items: (.*)/))[1];
const give = (p, name, n = 1) => s.run(`giveitem ${p.id} ${name} ${n}`, new RegExp(name.replace('_', '.'), 'i'));
const bar = async (p, from, label) => {
  const e = await p.next('xel:ui:progress', a => !label || a[1].label === label, 5000, from);
  await sleep(e.args[1].ms + 60);
  p.emit('xel:ui:result', e.args[0], true);
};
// The menu of the nearest object, through the prompt the server offers (the game's own when there are server props).
const press = async (p, t) => {
  p.ui = {};
  if (t?.prompt) p.emit('sixm:prop', t.prop);
  else {
    await until(`${p.name} to be offered a prompt`, () => p.events.filter(e => e.name === 'xel_grow:offer').at(-1)?.args[0]);
    p.emit('xel_grow:use');
  }
  return until(`${p.name} to see the menu`, () => p.ui.kind === 'menu' && p.ui);
};
const station = async (p, item, at) => {
  p.move(at); await sleep(150);
  await give(p, item);
  const from = p.events.length;
  await useItem(p, item);
  await bar(p, from);
  await p.told(/Set up/, from);
  return (await things()).find(t => t.owner === p.data.citizenid && Math.abs(t.x - at[0]) < 2 && Math.abs(t.y - at[1]) < 2);
};
const fresh = async t => (await things()).find(x => x.id === t.id);
// Starts a coke batch and goes through its three steps: `plan` says what to do at each, or null to let it go.
const cook = async (p, t, plan) => {
  await give(p, 'coca_paste', 2); await give(p, 'chem_solvent', 1);
  let from = p.events.length;
  await press(p, await fresh(t));
  await p.choose('Start a batch'); await p.choose('Cook Coke');
  await bar(p, from);
  await p.told(/It's going/, from);
  for (const [i, line] of plan.entries()) {
    await until('the next step', async () => { const x = await fresh(t); return x.batch.step === i + 1 && x.words === 'Tend the batch'; }, 6000);
    if (!line) { await until('it to pass', async () => (await fresh(t)).batch.step > i + 1, 6000); continue; }
    from = p.events.length;
    const ui = await press(p, await fresh(t));
    if (!/\n/.test(ui.def.subtitle)) throw new Error('no sign: ' + ui.def.subtitle);
    await p.choose(line);
    await bar(p, from);
    await p.told(/Purity \d+%/, from);
  }
  await until('ready', async () => (await fresh(t)).ready, 8000);
  from = p.events.length;
  await press(p, await fresh(t));
  await p.choose('^Take');
  await bar(p, from);
  await p.told(/You take 10 × Coke/, from);
};

const ann = await play(s, 'ann', [0, 0, 10]);
const bob = await play(s, 'bob', [50, 0, 10]);
let bench;

await test('effects: each additive turns some and adds its own, the same way each time', async () => {
  for (const [line, expect] of [
    ['weed - coffee', 'chatty+jittery 1.03'], // mellow turns chatty, then jittery comes
    ['coke - sugar_cubes', 'dreamy+giggly 1.52'], // sharp turns dreamy, giggly comes
    ['coke dreamy+giggly ginger', 'glowing+giggly+sharp 1.92'], // dreamy turns glowing, sharp comes back
    ['meth - honey', 'dreamy+drowsy 1.2'], // jittery turns dreamy, drowsy comes
    ['weed - charcoal', 'heavy+mellow 1.05'],
  ]) {
    const got = (await s.run(`t_preview ${line}`, /t_preview: (.*)/))[1];
    const [mix, value] = got.split(' ');
    same(`${mix.split('+').sort().join('+')} ${Math.round(Number(value) * 100) / 100}`, expect.split(' ')[0].split('+').sort().join('+') + ' ' + expect.split(' ')[1], line);
  }
});

await test('a batch cooked right: every sign read, 100 % purity', async () => {
  bench = await station(ann, 'lab_bench', [0, 0, 10]);
  same(bench.words, 'Use the bench', 'the words');
  await cook(ann, bench, ['Stir it', 'Turn the heat up', 'Filter it']);
  same(await items(ann, 'coke'), '10@100@sharp@Sharp', 'coke');
});

await test('the stove: its own words, and XEL\'s prompt and key instead of the game\'s on its small model', async () => {
  const stove = await station(ann, 'lab_stove', [10, 0, 10]);
  same(stove.words, 'Use the stove', 'the words');
  same(stove.prompt, false, 'the game\'s prompt on it');
  await until('ann to be offered the stove', () => ann.events.filter(e => e.name === 'xel_grow:offer').at(-1)?.args[0] === 'Use the stove');
  const ui = await press(ann, await fresh(stove));
  same(ui.def.title, 'Camping stove', 'the menu');
  if (!ui.def.items.some(i => i.label === 'Start a batch')) throw new Error('lines: ' + ui.def.items.map(i => i.label).join(' / '));
  await ann.shut();
  ann.move([0, 0, 10]); await sleep(300);
});

await test('a wrong line costs 20, a step let go 25', async () => {
  await cook(ann, bench, ['Let it cool', null, 'Filter it']);
  same((await items(ann, 'coke')).split('|').sort(), ['10@100@sharp@Sharp', '10@55@sharp@Sharp'], 'coke');
});

await test('a mixer: coke and sugar give dreamy and giggly; mixed twice the same, one stack', async () => {
  const mixer = await station(ann, 'lab_mixer', [5, 0, 10]);
  for (let round = 0; round < 2; round++) {
    await give(ann, 'sugar_cubes', 4);
    let from = ann.events.length;
    await press(ann, await fresh(mixer));
    await ann.choose('Mix something in');
    const list = await until('the products', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Mix what?' && ann.ui);
    const index = list.def.items.findIndex(i => i.description === 'Purity 100% · Sharp') + 1;
    ann.ui = {}; ann.emit('xel:ui:result', list.id, index);
    await ann.choose('Sugar cubes');
    await ann.fill({ count: 4 });
    await bar(ann, from);
    await ann.told(/Mixing/, from);
    await until('mixed', async () => (await fresh(mixer)).ready, 4000);
    from = ann.events.length;
    await press(ann, await fresh(mixer));
    await ann.choose('^Take');
    await bar(ann, from);
    await ann.told(/You take 4 × Coke/, from);
  }
  const coke = (await items(ann, 'coke')).split('|');
  if (!coke.includes('8@100@dreamy+giggly@Dreamy, Giggly')) throw new Error('coke: ' + coke.join(' '));
});

await test('the buyer pays for effects and purity', async () => {
  await s.run('t_place grow_buyer docks 200 0', /t_place: true/);
  ann.move([200, 0, 10]);
  await usePlace(ann, 'grow_buyer');
  const ui = await until('the buyer', () => ann.ui.kind === 'menu' && ann.ui);
  const row = ui.def.items.find(i => /^8 × Coke/.test(i.label));
  // 90 × 1.52 for one at 100 %, a percent less for each one sold.
  let expect = 0;
  for (let i = 0; i < 8; i++) expect += 90 * 1.52 * (100 - i) / 100;
  same(row.right, '$' + Math.floor(expect + 0.001).toLocaleString('en-US'), 'the price');
  if (!/Dreamy, Giggly/.test(row.description)) throw new Error('row: ' + row.description);
  await ann.shut();
  ann.move([0, 0, 10]);
});

await test('a product and what goes into it, both in the bag: mixed from there', async () => {
  await give(ann, 'duffelbag'); await give(ann, 'sugar_cubes', 4);
  ann.emit('xel:inv:close'); ann.inventory = null; await sleep(350); ann.emit('xel:inv:open');
  const away = async (name, purity) => {
    const it = await until(name + ' and the bag', () => ann.inventory?.other && ann.inventory.player.items.find(i => i.name === name && (!purity || i.metadata?.purity === purity)));
    ann.emit('xel:inv:move', 'player', it.slot, 'other', 0, it.count);
    await until(name + ' in the bag', () => Object.values(ann.inventory.other.items).some(i => i.name === name) && !ann.inventory.player.items.some(i => i.slot === it.slot));
  };
  await away('coke', 55); await away('sugar_cubes');
  ann.emit('xel:inv:close');
  const mixer = (await things()).find(t => t.type === 'mixer');
  ann.move([5, 0, 10]); await sleep(500);
  const from = ann.events.length, had = ann.data.items.coke;
  await press(ann, await fresh(mixer));
  await ann.choose('Mix something in');
  const list = await until('the products', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Mix what?' && ann.ui);
  ann.ui = {}; ann.emit('xel:ui:result', list.id, list.def.items.findIndex(i => /^Purity 55%/.test(i.description)) + 1);
  await ann.choose('Sugar cubes');
  await ann.fill({ count: 4 });
  await bar(ann, from);
  await ann.told(/Mixing/, from);
  await until('gone from the bag', () => ann.data.items.coke === had - 4 && !ann.data.items.sugar_cubes);
  same((await fresh(mixer)).batch.purity, 55, 'what is mixed');
  ann.move([0, 0, 10]);
});

await test('ways round it: someone else\'s batch, a batch without its items, a line that wasn\'t offered', async () => {
  bench ??= await station(ann, 'lab_bench', [0, 0, 10]);
  // Without the items: the line is there but can't be chosen, and a forged choice does nothing.
  ann.move([0, 0.5, 10]); await sleep(300);
  let ui = await press(ann, await fresh(bench));
  await ann.choose('Start a batch');
  ui = await until('recipes', () => ann.ui.kind === 'menu' && /Cook/.test(ann.ui.def.items[0].label) && ann.ui);
  same(ui.def.items[0].disabled, true, 'without items');
  ann.emit('xel:ui:result', ui.id, 1);
  await sleep(600);
  same((await fresh(bench)).batch, undefined, 'a batch');
  // Bob at Ann's bench: no line to start, to tend or to pack it up; a forged one does nothing.
  await give(ann, 'coca_paste', 2); await give(ann, 'chem_solvent', 1);
  let from = ann.events.length;
  await press(ann, await fresh(bench));
  await ann.choose('Start a batch'); await ann.choose('Cook Coke');
  await bar(ann, from);
  await until('a step', async () => (await fresh(bench)).words === 'Tend the batch', 6000);
  bob.move([0, -0.5, 10]); await sleep(300);
  ui = await press(bob, await fresh(bench));
  same(Object.values(ui.def.items).map(i => i.label), [], 'bob\'s lines');
  bob.emit('xel:ui:result', ui.id, 1);
  await sleep(500);
  same((await fresh(bench)).words, 'Tend the batch', 'the step is still there');
  bob.move([50, 0, 10]);
});

await s.remove();
finish();
