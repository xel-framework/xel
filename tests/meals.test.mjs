/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The game's own food as items: out of the pockets into the hand, and from a paid shelf into the pockets. The test player
// says what client/meals.luau would. `node tests/meals.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';

const APPLE = '4406fed0', CHIPS = '52e1f510', OTHER_CHIPS = 'f488ea4b', BEER = '9a754a3d', MACHINE_COFFEE = 'f6f998e4';
const s = await new Server({ ours: ['xel_core'], config: `Config.money.game = true
Config.start.money = { cash = 500, bank = 0, dirty = 0 }
if register_command then
	register_command("t_needs", function(_, w)
		local c = Core.sessions[tonumber(w[1])].character
		Core.characters.setMeta(c, "hunger", tonumber(w[2]))
		Core.characters.setMeta(c, "thirst", tonumber(w[3]))
		print("needs set")
	end)
	on("xel:itemUsed", function(_, item) print("USED " .. item.name) end)
end
` }).start();
await s.line(/XEL .* ready/);
const ann = await s.join('ann');
await ann.hello();
await ann.create('Ann', 'Dale');
const count = name => ann.data.items[name] ?? 0;
const slot = name => ann.inventory?.player?.items.find(i => i.name === name)?.slot;
const give = async (name, n) => { const had = count(name); await s.run(`giveitem ${ann.id} ${name} ${n}`, new RegExp(`\\+${n} ${name}`)); await until(name, () => count(name) === had + n); };
const asked = from => ann.events.slice(from).filter(e => e.name === 'xel:meal:hold').map(e => e.args);
const put = from => ann.events.slice(from).filter(e => e.name === 'xel:meal:put').map(e => e.args[0]);
const pause = () => sleep(600); // between two uses
async function use(name) {
  const from = ann.events.length;
  ann.emit('xel:inv:open'); await until(`the ${name}`, () => slot(name));
  ann.emit('xel:inv:use', slot(name));
  return from;
}
async function hold(name) {
  const from = await use(name);
  await until('their game to be asked', () => asked(from).length === 1);
  return asked(from)[0];
}
const need = (hunger, what) => until(what, () => Math.abs(ann.data.metadata.hunger - hunger) < 2)
  .catch(e => { throw new Error(`${e.message}: ${ann.data.metadata.hunger}`); });

await test('a game that can\'t hold it: eaten at once, with the gesture', async () => {
  await give('apple', 6); await s.run(`t_needs ${ann.id} 40 40`, /needs set/); await need(40, 'hungry');
  const from = await use('apple');
  await until('one less', () => count('apple') === 5); await need(50, 'fed');
  if (asked(from).length) throw new Error('asked all the same');
  if (!ann.events.slice(from).some(e => e.name === 'xel:body:anim')) throw new Error('no gesture');
  ann.emit('xel:meal:able'); await pause();
});

await test('in the hand first, then out of the pockets, and each bite feeds a part, the end the rest', async () => {
  const [id, thing, way] = await hold('apple');
  if (thing !== APPLE || way !== 'fruit') throw new Error(`${thing} ${way}`);
  await sleep(300); if (count('apple') !== 5) throw new Error('gone before it is held');
  ann.emit('xel:meal:held', id, true);
  await until('one less', () => count('apple') === 4);
  await sleep(300); await need(50, 'nothing before a bite');
  await s.run(`t_needs ${ann.id} 50 50`, /needs set/); await sleep(300);
  const now = () => ann.data.metadata.hunger, start = now();
  const bites = async (n) => { for (let i = 0; i < n; i++) { ann.emit('xel:body:consumed', 'food'); await sleep(60); } await sleep(400); };
  await bites(1); if (Math.abs(now() - start - 2) > 0.9) throw new Error(`one bite: ${start} to ${now()}`);
  await bites(2); if (Math.abs(now() - start - 6) > 0.9) throw new Error(`three bites: ${start} to ${now()}`);
  ann.emit('xel:meal:held', id, true); ann.emit('xel:meal:held', id + 1, true); // said again: nothing
  await sleep(300); if (count('apple') !== 4) throw new Error('taken twice');
  ann.emit('xel:meal:done'); await sleep(3300); await need(60, 'the rest of the apple');
  ann.emit('xel:body:consumed', 'food'); await need(75, 'a thing of the game\'s after it counts as one');
});

