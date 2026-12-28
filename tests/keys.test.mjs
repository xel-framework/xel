/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_keys: who can start an owned vehicle. `node tests/keys.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, own, out, sit, getOut, useItem, bar, held, engine } from './cars.mjs';

const rule = (chance, breaks, alarm) => t => t
  .replace(/ms = \d+/, 'ms = 600').replace(/chance = \d+/, `chance = ${chance}`).replace(/breaks = \d+/, `breaks = ${breaks}`)
  .replace(/alarm = \d+/, `alarm = ${alarm}`).replace(/pause = \d+/, 'pause = 1');
const s = await boot({
  ours: ['xel_core', 'xel_keys'], settings: { xel_keys: rule(100, 100, 100) },
  probe: 'on("xel_keys:alarm", function(source, v) print("ALARM " .. source .. " " .. v.plate) end)\ngo("t_shut", function(w) return car_locked(tonumber(w[1])) end)\n',
});
const HOLD = 'xel_keys:hold';
const off = (p, from = 0) => until(`${p.name}'s engine to be held off`, () => held(p, HOLD, from) === true, 4000);
const free = (p, from = 0) => until(`${p.name}'s engine to be free`, () => held(p, HOLD, from) === false && p.events.slice(from).some(e => e.name === HOLD), 5000);
const never = async (p, from, ms = 2200) => { await sleep(ms); if (p.events.slice(from).some(e => e.name === HOLD && e.args[0])) throw new Error(`${p.name} is held`); };

const bob = await play(s, 'bob', [0, 0, 10]), ann = await play(s, 'ann', [2, 0, 10]), cop = await play(s, 'cop', [100, 0, 10]);
const car = await own(s, bob);
await out(s, bob, car);
const keysOf = async p => { p.ui = {}; p.say('/keys'); await p.choose('.'); };

await test('the owner starts it, someone else doesn\'t, a passenger isn\'t asked', async () => {
  let from = bob.events.length;
  sit(bob, car); await never(bob, from); getOut(bob);
  from = ann.events.length;
  sit(ann, car, 0); await never(ann, from);
  sit(ann, car); await off(ann, from); await ann.told(/no key for this vehicle/, from);
  // Said again, for a game that let go in between.
  from = ann.events.length; await off(ann, from);
  getOut(ann); await free(ann, from);
});

await test('a key lent, and taken back', async () => {
  await keysOf(bob); await bob.choose('^Lend'); await bob.choose('^Ann');
  await ann.told(/lends you a key/);
  let from = ann.events.length;
  sit(ann, car); await never(ann, from);
  await sleep(200);
  await bob.choose('^Take back the key of Ann');
  await ann.told(/took back the key/, from); await off(ann, from);
  getOut(ann); await sleep(700);
});

await test('/keys: one step back, and all of it closed', async () => {
  await keysOf(bob); await bob.choose('^Lend'); await bob.back(); await bob.back();
  await bob.choose('.'); await bob.choose('^Lend'); await bob.shut();
});

await test('only from close, only what is theirs', async () => {
  await keysOf(bob); await bob.choose('^Lend');
  await until('the list', () => bob.ui.def?.items.some(i => /^Ann/.test(i.label)));
  ann.move([60, 0, 10]); await sleep(200);
  let from = bob.events.length;
  await bob.choose('^Ann'); await bob.told(/too far away/, from);
  ann.move([2, 0, 10]);
  bob.ui = {};
  ann.say('/keys');
  const ui = await until('her menu', () => ann.ui.def);
  if (!ui.items[0].disabled) throw new Error('she sees a vehicle that isn\'t hers');
  // Rubbish in place of a choice.
  for (const junk of [1, 99, -1, 'x', null, { back: 'x' }]) ann.emit('xel:ui:result', ann.ui.id, junk);
  from = ann.events.length;
  sit(ann, car); await off(ann, from); getOut(ann); await sleep(700);
});

