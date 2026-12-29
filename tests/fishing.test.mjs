/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_fishing: a rod, a wait, a catch, a market; and those who would rather not wait.
// `node tests/fishing.test.mjs [part of a name]`
import { appendFileSync } from 'node:fs';
import { Server, test, finish, until, sleep } from './harness.mjs';

const s = await new Server({
  ours: ['xel_core', 'xel_fishing', 'xel_catch'],
  config: 'Config.debug = true\nConfig.start.money = { cash = 0, bank = 0, dirty = 0 }\nConfig.money.max = 100000',
  files: {
    // Only fish bites, after a second; ten tries an hour; and the price goes down fast.
    'xel_fishing/config.luau': t => t + `
Config.minSeconds, Config.maxSeconds, Config.pause, Config.perHour = 1, 1, 0.2, 5
Config.market = { drop = 10, lowest = 50, back = 0 }
Config.game.pause = 3
for _, c in Config.catches do c.chance = c.name == "fish" and 1 or 0 end
`,
  },
}).start();
const SPOT = [0, 0, 10], MARKET = [100, 0, 10], AWAY = [40, 0, 10];
const go = async (p, at) => { p.move(at); await sleep(150); };
const use = async (p, type) => {
  const place = await until(`${p.name} to know of a ${type}`, () => p.places?.find(x => x.type === type));
  await sleep(750);
  p.ui = {};
  p.emit('xel:place:use', place.id);
};
const bar = (p, from) => p.next('xel:ui:progress', l => l[1].label === 'Fishing', 4000, from);
const fish = async (p, ms = 1050) => {
  const from = p.events.length;
  await use(p, 'fishing');
  const b = await bar(p, from);
  await sleep(ms);
  p.emit('xel:ui:result', b.args[0], true);
  return from;
};
const count = p => p.data.items.fish ?? 0;
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const play = async (name, at = SPOT) => {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
};

await s.line(/XEL .* ready/);
const ann = await play('ann'), bob = await play('bob');
await s.run(`setgroup ${ann.id} admin`, /group admin/);
for (const [at, line] of [[SPOT, 'fishing pier'], [MARKET, 'fish_market harbour']]) {
  await go(ann, at);
  const from = ann.events.length;
  ann.say('/place add ' + line);
  await ann.told(/^place \d+:/, from);
}

await test('no rod, no fish', async () => {
  const from = bob.events.length;
  await use(bob, 'fishing');
  await bob.told(/need a fishing rod/, from);
});

await test('a rod, a wait, a fish', async () => {
  await s.run(`giveitem ${bob.id} fishingrod 1`, /rod/i);
  const from = await fish(bob);
  await bob.told(/You caught: Fish/, from);
  await until('the fish', () => count(bob) === 1);
});

await test('a bar that is full too early, and one answered twice', async () => {
  const from = await fish(bob, 200);
  await bob.told(/pull your line in/, from);
  const b = bob.events.slice(from).find(e => e.name === 'xel:ui:progress');
  await sleep(1100);
  bob.emit('xel:ui:result', b.args[0], true);
  await sleep(300);
  same(count(bob), 1, 'fish');
});

await test('walking away ends it, with the bar still running', async () => {
  const from = bob.events.length;
  await use(bob, 'fishing');
  const b = await bar(bob, from);
  bob.move(AWAY);
  await bob.told(/walked away/, from, 2000);
  await bob.next('xel:ui:progress', l => l[0] !== b.args[0] && l[1].ms <= 200, 2000, from); // takes its place
  bob.emit('xel:ui:result', b.args[0], true);
  await sleep(300);
  same(count(bob), 1, 'fish');
  // From over there the key does nothing.
  const mark = bob.events.length;
  await use(bob, 'fishing');
  await bob.told(/Too far/, mark);
  await go(bob, SPOT);
});

await test('one line at a time, and the rod has to stay', async () => {
  const from = bob.events.length;
  await use(bob, 'fishing');
  const b = await bar(bob, from);
  await use(bob, 'fishing');
  await bob.told(/line is out already/, from);
  await s.run(`removeitem ${bob.id} fishingrod 1`);
  await until('no rod', () => !bob.data.items.fishingrod);
  await sleep(300);
  bob.emit('xel:ui:result', b.args[0], true);
  await bob.told(/need a fishing rod/, from);
  same(count(bob), 1, 'fish');
  await s.run(`giveitem ${bob.id} fishingrod 1`, /rod/i);
});

