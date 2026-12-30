/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Taking xel_grow's products: the bar, the item, the effect, the toxicity; purity and mixed effects that change a dose;
// mixing products, the warning and the overdose; going down. Ported from #46 by BlackPhantomm (tests/drugs.test.mjs).
// `node tests/grow_use.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play } from './cars.mjs';

// A short bar, no pause, and toxicity that stays put: the sums below are exact.
const s = await boot({
  ours: ['xel_core', 'xel_grow'],
  // Room for all of it in the pockets: what they take and what goes into a bag is pockets.test.mjs.
  config: 'Config.inventory.slots, Config.inventory.maxWeight = 30, 30000',
  settings: {
    xel_grow: t => t + `
Config.use.seconds, Config.use.pause, Config.use.toxicity.decay = 1, 0, 0
`,
  },
  probe: `
-- What the bench and the mixer give: an item with its purity, and its effects.
go("t_pure", function(w)
	local m = { purity = tonumber(w[3]) }
	if w[4] then m.mix = w[4] end
	return XEL.getPlayer(tonumber(w[1])):addItem(w[2], 1, m)
end)
go("t_dose", function(w) return json.encode(call("xel_grow", "dosePreview", w[1], w[2] ~= "-" and w[2] or nil, tonumber(w[3]))) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const has = (p, item) => p.data.items[item] ?? 0;
const tox = p => p.data.metadata.xel_grow_use?.tox ?? 0;
const preview = async (...w) => JSON.parse((await s.run(`t_dose ${w.join(' ')}`, /t_dose: (.*)/))[1]);
// Uses the stack of `name` that `pick` chooses (the first one without it), and answers its bar.
const dose = async (p, name, { answer = true, pick } = {}) => {
  await sleep(550);
  p.emit('xel:inv:open');
  const item = await until(`${p.name} to carry ${name}`, () => p.inventory?.player.items.find(i => i.name === name && (!pick || pick(i))));
  const from = p.events.length;
  p.emit('xel:inv:use', item.slot);
  p.emit('xel:inv:close');
  p.inventory = null;
  const e = await p.next('xel:ui:progress', l => /^Taking/.test(l[1].label), 5000, from);
  await sleep(answer ? e.args[1].ms + 60 : 50);
  p.emit('xel:ui:result', e.args[0], answer);
  return from;
};

const bob = await play(s, 'bob', [0, 0, 10]);

await test('a dose follows the product, its effects and its purity', async () => {
  // Coke at 100 %, with its own effect (sharp): stamina 0.5 × 0.8, a little quicker.
  const own = await preview('coke', '-', 100);
  same([own.filter, own.strength, own.seconds, own.stamina, own.pace, own.tox], ['POSTFX_DRUG_cokeGOOD', 0.5, 90, 0.4, 1.05, 18], 'coke');
  // Mixed to glowing: its colour, stronger, and a quarter longer; at 90 %, 95 % of the screen and of the time, and a
  // twentieth more toxicity.
  const mixed = await preview('coke', 'giggly+glowing+sharp', 90);
  same([mixed.filter, mixed.strength, mixed.seconds, mixed.tox], ['Drug_Mandy_Spangled', 0.76, 107, 18.9], 'glowing coke');
  // Weed at 0 %: no heal, half the time, half as much toxicity again.
  const bad = await preview('weed', '-', 0);
  same([bad.heal, bad.armour, bad.seconds, bad.tox], [0, 0, 60, 7.5], 'weed at 0 %');
  // Without a purity: Config.use.purity, 60.
  same((await preview('weed', '-')).heal, 9, 'weed at 60 %');
  same(await preview('weed_bud', '-', 100), null, 'buds');
});

await test('a dose: the bar, the item, the effect, the toxicity', async () => {
  await s.run(`t_pure ${bob.id} coke 100`, /t_pure: true/);
  await until('the coke', () => has(bob, 'coke') === 1);
  const from = await dose(bob, 'coke');
  await bob.told(/Wired\. Sharp\. \(100% pure\)/, from);
  await until('no coke', () => has(bob, 'coke') === 0);
  await bob.next('xel_grow:dose', l => l[0] === 'POSTFX_DRUG_cokeGOOD' && l[1] === 0.5 && l[2] === 0.4 && l[3] === 1.05, 3000, from);
  await until('toxicity 18', () => tox(bob) === 18);
});

await test('a bar stopped takes nothing', async () => {
  await s.run(`giveitem ${bob.id} weed 2`, /./);
  await until('weed', () => has(bob, 'weed') === 2);
  const from = await dose(bob, 'weed', { answer: false });
  await bob.told(/put it away/, from);
  await sleep(300);
  same(has(bob, 'weed'), 2, 'weed');
  same(tox(bob), 18, 'toxicity');
});

await test('the stack used: a mixed one shows its own colour', async () => {
  await s.run(`t_pure ${bob.id} coke 90 giggly+glowing+sharp`, /t_pure: true/);
  await s.run(`t_pure ${bob.id} coke 100`, /t_pure: true/);
  await until('two stacks', () => has(bob, 'coke') === 2);
  const from = await dose(bob, 'coke', { pick: i => i.metadata?.purity === 90 });
  await bob.told(/Wired\. .*Glowing.* \(90% pure\)/, from);
  await bob.next('xel_grow:dose', l => l[0] === 'Drug_Mandy_Spangled' && l[1] === 0.76, 3000, from);
  await until('the plain coke left', () => has(bob, 'coke') === 1);
  await until('toxicity 36.9', () => tox(bob) === 36.9);
});

await test('another product soon after counts more, and too much is an overdose', async () => {
  // Weed from elsewhere, at 60 %: 5 × 1.2, × 1.5 after coke = 9.
  let from = await dose(bob, 'weed');
  await bob.told(/Relaxed\. Mellow\. \(60% pure\)/, from);
  await until('toxicity 45.9', () => tox(bob) === 45.9);
  // Pills after weed: 8 × 1.2 × 1.5 = 14.4 more, 60.3: a warning. Then meth (jittery adds 3): 33 × 1.2 × 1.5 = 59.4, too much.
  await s.run(`giveitem ${bob.id} ecstasy 1`, /./);
  await s.run(`giveitem ${bob.id} meth 1`, /./);
  await until('pills and meth', () => has(bob, 'ecstasy') === 1 && has(bob, 'meth') === 1);
  from = await dose(bob, 'ecstasy');
  await bob.told(/don't feel well/, from);
  await until('toxicity 60.3', () => tox(bob) === 60.3);
  from = await dose(bob, 'meth');
  await bob.told(/heart is racing/, from);
  await bob.next('xel_grow:overdose', () => true, 3000, from);
});

await test('going down: the effects end, the toxicity is gone', async () => {
  // Their game reports the death, as health.set(0) makes it.
  const from = bob.events.length;
  bob.order({ do: 'died', weapon: '362c337e' });
  await until('bob down', () => bob.data.metadata.isDead);
  await bob.next('xel_grow:dose', l => l[0] === false, 3000, from);
  await until('no toxicity', () => tox(bob) === 0);
  same(has(bob, 'weed'), 1, 'weed kept');
  await s.run(`revive ${bob.id}`);
  await until('bob up', () => !bob.data.metadata.isDead);
});

await test('no errors', async () => {
  const bad = s.errors();
  if (bad.length) throw new Error(bad.join('\n'));
});

await s.remove();
finish();
