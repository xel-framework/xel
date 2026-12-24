/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
import assert from 'node:assert/strict';
import { Server, test, finish, until, sleep } from './harness.mjs';

// Stand in for a press on a package. The shop, menus, payment and pockets run on the server.
const props = `
Config.shelves = true
local placed = {}
prop = { place = function(spec)
	table.insert(placed, spec)
	return #placed
end }
register_command("t_shelf", function(_, args)
	emit("prop_interact", tonumber(args[1]), tonumber(args[2]))
	print("displays " .. #placed)
end)
`;
const s = await new Server({
  ours: ['xel_core', 'xel_shops'],
  config: 'Config.start.money = { cash = 100, bank = 200, dirty = 0 }',
  files: { 'xel_shops/config.luau': t => t + props },
}).start();
await s.line(/XEL .* ready/);
const at = [-793.11, -276.10, 3.37];
const a = await s.join('ann', at);
await a.hello();
await a.create('Ann', 'Moss');
const press = id => s.run('t_shelf ' + a.id + ' ' + id, /displays 29/);
const move = async pos => { a.move(pos); await sleep(350); };
const count = async name => {
  a.inventory = null;
  a.emit('xel:inv:open');
  await until('pockets', () => a.inventory?.player);
  a.emit('xel:inv:close');
  return Object.values(a.inventory.player.items).filter(i => i.name === name).reduce((n, i) => n + i.count, 0);
};

await test('an unknown object or a display across town opens nothing', async () => {
  await move(at);
  await press(999);
  await press(16);
  await sleep(200);
  assert.equal(a.ui.kind, undefined);
});

await test('one press, one product choice and one payment even when pressed again', async () => {
  const before = await count('sandwich');
  await press(11);
  await press(11);
  const items = await a.choose('sandwich');
  assert.ok(items.def.game);
  const pay = await a.choose('Pay in cash');
  assert.ok(pay.def.game);
  assert.ok(!pay.def.items.some(i => /sandwich/i.test(i.label)));
  a.emit('xel:ui:result', pay.id, 1);
  await until('one sandwich paid', () => a.data.money.cash === 86);
  await sleep(500);
  assert.equal(await count('sandwich'), before + 1);
  assert.equal(a.data.money.bank, 200);
  assert.equal(a.events.filter(e => e.name === 'xel_shops:take').length, 1);
});

await test('walk away during payment and keep the money', async () => {
  await sleep(1100);
  await press(11);
  await a.choose('sandwich');
  await until('payment options', () => a.ui.kind === 'menu' && a.ui.def.items.some(i => i.label === 'Pay by bank'));
  await move([-780, -276, 3]);
  await a.choose('Pay by bank');
  await sleep(300);
  assert.equal(a.data.money.bank, 200);
  assert.equal(a.events.filter(e => e.name === 'xel_shops:take').length, 1);
  assert.equal(a.data.money.cash, 86);
});

await test('a shared display sells a snack from the bank', async () => {
  await move([-1050.79, 215.89, 2.91]);
  await press(17);
  const items = await a.choose('Crisps');
  assert.ok(items.def.items.some(i => /sandwich/i.test(i.label)));
  await a.choose('Pay by bank');
  await until('one snack paid', () => a.data.money.bank === 197);
  assert.equal(await count('grocery_crisps'), 1);
  assert.equal(a.data.money.cash, 86);
});
await test('no script error', async () => assert.deepEqual(s.errors(), []));
await s.remove();
finish();