await test('pockets: full, and too full for what bit', async () => {
  const free = async () => {
    bob.inventory = null;
    bob.emit('xel:inv:open');
    const { maxWeight, weight } = (await until('his pockets', () => bob.inventory)).player;
    bob.emit('xel:inv:close');
    return maxWeight - weight;
  };
  // The four things of a new character and his fish take five of six places: two of them go, for the cans and the lighters.
  await s.run(`removeitem ${bob.id} water 2`); await s.run(`removeitem ${bob.id} bread 2`);
  await until('two places', () => !bob.data.items.water && !bob.data.items.bread);
  // A can of 350 g at a time, until a sardine still fits and a fish doesn't.
  const cans = Math.floor((await free() - 200) / 350);
  await s.run(`giveitem ${bob.id} cola ${cans}`);
  await until('cans', () => bob.data.items.cola === cans);
  let from = await fish(bob);
  await bob.told(/no room for it/, from);
  same(count(bob), 1, 'fish');
  await sleep(400);
  const lighters = Math.floor(await free() / 20);
  await s.run(`giveitem ${bob.id} lighter ${lighters}`);
  await until('lighters', () => bob.data.items.lighter === lighters);
  from = bob.events.length;
  await use(bob, 'fishing');
  await bob.told(/pockets are full/, from);
  await s.run(`removeitem ${bob.id} cola ${cans}`);
  await s.run(`removeitem ${bob.id} lighter ${lighters}`);
  await until('room', () => !bob.data.items.cola && !bob.data.items.lighter);
  // With a bag there is room again, and what is in it is sold like the rest.
  await s.run(`giveitem ${bob.id} duffelbag 1`, /duffelbag/);
});