await test('lent keys end when it is stored, and when it is sold', async () => {
  const lend = async () => { await keysOf(bob); await bob.choose('^Lend'); const from = ann.events.length; await bob.choose('^Ann'); await ann.told(/lends you a key/, from); bob.ui = {}; };
  await lend();
  await s.run(`t_recall ${car.id}`, /t_recall: in/);
  await out(s, bob, car);
  let from = ann.events.length;
  sit(ann, car); await off(ann, from); getOut(ann); await sleep(700);
  await lend();
  from = ann.events.length; const before = bob.events.length;
  sit(ann, car); await never(ann, from, 1300);
  await s.run(`t_sell ${car.id} ${cop.id}`, /sold/);
  await off(ann, from); getOut(ann); await sleep(700);
  sit(bob, car); await off(bob, before); getOut(bob);
  await s.run(`t_sell ${car.id} ${bob.id}`, /sold/);
  await sleep(700);
});

await test('police on duty start anything, off duty they don\'t', async () => {
  await s.run(`setjob ${cop.id} police 1`, /job police/);
  cop.move([1, 0, 10]);
  let from = cop.events.length;
  await until('off duty', () => cop.data.job.onDuty === false);
  sit(cop, car); await off(cop, from);
  await s.change('xel_keys', t => t); // and a restart while someone sits there
  from = cop.events.length;
  await until('it to be known again', () => held(cop, HOLD, from) === true, 5000);
  getOut(cop); await sleep(700);
});

await test('a lockpick: on foot, with a key, stopped, too early', async () => {
  await s.run(`giveitem ${ann.id} lockpick 3`, /lockpick/);
  await s.run(`giveitem ${bob.id} lockpick 1`, /lockpick/);
  let from = ann.events.length;
  await useItem(ann, 'lockpick'); await ann.told(/Stand beside a locked vehicle/, from);
  sit(bob, car); await sleep(1300);
  from = bob.events.length;
  await useItem(bob, 'lockpick'); await bob.told(/starts without it/, from);
  getOut(bob); await sleep(700);
  from = ann.events.length;
  sit(ann, car); await off(ann, from);
  await useItem(ann, 'lockpick'); await bar(ann, from, { early: true }); await ann.told(/You stopped/, from);
  await sleep(1100); from = ann.events.length;
  await useItem(ann, 'lockpick'); await bar(ann, from, { early: true, answer: false }); await ann.told(/You stopped/, from);
  // Out of the car before the end.
  await sleep(1100); from = ann.events.length;
  await useItem(ann, 'lockpick'); await ann.next('xel:ui:progress', () => true, 5000, from); getOut(ann);
  await bar(ann, from); await ann.told(/Stand beside a locked vehicle/, from);
  if (ann.data.items.lockpick !== 3) throw new Error('lockpicks: ' + ann.data.items.lockpick);
});

await test('a lockpick that works breaks, opens until the vehicle is stored, and rings', async () => {
  cop.ui = {}; cop.move([1, -100, 10]);
  await s.run(`t_duty ${cop.id}`);
  await until('on duty', () => cop.data.job.onDuty === true);
  let from = ann.events.length; const heard = cop.events.length, line = s.lines.length;
  sit(ann, car); await off(ann, from);
  await useItem(ann, 'lockpick'); await bar(ann, from);
  await ann.told(/broke/, from); await ann.told(/gives way/, from); await free(ann, from);
  await until('two left', () => ann.data.items.lockpick === 2);
  await cop.told(new RegExp(`forcing a vehicle.*${car.plate}.*100 m to the north\\.`), heard);
  await s.line(new RegExp(`ALARM ${ann.id} ${car.plate}`), 2000, line);
  // The owner isn't told that someone can start it.
  await keysOf(bob);
  const menu = await until('the vehicle', () => bob.ui.def?.items.some(i => /^Lend/.test(i.label)) && bob.ui.def);
  if (menu.items.length !== 1) throw new Error(JSON.stringify(menu.items));
  getOut(ann); await sleep(700);
  await s.run(`t_recall ${car.id}`, /in/); await out(s, bob, car);
  from = ann.events.length; sit(ann, car); await off(ann, from);
});

