/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Sales by a car dealer (xel_shops): to the nearest person by a bill at a price he sets, or to himself at the
// list price; and the ways round it. `node tests/dealer.test.mjs [part of a name]`
import { readFileSync } from 'node:fs';
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, usePlace } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_garage', 'xel_shops'],
  settings: { xel_shops: t => t + '\nConfig.dealership.sale.wait, Config.dealership.sale.pause, Config.pause = 3, 0, 0\n' },
  probe: `
go("t_place", function(w) return XEL.addPlace({ type = w[1], name = w[2], x = tonumber(w[3]), y = tonumber(w[4]), z = 10, data = w[5] and { garage = w[5] } or nil }) ~= nil end)
go("t_cars", function(w) local list = XEL.getPlayer(tonumber(w[1])):getVehicles() local out = {} for _, v in list do table.insert(out, v.label .. "@" .. v.garage) end return #out .. " " .. table.concat(out, ",") end)
go("t_states", function(w) local out = {} for _, v in XEL.getPlayer(tonumber(w[1])):getVehicles() do table.insert(out, v.state) end table.sort(out) return table.concat(out, ",") end)
go("t_spots", function(w) local n = 0 for _, p in XEL.getPlaces("vehiclespawn") or {} do if p.name == w[1] or p.name == w[1] .. "-2" then n += 1 end end return n end)
go("t_world", function(w) local out = {} for _, c in objects() do if c.zone == tonumber(w[1]) then local near = math.abs(c.pos.x - 20) < 3 and math.abs(c.pos.y - 900) < 3 table.insert(out, c.model .. "@" .. (near and "there" or "elsewhere") .. "/" .. tostring(car_locked(c.id))) end end return #out .. " " .. table.concat(out, " ") end)
go("t_zone", function(w) return player(tonumber(w[1])).zone end)
go("t_jail", function(w) return set_zone(tonumber(w[1]), 5) end)
go("t_offduty", function(w) return XEL.getPlayer(tonumber(w[1])):setDuty(false) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const company = async () => Number((await s.run('t_money cardealer', /t_money: (\d+)/))[1]);
const cars = async p => (await s.run(`t_cars ${p.id}`, /t_cars: (.*)/))[1];
const states = async p => (await s.run(`t_states ${p.id}`, /t_states: (.*)/))[1];
const money = p => [p.data.money.cash, p.data.money.bank];
const menu = (p, title) => until(`${p.name} to see ${title}`, () => p.ui.kind === 'menu' && new RegExp(title).test(p.ui.def.title) && p.ui);
// The dealership's catalogue, to the Emperor ($6,500).
const emperor = async (p, at) => {
  // A sale done, the catalogue is in front of them again: closed first.
  await sleep(300);
  if (p.ui.kind === 'menu') await p.shut();
  await usePlace(p, 'dealership', at);
  await p.choose('sedans'); await p.choose('^Emperor');
};
// The dealer sells the Emperor to the nearest person; what that person then has in front of them.
const offer = async (dealer, buyer, price) => {
  buyer.ui = {};
  await emperor(dealer);
  await dealer.choose(`^For ${buyer.data.firstname}`);
  await price();
  return until('the bill', () => buyer.ui.kind === 'menu' && /^Bill: /.test(buyer.ui.def.title) && buyer.ui);
};
const nothingFor = async (p, ms = 600) => { await sleep(ms); if (p.ui.kind === 'menu' && /^Bill/.test(p.ui.def.title)) throw new Error('a bill all the same'); };

await s.run('t_place garage central 50 0', /t_place: true/);
await s.run('t_place dealership north 0 2 central', /t_place: true/);
const dan = await play(s, 'dan', [0, 0, 10]), bea = await play(s, 'bea', [2, 0, 10]), tom = await play(s, 'tom', [200, 0, 10]);
await s.run(`setmoney ${bea.id} bank 100000`);
await until('her money', () => bea.data.money.bank === 100000);

await test('what is for sale: known models, each once, cheapest first, in a category with a name in each language', async () => {
  const read = f => readFileSync(new URL('../resources/' + f, import.meta.url), 'utf8');
  const known = new Set([...read('xel_core/config/vehicles.luau').matchAll(/model = "([0-9a-f]{16})"/g)].map(m => m[1]));
  const list = read('xel_shops/vehicles.luau'), text = read('xel_shops/config.luau'), seen = new Set();
  const parts = list.split(/\n\t\tid = "/).slice(1);
  if (parts.length < 9) throw new Error(`${parts.length} categories`);
  for (const part of parts) {
    const id = part.match(/^\w+/)[0], names = text.match(new RegExp(`\\n\\t\\t\\t${id} = "`, 'g')) ?? [];
    if (names.length < 2) throw new Error(`${id} has no name in each language`);
    let last = 0;
    for (const [, label, model, price] of part.matchAll(/label = "([^"]+)", model = "([^"]+)", price = (\d+)/g)) {
      if (!known.has(model) || seen.has(model) || Number(price) < last || Number(price) <= 0) throw new Error(`${id}: ${label} ${model} ${price}`);
      seen.add(model); last = Number(price);
    }
  }
  if (seen.size !== (list.match(/label = /g) ?? []).length || seen.size < 180) throw new Error(`${seen.size} vehicles read`);
});