await test('going down ends it too', async () => {
  let from = bob.events.length;
  await use(bob, 'fishing');
  const b = await bar(bob, from);
  bob.order({ do: 'died', weapon: '362c337e' });
  await bob.told(/can't fish like this/, from);
  await sleep(700);
  bob.emit('xel:ui:result', b.args[0], true);
  await sleep(300);
  same(count(bob), 1, 'fish');
  await s.run(`revive ${bob.id}`);
  await until('bob up', () => !bob.data.metadata.isDead);
});

// The game's own fishing: her game says which animal she holds up.
const ROD = 'ccca787d', BARE = '5595784f', YELLOWTAIL = '16f688dd327ab1af';
const short = m => (BigInt('0x' + m) & (2n ** 53n - 1n)).toString(16).padStart(14, '0');
const holdsUp = (p, model) => p.emit('xel_catch:caught', short(model));

await test('the game\'s own fishing: what she holds up is in her pockets, and the market buys it', async () => {
  await go(ann, AWAY);
  ann.order({ do: 'hold', weapon: ROD }); await sleep(300);
  let from = ann.events.length;
  holdsUp(ann, YELLOWTAIL);
  await ann.told(/need a fishing rod/, from); // in her hand, and not hers
  await s.run(`giveitem ${ann.id} fishingrod 1`, /rod/i);
  // Bare hands, a person she carries, and what isn't a model.
  ann.order({ do: 'hold', weapon: BARE }); await sleep(300);
  from = ann.events.length;
  holdsUp(ann, YELLOWTAIL);
  ann.order({ do: 'hold', weapon: ROD }); await sleep(300);
  holdsUp(ann, '362c337e362c337e');
  ann.emit('xel_catch:caught', { a: 1 });
  await sleep(500);
  same(Object.keys(ann.data.items).filter(n => n.startsWith('fish_')).join(), '', 'her pockets');
  await sleep(10000); // no more than four times in ten seconds is heard
  from = ann.events.length;
  holdsUp(ann, YELLOWTAIL);
  await ann.told(/You caught: Yellowtail snapper/, from);
  await until('the fish', () => ann.data.items.fish_yellowtail === 1);
  holdsUp(ann, YELLOWTAIL); // three seconds between two
  await sleep(500);
  same(ann.data.items.fish_yellowtail, 1, 'fish');
  await go(ann, MARKET);
  await use(ann, 'fish_market');
  const ui = await until('the list', () => ann.ui.kind === 'menu' && ann.ui);
  same(ui.def.items.map(i => i.right).join(), '$22,$22', 'prices');
  await ann.choose('Yellowtail snapper');
  await until('the money', () => ann.data.money.cash === 22);
  await s.run(`removeitem ${ann.id} fishingrod 1`);
  await s.run(`setmoney ${ann.id} cash 0`);
});

await test('the game\'s own fishing counts for the hour too', async () => {
  const dora = await play('dora', AWAY);
  await s.run(`giveitem ${dora.id} fishingrod 1`, /rod/i);
  await s.run(`giveitem ${dora.id} duffelbag 1`, /duffelbag/); // five eels are 4.5 kg
  dora.order({ do: 'hold', weapon: ROD }); await sleep(300);
  for (let n = 1; n <= 5; n++) {
    if (n > 1) await sleep(3100);
    holdsUp(dora, 'a6da38950fe0cd06');
    await until(n + ' eels', () => dora.data.items.fish_eel === n);
  }
  await sleep(3100);
  const from = dora.events.length;
  holdsUp(dora, 'a6da38950fe0cd06');
  await dora.told(/had enough of you/, from);
  same(dora.data.items.fish_eel, 5, 'eels');
  await dora.leave();
});

await test('so many tries an hour, also after leaving and coming back', async () => {
  for (let n = 2; n <= 4; n++) { await fish(bob); await until(n + ' fish', () => count(bob) === n); }
  let from = bob.events.length;
  await use(bob, 'fishing');
  await bob.told(/had enough of you/, from);
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await sleep(1100);
  await bob.select();
  await go(bob, SPOT);
  from = bob.events.length;
  await use(bob, 'fishing');
  await bob.told(/had enough of you/, from);
});

await test('someone who leaves with the line out gets nothing, and can fish again', async () => {
  let carl = await play('carl');
  await s.run(`giveitem ${carl.id} fishingrod 1`, /rod/i);
  const from = carl.events.length;
  await use(carl, 'fishing');
  await bar(carl, from);
  await carl.leave();
  await sleep(1200);
  carl = await s.join('carl', SPOT);
  // A game says hello until it is heard: his old connection may still be closing.
  await until('carl to be known', async () => { carl.emit('xel:hello:player', false); await sleep(700); return carl.characters || carl.data; }, 15000);
  if (!carl.data) await carl.select();
  same(count(carl), 0, 'fish');
  await go(carl, SPOT);
  await fish(carl);
  await until('a fish', () => count(carl) === 1);
  await carl.leave();
});

await test('the market: each fish brings a little less, and everything is sold once', async () => {
  await go(bob, MARKET);
  await use(bob, 'fish_market');
  const ui = await until('the list', () => bob.ui.kind === 'menu' && bob.ui);
  // 12 + 10.80 + 9.60 + 8.40
  same(ui.def.items[0].right, '$40', 'the price');
  // The same answer five times.
  for (let i = 0; i < 5; i++) bob.emit('xel:ui:result', ui.id, 1);
  await until('the money', () => bob.data.money.cash === 40);
  await sleep(400);
  same(bob.data.money.cash, 40, 'cash'); same(count(bob), 0, 'fish');
  const from = bob.events.length;
  await use(bob, 'fish_market');
  await bob.told(/Come back with fish/, from);
});

await test('the market: the price doesn\'t go below its floor; junk isn\'t bought', async () => {
  await s.run(`giveitem ${bob.id} fish 10`, /fish/i);
  await s.run(`giveitem ${bob.id} oldboot 1`, /boot/i);
  await s.run(`giveitem ${bob.id} snapper 1`, /snapper/i);
  await use(bob, 'fish_market');
  const ui = await until('the list', () => bob.ui.kind === 'menu' && bob.ui);
  // 60 % of 12, then 50 % nine times; a snapper at its full price.
  same(ui.def.items.map(i => i.right).join(), '$85,$61,$24', 'prices');
  await bob.choose('Red snapper');
  await until('the money', () => bob.data.money.cash === 64);
  same(bob.data.items.oldboot, 1, 'boots');
});

await test('the market: fish given away, the price gone down, or the seller gone, with the menu open', async () => {
  let ui = await until('the list again', () => bob.ui.kind === 'menu' && bob.ui);
  await s.run(`removeitem ${bob.id} fish 8`);
  await until('two fish', () => count(bob) === 2);
  await sleep(1100);
  let from = bob.events.length;
  await bob.choose('everything');
  await bob.told(/price has just gone down/, from);
  same(count(bob), 2, 'fish'); same(bob.data.money.cash, 64, 'cash');
  ui = await until('the list again', () => bob.ui.kind === 'menu' && bob.ui);
  same(ui.def.items[0].right, '$13', 'the price');
  bob.move(AWAY); await sleep(200);
  from = bob.events.length;
  await bob.choose('everything');
  await bob.told(/walked away/, from);
  same(count(bob), 2, 'fish'); same(bob.data.money.cash, 64, 'cash');
});

await test('the market: no room for the money, the fish come back', async () => {
  await go(bob, MARKET);
  await s.run(`setmoney ${bob.id} cash 100000`);
  await until('full', () => bob.data.money.cash === 100000);
  await use(bob, 'fish_market');
  const from = bob.events.length;
  await bob.choose('everything');
  await bob.told(/can't hold that much/, from);
  await until('the fish', () => count(bob) === 2);
  same(bob.data.money.cash, 100000, 'cash');
});

await test('the price comes back with time; the resource restarts with someone fishing', async () => {
  const file = s.dir + '/resources/xel_fishing/config.luau';
  appendFileSync(file, '\nConfig.market.back = 300\n');
  await s.run(`setmoney ${bob.id} cash 0`);
  await go(ann, SPOT); await go(bob, SPOT);
  await s.run(`giveitem ${ann.id} fishingrod 1`, /rod/i);
  const from = ann.events.length;
  await use(ann, 'fishing');
  await bar(ann, from);
  await s.run('restart xel_fishing', /xel_fishing/);
  await sleep(1200);
  await fish(bob);
  await until('a third fish', () => count(bob) === 3);
  await go(bob, MARKET);
  await use(bob, 'fish_market');
  await bob.choose('everything');
  await until('the money', () => bob.data.money.cash === 32); // 12 + 10.80 + 9.60
  await s.run(`giveitem ${bob.id} fish 1`);
  await sleep(700);
  await use(bob, 'fish_market');
  const ui = await until('the list', () => bob.ui.kind === 'menu' && bob.ui);
  same(ui.def.items[0].right, '$12', 'the price');
});

await test('no script error', async () => {
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
