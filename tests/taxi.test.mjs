/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_taxi: calls, the meter, paying or not, fares of the game's own, and the ways round them.
// `node tests/taxi.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, own, out, sit, getOut } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_taxi'],
  // A kilometre in two seconds is honest here.
  settings: { xel_taxi: t => t + `
Config.maxSpeed, Config.stay, Config.pause, Config.answer, Config.tell = 800, 2, 0, 3, 2
Config.fares.seconds, Config.fares.near, Config.fares.perHour = 1, 1500, 6
` },
  probe: 'go("t_place", function(w) return XEL.addPlace({ type = w[1], name = w[2], label = "The " .. w[2], x = tonumber(w[3]), y = tonumber(w[4]), z = 10 }) ~= nil end)\n',
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const company = async () => Number((await s.run('t_money taxi', /t_money: (\d+)/))[1]);
const cash = p => p.data.money.cash;
const told = async (p, line, pattern) => { const from = p.events.length; p.ui = {}; p.say(line); await p.told(pattern, from); };
const spot = p => { const a = p.events.filter(e => e.name === 'xel_taxi:spot').at(-1)?.args[0]; return a ? [a.x, a.y, a.label] : null; };
// The vehicle goes with tom: the server seats nobody in one that is far from them.
const put = (people, at) => { for (const p of people) { p.move(at); if (p === tom) p.order({ do: 'object', id: car.object }); } };
// Some 600 metres a second, all of them together.
const drive = async (people, to) => {
  const [x, y] = people[0].at, n = Math.ceil(Math.hypot(to[0] - x, to[1] - y) / 60);
  for (let i = 1; i <= n; i++) { put(people, [x + (to[0] - x) * i / n, y + (to[1] - y) * i / n, 10]); await sleep(100); }
};
const call = async p => { const from = p.events.length; p.say('/taxi'); await p.told(/Your call is out/, from); };
const take = async (d, name) => { d.ui = {}; d.say('/fares'); await d.choose(name); };
const payMenu = p => until('what to pay', () => p.ui.kind === 'menu' && /^Your ride/.test(p.ui.def.title) && p.ui);

// `let`: someone who leaves the game comes back as another test player.
let tom = await play(s, 'tom', [0, 0, 10]), tim = await play(s, 'tim', [100, 0, 10]), bob = await play(s, 'bob', [300, 300, 10]);
// Back in the game, playing the same character.
const rejoin = async name => { const p = await s.join(name); await p.hello(); return p.select(); };
const car = await own(s, tom); await out(s, tom, car);
const other = await own(s, tim); await out(s, tim, other);

await test('nobody drives: the customer is told; only drivers on duty see the calls', async () => {
  await told(bob, '/taxi', /No taxi is working/);
  await told(bob, '/fares', /for taxi drivers/);
  for (const p of [tom, tim]) await s.run(`setjob ${p.id} taxi 0`, /taxi/i);
  await told(tom, '/fares', /off duty/);
  for (const p of [tom, tim]) await s.run(`t_duty ${p.id}`, /t_duty/);
  await told(tom, '/taxi', /You are the taxi/);
});