await test('a customer at the counter: the list price, the share to the company, as before', async () => {
  await emperor(bea);
  const ui = await menu(bea, '^Emperor$');
  same(ui.def.subtitle, '$6,500', 'price');
  const before = await company();
  await bea.choose('Pay by bank');
  await bea.told(/The Emperor is yours/);
  same(money(bea), [1000, 93500], 'money');
  same(await company(), before + 650, 'the company');
  same(await cars(bea), '1 Emperor@central', 'her cars');
  await sleep(3500);
});

await test('a dealership without a spawn spot: the vehicle waits in the garage', async () => {
  same(await states(bea), 'stored', 'her car');
});

await test('a dealer off duty buys at the counter too', async () => {
  await s.run(`setjob ${dan.id} cardealer 0`, /cardealer/i);
  await s.run(`t_offduty ${dan.id}`, /t_offduty/);
  await emperor(dan);
  await menu(dan, '^Emperor$');
  await dan.shut();
  await s.run(`t_duty ${dan.id}`, /t_duty/);
  await until('on duty', () => dan.data.job.onDuty);
});

await test('a dealer sells to himself at the list price, and pays it', async () => {
  await s.run(`setmoney ${dan.id} bank 10000`);
  await until('his money', () => dan.data.money.bank === 10000);
  await emperor(dan);
  const ui = await menu(dan, '^Sell the Emperor');
  same(ui.def.items.map(i => i.label), ['For me', 'For Bea Dale'], 'the rows');
  const before = await company();
  await dan.choose('^For me'); await dan.choose('Pay by bank');
  await dan.told(/The Emperor is yours/);
  same(money(dan), [1000, 3500], 'money');
  same(await company(), before + 650, 'the company');
  same(await cars(dan), '1 Emperor@central', 'his cars');
  await sleep(3500);
});

await test('a bill to the nearest person: she sees the price, pays, owns the car; the company and the seller get theirs', async () => {
  const before = [await company(), dan.data.money.bank, bea.data.money.bank];
  const ui = await offer(dan, bea, () => dan.choose('^\\+20%'));
  same([ui.def.title, ui.def.subtitle], ['Bill: $7,800', 'Emperor. Dan Dale, Car dealer'], 'what she reads');
  same(ui.def.items.map(i => [i.label, i.disabled ?? false]), [['Pay in cash', true], ['Pay by bank', false], ['Refuse', false]], 'her choices');
  for (let i = 0; i < 4; i++) bea.emit('xel:ui:result', ui.id, 2); // pressed again and again: paid once
  await bea.told(/The Emperor is yours/);
  await dan.told(/Bea Dale paid \$7,800 for the Emperor\. For the company: \$1,950/);
  // The company gets the margin, $1,300, and its share of the list price, $650; the seller a fifth of that.
  await until('his share', () => dan.data.money.bank === before[1] + 390);
  same(bea.data.money.bank, before[2] - 7800, 'her bank');
  same(await company(), before[0] + 1950 - 390, 'the company');
  same(await cars(bea), '2 Emperor@central,Emperor@central', 'her cars');
  same(await cars(dan), '1 Emperor@central', 'his cars');
  await sleep(3500);
});

