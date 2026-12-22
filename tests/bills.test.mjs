/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_bills: written, paid now or later, refused, cancelled, and a server killed in the middle.
// `node tests/bills.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_bills'],
  settings: { xel_bills: t => t + '\nConfig.pause, Config.wait, Config.refusedPause = 0, 3, 0\n' },
  // "After": the money has moved and the bill was never told, as when a server dies there.
  probe: `
go("t_paid", function(w) return XEL.society.deposit("mechanic", XEL.getPlayer(tonumber(w[1])), "bank", tonumber(w[2]), "Bill " .. w[3] .. ": x") end)
go("t_offduty", function(w) return XEL.getPlayer(tonumber(w[1])):setDuty(false) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const money = p => [p.data.money.cash, p.data.money.bank];
const company = async name => Number((await s.run(`t_money ${name}`, /t_money: (\d+)/))[1]);
const refused = async (p, line, told) => { const from = p.events.length; p.ui = {}; p.say(line); await p.told(told, from); if (p.ui.kind) throw new Error('a form all the same'); };
const refusedWrite = async p => { const from = p.events.length; p.ui = {}; await sleep(520); p.emit('xel_bills:write'); await p.told(/Your job doesn't write bills/, from); if (p.ui.kind) throw new Error('a form all the same'); };
const form = async p => { p.ui = {}; p.say('/bill'); return until('the form', () => p.ui.kind === 'dialog' && p.ui); };
// Writes a bill; what the other then has in front of them.
const bill = async (p, to, amount, what = 'Tyres') => {
  to.ui = {};
  await form(p);
  await p.fill({ who: to.data.citizenid, amount, what });
  return until('the bill', () => to.ui.kind === 'menu' && /^Bill: /.test(to.ui.def.title) && to.ui);
};
// Kept once he is told so: it is on the disk by then.
const later = async p => { const from = p.events.length; await p.choose('Pay later'); await p.told(/waits for you/, from, 20000); };
const rows = async p => { p.ui = {}; p.say('/bills'); return (await until('the list', () => p.ui.kind === 'menu' && p.ui.def.title === 'Bills' && p.ui)).def; };
const none = async p => { const from = p.events.length; p.ui = {}; p.say('/bills'); await p.told(/You have no bills/, from); };

const mia = await play(s, 'mia', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), cop = await play(s, 'cop', [0, 1, 10]), boss = await play(s, 'boss', [50, 0, 10]);

await test('who may: a job of the settings, on duty, of a grade, near someone', async () => {
  await refused(bob, '/bill', /Your job doesn't write bills/);
  await s.run(`setjob ${mia.id} mechanic 1`, /mechanic/i); await s.run(`setjob ${cop.id} police 0`, /police/i); await s.run(`setjob ${boss.id} mechanic 2`, /mechanic/i);
  await s.run(`t_offduty ${mia.id}`);
  await refused(mia, '/bill', /off duty/);
  for (const p of [mia, cop, boss]) await s.run(`t_duty ${p.id}`, /t_duty/);
  await refused(cop, '/bill', /grade doesn't allow/);
  await refused(boss, '/bill', /Nobody is near/);
  await s.run(`setjob ${cop.id} police 1`, /police/i); await s.run(`t_duty ${cop.id}`, /t_duty/);
});

await test('amounts and words out of bounds, someone far, oneself: nothing', async () => {
  for (const wrong of [{ amount: 0 }, { amount: -5 }, { amount: 10001 }, { amount: 1.5 }, { amount: 'x' }, { what: '' }, { what: 'x'.repeat(41) }, { who: mia.data.citizenid }, { who: boss.data.citizenid }, { who: 7 }]) {
    bob.ui = {};
    await form(mia);
    await mia.fill({ who: bob.data.citizenid, amount: 100, what: 'Tyres', ...wrong });
    await sleep(120);
    if (bob.ui.kind) throw new Error('billed with ' + JSON.stringify(wrong));
  }
  // They walk away while the form is open.
  await form(mia);
  bob.move([30, 0, 10]); await sleep(150);
  const from = mia.events.length;
  await mia.fill({ who: bob.data.citizenid, amount: 100, what: 'Tyres' });
  await mia.told(/Bob Dale is too far/, from);
  bob.move([1, 0, 10]); await sleep(150);
  await none(bob);
});

await test('paid at once: to the company, with the share of the writer, and only once', async () => {
  const ui = await bill(mia, bob, 200);
  same([ui.def.title, ui.def.subtitle], ['Bill: $200', 'Tyres. Mia Dale, Mechanic'], 'what he reads');
  same(ui.def.items.map(i => i.label), ['Pay in cash', 'Pay by bank', 'Pay later', 'Refuse'], 'choices');
  for (let i = 0; i < 5; i++) bob.emit('xel:ui:result', ui.id, 1);
  await until('the money', () => bob.data.money.cash === 800);
  await until('her share', () => mia.data.money.bank === 5040);
  await sleep(200);
  same([money(bob), money(mia), await company('mechanic')], [[800, 5000], [1000, 5040], 160], 'money');
  await none(bob);
});

await test('refused, or no answer: nothing is owed', async () => {
  let from = mia.events.length;
  await bill(mia, bob, 100); await bob.choose('Refuse');
  await mia.told(/Bob Dale refuses/, from);
  from = mia.events.length;
  await bill(mia, bob, 100);
  await mia.told(/Bob Dale refuses/, from, 6000);
  await none(bob);
});

await test('later: in both lists, then paid from /bills; too little money is greyed and refused', async () => {
  await bill(mia, bob, 900, 'Engine'); await later(bob);
  same((await rows(mia)).items.map(i => [i.label, i.right]), [['Bills you wrote', '$900']], 'hers');
  same((await rows(boss)).items.map(i => [i.label, i.right]), [['Owed to the company', '$900']], "the boss's");
  same((await rows(bob)).items.map(i => [i.label, i.right, i.description]), [['Mechanic', '$900', 'Engine, today']], 'his');
  await bob.choose('Mechanic');
  const ui = await until('how', () => bob.ui.kind === 'menu' && /^Bill/.test(bob.ui.def.title) && bob.ui);
  same(ui.def.items.map(i => i.disabled ?? false), [true, false], 'greyed');
  bob.emit('xel:ui:result', ui.id, 1);
  await sleep(200);
  same(money(bob), [800, 5000], 'money');
  await rows(bob); await bob.choose('Mechanic'); await bob.choose('Pay by bank');
  await until('paid', () => bob.data.money.bank === 4100);
  await until('her share', () => mia.data.money.bank === 5220);
  await none(bob);
});

await test('the money is spent while they choose: the bill stays', async () => {
  await bill(mia, bob, 700); await later(bob);
  await rows(bob); await bob.choose('Mechanic');
  await until('how', () => bob.ui.kind === 'menu' && /^Bill/.test(bob.ui.def.title));
  const from = bob.events.length;
  const { id } = bob.ui;
  await s.run(`setmoney ${bob.id} cash 699`);
  bob.emit('xel:ui:result', id, 1);
  await until('a no', () => bob.notices(from).length || bob.data.money.cash === 699);
  await sleep(200);
  same(money(bob), [699, 4100], 'money');
  same((await rows(bob)).items.length, 1, 'bills');
});

await test('/bills: one step back, and all of it closed', async () => {
  await rows(mia); await mia.choose('Bills you wrote'); await mia.choose('Bob Dale');
  same((await mia.back()).def.title, 'Bills you wrote', 'from a bill');
  same((await mia.back()).def.title, 'Bills', 'from the bills they wrote');
  await mia.choose('Bills you wrote'); await mia.choose('Bob Dale'); await mia.shut();
  await rows(bob); await bob.choose('^Mechanic');
  same((await bob.back()).def.title, 'Bills', 'from paying'); await bob.shut();
});

// The app in the game's phone: its callbacks, as its script calls them.
let asks = 0;
const phone = async (p, name, ...more) => { await sleep(520); const id = `f${++asks}`, from = p.events.length; p.emit('xel:cb:xel_bills', id, name, ...more); return (await p.next('xel:cbr:xel_bills', x => x[0] === id, 8000, from)).args[2]; };
const list = l => Object.values(l ?? {});

await test('the app in the phone: their own bills, paid from it once, and nobody else\'s', async () => {
  let his = await phone(bob, 'bills'), hers = await phone(mia, 'bills');
  same(list(his.owe).map(b => [b.from, b.what, b.amount, b.age]), [['Mechanic', 'Tyres', 700, 'today']], 'his');
  same([list(his.wrote).length, his.boss], [0, false], 'he wrote none');
  same([list(hers.owe).length, list(hers.wrote).map(b => [b.to, b.amount])], [0, [['Bob Dale', 700]]], 'hers');
  same((await phone(boss, 'bills')).boss, true, "the boss's");
  const { id } = list(his.owe)[0], before = [money(bob), money(cop), await company('mechanic')];
  // Someone else's, one that isn't there, no such account, no money for it, not theirs to cancel.
  for (const [who, ...what] of [[cop, 'pay', id, 'bank'], [bob, 'pay', 'NOPE', 'bank'], [bob, 'pay', id, 'dirty'], [bob, 'pay', { id }, 'bank'], [bob, 'pay', id, 'cash'], [bob, 'cancel', id], [cop, 'cancel', id]]) await phone(who, ...what);
  same([money(bob), money(cop), await company('mechanic')], before, 'money after what they may not do');
  same(list((await phone(bob, 'bills')).owe).length, 1, 'still there');
  await bill(mia, bob, 5); const from = bob.events.length; await later(bob);
  await bob.next('xel_bills:changed', () => true, 5000, from);
  const small = list((await phone(bob, 'bills')).owe).find(b => b.amount === 5);
  const left = list((await phone(bob, 'pay', small.id, 'bank')).owe);
  same(left.map(b => b.amount), [700], 'after paying');
  same(money(bob)[1], before[0][1] - 5, 'bank');
  await phone(bob, 'pay', small.id, 'bank');
  same(money(bob)[1], before[0][1] - 5, 'paid twice');
  await bill(mia, bob, 6); await later(bob);
  const mine = list((await phone(mia, 'bills')).wrote).find(b => b.amount === 6);
  same(list((await phone(mia, 'cancel', mine.id)).wrote).map(b => b.amount), [700], 'after cancelling');
  mia.ui = {}; await sleep(520); mia.emit('xel_bills:write');
  await until('the form', () => mia.ui.kind === 'dialog'); mia.emit('xel:ui:result', mia.ui.id, false);
  await refusedWrite(bob);
});

await test('cancelled by the writer and by the boss, not by others; paid and cancelled at once', async () => {
  await s.run(`setmoney ${bob.id} cash 1000`);
  let from = bob.events.length;
  await rows(mia); await mia.choose('Bills you wrote'); await mia.choose('Bob Dale'); await mia.choose('Cancel');
  await bob.told(/Mechanic cancelled a bill of yours: \$700/, from);
  await none(bob);
  await bill(mia, bob, 100); await later(bob);
  await none(cop);
  // Both have it open: one of the two happens, never both.
  const before = await company('mechanic');
  await rows(boss); await boss.choose('Owed to the company'); await boss.choose('Bob Dale \\(Mia Dale\\)');
  const no = await until('the bill', () => boss.ui.kind === 'menu' && /^Bill/.test(boss.ui.def.title) && boss.ui);
  await rows(bob); await bob.choose('Mechanic');
  const yes = await until('how', () => bob.ui.kind === 'menu' && /^Bill/.test(bob.ui.def.title) && bob.ui);
  bob.emit('xel:ui:result', yes.id, 1); boss.emit('xel:ui:result', no.id, 1);
  await sleep(600);
  const paid = bob.data.money.cash === 900, cancelled = boss.notices().some(t => /is cancelled/.test(t));
  if (paid === cancelled) throw new Error(`paid ${paid}, cancelled ${cancelled}`);
  same(await company('mechanic'), before + (paid ? 80 : 0), 'the company');
  await none(bob);
});

await test('a dismissed writer can\'t cancel any more', async () => {
  await bill(mia, bob, 50); await later(bob);
  await rows(mia); await mia.choose('Bills you wrote');
  await mia.choose('Bob Dale');
  await until('the bill', () => mia.ui.kind === 'menu' && /^Bill/.test(mia.ui.def.title));
  await s.run(`setjob ${mia.id} unemployed 0`, /unemployed/i);
  const from = mia.events.length;
  await mia.choose('Cancel');
  await mia.told(/paid or cancelled/, from);
  same((await rows(bob)).items.length, 1, 'bills');
  await s.run(`setjob ${mia.id} mechanic 1`, /mechanic/i); await s.run(`t_duty ${mia.id}`, /t_duty/);
});

await test('three unpaid from one company are enough; another company may', async () => {
  for (let i = 0; i < 2; i++) { await bill(mia, bob, 10 + i); await later(bob); }
  await form(mia);
  const from = mia.events.length;
  await mia.fill({ who: bob.data.citizenid, amount: 10, what: 'x' });
  await mia.told(/has 3 unpaid bills/, from);
});

await test('a car dealer bills the price of a car', async () => {
  await s.run(`setjob ${boss.id} cardealer 0`, /cardealer/i); await s.run(`t_duty ${boss.id}`, /t_duty/);
  boss.move([2, 0, 10]); await sleep(200);
  const ui = await bill(boss, bob, 145000, 'Carbonizzare');
  same(ui.def.title, 'Bill: $145,000', 'what he reads');
  const from = boss.events.length;
  await bob.choose('Refuse'); await boss.told(/Bob Dale refuses/, from);
  await s.run(`setjob ${boss.id} mechanic 2`, /mechanic/i); await s.run(`t_duty ${boss.id}`, /t_duty/);
  boss.move([50, 0, 10]); await sleep(200);
});

await test('from the police there is no refusing, not even by leaving', async () => {
  const ui = await bill(cop, bob, 300, 'Broken window');
  if (ui.def.items.some(i => i.label === 'Refuse')) throw new Error('he could refuse');
  // Two at once, on the same person.
  await form(mia);
  let from = mia.events.length;
  await mia.fill({ who: bob.data.citizenid, amount: 10, what: 'x' });
  await mia.told(/giving Bob Dale a bill already/, from);
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await cop.told(/Bob Dale will pay later/);
  await sleep(1100);
  from = bob.events.length;
  await bob.select();
  await bob.told(/You have unpaid bills: 4, \$371 in all/, from);
});

await test('killed right after the money moved, and right before: settled without paying twice', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  await sleep(300);
  const file = s.dir + '/data/db/xel_bills.db';
  const read = () => { const db = new DatabaseSync(file); try { return db.prepare('SELECT id, amount, paying FROM xel_bills ORDER BY amount').all().map(r => ({ ...r })); } finally { db.close(); } };
  const [a, b] = read();
  same([a.amount, b.amount], [10, 11], 'bills on the disk');
  await s.run(`t_paid ${bob.id} 10 ${a.id}`, /t_paid: true/);
  await sleep(400);
  const bank = bob.data.money.bank;
  await s.crash();
  const db = new DatabaseSync(file);
  db.exec(`UPDATE xel_bills SET paying = 1 WHERE id IN ('${a.id}', '${b.id}')`);
  db.close();
  await s.start(); await s.line(/XEL .* ready/);
  const back = await s.join('bob', [1, 0, 10]);
  await back.hello(); await back.select();
  const during = await rows(back);
  same(during.items.filter(i => i.disabled).length, 2, 'not to be paid yet');
  await s.line(/was paid: settled/, 20000);
  await until('the other to be open again', async () => { const l = await rows(back); return l.items.length === 3 && l.items.every(i => !i.disabled); }, 8000);
  same(back.data.money.bank, bank, 'bank');
  same(read().map(r => [r.amount, r.paying]), [[11, 0], [50, 0], [300, 0]], 'on the disk');
});

await test('old ones are forgotten, and no script error', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const db = new DatabaseSync(s.dir + '/data/db/xel_bills.db');
  db.exec('UPDATE xel_bills SET at = 1000 WHERE amount < 100');
  db.close();
  await s.run('restart xel_bills'); await sleep(900);
  const bob = s.players.find(p => p.name === 'bob');
  same((await rows(bob)).items.map(i => i.right), ['$300'], 'left');
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
