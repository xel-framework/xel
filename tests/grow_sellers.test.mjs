/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Who sells what xel_grow needs: a purchase at each seller, the refusals, the stores of xel_shops, the set /place puts
// down, and configs from before, merged, emptied or wrong. `node tests/grow_sellers.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, usePlace, close } from './cars.mjs';

const probe = `
go("t_place", function(w) return XEL.addPlace({ type = w[1], name = w[2], x = tonumber(w[3]), y = tonumber(w[4]), z = 10 }) ~= nil end)
go("t_items", function(w) return XEL.getPlayer(tonumber(w[1])):itemCount(w[2]) end)
go("t_add", function(w) local ok, why = XEL.getPlayer(tonumber(w[1])):addItem(w[2], tonumber(w[3])) return ok and "yes" or why end)
go("t_where", function(w)
	local out = { pockets = 0, bag = 0 }
	for _, item in XEL.getPlayer(tonumber(w[1])):getItems() do
		if item.name == w[2] then out[item.inBag and "bag" or "pockets"] += item.count end
	end
	return out.pockets .. "+" .. out.bag
end)
go("t_cash", function(w) return XEL.getPlayer(tonumber(w[1])):getMoney(w[2] or "cash") end)
go("t_broke", function(w) local p = XEL.getPlayer(tonumber(w[1])) return p:removeMoney("cash", p:getMoney("cash") - tonumber(w[2])) end)
go("t_hardware", function() return XEL.addPlace({ type = "shop", name = "tools", x = 1200, y = 0, z = 10, data = { stock = "hardware" } }) ~= nil end)
go("t_shelf", function(w) return json.encode(call("xel_grow", "shopLines", w[1])) end)
`;
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const count = async (s, p, name) => Number((await s.run(`t_items ${p.id} ${name}`, /t_items: (\d+)/))[1]);
const cash = async (s, p, account = 'cash') => Number((await s.run(`t_cash ${p.id} ${account}`, /t_cash: (\d+)/))[1]);
const place = (s, type, x) => s.run(`t_place ${type} ${type} ${x} 0`, /t_place: true/);
const menu = p => until(`${p.name} to see a list`, () => p.ui.kind === 'menu' && p.ui.def.items && p.ui);
const labels = ui => ui.def.items.map(i => i.label);
// Opens the seller at x, and says what it has.
const look = async (p, type, x) => {
  p.move([x, 0, 10]); await sleep(300);
  await usePlace(p, type, [x, 0]);
  return labels(await menu(p));
};
const buy = async (p, type, x, item, n) => {
  await sleep(1100); // the pause between two purchases
  await look(p, type, x);
  const from = p.events.length;
  await p.choose(item);
  await p.fill({ count: n });
  return from;
};

const SELLERS = {
  grow_garden: ['Plant pot', 'Water jug', 'Fertiliser'],
  grow_seeds: ['Cannabis seed'],
  grow_hardware: ['Drying table', 'Chemistry bench', 'Camping stove', 'Mixer'],
  grow_chemist: ['Coca paste', 'Solvent', 'Base powder', 'Catalyst', 'Binder'],
};