await test('another margin, or a price: the bill says it', async () => {
  let ui = await offer(dan, bea, async () => { await dan.choose('Another margin'); await dan.fill({ value: 15 }); });
  same(ui.def.title, 'Bill: $7,475', 'with 15%');
  await bea.choose('Refuse');
  ui = await offer(dan, bea, async () => { await dan.choose('Another price'); await dan.fill({ value: 9999 }); });
  same(ui.def.title, 'Bill: $9,999', 'a price');
  await bea.choose('Refuse');
});

await test('refused, or no answer: nothing is made and nobody pays', async () => {
  const before = [await company(), money(dan), money(bea), await cars(bea)];
  let from = dan.events.length;
  await offer(dan, bea, () => dan.choose('^List price'));
  await bea.choose('Refuse');
  await dan.told(/Bea Dale refuses the bill/, from);
  from = dan.events.length;
  await offer(dan, bea, () => dan.choose('^\\+10%'));
  await dan.told(/Bea Dale refuses the bill/, from, 6000);
  // A row she may not choose (too little cash), or one that isn't there.
  for (const index of [1, 9, 'bank', -1]) {
    const ui = await offer(dan, bea, () => dan.choose('^\\+10%'));
    from = dan.events.length;
    bea.ui = {}; bea.emit('xel:ui:result', ui.id, index);
    await dan.told(/refuses the bill/, from);
  }
  await sleep(300);
  same([await company(), money(dan), money(bea), await cars(bea)], before, 'after');
});

await test('the price is the server\'s: out of bounds, not a number, never below the list price', async () => {
  const before = [await company(), money(bea), await cars(bea)];
  for (const [row, value] of [['Another price', 6499], ['Another price', 13001], ['Another price', 7000.5], ['Another price', 'x'], ['Another price', -7000],
    ['Another margin', -10], ['Another margin', 101], ['Another margin', 2.5], ['Another margin', null]]) {
    bea.ui = {};
    await emperor(dan);
    await dan.choose(`^For Bea`);
    await dan.choose(row); await dan.fill({ value });
    // Back to the prices, and no bill.
    await menu(dan, '^Price of the Emperor');
    await nothingFor(bea, 200);
    await dan.shut();
  }
  // The highest one is allowed: twice the list price.
  const ui = await offer(dan, bea, async () => { await dan.choose('Another price'); await dan.fill({ value: 13000 }); });
  same(ui.def.title, 'Bill: $13,000', 'the highest');
  await bea.choose('Refuse');
  same([await company(), money(bea), await cars(bea)], before, 'after');
});

await test('she walks away, or he goes off duty, before she pays: the sale is off', async () => {
  const before = [await company(), money(bea), await cars(bea)];
  let ui = await offer(dan, bea, () => dan.choose('^List price'));
  bea.move([30, 0, 10]); await sleep(300);
  let from = dan.events.length;
  bea.emit('xel:ui:result', ui.id, 2);
  await dan.told(/The sale is off/, from);
  bea.move([2, 0, 10]); await sleep(300);
  ui = await offer(dan, bea, () => dan.choose('^List price'));
  await s.run(`t_offduty ${dan.id}`, /t_offduty/);
  from = dan.events.length;
  bea.emit('xel:ui:result', ui.id, 2);
  await dan.told(/The sale is off/, from);
  same([await company(), money(bea), await cars(bea)], before, 'after');
  await s.run(`t_duty ${dan.id}`, /t_duty/);
  await until('on duty', () => dan.data.job.onDuty);
});

await test('nobody near: only for himself', async () => {
  bea.move([20, 0, 10]); await sleep(300);
  await emperor(dan);
  const ui = await menu(dan, '^Sell the Emperor');
  same(ui.def.items.map(i => [i.label, i.disabled ?? false]), [['For me', false], ['For someone', true]], 'the rows');
  await dan.shut();
  bea.move([2, 0, 10]); await sleep(300);
});

await test('the job menu: Sell a vehicle, at a dealership only', async () => {
  const press = p => { p.ui = {}; p.emit('xel:jobmenu'); };
  await sleep(600);
  press(dan);
  await dan.choose('^Sell a vehicle');
  await dan.choose('sedans'); await dan.choose('^Emperor');
  await menu(dan, '^Sell the Emperor');
  await dan.shut();
  dan.move([100, 0, 10]); await sleep(300);
  await sleep(600);
  const from = dan.events.length;
  press(dan);
  await dan.choose('^Sell a vehicle');
  await dan.told(/Go to a dealership first/, from);
  dan.move([0, 0, 10]); await sleep(300);
  // Not for another job.
  await s.run(`setjob ${tom.id} mechanic 0`, /mechanic/i); await s.run(`t_duty ${tom.id}`, /t_duty/);
  await sleep(600);
  press(tom);
  await sleep(700);
  if (tom.ui.kind === 'menu' && tom.ui.def.items.some(i => /Sell a vehicle/.test(i.label))) throw new Error('a mechanic sells');
});

