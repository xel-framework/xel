/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_school: the theory test, the way along the check points, and what ends it.
// `node tests/school.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, usePlace } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_school'],
  settings: { xel_school: t => t + `
Config.theory.questions, Config.theory.right, Config.theory.pause = 3, 2, 0
Config.test.pause, Config.test.away, Config.test.grace, Config.test.again = 0, 2, 1, 1
Config.licences[1].limit = 100
` },
  probe: `go("t_place", function(w) return XEL.addPlace({ type = w[1], name = w[2], x = tonumber(w[3]), y = tonumber(w[4]), z = 10, data = { step = tonumber(w[5]), only = w[6] } }) ~= nil end)
go("t_meta", function(w) return json.encode(XEL.getPlayer(tonumber(w[1])):getMeta(w[2])) end)
`,
});
const RIGHT = { 'You stop': 1 };
const { readFileSync } = await import('node:fs');
const { root } = await import('./harness.mjs');
for (const m of readFileSync(root + '/resources/xel_school/questions.luau', 'utf8').matchAll(/\{ "([^"]+)", "([^"]+)"/g)) RIGHT[m[1]] = m[2];
const meta = async (p, key) => JSON.parse((await s.run(`t_meta ${p.id} ${key}`, /t_meta: (.*)/))[1] || 'null');
const escape = x => x.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
const answer = async (p, n, well) => {
  const ui = await until(`question ${n}`, () => p.ui.kind === 'menu' && p.ui.def.title === `Question ${n} of 3` && p.ui);
  const good = RIGHT[ui.def.subtitle];
  const line = ui.def.items.find(i => (i.label === good) === well);
  p.ui = {};
  p.emit('xel:ui:result', ui.id, ui.def.items.indexOf(line) + 1);
};
const desk = async (p, choice) => { await usePlace(p, 'driving_school'); await p.choose(choice); };
const theory = async (p, ...marks) => { await desk(p, '^Theory'); await p.choose('^Pay in cash'); for (const [i, m] of marks.entries()) await answer(p, i + 1, m); };

const ann = await play(s, 'ann', [0, 0, 10]);
await s.run('t_place driving_school desk 0 0', /t_place: true/);

await test('without the theory test no licence, and it is paid for each time', async () => {
  await usePlace(ann, 'driving_school');
  const ui = await until('the desk', () => ann.ui.kind === 'menu' && ann.ui);
  if (ui.def.items.map(i => Boolean(i.disabled)).join() !== 'false,true,true,true') throw new Error(JSON.stringify(ui.def.items));
  ann.ui = {}; ann.emit('xel:ui:result', ui.id, false);
  const from = ann.events.length;
  await theory(ann, true, false, false);
  await ann.told(/1 out of 3: you needed 2/, from);
  if (ann.data.money.cash !== 900) throw new Error('cash ' + ann.data.money.cash);
});

await test('one step back, and all of it closed; a question has nothing before it', async () => {
  await desk(ann, '^Theory');
  const cash = ann.data.money.cash;
  await ann.back(); await ann.choose('^Theory'); await ann.shut();
  if (ann.data.money.cash !== cash) throw new Error('paid');
  await desk(ann, '^Theory'); await ann.choose('^Pay in cash');
  for (let n = 1; n <= 3; n++) {
    const ui = await until(`question ${n}`, () => ann.ui.kind === 'menu' && ann.ui.def.title === `Question ${n} of 3` && ann.ui);
    if (ui.def.back || ui.def.reach !== 10) throw new Error(JSON.stringify([ui.def.back, ui.def.reach]));
    ann.ui = {}; ann.emit('xel:ui:result', ui.id, false);
  }
  await ann.told(/0 out of 3/);
});

await test('two right answers out of three: passed', async () => {
  const from = ann.events.length;
  await theory(ann, true, false, true);
  await ann.told(/2 out of 3: you have passed/, from);
  if ((await meta(ann, 'school')).theory !== true) throw new Error('not kept');
});

await test('no way put down: no test', async () => {
  await usePlace(ann, 'driving_school');
  const ui = await until('the desk', () => ann.ui.kind === 'menu' && ann.ui);
  if (!ui.def.items[1].disabled || !/No route/.test(ui.def.items[1].description)) throw new Error(JSON.stringify(ui.def.items[1]));
  ann.ui = {}; ann.emit('xel:ui:result', ui.id, false);
  for (const [n, x, only] of [[2, 400, ''], [1, 200, ''], [3, 600, 'truck']]) await s.run(`t_place driving_check c${n} ${x} 0 ${n} ${only}`, /t_place: true/);
});

const MODELS = { '^Car licence': '3d45e1e69ec09232', '^Motorbike': '10d323d555ac74db', '^Truck': '2e5f37f8732e594f' };
const begin = async licence => {
  ann.order({ do: 'seat', object: 0 }); ann.move([0, 0, 10]); await sleep(1200);
  const from = ann.events.length;
  await desk(ann, licence);
  await ann.choose('^Pay by bank');
  const e = await ann.next('xel_school:test', a => a[0], 6000, from);
  const object = e.args[0];
  await sleep(300);
  ann.order({ do: 'seat', object, seat: -1, model: MODELS[licence] });
  await sleep(1200);
  return object;
};
// On its way to `x`, at `ms` metres a second, car and driver together.
const go = async (object, x, ms) => {
  while (Math.abs(ann.at[0] - x) > .5) {
    const d = Math.sign(x - ann.at[0]) * Math.min(ms / 5, Math.abs(x - ann.at[0]));
    ann.move([ann.at[0] + d, 0, 10]); ann.order({ do: 'object', id: object });
    await sleep(200);
  }
};
const over = from => ann.next('xel_school:test', a => a[0] === false, 8000, from);

await test('the whole way at a fair speed: the licence, and the vehicle goes', async () => {
  const from = ann.events.length;
  const object = await begin('^Car licence');
  await go(object, 200, 25);
  await ann.told(/Check point 2 of 2/, from);
  await go(object, 400, 25);
  await ann.told(/bring it back/, from);
  await go(object, 0, 25);
  await ann.told(/You have your licence: Car licence/, from);
  if ((await meta(ann, 'licences')).driver !== true) throw new Error('no licence');
  if (ann.data.money.bank !== 4500) throw new Error('bank ' + ann.data.money.bank);
});

await test('put at the check points by a changed game: none of them counts, driven to it does', async () => {
  const from = ann.events.length;
  const object = await begin('^Motorbike');
  const jump = async x => { ann.move([x, 0, 10]); ann.order({ do: 'object', id: object }); await sleep(1800); };
  await jump(200);
  await ann.told(/You didn't drive here/, from);
  for (const x of [400, 0, 200]) await jump(x);
  if (ann.notices(from).some(n => /Check point 2|bring it back|You have your licence/.test(JSON.stringify(n)))) throw new Error('passed');
  await jump(0); await go(object, 200, 20);
  await ann.told(/Check point 2 of 2/, from);
  ann.say('/stoptest'); await ann.told(/You stopped the test/, from);
  ann.order({ do: 'seat', object: 0 }); await ann.next('removed', e => e.id === object, 8000, from);
  if ((await meta(ann, 'licences')).bike) throw new Error('a licence all the same');
});

await test('too fast and knocks: three faults and it is over', async () => {
  const from = ann.events.length;
  const object = await begin('^Motorbike');
  ann.emit('xel_school:knock');
  await ann.told(/A knock. Fault 1 of 3/, from);
  await go(object, 190, 45);
  await ann.told(/Too fast: \d+ km\/h where 80 is the limit. Fault 2 of 3/, from);
  ann.emit('xel_school:knock');
  await ann.told(/Too many faults/, from);
  await over(from);
  if ((await meta(ann, 'licences')).bike) throw new Error('a licence all the same');
  // Put out of the vehicle, the game's way, and the vehicle goes.
  await ann.next('xel_school:out', a => a[0] === object, 8000, from);
  ann.order({ do: 'seat', object: 0 });
  await ann.next('removed', e => e.id === object, 8000, from);
  // The test is over: she can start again from the desk, and pays again.
  const bank = ann.data.money.bank;
  const mark = ann.events.length;
  const again = await begin('^Motorbike');
  if (again === object) throw new Error('the same vehicle');
  await until('paid again', () => ann.data.money.bank === bank - 400);
  ann.say('/stoptest');
  await ann.told(/You stopped the test/, mark);
  ann.order({ do: 'seat', object: 0 });
  await ann.next('removed', e => e.id === again, 8000, mark);
});

await test('out of the vehicle for too long; and /stoptest', async () => {
  let from = ann.events.length;
  await begin('^Truck');
  ann.order({ do: 'seat', object: 0 });
  await ann.told(/Back in the vehicle/, from);
  await ann.told(/You left the vehicle/, from);
  await sleep(600);
  from = ann.events.length;
  await begin('^Truck');
  ann.say('/stoptest');
  await ann.told(/You stopped the test/, from);
  ann.order({ do: 'seat', object: 0 });
});

await test('the tablet: what is right only comes after the answer, and an old answer counts for nothing', async () => {
  const bob = await play(s, 'bob', [0, 0, 10]);
  bob.emit('xel_school:page');
  const start = bob.events.length;
  await desk(bob, '^Theory'); await bob.choose('^Pay in cash');
  const next = (what, from) => bob.next('xel_school:tablet', a => a[0] && a[0][what], 6000, from).then(e => e.args[0][what]);
  let from = start, old;
  for (let n = 1; n <= 3; n++) {
    const q = await until(`question ${n}`, () => bob.events.slice(start).find(e => e.name === 'xel_school:tablet' && e.args[0]?.question?.n === n)?.args[0].question);
    if ('right' in q) throw new Error(JSON.stringify(q));
    const good = q.answers.indexOf(RIGHT[q.text]) + 1, bad = good === 1 ? 2 : 1;
    if (old) bob.emit('xel_school:answer', old, good);
    bob.emit('xel_school:answer', q.id, 9);
    from = bob.events.length;
    bob.emit('xel_school:answer', q.id, n === 2 ? bad : good);
    const v = await next('verdict', from);
    if (v.right !== good || v.chosen !== (n === 2 ? bad : good)) throw new Error(JSON.stringify([q, v]));
    old = q.id;
  }
  const r = await next('result', from);
  if (!r.passed || r.right !== 2 || r.wrong.length !== 1) throw new Error(JSON.stringify(r));
  if ((await meta(bob, 'school')).theory !== true) throw new Error('not kept');
});

await test('the tablet: giving up is a failed test', async () => {
  const cat = await play(s, 'cat', [0, 0, 10]);
  cat.emit('xel_school:page');
  const from = cat.events.length;
  await desk(cat, '^Theory'); await cat.choose('^Pay in cash');
  await cat.next('xel_school:tablet', a => a[0]?.question, 6000, from);
  cat.emit('xel_school:leave');
  await cat.told(/you gave up/, from);
  await sleep(300);
  if ((await meta(cat, 'school')).theory) throw new Error('passed');
});

await test('not a word of complaint', async () => { if (s.errors().length) throw new Error(s.errors().join('\n      ')); });
await s.remove();
finish();
