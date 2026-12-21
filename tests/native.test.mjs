/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_native: the game's own money is XEL's. The test player stands in for FasterMP's `wallet` resource: it says hello,
// reads the balances it is set to (wallet:accounts) and tells what the game did (wallet:game). `node tests/native.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_native'],
  // A stand-in for xel_robbery's `robbing`: t_rob <player> on|off.
  settings: { xel_native: t => t.replace('earnHour = 20000', 'earnHour = 3000').replace('robberies = "xel_robbery"', 'robberies = "zz_probe"') },
  config: 'Config.paycheck.minutes = 0',
  probe: 'local robbing = {}\nprovide("robbing", function(id) return robbing[id] == true end)\ngo("t_rob", function(w) robbing[tonumber(w[1])] = w[2] == "on" return w[2] end)\n',
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const bob = await play(s, 'bob', [0, 0, 10]); // $1,000 cash, $5,000 bank
const money = () => ({ cash: bob.data.money.cash, bank: bob.data.money.bank, dirty: bob.data.money.dirty });
const accounts = (from) => bob.events.slice(from).filter(e => e.name === 'wallet:accounts').map(e => e.args[0]);
// What the game did; then XEL holds `want`, and the game is set to `game` (XEL's cash and bank, unless said).
const game = async (cash, bank, what, want, set = { cash: Math.min(want.cash, 20000), bank: want.bank }) => {
  const from = bob.events.length;
  bob.emit('wallet:game', cash, bank, what);
  await until(`${cash}, ${bank} (${what}) booked`, () => JSON.stringify(accounts(from).at(-1)) === JSON.stringify(set)
    && JSON.stringify(money()) === JSON.stringify(want));
  return from;
};

await test('the game is set to XEL: when its wallet says hello, and after every change of XEL\'s own', async () => {
  let from = bob.events.length;
  bob.emit('wallet:hello');
  await until('the balances', () => JSON.stringify(accounts(from).at(-1)) === JSON.stringify({ cash: 1000, bank: 5000 }));
  from = bob.events.length;
  await s.run(`addmoney ${bob.id} bank 500`, /bank/);
  await until('the new bank', () => JSON.stringify(accounts(from).at(-1)) === JSON.stringify({ cash: 1000, bank: 5500 }));
  from = bob.events.length;
  await s.run(`addmoney ${bob.id} dirty 10`, /dirty/);
  await sleep(600);
  same(accounts(from), [], 'dirty money is not the game\'s');
});

await test('a spend comes off the side the game took it from, and what isn\'t there off the other', async () => {
  await game(-100, 0, 'Game', { cash: 900, bank: 5500, dirty: 10 });
  await game(-50, -200, 'Game', { cash: 850, bank: 5300, dirty: 10 });
  await game(-1000, 0, 'Game', { cash: 0, bank: 5150, dirty: 10 });
  await game(-150, 0, 'Fuel', { cash: 0, bank: 5000, dirty: 10 });
});

await test('a cash machine moves money between the two: nothing spent, nothing paid', async () => {
  await game(500, -500, 'ATM', { cash: 500, bank: 4500, dirty: 10 });
  await game(-300, 300, 'ATM', { cash: 200, bank: 4800, dirty: 10 });
  // Part move, part spend: 100 into the bank, 150 spent from the cash.
  await game(-250, 100, 'Game', { cash: 50, bank: 4900, dirty: 10 });
});

await test('what the game pays is dirty money, within the limits; their game\'s cash is set back', async () => {
  let from = await game(300, 0, 'Game', { cash: 50, bank: 4900, dirty: 310 });
  await bob.told(/\$300 from the game: dirty money/, from);
  // Part move, part pay: 100 from the bank to the cash, 400 paid.
  await game(500, -100, 'Game', { cash: 150, bank: 4800, dirty: 710 });
  // More than earnOnce ($5,000) in one, then more than earnHour ($3,000 here) in the hour: refused, all of it.
  from = bob.events.length;
  bob.emit('wallet:game', 6000, 0, 'Game');
  await bob.told(/\$6,?000 from the game wasn't kept/, from);
  from = bob.events.length;
  bob.emit('wallet:game', 2500, 0, 'Game');
  await bob.told(/\$2,?500 from the game wasn't kept/, from);
  await game(2300, 0, 'Game', { cash: 150, bank: 4800, dirty: 3010 });
  await sleep(300);
  same(money(), { cash: 150, bank: 4800, dirty: 3010 }, 'after the refusals');
});

await test('a lie changes nothing', async () => {
  for (const [cash, bank] of [['x', 0], [1.5, 0], [0, 0], [1e12, 0], [null, 5], [-0.5, 1], [{}, []]]) bob.emit('wallet:game', cash, bank, 'Game');
  await game(-1, 0, { x: 1 }, { cash: 149, bank: 4800, dirty: 3010 });
});

await test('cash in hand stops at the game\'s $20,000; the rest stays in XEL and is booked all the same', async () => {
  const from = bob.events.length;
  await s.run(`addmoney ${bob.id} cash 29851`, /cash/);
  await until('20,000 in the game\'s hand', () => JSON.stringify(accounts(from).at(-1)) === JSON.stringify({ cash: 20000, bank: 4800 }));
  await game(-20000, 20000, 'ATM', { cash: 10000, bank: 24800, dirty: 3010 }, { cash: 10000, bank: 24800 });
});

await test('during a robbery what the game pays is the robbery\'s: not booked here, and taken out of the game', async () => {
  await s.run(`t_rob ${bob.id} on`, /t_rob: on/);
  const from = bob.events.length;
  bob.emit('wallet:game', 700, 0, 'Game');
  await until('the game set back', () => accounts(from).length > 0);
  await sleep(500);
  same(money(), { cash: 10000, bank: 24800, dirty: 3010 }, 'nothing paid');
  same(accounts(from).at(-1), { cash: 10000, bank: 24800 }, 'the game\'s cash taken out');
  if (bob.notices(from).some(n => /from the game/.test(n))) throw new Error('told of money the robbery pays');
  // What only moved is booked all the same; a buy still costs.
  await game(500, -100, 'Game', { cash: 10100, bank: 24700, dirty: 3010 });
  await game(-100, 0, 'Game', { cash: 10000, bank: 24700, dirty: 3010 });
  await s.run(`t_rob ${bob.id} off`, /t_rob: off/);
});

await test('without a character nothing is booked, and nothing breaks', async () => {
  const eve = await s.join('eve', [30, 0, 10]);
  await eve.hello();
  eve.emit('wallet:hello');
  eve.emit('wallet:game', 500, 0, 'Game');
  eve.emit('wallet:game', -500, 0, 'Game');
  await sleep(800);
  eve.leave();
});

await test('a game that doesn\'t take a write is said in the console', async () => {
  bob.emit('wallet:stuck', 'bank');
  await s.line(/didn't take a write to its bank/);
});

await test('not a word of complaint', async () => { const bad = s.errors(); if (bad.length) throw new Error(bad.join('\n')); });
await s.remove();
finish();