await test('with a spawn spot of its name, the vehicle stands there', async () => {
  await s.run('t_place vehiclespawn north 6 6', /t_place: true/);
  const before = (await states(tom)) || '';
  same(before, '', 'his cars before');
  await s.run(`setmoney ${tom.id} bank 100000`);
  await until('his money', () => tom.data.money.bank === 100000);
  tom.move([0, 0, 10]);
  await sleep(900);
  await emperor(tom);
  await tom.choose('Pay by bank');
  await tom.told(/The Emperor is yours/);
  same(await states(tom), 'out', 'his car');
});

await test('two spots by command: the second when the first is taken, the garage when both are', async () => {
  await s.run(`admin add ${dan.id}`, /admin/);
  await s.run('t_place dealership south 0 -600', /t_place: true/);
  await s.run('t_place dealership west -600 0', /t_place: true/);
  const put = async at => { dan.move(at); await sleep(900); dan.say('/place add vehiclespawn dealer'); await sleep(900); };
  // north's spot of the test above is at 6, 6; this is its second
  await put([30, 6, 10]);
  await put([40, 6, 10]); // a third one: refused
  same(Number((await s.run('t_spots north', /t_spots: (\d+)/))[1]), 2, 'spots of north');
  await put([0, -590, 10]);
  same(Number((await s.run('t_spots south', /t_spots: (\d+)/))[1]), 1, 'spots of south');
  dan.move([0, 0, 10]);
  const buy = async p => {
    await s.run(`setmoney ${p.id} bank 100000`);
    await until('money', () => p.data.money.bank === 100000);
    p.move([0, 0, 10]);
    await sleep(900);
    p.ui = {};
    await emperor(p);
    await p.choose('Pay by bank');
    await until('paid', () => p.data.money.bank === 93500);
    await sleep(3500);
  };
  const out = async p => (await states(p)).split(',').filter(x => x === 'out').length;
  // tom's car of the test above stands on the first spot
  const eve = await play(s, 'eve', [200, 50, 10]);
  const before = await out(bea);
  await buy(bea);
  same(await out(bea), before + 1, 'bea, on the second spot');
  await buy(eve);
  same(await states(eve), 'stored', 'eve, both spots taken');
});

await test('no spot of its own: one of a garage close by, and why when it goes to the garage', async () => {
  await s.run('t_place garage pier 300 0', /t_place: true/);
  await s.run('t_place dealership quay 320 0 pier', /t_place: true/);
  const fay = await play(s, 'fay', [320, 2, 10]), gus = await play(s, 'gus', [320, 3, 10]);
  for (const p of [fay, gus]) await s.run(`setmoney ${p.id} bank 100000`);
  const buy = async p => { await sleep(900); p.ui = {}; const from = p.events.length; await emperor(p, [320, 0]); await p.choose('Pay by bank'); await p.told(/The Emperor is yours/, from); return from; };
  // A garage far away numbered like the dealership: its spot isn't the dealership's.
  await s.run('t_place vehiclespawn quay 900 0', /t_place: true/);
  // A garage with no spot: the log names the dealership.
  const mark = s.lines.length;
  await buy(fay);
  same(await states(fay), 'stored', 'fay, no spot anywhere');
  await s.line(/dealership "quay": what is bought there goes to the garage/, 3000, mark);
  await s.run('t_place vehiclespawn pier 340 0', /t_place: true/);
  await s.run('t_place vehiclespawn pier-2 350 0', /t_place: true/);
  await buy(fay);
  same(await states(fay), 'out,stored', 'fay, on the spot of the garage');
  await buy(gus);
  same(await states(gus), 'out', 'gus, on its second spot');
  const hal = await play(s, 'hal', [320, 1, 10]);
  await s.run(`setmoney ${hal.id} bank 100000`);
  const from = await buy(hal);
  same(await states(hal), 'stored', 'hal, both taken');
  await hal.told(/Every parking spot here is taken/, from);
});