await test('one that fails, and one given away during the try', async () => {
  await s.change('xel_keys', rule(0, 0, 0));
  let from = ann.events.length;
  await useItem(ann, 'lockpick'); await bar(ann, from); await ann.told(/doesn't give way/, from);
  if (ann.data.items.lockpick !== 2) throw new Error('used up');
  await s.change('xel_keys', rule(100, 0, 0));
  from = ann.events.length;
  await off(ann, from);
  await useItem(ann, 'lockpick'); await ann.next('xel:ui:progress', () => true, 5000, from);
  await s.run(`removeitem ${ann.id} lockpick 2`, /lockpick/);
  await bar(ann, from); await ann.told(/didn't work/, from);
  if (held(ann, HOLD, from) !== true) throw new Error('open without a lockpick');
});

await test('the doors: whoever has a key, from close by; the police from beside it; a lockpick, and then the engine still needs one', async () => {
  await s.change('xel_keys', rule(100, 0, 0));
  getOut(ann); getOut(bob); cop.move([60, 0, 10]);
  await s.run(`t_recall ${car.id}`, /in/); await out(s, bob, car); await sleep(500);
  const shut = async () => (await s.run(`t_shut ${car.object}`, /t_shut: (\w+)/))[1] === 'true';
  const press = async (p, words) => { await sleep(800); const from = p.events.length; p.emit('xel_keys:doors'); await p.told(words, from); };
  await press(ann, /No vehicle you have a key for/);
  if (await shut()) throw new Error('she has no key');
  await press(bob, /^Locked: /);
  if (!await shut()) throw new Error('not locked');
  await press(ann, /No vehicle you have a key for/);
  bob.move([40, 0, 10]); await sleep(300);
  await press(bob, /No vehicle you have a key for/);
  bob.move([0, 0, 10]);
  await press(cop, /No vehicle you have a key for/);
  cop.move([2, 1, 10]); await sleep(300);
  await press(cop, /^Open: /); await press(cop, /^Locked: /);
  // Its owner is told why not, and no bar runs.
  await s.run(`giveitem ${bob.id} lockpick 1`, /lockpick/);
  await sleep(1100); let from = bob.events.length; await useItem(bob, 'lockpick'); await bob.told(/already have the key/, from);
  await s.run(`giveitem ${ann.id} lockpick 1`, /lockpick/);
  from = ann.events.length;
  await sleep(1100); await useItem(ann, 'lockpick'); await bar(ann, from); await ann.told(/The door opens/, from);
  if (await shut()) throw new Error('still locked');
  from = ann.events.length; sit(ann, car); await off(ann, from); getOut(ann); await sleep(700);
  await sleep(800); from = bob.events.length; bob.say('/lock'); await bob.told(/^Locked: /, from);
  await press(bob, /^Open: /);
  // From inside: locked once the last one is out, unless opened again before.
  sit(bob, car); sit(ann, car, 0); await sleep(1300);
  await press(bob, /^It locks when everybody is out/);
  getOut(bob); await sleep(2600);
  if (await shut()) throw new Error('locked with somebody inside');
  getOut(ann); await until('it to lock', shut, 5000);
  await press(bob, /^Open: /);
  sit(bob, car); await sleep(1300);
  await press(bob, /^It locks when everybody is out/); await press(bob, /^Open: /);
  getOut(bob); await sleep(2800);
  if (await shut()) throw new Error('locked though they changed their mind');
  // A key lent opens too, until it is taken back.
  await keysOf(bob); await bob.choose('^Lend'); await bob.choose('^Ann'); await ann.told(/lends you a key/, from);
  await press(ann, /^Locked: /); await press(ann, /^Open: /);
  await bob.choose('^Take back the key of Ann'); bob.ui = {};
  await press(ann, /No vehicle you have a key for/);
});

await test('leaving in the middle of a try', async () => {
  await s.run(`giveitem ${ann.id} lockpick 1`, /lockpick/);
  let at = ann.events.length; sit(ann, car); await off(ann, at);
  await sleep(1100);
  const from = ann.events.length;
  await useItem(ann, 'lockpick'); await ann.next('xel:ui:progress', () => true, 5000, from);
  await ann.leave();
  await sleep(1500);
});

await test('the client holds while told to, and never starts an engine', () => engine(['xel_keys'], `
local say = R.xel_keys.net["xel_keys:hold"]
frame() assert(not off())
say(true) frame() assert(off())
hold = nil frame() assert(off(), "taken up again when someone else let go")
say(false) assert(hold == nil) frame() assert(not off())
say(true) frame() seat(false) frame() seat(true) frame() assert(not off(), "another car is another matter")
say(true) frame() assert(off())
`));

await test('not a word of complaint', async () => { if (s.errors().length) throw new Error(s.errors().join('\n')); });
await s.remove();
finish();