{
  const s = await boot({ ours: ['xel_core', 'xel_shops', 'xel_grow'], probe, config: 'Config.start.money = { cash = 5000, bank = 5000, dirty = 0 }\n' });
  const ann = await play(s, 'ann', [0, 0, 10]);
  const all = ['grow_garden', 'grow_seeds', 'grow_hardware', 'grow_chemist', 'grow_grocer', 'grow_supplier', 'lab_supplier'];
  const list = (await s.run('place', /Types: (.*)/))[1].split(', ');
  for (const [i, type] of all.entries()) await place(s, type, i * 100);
  await place(s, 'shop', 1000);
  await s.run(`t_add ${ann.id} duffelbag 1`, /t_add: yes/); // what she buys here doesn't fit six places
  await s.run('t_hardware', /t_hardware: true/);

  await test('each seller has its own list, someone standing there, and is on the map or not', async () => {
    const lists = {};
    for (const type of Object.keys(SELLERS)) { lists[type] = await look(ann, type, all.indexOf(type) * 100); await close(ann); }
    same(lists, SELLERS, 'lists');
    const seen = type => ann.places.find(p => p.type === type);
    same(all.map(t => [t, !!seen(t).blip, !!seen(t).ped]), [['grow_garden', true, true], ['grow_seeds', false, true], ['grow_hardware', true, true],
      ['grow_chemist', false, true], ['grow_grocer', true, true], ['grow_supplier', true, false], ['lab_supplier', false, false]], 'map and person');
  });

  await test('a purchase at each: the items, and the price in cash', async () => {
    for (const [type, item, name, n, price] of [['grow_garden', 'Plant pot', 'grow_pot', 2, 30], ['grow_seeds', 'Cannabis seed', 'weed_seed', 3, 120],
      ['grow_hardware', 'Drying table', 'grow_rack', 1, 450], ['grow_chemist', 'Solvent', 'chem_solvent', 1, 35], ['grow_grocer', 'Honey', 'honey', 2, 16]]) {
      const money = await cash(s, ann);
      const from = await buy(ann, type, all.indexOf(type) * 100, item, n);
      await ann.told(/Bought for/, from);
      same([await count(s, ann, name), money - await cash(s, ann)], [n, price], type);
    }
  });

  await test('the two old types: named to staff only while the server has some', async () => {
    const types = async () => (await s.run('place', /Types: (.*)/))[1].split(', ');
    const old = ['grow_supplier', 'lab_supplier'];
    same(old.filter(t => list.includes(t)), [], 'before there was one');
    const now = await types();
    same([...old, 'grow_garden'].filter(t => now.includes(t)), [...old, 'grow_garden'], 'with one of each');
  });

  await test('places from before the update sell all they did', async () => {
    same((await look(ann, 'grow_supplier', 500)).length, 5, 'the supplier'); await close(ann);
    same((await look(ann, 'lab_supplier', 600)).length, 16, 'the chemist'); await close(ann);
    await ann.told(/Bought for/, await buy(ann, 'lab_supplier', 600, 'Vanilla', 1));
    same(await count(s, ann, 'vanilla'), 1, 'vanilla');
  });

  await test('refused: no money, pockets full, walked away, a count that was not offered', async () => {
    const bob = await play(s, 'bob', [0, 0, 10]);
    await s.run(`t_broke ${bob.id} 700`, /t_broke: true/);
    let from = await buy(bob, 'grow_hardware', 200, 'Camping stove', 1);
    await bob.told(/Not bought: You don't have enough money/, from);
    same([await count(s, bob, 'lab_stove'), await cash(s, bob)], [0, 700], 'after the refusal');
    // Twenty jugs are 20 kg: with a bag, once.
    await s.run(`t_add ${bob.id} duffelbag 1`, /t_add: yes/);
    from = await buy(bob, 'grow_garden', 0, 'Water jug', 20);
    await bob.told(/Bought for/, from);
    from = await buy(bob, 'grow_garden', 0, 'Water jug', 20);
    await bob.told(/Not bought: .*(pockets|room|carry)/i, from);
    const had = await count(s, bob, 'grow_pot'), money = await cash(s, bob);
    await sleep(1100);
    await look(bob, 'grow_garden', 0);
    await bob.choose('Plant pot');
    await until('the form', () => bob.ui.kind === 'dialog');
    bob.move([60, 0, 10]); await sleep(400);
    from = bob.events.length;
    await bob.fill({ count: 1 });
    await bob.told(/You walked away/, from);
    for (const n of [0, -3, 1.5, 500]) {
      await sleep(1100);
      await look(bob, 'grow_garden', 0);
      await bob.choose('Plant pot');
      await bob.fill({ count: n });
      await sleep(300);
      bob.ui = {};
    }
    same([await count(s, bob, 'grow_pot'), await cash(s, bob)], [had, money], 'nothing changed');
    await bob.leave();
  });

  await test('full pockets: no bag, no sale and no money gone; with a bag it goes there, paid once', async () => {
    const eve = await play(s, 'eve', [0, 0, 10]);
    const where = async name => (await s.run(`t_where ${eve.id} ${name}`, /t_where: (\S+)/))[1];
    for (const name of ['rope', 'lockpick', 'radio', 'bandage', 'cola', 'burger']) await s.run(`t_add ${eve.id} ${name} 1`, /t_add: /);
    await s.run(`t_add ${eve.id} scrap 1`, /t_add: (no_room|too_heavy)/);
    const money = await cash(s, eve);
    for (const [type, x, item, name] of [['grow_garden', 0, 'Plant pot', 'grow_pot'], ['grow_seeds', 100, 'Cannabis seed', 'weed_seed'], ['grow_chemist', 300, 'Solvent', 'chem_solvent']]) {
      const from = await buy(eve, type, x, item, 1);
      await eve.told(/Not bought: .*(pockets|room|carry)/i, from);
      same([await where(name), await cash(s, eve)], ['0+0', money], type);
    }
    // The stores of xel_shops, the same way.
    await look(eve, 'shop', 1000); await eve.choose('Herbs and spices'); await until('the additives', () => eve.ui.kind === 'menu' && eve.ui.def.items.some(i => i.label === 'Honey'));
    let from = eve.events.length;
    await eve.choose('Honey'); await eve.choose('Pay in cash'); await eve.told(/pockets/i, from); eve.ui = {};
    same([await where('honey'), await cash(s, eve)], ['0+0', money], 'the store');
    await s.run(`t_add ${eve.id} duffelbag 1`, /t_add: yes/);
    await eve.told(/Bought for/, await buy(eve, 'grow_garden', 0, 'Plant pot', 2));
    same([await where('grow_pot'), money - await cash(s, eve)], ['0+2', 30], 'in the bag');
    await eve.leave();
  });

  await test('the stores have the additives while xel_grow runs, at the price of its list', async () => {
    const sorts = await look(ann, 'shop', 1000);
    if (!sorts.includes('Herbs and spices')) throw new Error('sorts: ' + sorts);
    await ann.choose('Herbs and spices');
    await until('the additives', () => ann.ui.kind === 'menu' && ann.ui.def.items.some(i => i.label === 'Honey'));
    same(ann.ui.def.items.length, 8, 'how many');
    const money = await cash(s, ann), had = await count(s, ann, 'honey');
    await ann.choose('Honey'); await ann.choose('Pay in cash');
    await until('the honey', async () => await count(s, ann, 'honey') === had + 1);
    same(money - await cash(s, ann), 8, 'price');
    ann.ui = {};
    await s.run('stop xel_grow'); await sleep(800);
    ann.move([1050, 0, 10]); await sleep(1500);
    const without = await look(ann, 'shop', 1000);
    if (without.includes('Herbs and spices')) throw new Error('still there: ' + without);
    await close(ann);
    await s.run('start xel_grow'); await sleep(1500);
    if (!(await look(ann, 'shop', 1000)).includes('Herbs and spices')) throw new Error('not back');
    await close(ann);
    // A config of xel_shops from before `brought` has them too; with none named, no.
    for (const [brought, there] of [['nil', true], ['{}', false], ['{ "xel_grow" }', true]]) {
      await s.change('xel_shops', t => t + `\nConfig.brought = ${brought}\n`);
      same((await look(ann, 'shop', 1000)).includes('Herbs and spices'), there, `brought = ${brought}`);
      await close(ann);
    }
  });

  await test('the hardware shops have the tables and benches, at the price of the seller', async () => {
    const got = await look(ann, 'shop', 1200);
    for (const label of ['Crowbar', ...SELLERS.grow_hardware]) if (!got.includes(label)) throw new Error(`no ${label} in: ${got}`);
    const money = await cash(s, ann);
    await ann.choose('Camping stove'); await ann.choose('Pay in cash');
    await until('the stove', async () => await count(s, ann, 'lab_stove') === 1);
    same(money - await cash(s, ann), 800, 'price');
    ann.ui = {};
  });

  await test('/place city growing: the whole set, someone at each; once; the ones staff removed come back alone', async () => {
    await until('its places again', () => ann.places.some(p => p.type === 'grow_garden'));
    const before = ann.places.length;
    await s.run('place city growing', /11 places put down \(growing\)/);
    await until('all of them', () => ann.places.length === before + 11);
    const put = ann.places.filter(p => /^grow_/.test(p.type) && p.y !== 0);
    const by = {};
    for (const p of put) { by[p.type] = (by[p.type] ?? 0) + 1; if (!p.ped) throw new Error('nobody at ' + p.type); }
    same([by.grow_garden, by.grow_hardware, by.grow_seeds, by.grow_chemist], [3, 3, 3, 2], 'of each');
    await s.run('place city growing', /\b0 places put down/);
    await s.run(`place remove ${put.find(p => p.type === 'grow_seeds').id}`);
    await s.run('place city growing', /\b1 places put down/);
    await s.run('place city growing remove', /\b11 places removed/);
    await until('those by hand to stay', () => ann.places.length === before);
  });

  // The rest changes the config of the same server; the places stay. The core forgets a type only when it starts again.
  const change = async fn => {
    await s.change('xel_grow', fn);
    Object.assign(ann, { places: [], data: null, characters: null, ui: {} });
    const from = s.lines.length;
    await s.run('restart xel_core');
    await s.line(/XEL .* ready/, 15000, from);
    await ann.hello();
    if (!ann.data) await ann.select(0);
    await until('the places', () => ann.places.some(p => p.type === 'shop'), 15000);
    await sleep(1500);
  };
  await test('a config from before the table: the old places sell at its prices, the new ones are not there', async () => {
    await change(t => t + `
Config.sellers = nil
for _, words in Config.text do
	for _, key in { "garden", "seeds", "seedsPrompt", "hardware", "grocer", "stores", "noMoney" } do words[key] = nil end
end
Config.supplier = { account = "bank", items = { { name = "weed_seed", price = 77 } } }
Config.chemist = { account = "cash", items = { { name = "honey", price = 9 } } }
`);
    await until('only the old types', () => ann.places.some(p => p.type === 'grow_supplier') && !ann.places.some(p => p.type === 'grow_garden'));
    const bank = await cash(s, ann, 'bank');
    await ann.told(/Bought for/, await buy(ann, 'grow_supplier', 500, 'Cannabis seed', 1));
    same(bank - await cash(s, ann, 'bank'), 77, 'price');
    same(await look(ann, 'lab_supplier', 600), ['Honey'], 'chemist'); await close(ann);
    same((await s.run('t_shelf general', /t_shelf: (.*)/))[1].length, 2, 'nothing for the stores');
    await s.run(`t_broke ${ann.id} 3`, /t_broke: true/);
    const from = await buy(ann, 'lab_supplier', 600, 'Honey', 1);
    await ann.told(/Not bought: That didn't work/, from); // it has no words for that
  });

  await test('the table and an old list together: the old list keeps its place', async () => {
    await s.change('xel_grow', t => t + `
Config.sellers = { grow_supplier = { label = "supplier", items = { { name = "weed_seed", price = 1 } } },
	grow_garden = { label = "Green Corner", items = { { name = "weed_seed", price = 5 }, { name = "coca_paste", price = 6 }, { name = "cola", price = 2 } } } }
`);
    await s.line(/Config.supplier counts for grow_supplier/);
    await until('the new garden', () => ann.places.some(p => p.type === 'grow_garden' && p.label === 'Green Corner'));
    const ui = await (async () => { ann.move([500, 0, 10]); await sleep(300); await usePlace(ann, 'grow_supplier'); return menu(ann); })();
    if (!/77/.test(ui.def.items[0].right)) throw new Error('price: ' + ui.def.items[0].right);
    await close(ann);
    same((await look(ann, 'grow_garden', 0)).length, 3, 'a merged seller, with an item of the core'); await close(ann);
  });

  await test('an empty table, and lines that make no sense: no error, only a line in the console', async () => {
    await change(t => t + 'Config.sellers, Config.supplier, Config.chemist = {}, nil, nil\n');
    await until('no seller left', () => !ann.places.some(p => /supplier|grow_/.test(p.type)));
    const from = s.lines.length;
    await s.change('xel_grow', t => t + `
Config.sellers = { grow_garden = { label = "garden", account = "gold", items = { { name = "grow_pot", price = "x" }, { name = "no_such_thing", price = 4 }, 7 } },
	grow_seeds = { items = {} }, grow_chemist = 5 }
`);
    await until('the garden again', () => ann.places.some(p => p.type === 'grow_garden'));
    const said = s.lines.slice(from).filter(l => /config: /.test(l)).join('\n');
    for (const re of [/no account is called "gold"/, /grow_garden: item 1 needs/, /grow_garden: item 3 needs/, /grow_chemist isn't a seller/]) if (!re.test(said)) throw new Error(`no ${re} in: ${said}`);
    ann.move([0, 0, 10]); await sleep(300);
    const at = ann.events.length;
    await usePlace(ann, 'grow_garden');
    await ann.told(/Nothing for sale/, at);
  });
  await test('no errors', async () => { if (s.errors().length) throw new Error(s.errors().join('\n')); });
  await s.remove();
}

await test('without xel_shops: another seller has the additives', async () => {
  const s = await boot({ ours: ['xel_core', 'xel_grow'], probe });
  try {
    const ann = await play(s, 'ann', [0, 0, 10]);
    await place(s, 'grow_grocer', 0);
    same((await look(ann, 'grow_grocer', 0)).length, 8, 'the grocer'); await close(ann);
    await ann.told(/Bought for/, await buy(ann, 'grow_grocer', 0, 'Chili', 1));
    if (s.errors().length) throw new Error(s.errors().join('\n'));
  } finally { await s.remove(); }
});
finish();