await test('the showroom: from the first list on, the vehicle of the row they are on; nothing of it stays', async () => {
  await s.run('t_place garage hall 50 900', /t_place: true/);
  await s.run('t_place dealership hall 0 900 hall', /t_place: true/);
  const gus = await play(s, 'ivy', [0, 900, 10]);
  await s.run(`setmoney ${gus.id} bank 100000`);
  await until('money', () => gus.data.money.bank === 100000);
  const world = async zone => (await s.run(`t_world ${zone}`, /t_world: (.*)/))[1];
  const zone = async p => Number((await s.run(`t_zone ${p.id}`, /t_zone: (\d+)/))[1]);
  const open = async () => { await sleep(300); if (gus.ui.kind === 'menu') await gus.shut(); await usePlace(gus, 'dealership', [0, 900]); };
  const row = label => gus.ui.def.items.findIndex(i => i.label === label);
  const on = i => gus.emit('xel:ui:at', gus.ui.id, i + 1);
  // No place for it: the list alone, as before.
  await open(); await gus.choose('sedans'); await menu(gus, 'sedans');
  if (gus.ui.def.tells) throw new Error('it asks for the row');
  await gus.choose('^Emperor'); await menu(gus, 'Emperor');
  same(await zone(gus), 0, 'no showroom, no world of their own');
  await s.run('t_place showroom hall 20 900', /t_place: true/);

  await open();
  const mine = 800000 + gus.id;
  const seen = async (what, not) => until(what, async () => { const w = await world(mine); const m = /^1 ([0-9a-f]{16})@there\/true$/.exec(w); return m && m[1] !== not && m[1]; });
  const first = await seen('a vehicle with the first list');
  same(await zone(gus), mine, 'their own world');
  same(Math.abs(gus.events.filter(e => e.name === 'xel_shops:showroom').at(-1).args[0].x - 20) < 3, true, 'the camera');
  on(1); const second = await seen('that of the next category', first);
  // Down the list fast: the last one asked, and one at a time. What isn't a row changes nothing.
  for (let i = 0; i < gus.ui.def.items.length; i += 1) on(i);
  on(1); await sleep(1500); same(await seen('the last one asked'), second, 'the last one asked');
  on('x');
  await sleep(500); same(await seen('the same'), second, 'after what is no row');
  await gus.choose('sedans'); await menu(gus, 'sedans');
  const sedan = await seen('the first sedan', second);
  const i = row('Emperor'); on(i); await seen('the Emperor', i ? sedan : undefined);
  // Chosen: how to pay, with it still in front of them. Back: the list, on its row.
  await gus.choose('^Emperor'); await menu(gus, 'Emperor');
  same(await zone(gus), mine, 'still there to pay');
  gus.emit('xel:ui:result', gus.ui.id, 'back'); await menu(gus, 'sedans'); same(gus.ui.def.at, i + 1, 'the row they were on');
  await gus.choose('^Emperor'); await menu(gus, 'Emperor'); await gus.choose('Pay by bank');
  await until('paid', () => gus.data.money.bank < 100000);
  await until('the papers', async () => /^1 /.test(await cars(gus)));
  const none = async what => until(what, async () => await zone(gus) === 0 && await world(mine) === '0 ');
  const leave = async () => { for (let n = 0; n < 4 && gus.ui.kind === 'menu'; n += 1) { await gus.shut(); await sleep(400); } };
  await leave(); await none('back among the others');
  same(gus.events.filter(e => e.name === 'xel_shops:showroom').at(-1).args.length, 0, 'the camera is theirs again');

  // Closed, walked off, sent elsewhere: the vehicle goes, and a zone that isn't ours is left alone.
  await open(); await seen('again'); await leave(); await none('closed');
  await open(); await seen('again'); gus.move([30, 900, 10]); await sleep(900); await gus.choose('sedans'); await none('walked off');
  gus.move([0, 900, 10]); await sleep(900);
  await open(); await seen('again'); await s.run(`t_jail ${gus.id}`, /t_jail: true/); await sleep(1500);
  same([await zone(gus), await world(mine)], [5, '0 '], 'sent elsewhere');
});

await test('no script error', async () => {
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
