/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The pockets: few places and little weight, what is worn and carried weapons apart from them, the bag for the rest, and somebody
// who had more from before.
// `node tests/pockets.test.mjs [part of a name]`.
import { Server, test, finish, until, sleep } from './harness.mjs';

const s = await new Server({ ours: ['xel_core', 'xel_bag'], config: 'Config.debug = true\nConfig.weapons.wheel = true' }).start();
await s.line(/XEL .* ready/);
const ann = await s.join('ann', [0, 0, 10]);
await ann.hello();
await ann.create('Ann', 'Moss');
ann.emit('xel:hello:player', false, true);

const mine = () => ann.inventory?.player.items ?? [];
const all = name => mine().filter(i => i.name === name);
const give = (name, n = 1) => s.run(`giveitem ${ann.id} ${name} ${n}`, new RegExp(`\\+${n} ${name}|Too heavy|No room|full`, 'i'));

await test('six places and five kilos, and the page is told of the two rooms apart', async () => {
  ann.emit('xel:inv:open');
  await until('the inventory', () => ann.inventory);
  const p = ann.inventory.player;
  if (p.slots !== 6 || p.maxWeight !== 5000) throw new Error(JSON.stringify([p.slots, p.maxWeight]));
  if (p.rooms.map(r => `${r.name}:${r.first}:${r.slots}`).join() !== 'wear:1001:24,weapons:2001:14') throw new Error(JSON.stringify(p.rooms));
});

await test('a weapon and a bag take no place and no weight of the pockets', async () => {
  const before = ann.inventory.player.weight;
  await give('machete');
  await give('duffelbag');
  await until('both', () => all('machete').length && all('duffelbag').length);
  if (all('machete')[0].slot < 2001 || all('duffelbag')[0].slot < 1001 || all('duffelbag')[0].slot > 1024) throw new Error(JSON.stringify(mine()));
  if (ann.inventory.player.weight !== before) throw new Error(`${before} -> ${ann.inventory.player.weight}`);
});

await test('nothing goes from one room to another', async () => {
  const knife = all('machete')[0].slot;
  ann.emit('xel:inv:move', 'player', knife, 'player', 6, 1);
  ann.emit('xel:inv:move', 'player', all('duffelbag')[0].slot, 'player', 2003, 1);
  const water = mine().find(i => i.slot <= 6);
  ann.emit('xel:inv:move', 'player', water.slot, 'player', 1005, 1);
  ann.emit('xel:inv:move', 'player', water.slot, 'player', knife, 1);
  await sleep(400);
  if (all('machete')[0].slot !== knife || !mine().some(i => i.name === water.name && i.slot === water.slot)) throw new Error(JSON.stringify(mine()));
  ann.emit('xel:inv:move', 'player', knife, 'player', 2009, 1);
  await until('within its own room', () => all('machete')[0].slot === 2009);
});

await test('five kilos and no more', async () => {
  await s.run(`giveitem ${ann.id} scrap 9`, /Too heavy/);
  await sleep(200);
  if (all('scrap').length) throw new Error('taken all the same');
});
await s.remove();
finish();
