/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The rope: who can be tied up, by whom they are freed, and what it never undoes.
// `node tests/rope.test.mjs`
import { test, finish, until, sleep, OWN_SEATS } from './harness.mjs';
import { boot, play, useItem, bar, close, own, out, sit, getOut } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_jobs', 'xel_rope'],
  // More ropes than the pockets take: this suite is not about them.
  config: 'Config.death.seconds = 60\nConfig.inventory.slots, Config.inventory.maxWeight = 30, 30000',
  settings: {
    xel_jobs: t => OWN_SEATS + t + '\nConfig.cuffs.ms = 300\n',
    // The chance: one try in two, decided by the test (below).
    xel_rope: t => t + `
Config.ms, Config.untieMs, Config.cutMs, Config.askSeconds, Config.pause, Config.askedPause = 400, 900, 300, 2, 0.2, 0.2
Config.struggle = { after = 2, every = 1, ms = 300, chance = 0 }
register_command("chance", function(_, words) Config.struggle.chance = tonumber(words[1]) print("chance " .. words[1]) end)
register_command("comesback", function(_, words) Config.comesBack = words[1] == "true" print("back " .. words[1]) end)
`,
  },
});
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), cop = await play(s, 'cop', [0, 1, 10]);
const ropes = p => p.data.items.rope ?? 0;
const state = p => p.data.metadata.cuffed ?? false;
const free = p => until(`${p.name} to be free`, () => !state(p));
const tiedUp = p => until(`${p.name} to be tied`, () => state(p) === 'rope');
// Uses the rope on someone and answers the menu. `say`: what the other answers when asked.
const start = async (p, name, other, say) => {
  p.ui = {};
  if (other) other.ui = {};
  const from = p.events.length;
  await useItem(p, 'rope');
  await p.choose(name);
  if (say !== undefined) {
    const q = await until('the question', () => other.ui.kind === 'dialog' && other.ui);
    if (!/Let yourself be tied/.test(q.def.title)) throw new Error(q.def.title);
    if (say !== null) other.emit('xel:ui:result', q.id, say);
  }
  return from;
};
const tie = async (p, name, other) => { const from = await start(p, name, other, {}); await bar(p, from); await tiedUp(other); };
const line = async (p, text) => { await sleep(550); const from = p.events.length; p.say(text); return from; };
const noBar = (p, from) => { if (p.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar all the same'); };

await test('ready: ropes, and an officer on duty', async () => {
  await s.run(`giveitem ${ann.id} rope 5`, /rope/i);
  await s.run(`giveitem ${cop.id} handcuffs 1`, /handcuffs/i);
  await s.run(`setjob ${cop.id} police 1`, /police/);
  cop.say('/duty');
  await until('duty', () => cop.data.job.onDuty && ropes(ann) === 5);
});

await test('someone who says no, or nothing, isn\'t tied', async () => {
  let from = await start(ann, 'Bob', bob, false);
  await ann.told(/doesn't let you/, from); noBar(ann, from);
  from = await start(ann, 'Bob', bob, null);
  await ann.told(/doesn't let you/, from, 4000); noBar(ann, from);
  same(ropes(ann), 5, 'ropes'); same(state(bob), false, 'bob');
});

await test('someone who agrees is tied, as in handcuffs, for one rope', async () => {
  await tie(ann, 'Bob', bob);
  same(ropes(ann), 4, 'ropes');
  bob.inventory = null; bob.emit('xel:inv:open'); await sleep(400);
  if (bob.inventory) throw new Error('reaches into his pockets');
  // Not twice, and someone tied can't untie himself or tie others.
  await useItem(ann, 'rope');
  const menu = await until('the menu', () => ann.ui.kind === 'menu' && ann.ui);
  same(menu.def.items.map(i => i.label).join().includes('Bob'), false, 'offered again');
  await close(ann);
  for (const to of [cop.id, bob.id]) await bob.told(/can't do that in your state|isn't tied/, await line(bob, `/untie ${to}`));
  same(state(bob), 'rope', 'bob');
});

await test('untied by hand: it takes its time, and the rope comes back once', async () => {
  let from = await line(ann, '/untie');
  await bar(ann, from, { early: true });
  await ann.told(/You stopped/, from);
  same(state(bob), 'rope', 'bob, untied in no time');
  from = await line(ann, '/untie');
  const two = await line(cop, `/untie ${bob.id}`);
  await cop.told(/busy with/, two);
  await bar(ann, from);
  await free(bob);
  await until('the rope back', () => ropes(ann) === 5);
  same(ropes(cop), 0, 'the other one\'s ropes');
  await ann.told(/Nobody close to you is tied/, await line(ann, '/untie'));
});

await test('with a knife it is quicker, and the rope is lost; or as a setting it always is', async () => {
  await tie(ann, 'Bob', bob);
  await s.run(`giveitem ${cop.id} knife 1`, /knife/i);
  await until('a knife', () => cop.data.items.knife === 1);
  const from = await line(cop, '/untie');
  const e = await cop.next('xel:ui:progress', () => true, 4000, from);
  same(e.args[1].ms, 300, 'ms');
  await bar(cop, from);
  await free(bob); await sleep(200);
  same(ropes(cop) + ropes(ann), 4, 'ropes');
  await s.run(`comesback false`, /back false/);
  await tie(ann, 'Bob', bob);
  await bar(ann, await line(ann, '/untie'));
  await free(bob); await sleep(200);
  same(ropes(ann), 3, 'ropes');
  await s.run(`comesback true`, /back true/);
});

await test('walks away, too early, or the rope is gone: nothing happens', async () => {
  let from = await start(ann, 'Bob', bob, {});
  await ann.next('xel:ui:progress', () => true, 4000, from);
  bob.move([30, 0, 10]);
  await bar(ann, from);
  await ann.told(/isn't close/, from);
  bob.move([1, 0, 10]); await sleep(200);
  from = await start(ann, 'Bob', bob, {});
  await bar(ann, from, { early: true });
  await ann.told(/You stopped/, from);
  from = await start(ann, 'Bob', bob, {});
  await ann.next('xel:ui:progress', () => true, 4000, from);
  await s.run(`removeitem ${ann.id} rope 3`); await until('no rope', () => !ropes(ann));
  await bar(ann, from);
  await ann.told(/don't have a rope/, from);
  same(state(bob), false, 'bob');
  await s.run(`giveitem ${ann.id} rope 5`, /rope/i);
  await until('ropes', () => ropes(ann) === 5);
});

await test('two ropes for one person: one ties, the other is kept', async () => {
  await s.run(`giveitem ${cop.id} rope 1`, /rope/i);
  await until('a rope', () => ropes(cop) === 1);
  const from = await start(ann, 'Bob', bob, {});
  const two = await start(cop, 'Bob');
  await cop.told(/busy with/, two);
  await bar(ann, from); await tiedUp(bob);
  await until('one rope of hers gone, and only that', () => ropes(ann) * 10 + ropes(cop) === 41);
});

await test('the police free someone from a rope', async () => {
  const from = await line(cop, `/uncuff ${bob.id}`), told = bob.events.length - 1;
  await bar(cop, from);
  await free(bob);
  await bob.told(/untied you/, Math.max(0, told));
});

await test('real handcuffs: no rope over them, and neither /untie nor /struggle opens them', async () => {
  await s.run('chance 1', /chance 1/);
  // Over a rope they go, and from then on they are handcuffs.
  await tie(ann, 'Bob', bob);
  await sleep(2100);
  const pull = await line(bob, '/struggle');
  await bob.next('xel:ui:progress', () => true, 4000, pull);
  const untie = await line(ann, '/untie');
  await ann.next('xel:ui:progress', () => true, 4000, untie);
  await bar(cop, await line(cop, `/cuff ${bob.id}`));
  await until('handcuffs', () => state(bob) === true);
  await bar(bob, pull); await bar(ann, untie);
  await ann.told(/Those are handcuffs/, untie);
  await sleep(200);
  same(state(bob), true, 'bob');
  await ann.told(/Those are handcuffs/, await line(ann, `/untie ${bob.id}`));
  await ann.told(/Nobody close to you is tied/, await line(ann, '/untie'));
  await bob.told(/They don't give/, await line(bob, '/struggle'));
  await useItem(ann, 'rope');
  const menu = await until('the menu', () => ann.ui.kind === 'menu' && ann.ui);
  if (menu.def.items.some(i => /Bob/.test(i.label))) throw new Error('a rope over handcuffs');
  await close(ann);
  await bar(cop, await line(cop, `/uncuff ${bob.id}`)); await free(bob);
});

await test('struggling: after a time, not in a row, not in no time, and by chance', async () => {
  await s.run('chance 0', /chance 0/);
  await bob.told(/aren't tied up/, await line(bob, '/struggle'));
  await tie(ann, 'Bob', bob);
  await bob.told(/Try again in \d/, await line(bob, '/struggle'));
  await sleep(2000);
  const heard = ann.events.length;
  let from = await line(bob, '/struggle');
  await bar(bob, from);
  await bob.told(/The rope holds/, from); await ann.told(/Bob \w+ pulls at the rope/, heard);
  await bob.told(/Try again in \d/, await line(bob, '/struggle'));
  await s.run('chance 1', /chance 1/);
  await sleep(1500);
  from = await line(bob, '/struggle');
  await bar(bob, from, { early: true });
  await bob.told(/You stopped/, from); same(state(bob), 'rope', 'bob');
  await sleep(1500);
  const n = ropes(ann);
  await bar(bob, await line(bob, '/struggle'));
  await free(bob); same(ropes(ann), n, 'ropes');
});

await test('leaving while tied: still tied on return, and the wait starts again', async () => {
  await tie(ann, 'Bob', bob);
  await sleep(1800);
  await bob.leave(); await sleep(600);
  const back = await s.join('bob', [1, 0, 10]);
  await back.hello();
  if (!back.data) await back.select(0);
  same(state(back), 'rope', 'bob');
  await back.told(/Try again in \d/, await line(back, '/struggle'));
  await bar(ann, await line(ann, '/untie'));
  await free(back);
  globalThis.bob2 = back;
});

await test('down: not asked. Up again in the meantime: not tied', async () => {
  const bob = globalThis.bob2;
  const fall = async () => { bob.order({ do: 'died', weapon: '362c337e' }); await until('bob down', () => bob.data.metadata.isDead); await sleep(400); };
  const up = async () => { await s.run(`revive ${bob.id}`); await until('bob up', () => !bob.data.metadata.isDead); };
  await fall();
  let from = await start(ann, 'Bob', bob);
  await ann.next('xel:ui:progress', () => true, 4000, from);
  if (bob.ui.kind) throw new Error('asked');
  await up();
  await bar(ann, from);
  await ann.told(/doesn't let you/, from); same(state(bob), false, 'bob');
  await sleep(500);
  await fall();
  await bar(ann, await start(ann, 'Bob', bob)); await tiedUp(bob);
  await bob.told(/can't do that/, await line(bob, '/struggle'));
  await up(); same(state(bob), 'rope', 'bob');
  await bar(ann, await line(ann, '/untie')); await free(bob);
});

await test('in a vehicle: no rope; someone tied can be put into one by the police', async () => {
  const bob = globalThis.bob2, car = await own(s, ann);
  await out(s, ann, car);
  sit(bob, car); await sleep(1300);
  await ann.told(/Not in a vehicle/, await start(ann, 'Bob'));
  getOut(bob); sit(ann, car); await sleep(300);
  const from = ann.events.length;
  await useItem(ann, 'rope'); await ann.told(/Not in a vehicle/, from);
  getOut(ann); await sleep(1300);
  await tie(ann, 'Bob', bob);
  bob.ui = {};
  const put = await line(cop, `/putin ${bob.id}`);
  await cop.next('xel:ui:progress', () => true, 4000, put);
  if (bob.ui.kind) throw new Error('asked');
  await bar(cop, put);
  const asked = await bob.next('xel_jobs:putIn', () => true, 4000, 0);
  bob.emit('xel_jobs:seat', asked.args[0], 'no'); await cop.told(/didn't|couldn't|not|work/i, put);
  await bar(ann, await line(ann, '/untie')); await free(bob);
});

await test('either leaves in the middle: the rope is not lost, nor had twice', async () => {
  const bob = globalThis.bob2, n = ropes(ann);
  let from = await start(ann, 'Bob', bob, {});
  await ann.next('xel:ui:progress', () => true, 4000, from);
  await bob.leave(); await sleep(400);
  await bar(ann, from);
  await ann.told(/isn't close/, from);
  same(ropes(ann), n, 'ropes');
  from = await start(ann, 'Cop', cop, {});
  await ann.next('xel:ui:progress', () => true, 4000, from);
  await ann.leave(); await sleep(800);
  same(state(cop), false, 'the officer');
});

await test('no script error', async () => {
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
