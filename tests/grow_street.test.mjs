/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_grow's sales to passers-by (street.luau): what is sold and paid, a refusal, the call to the police, the limits of
// the hour and of the place, and the lies of a changed game. `node tests/grow_street.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_jobs', 'xel_grow'],
  settings: { xel_grow: t => t + `
Config.pause = 0
Config.street.ms, Config.street.refuse, Config.street.call = 300, 0, 100
Config.street.perHour = 4
Config.street.area = { radius = 40, most = 3, minutes = 10 }
` },
  probe: `
go("t_give", function(w) return XEL.getPlayer(tonumber(w[1])):addItem(w[2], tonumber(w[3]), { purity = tonumber(w[4]) }) end)
go("t_count", function(w) local n = 0 for _, i in XEL.getPlayer(tonumber(w[1])):getInventory().items do if i.name == w[2] then n += i.count end end return n end)
go("t_stow", function(w) return XEL.getPlayer(tonumber(w[1])):stow(w[2], tonumber(w[3])) end)
go("t_bag", function(w) local n = 0 for _, i in (XEL.getPlayer(tonumber(w[1])):getItems()) do if i.inBag and i.name == w[2] then n += i.count end end return n end)
go("t_dirty", function(w) return XEL.getPlayer(tonumber(w[1])):getMoney("dirty") end)
go("t_asked", function(w) local m = XEL.getPlayer(tonumber(w[1])).metadata.xel_grow_street return m and m.asked or 0 end)
go("t_old", function(w) local p = XEL.getPlayer(tonumber(w[1])) local m = p.metadata.xel_grow_street return p:setMeta("xel_grow_street", { since = m.since - 3600, asked = m.asked }) end)
`,
});
const num = async (what, p, more = '') => Number((await s.run(`${what} ${p.id} ${more}`.trim(), new RegExp(`${what}: (\\S+)`)))[1]);
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const between = (n, a, b, what) => { if (!(n >= a && n <= b)) throw new Error(`${what}: ${n}, not from ${a} to ${b}`); };
const give = (p, n = 30, item = 'weed') => s.run(`t_give ${p.id} ${item} ${n} 100`, /t_give: true/);
const go = async (p, at) => { p.at = at; p.move(at); await sleep(300); };
const person = async (name, at) => { const p = await play(s, name, at); p.at = at; return p; };
// Asks the passer-by beside them, and fills the bar.
const ask = async (p, who) => {
  const from = p.events.length;
  p.emit('xel_grow:sell', who ?? { x: p.at[0] + 1, y: p.at[1], z: 10 });
  const e = await p.next('xel:ui:progress', () => true, 3000, from);
  await sleep(e.args[1].ms + 60);
  p.emit('xel:ui:result', e.args[0], true);
  return from;
};
const refused = async (p, who, text) => {
  const from = p.events.length, had = await num('t_count', p, 'weed'), money = await num('t_dirty', p);
  p.emit('xel_grow:sell', who);
  if (text) await p.told(text, from); else await sleep(500);
  if (p.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar came');
  same(await num('t_count', p, 'weed'), had, 'weed'); same(await num('t_dirty', p), money, 'dirty money');
};

const ann = await person('ann', [0, 0, 10]), bob = await person('bob', [500, 0, 10]);
let cop;

await test('their game is told what these people buy, and the word', async () => {
  const from = ann.events.length;
  ann.emit('xel_grow:street');
  const t = (await ann.next('xel_grow:street', () => true, 3000, from)).args[0];
  same(t.items.weed, true, 'weed'); same(t.items.weed_seed, undefined, 'a seed'); same(t.word, 'Sell', 'the word');
});
await test('nothing to sell: told so, no bar', () => refused(ann, { x: 1, y: 0, z: 10 }, /./));
await test('a sale: one to three, paid in dirty money', async () => {
  await give(ann);
  const from = await ask(ann);
  await ann.told(/sold for/, from);
  const left = await num('t_count', ann, 'weed'), money = await num('t_dirty', ann), n = 30 - left;
  between(n, 1, 3, 'sold');
  // 30 each, a tenth more for what weed does by itself, a fifth more in the street; one percent less after each one.
  between(money, Math.floor(n * 33 * 1.2 * 0.97) - 2, Math.floor(n * 33 * 1.2), 'paid');
  same(await num('t_asked', ann), 1, 'asked');
});
await test('lies: far away, not a number, no table, an object that isn\'t there', async () => {
  await refused(ann, { x: 50, y: 0, z: 10 }, /walked away/);
  await refused(ann, { x: 'here', y: 0, z: 10 });
  await refused(ann, 5);
  await refused(ann, { x: 1, y: 0, z: 10, object: 999999 }, /walked away/);
  same(await num('t_asked', ann), 1, 'asked');
});
await test('two at once: one bar, one sale', async () => {
  const had = await num('t_count', ann, 'weed'), from = ann.events.length;
  for (let i = 0; i < 3; i++) ann.emit('xel_grow:sell', { x: 1, y: 0, z: 10 });
  const e = await ann.next('xel:ui:progress', () => true, 3000, from);
  await sleep(400); ann.emit('xel:ui:result', e.args[0], true);
  await ann.told(/sold for/, from); await sleep(300);
  same(ann.events.slice(from).filter(x => x.name === 'xel:ui:progress').length, 1, 'bars');
  between(had - await num('t_count', ann, 'weed'), 1, 3, 'sold');
});
await test('the third sale here is the last: the next one has to move on, whoever sells', async () => {
  await ann.told(/sold for/, await ask(ann));
  await give(bob); await go(bob, [5, 0, 10]);
  await refused(bob, { x: 6, y: 0, z: 10 }, /Move on/);
  await go(bob, [500, 0, 10]);
  await bob.told(/sold for/, await ask(bob));
});
await test('two sell the last one of a place at once: one of them has to move on', async () => {
  const cat = await person('cat', [0, 900, 10]), dan = await person('dan', [4, 900, 10]);
  await give(cat); await give(dan);
  await cat.told(/sold for/, await ask(cat)); await cat.told(/sold for/, await ask(cat));
  const [a, b] = await Promise.all([ask(cat), ask(dan)]);
  const said = async (p, from) => (await p.told(/sold for|Move on/, from), p.events.slice(from).some(e => /Move on/.test(JSON.stringify(e.args))));
  const moved = [await said(cat, a), await said(dan, b)];
  same(moved.filter(Boolean).length, 1, 'told to move on');
});
await test('in the bag only: sold from there; with some in the pockets too, the pockets first', async () => {
  const eve = await person('eve', [0, 1500, 10]);
  await s.run(`t_give ${eve.id} duffelbag 1 0`, /t_give: true/);
  await s.run(`t_stow ${eve.id} weed 20`, /t_stow: 20/);
  same(await num('t_count', eve, 'weed'), 0, 'in the pockets');
  await eve.told(/sold for/, await ask(eve));
  const bag = await num('t_bag', eve, 'weed');
  between(20 - bag, 1, 3, 'sold from the bag'); between(await num('t_dirty', eve), 1, 1000, 'paid');
  await give(eve, 10, 'coke');
  await eve.told(/sold for/, await ask(eve));
  same(await num('t_bag', eve, 'weed'), bag, 'the bag'); between(10 - await num('t_count', eve, 'coke'), 1, 3, 'sold from the pockets');
});
await test('enough in this hour, wherever; the next hour is a new one', async () => {
  await go(ann, [0, 500, 10]);
  await ann.told(/sold for/, await ask(ann));
  await refused(ann, { x: 1, y: 500, z: 10 }, /Lie low/);
  await s.run(`t_old ${ann.id}`, /t_old: true/);
  await ann.told(/sold for/, await ask(ann));
  same(await num('t_asked', ann), 1, 'asked');
});
await test('they get into a vehicle during the bar: it stops, nothing taken, nobody counted', async () => {
  const had = await num('t_count', ann, 'weed'), money = await num('t_dirty', ann), asked = await num('t_asked', ann);
  const from = ann.events.length;
  ann.emit('xel_grow:sell', { x: ann.at[0] + 1, y: ann.at[1], z: 10 });
  await ann.next('xel:ui:progress', () => true, 3000, from);
  ann.emit('xel_grow:rides');
  await ann.told(/walked away/, from); await sleep(500);
  same(await num('t_count', ann, 'weed'), had, 'weed'); same(await num('t_dirty', ann), money, 'dirty money');
  same(await num('t_asked', ann), asked, 'asked');
  await ann.told(/sold for/, await ask(ann));
});
await test('police on duty can\'t', async () => {
  cop = await person('cop', [800, 0, 10]);
  await give(cop);
  await s.run(`setjob ${cop.id} police 2`, /police/i); await s.run(`t_duty ${cop.id}`, /t_duty/);
  await until('on duty', () => cop.data.job.name === 'police' && cop.data.job.onDuty);
  await refused(cop, { x: 801, y: 0, z: 10 }, /./);
});
await test('they want none: nothing sold, counted, and the police get a call that isn\'t to the metre', async () => {
  await s.change('xel_grow', t => t + '\nConfig.street.refuse = 100\n');
  await sleep(500);
  const at = cop.events.length, had = await num('t_count', bob, 'weed'), asked = await num('t_asked', bob);
  await bob.told(/taking out their phone/, await ask(bob));
  same(await num('t_count', bob, 'weed'), had, 'weed'); same(await num('t_asked', bob), asked + 1, 'asked');
  const list = (await cop.next('xel_jobs:alerts', a => Object.keys(a[0] ?? {}).length > 0, 4000, at)).args[0];
  const a = Object.values(list).at(-1);
  between(Math.hypot(a.x - 500, a.y), 0, 31, 'metres from the deal');
});
await test('a config from before this: off, no error, and their game is told once', async () => {
  await s.change('xel_grow', t => t + '\nConfig.street = nil\n');
  await sleep(500);
  const from = ann.events.length, n = s.errors().length;
  ann.emit('xel_grow:street');
  same((await ann.next('xel_grow:street', () => true, 3000, from)).args[0], false, 'what is sold');
  await refused(ann, { x: ann.at[0] + 1, y: ann.at[1], z: 10 });
  same(s.errors().length, n, 'errors');
});
if (s.errors().length) console.log(s.errors().join('\n'));
await s.remove();
finish();
