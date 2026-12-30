/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_mechanic: taking charge, trying parts, the quote, who is paid, and the ways round them.
// `node tests/mechanic.test.mjs [part of a name]`
import { test, finish, until, sleep, root } from './harness.mjs';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { boot, play, own, out, sit, getOut, bar, usePlace, close } from './cars.mjs';

const KIT = 'cedc489e', PAINT = 'fdb508cb', RIMS = '5fbd8e4d', STITCH = '25a87527', NO_NAME = '4240f27e';
const FIRST = { [PAINT]: 'bf536a49', [RIMS]: '97f5bb7', [NO_NAME]: 'cca9263b' };
const s = await boot({
  ours: ['xel_core', 'xel_repair', 'xel_mechanic'],
  // The test players never read a vehicle: no point in waiting for it.
  files: { 'xel_core/server/vehicles.luau': t => t.replace('WAIT_READ = 15', 'WAIT_READ = 1') },
  settings: { xel_mechanic: t => t + '\nConfig.ms, Config.wait = 700, 6\n' },
  config: 'Config.paycheck.minutes = 0',
  probe: `XEL.on("ready", function() XEL.addPlace({ type = "repair_shop", name = "east", label = "East workshop", x = 0, y = 0, z = 10 }) end)
go("t_looks", function(w) return json.encode(car_looks(tonumber(w[1]))) end)
go("t_set", function(w)
	local parts = {}
	for slot, item in w[3]:gmatch("(%x+)=(%x+)") do table.insert(parts, { slot, item }) end
	return set_car_looks(tonumber(w[1]), { kit = w[2], parts = parts })
end)
go("t_drives", function(w) local p = player(tonumber(w[1])) return type(p.car) == "table" and p.car.driver == true and p.car.object or 0 end)
go("t_loose", function(w) return spawn_car(tonumber(w[1]), w[2] or "3d45e1e69ec09232", { handoff = true }) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const total = p => p.data.money.cash + p.data.money.bank;
const balance = async () => Number((await s.run('t_money mechanic', /t_money: (\d+)/))[1]);
// What the server keeps of a vehicle's looks, and what their game would have told it.
const looks = async object => Object.fromEntries(JSON.parse((await s.run(`t_looks ${object}`, /t_looks: (.*)/))[1])?.parts ?? []);
const wear = (object, parts, kit = KIT) => s.run(`t_set ${object} ${kit} ${Object.entries(parts).map(([a, b]) => `${a}=${b}`).join(',')}`, /t_set: true/);

// Their game: the parts of the car it drives, what it refuses, and the page.
const list = v => (Array.isArray(v) ? v : []);
const game = p => {
  Object.assign(p, { worn: { ...FIRST }, kit: KIT, body: 0.5, broken: 0b1_0000_0011, refuses: null, fits: 0, repairs: 0, says: 'ok', repairSays: 'ok', sheet: null, state: null });
  const wearIt = o => {
    const on = [];
    for (const item of list(o.off)) for (const [s, i] of Object.entries(p.worn)) if (i === item) delete p.worn[s];
    for (const [slot, item] of list(o.put)) if (p.refuses !== true && p.refuses !== item) { p.worn[slot] = item; on.push([slot, item]); }
    return on;
  };
  const take = p.take.bind(p);
  p.take = e => {
    take(e);
    const [a, b] = e.args ?? [];
    if (e.name === 'xel_mechanic:car') {
      if (p.silent) return;
      if (p.says !== 'ok') return p.emit('xel_mechanic:done', a, p.says);
      if (b.what === 'read') return p.emit('xel_mechanic:done', a, 'ok', { looks: p.kit && { kit: p.kit, parts: Object.entries(p.worn) }, body: p.body, broken: p.broken });
      p.fits++;
      p.emit('xel_mechanic:done', a, 'ok', wearIt(b));
    } else if (e.name === 'xel_mechanic:back') {
      wearIt(a);
    } else if (e.name === 'xel_mechanic:page') {
      if (!a) { p.sheet = null; return; }
      if (a.sheet) { p.sheet = a.sheet; p.sheet.lines = list(a.sheet.lines); }
      if (a.state) p.state = a.state;
    } else if (e.name === 'xel:ask:xel_repair') {
      if (p.repairSays === 'ok') p.repairs++;
      p.emit('xel:ui:result', a, true, p.repairSays);
    }
  };
  p.emit('xel_mechanic:ready');
  return p;
};
const bob = game(await play(s, 'bob', [0, 0, 10])), meg = game(await play(s, 'meg', [5, 0, 10])), max = game(await play(s, 'max', [6, 0, 10]));
const hire = async p => { await s.run(`setjob ${p.id} mechanic 1`, /job mechanic/); await s.run(`t_duty ${p.id}`); await until('on duty', () => p.data.job.name === 'mechanic' && p.data.job.onDuty); };
await hire(meg); await hire(max);
// At the wheel, and the server knows it: what their game says of a car counts only from then on.
const drive = async (p, c) => { sit(p, c); await until(`${p.name} at the wheel`, async () => Number((await s.run(`t_drives ${p.id}`, /t_drives: (\d+)/))[1]) === c.object); };
const car = await own(s, bob);
await out(s, bob, car);
await wear(car.object, FIRST);
await drive(bob, car);
bob.emit('xel_repair:glass', 0); // it was brand new once, with all its windows
await sleep(600); // heard while he drives: getting out, just below, can overtake it on the way

const press = (p, what, a, b) => p.emit('xel_mechanic:do', p.sheet?.id ?? p.old, what, a, b);
const desk = async p => { await sleep(1400); await usePlace(p, 'repair_shop'); };
const yes = p => p.fill({});
const take = async (m = meg, client = bob) => { await desk(m); if (m !== client) await yes(client); return until('the job sheet', () => m.sheet); };
const lineOf = (p, label) => p.sheet.lines.findIndex(l => l.label === label) + 1;
const settled = (p, what, check) => until(what, () => p.state && !p.state.fitting && check(p.state));
// Chooses another main paint, and gives its line and place.
const repaint = async (m = meg, other = 1) => {
  const i = lineOf(m, 'Main'), l = m.sheet.lines[i - 1];
  const n = (l.own - 1 + other) % l.count + 1;
  press(m, 'pick', i, n);
  await settled(m, 'the paint', st => st.at[i - 1] === n);
  return [i, n];
};
const giveBack = async (m = meg) => { press(m, 'end'); await until('the sheet to close', () => !m.sheet); await until('its own paint', async () => (await looks(car.object))[PAINT] === FIRST[PAINT]); await sleep(200); };

await test('nothing without an empty-handed yes: no vehicle, a no, and someone off duty', async () => {
  getOut(bob); await sleep(300);
  let m = meg.events.length;
  await desk(meg); await meg.told(/No vehicle in the bay/, m);
  await drive(bob, car); await sleep(300);
  m = meg.events.length;
  await desk(meg); await close(bob); await meg.told(/Bob Dale doesn't want to/, m);
  if (meg.sheet) throw new Error('a sheet all the same');
  // Not a mechanic: the workshop treats them as any driver, and pressing the page's buttons does nothing.
  bob.emit('xel_mechanic:do', 1, 'pick', 1, 1); bob.emit('xel_mechanic:do', 1, 'quote');
});

await test('the sheet: the state of the vehicle, and only parts its model has', async () => {
  const sheet = await take();
  same([sheet.body, sheet.windows, sheet.doors, sheet.repairPrice], [50, 2, 1, '$790'], 'state');
  same([sheet.papers, sheet.client], [`Plate ${car.plate}`, 'Client: Bob Dale'], 'papers');
  const by = Object.fromEntries(sheet.lines.map(l => [l.id, l]));
  // Every paint, its own bonnets, rims of any car. No second paint: this one has none to change.
  same([by.main.count, by.main.swatches, by.bonnet.count, by.bonnet.first, by.second ?? null], [248, '1-248', 3, 'None', null], 'lines');
  if (by.rims.count < 480 || by.rims.tags.length < 10 || JSON.stringify(sheet).length > 30000) throw new Error(`${by.rims.count} rims, ${JSON.stringify(sheet).length} bytes`);
  if (sheet.swatches.names.split('|')[by.main.own - 1] !== 'Pure white') throw new Error('its own paint');
  same((await looks(car.object))[PAINT], FIRST[PAINT], 'paint');
  await giveBack();
});

await test('tried on the vehicle, paid, kept: the company, the mechanic and the supplier get their part', async () => {
  const before = { bob: total(bob), meg: total(meg), company: await balance() };
  await take();
  const [i] = await repaint();
  const paint = bob.worn[PAINT];
  if (paint === FIRST[PAINT]) throw new Error('not tried on');
  press(meg, 'repair', true); press(meg, 'labour', 210);
  await settled(meg, 'the total', st => st.total === '$1,900'); // 790 + 900 + 210
  const from = bob.events.length, m = meg.events.length;
  press(meg, 'quote');
  const ui = await until('the quote', () => bob.ui.kind === 'menu' && bob.ui.def);
  if (ui.hold !== true || ui.back || !/Meg Dale: \$1,900/.test(ui.title) || !ui.items[0].disabled || ui.items.length !== 5) throw new Error(JSON.stringify(ui));
  // Nothing changes while it is read.
  press(meg, 'labour', 2000); press(meg, 'pick', i, meg.sheet.lines[i - 1].own); await sleep(300);
  await bob.choose('bank');
  same(total(bob), before.bob, 'paid before the work');
  await bar(meg, m); await bob.told(/You paid \$1,900/, from);
  // 1690 of parts: 676 to the supplier. 1014 + 210 = 1224, half each.
  await meg.told(/\$612 for your work/, m);
  await until('the money', () => total(bob) === before.bob - 1900 && total(meg) === before.meg + 612);
  same(await balance(), before.company + 612, 'company');
  same([bob.repairs, bob.worn[PAINT], (await looks(car.object))[PAINT]], [1, paint, paint], 'kept');
  // The papers have it: put away and taken out, it is the same colour.
  getOut(bob); await sleep(1300);
  await s.run(`t_recall ${car.id}`, /t_recall: in/);
  await out(s, bob, car);
  await until('the same paint', async () => (await looks(car.object))[PAINT] === paint);
  await wear(car.object, FIRST); bob.worn = { ...FIRST }; await drive(bob, car); await sleep(1300);
});

await test('a no, a quote taken back, and one that is too dear', async () => {
  const before = { bob: total(bob), meg: total(meg) };
  await take(); await repaint();
  const m = meg.events.length;
  press(meg, 'quote'); await close(bob);
  await settled(meg, 'the no', st => /said no/.test(st.told) && !st.waiting);
  // Taken back, then dearer: a yes to the first one is worth nothing.
  press(meg, 'quote');
  const old = await until('the quote', () => bob.ui.kind === 'menu' && bob.ui);
  press(meg, 'withdraw'); await settled(meg, 'it back', st => !st.waiting);
  press(meg, 'labour', 2000); await settled(meg, 'the labour', st => st.labour === 2000);
  const from = bob.events.length;
  bob.ui = {}; bob.emit('xel:ui:result', old.id, 4); await bob.told(/isn't good any more/, from);
  // A disabled line or one that isn't there is a no.
  for (const answer of [1, 99, 'bank', -1]) {
    await until('room for a quote', () => !meg.state.waiting); press(meg, 'quote');
    const ui = await until('the quote', () => bob.ui.kind === 'menu' && bob.ui);
    bob.ui = {}; bob.emit('xel:ui:result', ui.id, answer);
    await settled(meg, 'the no', st => !st.waiting && /said no/.test(st.told));
  }
  for (const junk of [-5, 2001, 10.5, 'x', null]) press(meg, 'labour', junk);
  await sleep(200); same(meg.state.labour, 2000, 'labour');
  if (meg.events.slice(m).some(e => e.name === 'xel:ui:progress')) throw new Error('worked for nothing');
  same([total(bob), total(meg)], [before.bob, before.meg], 'money');
  await giveBack(); same(bob.worn[PAINT], FIRST[PAINT], 'on the vehicle');
});

await test('two mechanics on one vehicle, and rubbish from the page', async () => {
  await desk(meg); const x = max.events.length;
  await desk(max); await max.told(/already working on it/, x);
  await yes(bob); await until('the job sheet', () => meg.sheet);
  const x2 = max.events.length;
  await desk(max); await max.told(/already working on it/, x2);
  // Somebody else's job, lines that aren't there.
  max.emit('xel_mechanic:do', meg.sheet.id, 'pick', 1, 1); max.emit('xel_mechanic:do', meg.sheet.id, 'end');
  for (const [a, b] of [[0, 1], [999, 1], [1, 999], [1, 0], [1, 1.5], ['x', {}], [null, null]]) press(meg, 'pick', a, b);
  for (const what of ['work', '__index', null, {}]) press(meg, what, 1, 1);
  press(meg, 'quote');
  await settled(meg, 'nothing to bill', st => /nothing to bill/.test(st.told));
  same([bob.ui.kind ?? null, meg.state.total], [null, '$0'], 'nothing done');
  await giveBack();
});

await test('a part that doesn\'t take is not sold', async () => {
  await take();
  const i = lineOf(meg, 'Rims'), l = meg.sheet.lines[i - 1];
  bob.refuses = true;
  press(meg, 'pick', i, l.own % l.count + 1);
  await settled(meg, 'its own rims', st => st.at[i - 1] === l.own && /doesn't take it/.test(st.told));
  same([meg.state.total, meg.state.ready], ['$0', false], 'total');
  bob.refuses = null;
  // It took when it was tried, but not at the end: nobody pays.
  await repaint();
  const before = total(bob), m = meg.events.length;
  press(meg, 'quote'); await bob.choose('bank');
  bob.refuses = bob.worn[PAINT];
  await bar(meg, m); await meg.told(/couldn't be finished. Nobody was paid/, m);
  bob.refuses = null;
  same(total(bob), before, 'bob');
  await until('the sheet again', () => meg.sheet); await giveBack();
});

await test('leaving in the middle: the parts come off and nobody pays', async () => {
  const before = { bob: total(bob), meg: total(meg), company: await balance() };
  // The mechanic walks off.
  await take(); await repaint(); let from = bob.events.length;
  meg.move([300, 0, 10]); await bob.told(/mechanic has gone/, from);
  await until('its own paint', async () => (await looks(car.object))[PAINT] === FIRST[PAINT]);
  meg.move([5, 0, 10]);
  // The client drives off while the mechanic works.
  await take(); await repaint(); let m = meg.events.length;
  press(meg, 'quote'); await bob.choose('bank'); await meg.next('xel:ui:progress', () => true, 5000, m);
  bob.move([200, 0, 10]); bob.order({ do: 'object', id: car.object });
  await meg.told(/Bob Dale has gone|left the bay/, m);
  await until('its own paint', async () => (await looks(car.object))[PAINT] === FIRST[PAINT]);
  bob.move([0, 0, 10]); bob.order({ do: 'object', id: car.object }); await sleep(800);
  // The bar is stopped, or said to be full too early.
  await take(); await repaint(); m = meg.events.length;
  press(meg, 'quote'); await bob.choose('bank'); await bar(meg, m, { early: true }); await meg.told(/work was stopped/, m);
  await until('the sheet again', () => meg.sheet); await giveBack();
  same([total(bob), total(meg), await balance()], [before.bob, before.meg, before.company], 'money');
});

await test('put away while parts are tried on it: it comes back as it was', async () => {
  await take(); await repaint();
  const tried = bob.worn[PAINT];
  await wear(car.object, { ...FIRST, [PAINT]: tried }); // their game has told the server
  await s.run(`t_recall ${car.id}`, /t_recall: in/);
  const m = meg.events.length;
  await meg.told(/left the bay/, m - 5);
  getOut(bob); bob.worn = { ...FIRST }; await sleep(300);
  await out(s, bob, car);
  await until('its own paint', async () => (await looks(car.object))[PAINT] === FIRST[PAINT]);
  await drive(bob, car); await sleep(1300);
});

await test('the money is gone by the time it is paid', async () => {
  await take(); await repaint();
  const m = meg.events.length, from = bob.events.length;
  press(meg, 'quote'); await bob.choose('bank'); await meg.next('xel:ui:progress', () => true, 5000, m);
  const bank = bob.data.money.bank;
  await s.run(`removemoney ${bob.id} bank ${bank}`, /bank/);
  await bar(meg, m); await bob.told(/couldn't pay/, from); await meg.told(/Bob Dale couldn't pay/, m);
  await s.run(`addmoney ${bob.id} bank ${bank}`, /bank/);
  await until('the sheet again', () => meg.sheet); await giveBack();
});

await test('the repair fails after it was paid: that part comes back, and nobody earns on it', async () => {
  const before = { bob: total(bob), meg: total(meg), company: await balance() };
  bob.repairSays = 'cant';
  await take();
  press(meg, 'repair', true); press(meg, 'labour', 100); await settled(meg, 'the total', st => st.total === '$890');
  const m = meg.events.length, from = bob.events.length;
  press(meg, 'quote'); await bob.choose('cash'); await bar(meg, m);
  await bob.told(/got \$790 back/, from); await meg.told(/\$50 for your work/, m);
  await until('the money', () => total(bob) === before.bob - 100 && total(meg) === before.meg + 50);
  same(await balance(), before.company + 50, 'company');
  bob.repairSays = 'ok';
});

await test('nobody inside: the server shows it to everyone, but somebody has to be at the wheel to finish', async () => {
  await take(); getOut(bob); await sleep(300);
  const fits = bob.fits;
  await repaint();
  if (bob.fits !== fits || (await looks(car.object))[PAINT] === FIRST[PAINT]) throw new Error('not shown');
  press(meg, 'quote'); await settled(meg, 'the wheel', st => /must be at the wheel/.test(st.told));
  // The mechanic takes it: their game does the work, the client still pays.
  meg.worn = { ...FIRST }; await drive(meg, car); await sleep(300);
  const before = total(bob), m = meg.events.length;
  press(meg, 'quote'); await bob.choose('bank'); await bar(meg, m); await meg.told(/Done, and paid: \$1,000/, m);
  await until('the money', () => total(bob) === before - 1000);
  if (meg.worn[PAINT] === FIRST[PAINT]) throw new Error('not fitted by the mechanic');
  getOut(meg); await wear(car.object, FIRST); await drive(bob, car); await sleep(1300);
});

await test('a vehicle nobody owns, worked on by a mechanic alone, who pays like anyone', async () => {
  getOut(bob); bob.move([60, 0, 10]); await sleep(300);
  const loose = { object: Number((await s.run(`t_loose ${max.id}`, /t_loose: (\d+)/))[1]) };
  await wear(loose.object, { ...FIRST, [STITCH]: '321f77dd' });
  max.worn = { ...FIRST, [STITCH]: '321f77dd' };
  await drive(max, loose); await sleep(1300);
  const before = total(max), x = max.events.length;
  const sheet = await take(max, max);
  same([sheet.papers, sheet.client], ['No papers', 'You work for yourself'], 'papers');
  if (!lineOf(max, 'Stitching')) throw new Error('no stitching');
  const i = lineOf(max, 'Stitching');
  press(max, 'pick', i, sheet.lines[i - 1].own % 248 + 1); await settled(max, 'the stitching', st => st.ready);
  press(max, 'quote'); await max.choose('cash'); await bar(max, x); await max.told(/You paid \$250/, x);
  // 150 of parts, 60 gone; 90 + 100, half to the company.
  await until('the money', () => total(max) === before - 250 + 95);
  getOut(max); bob.move([0, 0, 10]); await drive(bob, car); await sleep(1300);
});

await test('a vehicle whose parts can\'t be read: only the repair; a game that says nothing or lies', async () => {
  bob.kit = null;
  let sheet = await take();
  same([sheet.readable, sheet.lines.length ?? 0, sheet.repairPrice], [false, 0, '$790'], 'sheet');
  press(meg, 'end'); await until('closed', () => !meg.sheet); bob.kit = KIT;
  for (const says of ['old', 'moving', { a: 1 }]) {
    bob.says = says; const m = meg.events.length;
    await desk(meg); await yes(bob); await meg.told(/updated|stand still|can't be done/, m);
  }
  bob.says = 'ok';
  // It says the vehicle came with other rims than the server knows: the server is right.
  bob.worn[RIMS] = 'e34300e9';
  sheet = await take(); const i = lineOf(meg, 'Rims'), own = sheet.lines[i - 1].own;
  press(meg, 'pick', i, own + 1); await settled(meg, 'other rims', st => st.at[i - 1] === own + 1);
  press(meg, 'pick', i, own); await settled(meg, 'its own', st => st.at[i - 1] === own);
  same(bob.worn[RIMS], FIRST[RIMS], 'own rims');
  bob.worn = { ...FIRST };
  await giveBack();
});

await test('a part where there was none comes off again; a wrap and a design share one place', async () => {
  // Two vehicles in the bay: the mechanic says which.
  const other = { object: Number((await s.run(`t_loose ${max.id}`, /t_loose: (\d+)/))[1]) };
  await drive(max, other); await sleep(400);
  await desk(meg); await meg.choose('^Bob Dale'); await yes(bob);
  let sheet = await until('the job sheet', () => meg.sheet);
  getOut(max); await sleep(300);
  const bonnet = lineOf(meg, 'Bonnet'), wrap = lineOf(meg, 'Wrap'), design = lineOf(meg, 'Design');
  press(meg, 'pick', bonnet, 2); await settled(meg, 'a bonnet', st => st.at[bonnet - 1] === 2 && /Bonnet: Standard 1/.test(st.bill[0].label));
  const put = Object.keys(bob.worn).length;
  same(put, 4, 'parts on it');
  press(meg, 'pick', wrap, 2); await settled(meg, 'a wrap', st => st.at[wrap - 1] === 2);
  press(meg, 'pick', design, 3); await settled(meg, 'a design', st => st.at[design - 1] === 3 && st.at[wrap - 1] === sheet.lines[wrap - 1].own);
  same([meg.state.bill.length, Object.keys(bob.worn).length], [2, 5], 'one of the two');
  press(meg, 'end'); await until('closed', () => !meg.sheet);
  await until('all off', () => JSON.stringify(Object.entries(bob.worn).sort()) === JSON.stringify(Object.entries(FIRST).sort()));
  // Two people's vehicles refuse a part: it isn't offered any more.
  await sleep(300); sheet = await take(); const count = sheet.lines[bonnet - 1].count;
  bob.refuses = true; press(meg, 'pick', bonnet, 2); await settled(meg, 'a no', st => /doesn't take it/.test(st.told)); bob.refuses = null;
  press(meg, 'end'); await until('closed', () => !meg.sheet); await sleep(300);
  same((await take()).lines[bonnet - 1].count, count, 'still offered: one word isn\'t enough');
  press(meg, 'end'); await until('closed', () => !meg.sheet); getOut(bob); await sleep(200);
  meg.worn = { ...FIRST }; await drive(meg, car); await sleep(1300);
  await take(meg, meg); meg.refuses = true; press(meg, 'pick', bonnet, 2); await settled(meg, 'a no', st => /doesn't take it/.test(st.told)); meg.refuses = null;
  press(meg, 'end'); await until('closed', () => !meg.sheet); getOut(meg); await drive(bob, car); await sleep(1300);
  same((await take()).lines[bonnet - 1].count, count - 1, 'gone');
  await giveBack();
});

await test('a window that a model doesn\'t have isn\'t broken', async () => {
  getOut(bob); bob.move([60, 0, 10]); await sleep(300);
  const thrax = '98616824b640027a', open = { object: Number((await s.run(`t_loose ${max.id} ${thrax}`, /t_loose: (\d+)/))[1]) };
  max.order({ do: 'seat', object: open.object, seat: -1, model: thrax }); await sleep(400);
  max.worn = { ...FIRST }; max.body = 1; max.broken = 0b11;
  const look = async () => { const l = await take(max, max); press(max, 'end'); await until('closed', () => !max.sheet); await sleep(200); return [l.windows, l.doors, l.repairPrice ?? null]; };
  same(await look(), [0, 0, null], 'brand new');
  max.body = 0.5; same(await look(), [0, 0, '$550'], 'dented: no glass on the bill');
  // Another one of that model has the second window: that one can break.
  max.emit('xel_repair:glass', 0b01); await sleep(200);
  max.body = 1; same(await look(), [1, 0, '$160'], 'one of the two');
  for (const junk of [null, -1, 'x', 1e9, {}]) max.emit('xel_repair:glass', junk);
  await sleep(200); same(await look(), [1, 0, '$160'], 'after rubbish');
  // It is remembered.
  await s.run('restart xel_repair'); await sleep(1500);
  same(await look(), [1, 0, '$160'], 'after a restart');
  getOut(max); max.body = 0.5; bob.move([0, 0, 10]); await drive(bob, car); await sleep(1300);
});

await test('the bonnet is up while the engine is looked at', async () => {
  const hoods = from => bob.events.slice(from).filter(e => e.name === 'xel_mechanic:hood').map(e => e.args[1]);
  await take(); const from = bob.events.length;
  press(meg, 'hood', true); press(meg, 'hood', true); press(meg, 'hood', 'x'); press(meg, 'hood', true);
  await until('three orders', () => hoods(from).length === 3);
  same(hoods(from), [true, false, true], 'orders');
  max.emit('xel_mechanic:do', meg.sheet.id, 'hood', false);
  await giveBack(); same(hoods(from), [true, false, true, false], 'shut at the end');
});

await test('the script stops, then the client disconnects, with parts on trial', async () => {
  await take(); await repaint();
  await s.run('restart xel_mechanic');
  await until('its own paint', async () => (await looks(car.object))[PAINT] === FIRST[PAINT]);
  await sleep(1200); meg.sheet = null; meg.emit('xel_mechanic:ready'); await sleep(200);
  await take(); await repaint(); const m = meg.events.length, before = total(meg);
  press(meg, 'quote'); await bob.choose('bank'); await meg.next('xel:ui:progress', () => true, 5000, m);
  await bob.leave(); await meg.told(/Bob Dale has gone/, m, 15000);
  same(total(meg), before, 'meg');
  await sleep(4000);
  const disk = await s.disk();
  const kept = JSON.parse(disk.get(`SELECT looks FROM xel_vehicles WHERE id = ${car.id}`).looks); disk.close();
  same(Object.fromEntries(kept.parts)[PAINT], FIRST[PAINT], 'in the papers');
});

await test('the client script: what the car wears is read back, parts come off once it stands, no focus is left', async () => {
  if (!process.env.LUAU) return console.log('      LUAU is not set: the client script was not run.');
  const host = `
local at, waiting = 0, {}
local heard, cbs, hooks, sent, page, focus, worn, speed, refuses = {}, {}, {}, {}, {}, false, { a1 = "1", b2 = "2" }, 0, {}
local function looks() local l = {} for s, i in worn do table.insert(l, { s, i }) end return { kit = "c", parts = l } end
local doors, screens = {}, {}
local function call(_, what, _, on_) if what == "clearScreen" then table.insert(screens, on_) end end
local car = {
	doors = function() local l = {} for d in doors do table.insert(l, d) end return l end, door = function(_, d, on_) doors[d] = on_ or nil return true end,
	health = function() return { body = 1, parts = 0 } end, looks = looks, model = function() return "m" end,
	fit = function(l, off) if speed > 0 then return false, "Stop the car first." end for _, p in l.parts or {} do if not refuses[p[2]] then worn[p[1]] = "0" .. p[2] end end
		for _, h in off or {} do for s, i in worn do if i == h then worn[s] = nil end end end return true, 1 end,
}
local net = { on = function(e, fn) heard[e] = fn end, emit = function(...) table.insert(sent, { ... }) end }
local on_tick
local function on(e, fn) if e == "tick" then on_tick(fn) else hooks[e] = fn end end
local XEL = { on = function(e, fn) hooks[e] = fn end, thread = function(fn) coroutine.wrap(fn)() end, wait = function(ms) table.insert(waiting, { at + ms, coroutine.running() }) coroutine.yield() end }
local input = { pad_pressed = function() return false end, hide_pad = function() end }
local function SendNUIMessage(m) table.insert(page, m) end
local function SetNuiFocus(k) focus = k end
local function IsNuiFocused() return focus end
local function RegisterNUICallback(n, fn) cbs[n] = fn end
local function set_interval() end
local looked, held = nil, false
local now = function() return at / 1000 end
local me = function() return { id = 1 } end
local player = function() return { pos = { x = 0, y = 0, z = 10 }, heading = 0 } end
local camera = { set = function(a, b, fov) looked = { a = a, b = b, fov = fov } end, clear = function() looked = nil end }
local ped = { hide = function(v) held = v end }
local ticks = {}
on_tick = function(fn) table.insert(ticks, fn) end
local function frames(n) for _ = 1, n do at += 16 for _, fn in ticks do fn() end end end
local function run(ms) local till = at + ms while at < till do at += 50 local now_ = waiting waiting = {} for _, w in now_ do if w[1] <= at then coroutine.resume(w[2]) else table.insert(waiting, w) end end end end
`, cases = `
heard["xel_mechanic:car"](1, { what = "fit", kit = "c", put = { { "a1", "7" }, { "b2", "8" } } }) run(200)
assert(sent[1][3] == "ok" and #sent[1][4] == 2 and worn.a1 == "07")
refuses["9"] = true
heard["xel_mechanic:car"](2, { what = "fit", kit = "c", put = { { "a1", "9" } } }) run(3000)
assert(sent[2][3] == "ok" and #sent[2][4] == 0)
speed = 5
heard["xel_mechanic:car"](3, { what = "fit", kit = "c", put = { { "a1", "1" } } }) run(100)
assert(sent[3][3] == "moving")
worn.c3 = "3" heard["xel_mechanic:back"]({ kit = "c", put = { { "a1", "1" }, { "b2", "2" } }, off = { "3" } }) run(5000)
assert(worn.a1 == "07") speed = 0 run(1500)
assert(worn.a1 == "01" and worn.b2 == "02" and worn.c3 == nil and #waiting == 0)
heard["xel_mechanic:page"]({ state = {} }) assert(not focus) -- folded stays folded
for _, close in {
	function() heard["xel_mechanic:page"](false) end, function() cbs["do"]({ what = "fold" }, function() end) end,
	function() hooks.playerUnloaded() end, function() hooks.resource_stopping() end,
} do
	heard["xel_mechanic:page"]({ sheet = { spot = { x = 0, y = 0, z = 10, heading = 0 } }, state = {} }) frames(3) assert(focus and held and looked) close() assert(not focus and not held and not looked)
end
-- The camera: in front of it at first (it looks north), then behind, the short way round, never through it.
heard["xel_mechanic:page"]({ sheet = { spot = { x = 0, y = 0, z = 10, heading = 0 } }, state = {} }) frames(200)
assert(looked.a.y > 3)
cbs["do"]({ what = "view", a = "rear" }, function() end)
for _ = 1, 200 do frames(1) assert(math.sqrt(looked.a.x ^ 2 + looked.a.y ^ 2) > 2.5) end
assert(looked.a.y < -3)
cbs["do"]({ what = "turn", a = 90, b = 500 }, function() end) cbs["do"]({ what = "zoom", a = -1 }, function() end) frames(200)
assert(looked.a.z > 12 and looked.a.z < 16)
cbs["do"]({ what = "view", a = "inside" }, function() end) frames(300)
assert(math.abs(looked.a.y) < 1 and looked.b.y > looked.a.y)
assert(screens[1] == true and screens[2] == false)
-- The bonnet: up and down again, but one that was open stays.
cbs["do"]({ what = "fold" }, function() end)
heard["xel_mechanic:hood"](5, true) assert(doors.hood) heard["xel_mechanic:hood"](5, false) assert(not doors.hood)
heard["xel_mechanic:hood"](5, true) hooks.resource_stopping() assert(not doors.hood)
doors.hood = true heard["xel_mechanic:hood"](5, true) heard["xel_mechanic:hood"](5, false) assert(doors.hood)
-- Asked for once when the engine's category opens, and let go when it closes or the sheet is folded.
heard["xel_mechanic:page"]({ sheet = { id = 4, spot = { x = 0, y = 0, z = 10, heading = 0 } }, state = {} })
local from = #sent
for _, d in { "power", "power", "paint", "power" } do cbs["do"]({ what = "view", a = "engine", b = d }, function() end) end
cbs["do"]({ what = "fold" }, function() end)
local said = "" for i = from + 1, #sent do said ..= sent[i][3] .. tostring(sent[i][4]) .. " " end
assert(said == "hoodtrue hoodfalse hoodtrue hoodfalse ", said)
print("fine")
`;
  const dir = mkdtempSync(join(tmpdir(), 'xelmech-')), file = join(dir, 'client.luau');
  writeFileSync(file, `${host}\ndo\n${readFileSync(root + '/resources/xel_mechanic/client.luau', 'utf8')}\nend\n${cases}`);
  const r = spawnSync(process.env.LUAU, [file], { encoding: 'utf8' });
  rmSync(dir, { recursive: true, force: true });
  if (!/fine/.test(r.stdout)) throw new Error(r.stdout + r.stderr);
});

await test('not a word of complaint', async () => { const bad = [...s.errors(), ...s.lines.filter(l => /owed:|mechanic\] database:/.test(l))]; if (bad.length) throw new Error(bad.join('\n')); });
await s.remove();
finish();
