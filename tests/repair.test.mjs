/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_repair: kits, and the workshop. `node tests/repair.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, own, out, sit, getOut, useItem, bar, usePlace, close } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_repair'],
  settings: { xel_repair: t => t.replace('ms = 15000', 'ms = 600').replace('ms = 10000', 'ms = 700').replace('ms = 20000', 'ms = 600').replace('pause = 20', 'pause = 1').replace('wait = 45', 'wait = 5') },
  // More kits than the pockets take: this suite is not about them.
  config: 'Config.paycheck.minutes = 0\nConfig.inventory.slots, Config.inventory.maxWeight = 30, 30000',
  probe: 'XEL.on("ready", function() XEL.addPlace({ type = "repair_shop", name = "east", label = "East workshop", x = 0, y = 0, z = 10 }) end)\n',
});
// Their game: what it answers to each order, and how often it repaired.
const game = p => {
  p.says = { look: 'ok', repair: 'ok' }; p.repairs = 0;
  const take = p.take.bind(p);
  p.take = e => {
    take(e);
    if (e.name !== 'xel:ask:xel_repair') return;
    const [id, { name, data }] = e.args;
    // On foot: what is broken on the vehicle the server names, then its repair.
    if (name === 'lookBeside') return p.emit('xel:ui:result', id, true, ...(p.beside?.[data] ?? ['noCar']));
    if (name === 'beside') {
      if ((p.outside ?? 'ok') === 'ok') p.repaired = data;
      return p.emit('xel:ui:result', id, true, p.outside ?? 'ok');
    }
    const said = p.says[data];
    if (data === 'repair' && said === 'ok') p.repairs++;
    if (said !== undefined) p.emit('xel:ui:result', id, true, said, p.body, p.parts);
  };
  return p;
};
const bob = game(await play(s, 'bob', [0, 0, 10])), meg = game(await play(s, 'meg', [5, 0, 10])), max = await play(s, 'max', [6, 0, 10]);
const car = await own(s, bob);
await out(s, bob, car);
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const total = p => p.data.money.cash + p.data.money.bank;
const balance = async () => Number((await s.run('t_money mechanic', /t_money: (\d+)/))[1]);
const kits = () => bob.data.items.repairkit ?? 0;
const visit = async () => { await sleep(1050); const from = bob.events.length; await usePlace(bob, 'repair_shop'); return from; };

await test('a kit: only at the wheel, and only if something is broken', async () => {
  await s.run(`giveitem ${bob.id} repairkit 3`, /repairkit/);
  sit(bob, car, 0); await sleep(200);
  let from = bob.events.length;
  await useItem(bob, 'repairkit'); await bob.told(/at the wheel/, from);
  sit(bob, car); await sleep(200);
  bob.says.look = 'whole'; from = bob.events.length;
  await useItem(bob, 'repairkit'); await bob.told(/nothing to repair/, from);
  bob.says.look = 'noCar'; from = bob.events.length;
  await useItem(bob, 'repairkit'); await bob.told(/Sit at the wheel/, from);
  bob.says.look = { a: 1 }; from = bob.events.length; // rubbish counts as a no
  await useItem(bob, 'repairkit'); await bob.told(/can't be repaired/, from);
  bob.says.look = 'ok';
  // Two windows this model never showed whole, and nothing else: nothing to repair.
  bob.body = 1; bob.parts = 0b11; from = bob.events.length;
  await useItem(bob, 'repairkit'); await bob.told(/nothing to repair/, from);
  bob.body = bob.parts = undefined;
  same(kits(), 3, 'kits');
});

await test('a kit on foot: beside an empty vehicle that the server sees there too', async () => {
  const had = kits(), look = bob.says.look, use = async words => { const from = bob.events.length; await useItem(bob, 'repairkit'); await bob.told(words, from); };
  getOut(bob); await sleep(300);
  bob.says.look = 'noCar';
  await use(/right beside it/); // not in their game, or a wreck
  bob.beside = { [car.object]: ['ok', 0.4, 1] };
  const [x, y, z] = bob.at ?? [0, 0, 10];
  bob.move([x + 30, y, z]); await sleep(400); await use(/right beside it/); // too far from it
  bob.move([x, y, z]); await sleep(400);
  meg.says.look = 'ok'; sit(meg, car); await sleep(300);
  await use(/Someone is in it/); // whatever their game says
  getOut(meg); await sleep(2300);
  same(kits(), had, 'kits so far');
  let from = bob.events.length;
  await useItem(bob, 'repairkit'); await bar(bob, from);
  await bob.told(/good as new/, from);
  same(bob.repaired, car.object, 'the vehicle'); await until('a kit less', () => kits() === had - 1);
  const work = bob.events.slice(from).filter(e => e.name === 'xel_repair:work').map(e => e.args.length > 0 && e.args[0] !== null);
  same(work.join(), 'true,false', 'the gesture');
  // It didn't work: the kit comes back.
  bob.outside = 'moving'; from = bob.events.length;
  await useItem(bob, 'repairkit'); await bar(bob, from); await bob.told(/Stand still.*keep/, from);
  await until('the kit back', () => kits() === had - 1);
  await s.run(`giveitem ${bob.id} repairkit 1`, /repairkit/); await until('as many kits as before', () => kits() === had);
  bob.says.look = look; bob.beside = bob.outside = undefined; sit(bob, car); await sleep(300);
});

await test('a kit is used up when it worked, and only then', async () => {
  let from = bob.events.length;
  await useItem(bob, 'repairkit'); await bar(bob, from); await bob.told(/good as new/, from);
  await until('two kits', () => kits() === 2); same(bob.repairs, 1, 'repairs');
  for (const [said, words] of [['moving', /Stand still.*keep/], ['whole', /nothing to repair.*keep/], ['old', /update it.*keep/]]) {
    bob.says.repair = said; from = bob.events.length;
    await useItem(bob, 'repairkit'); await bar(bob, from); await bob.told(words, from);
    await until('the kit back', () => kits() === 2);
  }
  bob.says.repair = 'ok'; from = bob.events.length;
  await useItem(bob, 'repairkit'); await bar(bob, from, { early: true }); await bob.told(/You stopped/, from);
  from = bob.events.length;
  await useItem(bob, 'repairkit'); await bob.next('xel:ui:progress', () => true, 5000, from); bob.move([4, 0, 10]);
  await bar(bob, from); await bob.told(/Stand still/, from);
  from = bob.events.length;
  await useItem(bob, 'repairkit'); await bob.next('xel:ui:progress', () => true, 5000, from); getOut(bob);
  await bar(bob, from); await bob.told(/same vehicle/, from);
  sit(bob, car); await sleep(200);
  from = bob.events.length;
  await useItem(bob, 'repairkit'); await bob.next('xel:ui:progress', () => true, 5000, from);
  await useItem(bob, 'repairkit'); await bob.told(/One moment/, from); // two at once
  await s.run(`removeitem ${bob.id} repairkit 2`, /repairkit/);
  await bar(bob, from); await bob.told(/didn't work/, from);
  same(bob.repairs, 1, 'repairs');
});

await test('nobody on duty: the workshop does it, dearer', async () => {
  const before = total(bob);
  let from = await visit();
  await bob.choose('bank'); await bar(bob, from); await bob.told(/good as new.*\$2,000/, from);
  await until('the price', () => total(bob) === before - 2000); same(bob.repairs, 2, 'repairs');
  same(await balance(), 0, 'company');
  // Cash isn't enough: the line can't be chosen, whatever their game says.
  from = await visit(); await bob.choose('cash'); await sleep(400);
  if (bob.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('works for nothing');
  // It fails: the money comes back.
  bob.says.repair = 'cant';
  from = await visit(); await bob.choose('bank'); await bar(bob, from); await bob.told(/money back/, from);
  bob.says.repair = 'ok';
  await until('the money back', () => total(bob) === before - 2000);
});

const hire = async p => { await s.run(`setjob ${p.id} mechanic 1`, /job mechanic/); await s.run(`t_duty ${p.id}`); await until('on duty', () => p.data.job.name === 'mechanic' && p.data.job.onDuty); };

await test('a mechanic names a price, the driver pays, both get their part', async () => {
  await hire(meg); await hire(max);
  const before = { bob: total(bob), meg: total(meg), max: total(max) };
  let from = await visit(); const m = meg.events.length, x = max.events.length;
  const form = await meg.fill({ price: 301 });
  if (form.def.fields[0].min !== 50 || form.def.fields[0].max !== 1500) throw new Error(JSON.stringify(form.def.fields));
  const menu = await until('the price', () => bob.ui.kind === 'menu' && bob.ui.def);
  if (!/Meg Dale: \$301/.test(menu.title)) throw new Error(menu.title);
  await max.fill({ price: 50 }); await max.told(/Somebody else/, x); // too late
  await bob.choose('cash'); await meg.told(/Bob Dale agreed/, m);
  same(total(bob), before.bob, 'paid before the work');
  await bar(meg, m); await bob.told(/good as new.*\$301/, from); await meg.told(/\$151 for your work/, m);
  await until('the money', () => total(bob) === before.bob - 301 && total(meg) === before.meg + 151);
  same(await balance(), 150, 'company'); same(total(max), before.max, 'max'); same(bob.repairs, 3, 'repairs');
});

await test('prices out of bounds, a no from each side, walking off, failing', async () => {
  const before = { bob: total(bob), meg: total(meg), repairs: bob.repairs };
  await s.run(`setjob ${max.id} unemployed`, /unemployed/); await sleep(200);
  for (const price of [49, 1501, -5, 100.5, 'x', null]) {
    const from = await visit(); await meg.fill({ price }); await bob.told(/No mechanic took it/, from);
  }
  // The driver says no.
  let from = await visit(); let m = meg.events.length;
  await meg.fill({ price: 400 }); await close(bob); await meg.told(/didn't agree/, m);
  // The driver leaves the car during the work: nobody pays.
  from = await visit(); m = meg.events.length;
  await meg.fill({ price: 400 }); await bob.choose('bank'); await meg.told(/agreed/, m);
  getOut(bob); await bar(meg, m); await bob.told(/same vehicle/, from); await meg.told(/Nobody was paid/, m);
  sit(bob, car); await sleep(200);
  // The mechanic walks off.
  from = await visit(); m = meg.events.length;
  await meg.fill({ price: 400 }); await bob.choose('bank'); await meg.told(/agreed/, m);
  meg.move([300, 0, 10]); await bar(meg, m); await bob.told(/mechanic stopped/, from);
  // On duty, but far: they hear of it, and nothing is done without them.
  from = await visit(); await bob.told(/not here/, from); await meg.told(/Bob Dale waits.*East workshop/, m);
  meg.move([5, 0, 10]); await sleep(200);
  // The repair fails after the money was taken.
  bob.says.repair = 'cant'; from = await visit(); m = meg.events.length;
  await meg.fill({ price: 400 }); await bob.choose('bank'); await bar(meg, m); await bob.told(/money back/, from);
  bob.says.repair = 'ok';
  await sleep(300);
  same(total(bob), before.bob, 'bob'); same(total(meg), before.meg, 'meg'); same(await balance(), 150, 'company'); same(bob.repairs, before.repairs, 'repairs');
});

await test('the mechanic disconnects during the work, then the driver during the offer', async () => {
  const before = total(bob);
  const from = await visit(); const m = meg.events.length;
  await meg.fill({ price: 400 }); await bob.choose('bank'); await meg.next('xel:ui:progress', () => true, 5000, m);
  await meg.leave();
  await bob.told(/mechanic stopped/, from, 15000);
  same(total(bob), before, 'bob');
  await hire(max); const x = max.events.length;
  await visit(); await until('the offer', () => max.ui.kind === 'dialog');
  await bob.leave();
  await max.fill({ price: 400 }); await max.told(/they are gone/, x);
});

await test('a game that never answers, and a driver who leaves in the middle of a repair: nothing is lost', async () => {
  await s.run(`setjob ${max.id} unemployed`, /unemployed/);
  const kim = game(await play(s, 'kim', [0, 0, 10]));
  const hers = await own(s, kim);
  await out(s, kim, hers); sit(kim, hers); await sleep(300);
  const before = total(kim), order = from => kim.next('xel:ask:xel_repair', a => a[1].data === 'repair', 5000, from);
  kim.says.repair = undefined;
  let from = kim.events.length;
  await usePlace(kim, 'repair_shop'); await kim.choose('bank'); await bar(kim, from); await order(from);
  await until('the price', () => total(kim) === before - 2000);
  await kim.told(/money back/, from, 12000);
  await until('the money back', () => total(kim) === before);
  await sleep(1050); from = kim.events.length;
  await usePlace(kim, 'repair_shop'); await kim.choose('bank'); await bar(kim, from); await order(from);
  await until('the price', () => total(kim) === before - 2000);
  await kim.leave();
  await sleep(1500);
  const again = await s.join('kim');
  await again.hello(); if (!again.data) await again.select();
  await until('the money back', () => total(again) === before, 30000);
  // The same with a kit.
  const lee = game(await play(s, 'lee', [0, 0, 10])), his = await own(s, lee);
  await out(s, lee, his); sit(lee, his); await sleep(300);
  await s.run(`giveitem ${lee.id} repairkit 1`, /repairkit/); await until('a kit', () => lee.data.items.repairkit === 1);
  lee.says.repair = undefined; from = lee.events.length;
  await useItem(lee, 'repairkit'); await bar(lee, from);
  await lee.next('xel:ask:xel_repair', a => a[1].data === 'repair', 5000, from);
  await until('the kit used', () => !lee.data.items.repairkit);
  await lee.leave();
  await sleep(1500);
  const back = await s.join('lee');
  await back.hello(); if (!back.data) await back.select();
  await until('the kit back', () => back.data.items?.repairkit === 1, 15000);
});

await test('not a word of complaint', async () => { const bad = [...s.errors(), ...s.lines.filter(l => /owed:/.test(l))]; if (bad.length) throw new Error(bad.join('\n')); });
await s.remove();
finish();