await test('a call reaches the drivers, and the first to take it has it', async () => {
  const from = [tom, tim, bob].map(p => p.events.length);
  await call(bob);
  await tom.told(/Call #1: Bob Dale, 424 m to the north-east/, from[0]);
  await tim.told(/Call #1: Bob Dale, 360 m to the north/, from[1]);
  for (const p of [tom, tim]) { p.ui = {}; p.say('/fares'); }
  for (const p of [tom, tim]) await until('the list', () => p.ui.kind === 'menu');
  same(tom.ui.def.items.map(i => [i.label, i.disabled ?? false]), [['#1 Bob Dale', false], ['Look for a fare', true]], 'list');
  for (const p of [tom, tim]) p.emit('xel:ui:result', p.ui.id, 1);
  await until('one of them to be late', () => [tom, tim].some((p, i) => p.notices(from[i]).some(t => /Someone else has that call/.test(t))));
  const won = [tom, tim].filter(p => spot(p));
  same(won.length, 1, 'drivers who have it');
  await bob.told(new RegExp(`${won[0].data.firstname} Dale takes you`), from[2]);
  // Given up: open again, and the other takes it.
  const mark = bob.events.length;
  won[0].ui = {}; won[0].say('/fares'); await won[0].choose('Give it up');
  await bob.told(/Your driver can't come/, mark);
  await until('no mark', () => spot(won[0]) === null);
  await take(tom, 'Bob Dale');
  await until('the mark', () => JSON.stringify(spot(tom)) === JSON.stringify([300, 300, 'Bob Dale']));
});

await test('the meter starts only with both in the same vehicle, and counts what it drives', async () => {
  let from = bob.events.length;
  sit(tom, car);
  await drive([tom], [300, 300]);
  tim.move([300, 300, 10]); tim.order({ do: 'object', id: other.object }); await sleep(200);
  sit(bob, other, 0); // in some other vehicle
  await sleep(1300);
  if (bob.notices(from).some(t => /meter runs/.test(t))) throw new Error('the meter runs');
  sit(bob, car, 0);
  await bob.told(/The meter runs: \$10, and \$90/, from);
  same(spot(tom), null, 'mark');
  from = bob.events.length;
  await drive([tom, bob], [300, 1300]);
  await bob.told(/Meter: \$\d+ for/, from);
  await sleep(1200);
  // A jump isn't driven.
  put([tom, bob], [300, 9300, 10]); await sleep(1200);
  await told(bob, '/taxi', /Meter: \$(98|99|100) for 1\.0 km/);
});

await test('getting out ends it; he pays what the meter says, once, and the company gets its part', async () => {
  const before = cash(bob), had = cash(tom), from = tom.events.length;
  bob.ui = {};
  getOut(bob);
  const ui = await payMenu(bob);
  for (let i = 0; i < 4; i++) bob.emit('xel:ui:result', ui.id, 1);
  await tom.told(/Bob Dale paid \$(98|99|100)\. The company gets \$(19|20)/, from);
  await sleep(300);
  const price = before - cash(bob), part = await company();
  if (price < 98 || price > 100) throw new Error('price ' + price);
  same([part, cash(tom) - had], [Math.floor(price / 5), price - part], 'company and driver');
  getOut(tom);
});

// Together in the car, the meter running.
const ride = async (km = 0.6) => {
  put([tom, bob], [0, 0, 10]); await sleep(200);
  await call(bob); await take(tom, 'Bob Dale');
  const from = bob.events.length;
  sit(tom, car); sit(bob, car, 0);
  await bob.told(/The meter runs/, from);
  await drive([tom, bob], [km * 1000, 0]);
  await sleep(1100);
};

await test('a minute without an answer, or no money: he owes it, and gets no other taxi before', async () => {
  await ride();
  let from = tom.events.length;
  bob.ui = {};
  getOut(bob); getOut(tom);
  await payMenu(bob);
  await tom.told(/Bob Dale hasn't paid the \$6\d/, from, 6000);
  bob.ui = {}; bob.say('/taxi'); await payMenu(bob);
  const money = bob.data.money;
  await s.run(`setmoney ${bob.id} cash 5`); await s.run(`setmoney ${bob.id} bank 5`);
  bob.emit('xel:ui:result', bob.ui.id, 1); // they were there when he was asked
  await sleep(500);
  same([cash(bob), bob.data.money.bank], [5, 5], 'money');
  await s.run(`setmoney ${bob.id} cash ${money.cash}`); await s.run(`setmoney ${bob.id} bank ${money.bank}`);
  await sleep(200);
  from = tom.events.length;
  bob.ui = {}; bob.say('/taxi'); await payMenu(bob); await bob.choose('Pay by bank');
  await tom.told(/Bob Dale paid/, from);
});

await test('in and out on the spot costs nothing', async () => {
  await ride(0);
  const from = bob.events.length, before = cash(bob);
  getOut(bob); getOut(tom);
  await bob.told(/Too short a ride/, from);
  same(cash(bob), before, 'cash');
});

await test('the customer leaves in the middle: asked when he is back. The driver: nothing to pay', async () => {
  await ride();
  let from = tom.events.length;
  // Gone from the game: /logout isn't possible in a vehicle.
  await bob.leave();
  await tom.told(/Bob Dale hasn't paid/, from);
  bob = await rejoin('bob');
  getOut(tom); await sleep(200);
  bob.ui = {}; bob.say('/taxi'); await payMenu(bob); await bob.choose('Pay in cash');
  await tom.told(/Bob Dale paid/, from);
  await ride();
  from = bob.events.length;
  await tom.leave();
  await bob.told(/Your driver is gone/, from);
  getOut(bob);
  tom = await rejoin('tom');
  if (!tom.data.job.onDuty) await s.run(`t_duty ${tom.id}`, /t_duty/);
  await s.run(`t_recall ${car.id}`, /t_recall/); // it went to the garage when he left
  await out(s, tom, car);
});

await test('someone goes down: in the ride nobody owes, before it the call ends or is open again', async () => {
  await ride();
  let from = tom.events.length;
  bob.order({ do: 'died', weapon: '362c337e' });
  await tom.told(/Someone is down/, from);
  getOut(bob); getOut(tom);
  await s.run(`revive ${bob.id}`); await until('bob up', () => !bob.data.metadata.isDead);
  put([bob, tom], [0, 0, 10]);
  await call(bob); await take(tom, 'Bob Dale');
  from = bob.events.length;
  tom.order({ do: 'died', weapon: '362c337e' });
  await bob.told(/Your driver can't come/, from);
  await s.run(`revive ${tom.id}`); await until('tom up', () => !tom.data.metadata.isDead);
  await take(tom, 'Bob Dale');
  from = tom.events.length;
  bob.say('/taxi'); await bob.fill({});
  await bob.told(/Your taxi is cancelled/);
  await tom.told(/doesn't need you any more/, from);
  await until('no mark', () => spot(tom) === null);
});

await test('fares of the game: none without places; then from one to another, paid less', async () => {
  await take(tom, 'Look for a fare');
  await tom.told(/Nobody needs a taxi/);
  for (const [type, name, x, y] of [['bank', 'a', 1000, 0], ['shop', 'b', 0, 3000], ['office', 'c', 500, 0]]) {
    await s.run(`t_place ${type} ${name} ${x} ${y}`, /t_place/);
  }
});

const fare = async () => {
  put([tom], [0, 0, 10]); await sleep(150);
  const from = tom.events.length;
  await take(tom, 'Look for a fare');
  await tom.told(/A customer waits at/, from);
  await until('the mark', () => spot(tom)?.[0] === 1000);
};

await test('a fare driven honestly pays once', async () => {
  await fare();
  let from = tom.events.length;
  await drive([tom], [1000, 0]);
  await tom.told(/Come with a vehicle/, from);
  sit(tom, car);
  // 5 + 3.16 km at 40.
  await tom.told(/They want to go to .*3162 m to the north.* It pays \$131/, from);
  same(spot(tom).slice(0, 2), [0, 3000], 'mark');
  const before = cash(tom), had = await company();
  await drive([tom], [0, 3000]);
  await tom.told(/Your customer paid \$131\. The company gets \$26/, from);
  await sleep(2500);
  same([cash(tom) - before, await company() - had], [105, 26], 'driver and company');
});

await test('there by a jump, or without the vehicle: no pay', async () => {
  await fare();
  let from = tom.events.length;
  const before = cash(tom);
  put([tom], [1000, 0, 10]);
  await tom.told(/They want to go to/, from);
  put([tom], [0, 3000, 10]);
  await tom.told(/doesn't know how they got here/, from);
  await fare();
  from = tom.events.length;
  put([tom], [1000, 0, 10]);
  await tom.told(/They want to go to/, from);
  getOut(tom);
  await tom.told(/You left your customer alone/, from);
  same([cash(tom), spot(tom)], [before, null], 'cash and mark');
});

await test('not while someone waits; given up; gone with logging out; and so many an hour', async () => {
  tom.ui = {}; tom.say('/fares');
  const open = await until('the list', () => tom.ui.kind === 'menu' && tom.ui);
  bob.move([50, 0, 10]); await sleep(100);
  await call(bob);
  let from = tom.events.length;
  tom.emit('xel:ui:result', open.id, 1);
  await tom.told(/A real customer is waiting/, from);
  bob.ui = {}; bob.say('/taxi'); await bob.fill({}); await sleep(200);
  await fare();
  tom.ui = {}; tom.say('/fares'); await tom.choose('Give it up');
  await until('no mark', () => spot(tom) === null);
  await fare();
  tom.say('/logout');
  await until('the list', () => tom.characters && !tom.data, 30000); // a minute in, the platform copies the database and nobody reads it
  await sleep(1100);
  await tom.select();
  if (!tom.data.job.onDuty) await s.run(`t_duty ${tom.id}`, /t_duty/);
  await fare();
  await s.run(`setjob ${tom.id} unemployed 0`, /unemployed/i);
  await until('no mark', () => spot(tom) === null);
  await s.run(`setjob ${tom.id} taxi 0`, /taxi/i); await s.run(`t_duty ${tom.id}`, /t_duty/);
  from = tom.events.length;
  await take(tom, 'Look for a fare');
  await tom.told(/enough for now/, from);
});

// The app in the game's phone: what xel_phone asks and gets.
let asks = 0;
const phone = async (p, resource, ...go) => { await sleep(520); const id = `t${++asks}`, from = p.events.length; p.emit(`xel:cb:${resource}`, id, 'phone', ...go); return (await p.next(`xel:cbr:${resource}`, x => x[0] === id, 8000, from)).args[2]; };
await test('the app in the phone: a taxi called and cancelled from it', async () => {
  const home = await phone(bob, 'xel_taxi');
  same([home.name, home.under, home.first.text], ['Taxi', 'No taxi called', 'Call a taxi'], 'before');
  const waits = await phone(bob, 'xel_taxi', home.first.go);
  same([waits.under, waits.first.text], ['Looking for a driver', 'Cancel'], 'called');
  bob.ui = {};
  await phone(bob, 'xel_taxi', waits.first.go);
  await bob.fill({});
  await until('the taxi to be cancelled', async () => (await phone(bob, 'xel_taxi')).under === 'No taxi called');
});

await test('rubbish from a player\'s game, and no script error', async () => {
  for (const junk of [null, -1, 'x', {}, [], true]) bob.emit('xel_taxi:hello', junk, junk);
  await sleep(400);
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