await test('busy: it stays; refused: the gesture; gone meanwhile: nothing in the hand either', async () => {
  await s.run(`t_needs ${ann.id} 40 40`, /needs set/); await need(40, 'hungry');
  let [id] = await hold('apple'); ann.emit('xel:meal:held', id, 'busy');
  await ann.told(/Finish what is in your hand/); if (count('apple') !== 4) throw new Error('used');
  await pause(); [id] = await hold('apple'); ann.emit('xel:meal:held', id, false);
  await until('one less', () => count('apple') === 3); await need(50, 'fed at once');
  await pause(); const from = ann.events.length; ann.emit('xel:inv:open'); const at = await until('the slot', () => slot('apple')); [id] = await hold('apple');
  ann.emit('xel:inv:destroy', at, 3); await until('none', () => count('apple') === 0);
  ann.emit('xel:meal:held', id, true); await until('it is put away', () => put(from).length === 1);
  ann.emit('xel:body:consumed', 'food'); ann.emit('xel:meal:away'); await sleep(300);
  if (count('apple')) throw new Error('made from nothing');
});

await test('from a shelf of the game\'s: paid, it goes to the pockets, one for each payment', async () => {
  const take = async (thing) => { const from = ann.events.length; ann.emit('xel:meal:taken', thing); return from; };
  let from = await take(CHIPS); await sleep(3600);
  if (put(from).length) throw new Error('without a payment');
  ann.emit('xel:meal:away'); await sleep(200); if (count('chips')) throw new Error('without a payment');
  ann.emit('xel:meal:done');
  ann.emit('wallet:game', -3, 0, 'Game'); from = await take(CHIPS);
  await until('their game to put it away', () => put(from)[0] === CHIPS);
  if (count('chips')) throw new Error('before it is away');
  ann.emit('xel:meal:away'); await until('the chips', () => count('chips') === 1);
  ann.emit('xel:meal:away'); from = await take(CHIPS); await sleep(3600);
  if (put(from).length || count('chips') !== 1) throw new Error('two for one payment');
  // The price told after the thing.
  from = await take(CHIPS); await sleep(300); ann.emit('wallet:game', -3, 0, 'Game');
  await until('put away', () => put(from).length === 1); ann.emit('xel:meal:away');
  await until('a second one', () => count('chips') === 2);
  // Petrol pays for nothing; neither does a thing the server doesn't know.
  ann.emit('wallet:game', -30, 0, 'Fuel'); from = await take(CHIPS); await take('deadbeef'); await take(5); await sleep(3600);
  if (put(from).length) throw new Error('petrol');
});

await test('another brand comes out as itself; eaten at once it stays out of the pockets', async () => {
  await s.run(`removeitem ${ann.id} chips 2`, /chips/); await until('none', () => count('chips') === 0);
  let from = ann.events.length; ann.emit('wallet:game', -3, 0, 'Game'); ann.emit('xel:meal:taken', OTHER_CHIPS);
  await until('put away', () => put(from)[0] === OTHER_CHIPS); ann.emit('xel:meal:away');
  await until('the chips', () => count('chips') === 1); await pause();
  const [id, thing, way] = await hold('chips');
  if (thing !== OTHER_CHIPS || way !== 'bag') throw new Error(`${thing} ${way}`);
  ann.emit('xel:meal:held', id, false); await until('used', () => count('chips') === 0);
  from = ann.events.length; ann.emit('wallet:game', -3, 0, 'Game'); ann.emit('xel:meal:taken', CHIPS);
  await until('asked', () => put(from).length === 1); ann.emit('xel:body:consumed', 'food'); ann.emit('xel:meal:away');
  await sleep(400); if (count('chips')) throw new Error('eaten and kept');
});

await test('less than the thing costs doesn\'t pay for it, and still pays for a cheaper one', async () => {
  await sleep(500); const from = ann.events.length; ann.emit('xel:meal:done');
  ann.emit('wallet:game', -1, 0, 'Game'); ann.emit('xel:meal:taken', BEER); await sleep(3600);
  if (put(from).length || count('beer')) throw new Error('a beer for $1');
  ann.emit('xel:meal:taken', APPLE); await until('put away', () => put(from)[0] === APPLE);
  const had = count('apple'); ann.emit('xel:meal:away'); await until('the apple', () => count('apple') === had + 1);
});

await test('the coffee machine: the game takes no money, so it is taken here, drunk on the spot or not', async () => {
  ann.emit('xel:meal:done'); let cash = ann.data.money.cash, from = ann.events.length;
  ann.emit('xel:meal:taken', MACHINE_COFFEE); await until('paid', () => ann.data.money.cash === cash - 3);
  await until('put away', () => put(from)[0] === MACHINE_COFFEE); ann.emit('xel:meal:away');
  await until('the coffee', () => count('coffee') === 1);
  const [, thing, way] = await hold('coffee'); if (thing !== MACHINE_COFFEE || way !== 'cup') throw new Error(`${thing} ${way}`);
  ann.emit('xel:meal:done'); cash = ann.data.money.cash;
  ann.emit('xel:meal:taken', MACHINE_COFFEE); ann.emit('xel:body:consumed', 'drink');
  await until('paid too', () => ann.data.money.cash === cash - 3);
});

await test('no word of complaint', async () => { if (s.errors().length) throw new Error(s.errors().join('\n      ')); });
await s.remove();
finish();
