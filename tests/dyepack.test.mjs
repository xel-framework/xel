/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_robbery's dye packs: a bank's money in sealed bags, packs that tick and go off, the jammer that keeps them quiet,
// and the ways round them. `node tests/dyepack.test.mjs`
import { appendFileSync } from 'node:fs';
import { Server, test, finish, until, sleep } from './harness.mjs';

const PISTOL = '362c337e', BARE = '5595784f';
const s = await new Server({
  ours: ['xel_core', 'xel_jobs', 'xel_shops', 'xel_robbery'],
  config: 'Config.start.money = { cash = 0, bank = 0, dirty = 0 }',
  files: {
    // Every bag has a pack, short times, and the bank can be robbed again at once.
    'xel_robbery/config.luau': t => t + `
Config.holdups = true
Config.pause = 0.2
Config.kinds.bank.police = 1
Config.kinds.bank.cooldown = 0
Config.kinds.bank.steps = { vault = { ms = 300, opens = 1 }, cash = { ms = 300, after = "vault", dirty = { 1000, 1000 }, dye = 1 } }
Config.dye.openMs, Config.dye.fuse, Config.jammer.seconds = 600, 2, 5
`,
  },
}).start();
const BANK = [200, 0, 10], VAULT = [203, 0, 10], CASH = [206, 0, 10], OUT = [200, 60, 10];
const go = async (p, at) => { p.move(at); await sleep(150); };
const hold = async (p, w) => { p.order({ do: 'hold', weapon: w }); await sleep(150); };
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const has = (p, item) => p.data.items[item] ?? 0;
const dirty = p => p.data.money.dirty;
const play = async (name, at) => {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
};
const put = async (at, line, settings = {}) => {
  await go(ann, at);
  let from = ann.events.length;
  ann.say('/place add ' + line);
  const id = Number((await ann.told(/^place \d+:/, from)).match(/^place (\d+):/)[1]);
  for (const [k, v] of Object.entries(settings)) {
    from = ann.events.length;
    ann.say(`/place set ${id} ${k} ${v}`);
    await ann.told(new RegExp(k), from);
  }
  return id;
};
const settings = async line => { appendFileSync(s.dir + '/resources/xel_robbery/config.luau', line + '\n'); await s.run('restart xel_robbery'); await sleep(1200); };
// Fills the bar that came after `from`.
const fillBar = async (p, from, ms = 650) => {
  const b = await p.next('xel:ui:progress', () => true, 4000, from);
  await sleep(ms);
  p.emit('xel:ui:result', b.args[0], true);
};
const work = async (p, id) => { await sleep(250); const from = p.events.length; p.emit('xel_robbery:act', id); await fillBar(p, from, 350); return from; };
const use = async (p, name) => {
  await sleep(550);
  p.ui = {};
  const from = p.events.length;
  p.inventory = null;
  p.emit('xel:inv:open');
  const item = await until(`${p.name} to carry ${name}`, () => p.inventory?.player.items.find(i => i.name === name));
  p.emit('xel:inv:use', item.slot);
  p.emit('xel:inv:close');
  return from;
};
// Answers the question about opening a bag without a jammer.
const yes = async (p, answer = {}) => {
  const q = await until('the question', () => p.ui.kind === 'dialog' && /without a jammer/.test(p.ui.def.title) && p.ui);
  p.ui = {};
  p.emit('xel:ui:result', q.id, answer);
};
// The bank held up, up to the bag in rob's pockets.
const robBank = async () => {
  await go(rob, OUT); await go(bob, OUT); await sleep(1300); // the last one is over
  await go(rob, BANK); await go(bob, [201, 0, 10]); await hold(rob, PISTOL);
  let from = rob.events.length;
  rob.emit('xel_robbery:start', bank);
  await rob.told(/Hold-up: /, from);
  await go(rob, VAULT); from = await work(rob, vault); await rob.told(/vault door is open/, from, 5000);
  await go(rob, CASH); from = await work(rob, cash); await rob.told(/may be a dye pack/, from);
  await until('a bag', () => has(rob, 'robbery_moneybag') === 1);
};

await s.line(/XEL .* ready/);
const ann = await play('ann', BANK), rob = await play('rob', OUT), cop = await play('cop', [0, -500, 10]), bob = await play('bob', OUT);
await s.run(`setgroup ${ann.id} admin`, /group admin/);
const bank = await put(BANK, 'robbery central', { kind: 'bank' });
const vault = await put(VAULT, 'robbery_spot v1', { robbery: 'central', what: 'vault' });
const cash = await put(CASH, 'robbery_spot m1', { robbery: 'central', what: 'cash' });
await go(ann, [0, -900, 10]);
await s.run(`giveitem ${rob.id} pistol 1`);
await s.run(`setjob ${cop.id} police 1`, /police/);
if (!cop.data.job.onDuty) cop.say('/duty');
await until('police on duty, and a gun', () => cop.data.job.onDuty && has(rob, 'pistol'));

await test('dye packs: the money of a bank comes in a bag, whose data their game never sees', async () => {
  const before = dirty(rob);
  await robBank();
  same(dirty(rob), before, 'dirty money');
  rob.inventory = null; rob.emit('xel:inv:open');
  const bag = await until('the bag', () => rob.inventory?.player.items.find(i => i.name === 'robbery_moneybag'));
  rob.emit('xel:inv:close');
  if (Object.keys(bag.metadata ?? {}).length) throw new Error(JSON.stringify(bag.metadata));
});

await test('dye packs: away from the bank it ticks, goes off, and the police are told', async () => {
  const from = rob.events.length, heard = cop.events.length, before = dirty(rob);
  await go(bob, [203, 60, 10]); const seen = bob.events.length;
  await go(rob, OUT);
  await rob.told(/begins to tick/, from);
  await rob.told(/The dye pack goes off/, from, 5000);
  await bob.told(/goes off in the bag of Rob/, seen);
  await cop.told(/dye pack went off/i, heard);
  await until('dyed', () => has(rob, 'robbery_dyedmoney') === 1 && !has(rob, 'robbery_moneybag'));
  same(dirty(rob), before, 'dirty money');
});

await test('the jammer: stops one that ticks, one at a time, and the bag opens for its money, once', async () => {
  await robBank();
  await s.run(`giveitem ${rob.id} dyejammer 2`); await until('jammers', () => has(rob, 'dyejammer') === 2);
  const before = dirty(rob);
  let from = rob.events.length;
  await go(rob, OUT); await rob.told(/begins to tick/, from);
  from = await use(rob, 'dyejammer'); await rob.told(/jammer runs/, from);
  from = await use(rob, 'dyejammer'); await rob.told(/running already/, from);
  same(has(rob, 'dyejammer'), 1, 'jammers');
  await sleep(1200); same(has(rob, 'robbery_moneybag'), 1, 'bags');
  from = await use(rob, 'robbery_moneybag'); // no question
  await fillBar(rob, from, 100); await sleep(400); same(dirty(rob), before, 'after a bar answered too early');
  from = await use(rob, 'robbery_moneybag'); await fillBar(rob, from);
  await until('the money', () => dirty(rob) === before + 1000);
  same(has(rob, 'robbery_moneybag'), 0, 'bags'); same(has(rob, 'robbery_dyedmoney'), 1, 'dyed');
  await rob.told(/battery of your jammer is empty/, from, 7000);
});

await test('the jammer of a friend beside does it too; when it stops, the pack ticks again', async () => {
  await robBank();
  await s.run(`giveitem ${bob.id} dyejammer 1`); await until('a jammer', () => has(bob, 'dyejammer') === 1);
  await go(bob, [203, 60, 10]);
  const on = await use(bob, 'dyejammer'); await bob.told(/jammer runs/, on);
  const from = rob.events.length;
  await go(rob, OUT); await sleep(3200);
  if (rob.notices(from).some(t => /tick|goes off/.test(t))) throw new Error('not kept quiet');
  await bob.told(/battery of your jammer is empty/, on, 7000);
  await rob.told(/begins to tick/, from, 4000);
  await rob.told(/The dye pack goes off/, from, 5000);
});

await test('a bag opened without a jammer goes off, wherever it is; no to the question leaves it', async () => {
  await robBank();
  const before = dirty(rob);
  await use(rob, 'robbery_moneybag'); await yes(rob, false); await sleep(300);
  same(has(rob, 'robbery_moneybag'), 1, 'bags');
  const from = await use(rob, 'robbery_moneybag'); await yes(rob); await fillBar(rob, from);
  await rob.told(/The dye pack goes off/, from);
  same(dirty(rob), before, 'dirty money');
});

await test('a bag that left the pockets during the bar pays nothing; one from staff is empty', async () => {
  await robBank();
  const before = dirty(rob);
  let from = await use(rob, 'robbery_moneybag'); await yes(rob);
  const b = await rob.next('xel:ui:progress', () => true, 4000, from);
  await s.run(`removeitem ${rob.id} robbery_moneybag 1`); await until('no bag', () => !has(rob, 'robbery_moneybag'));
  await s.run(`giveitem ${rob.id} robbery_moneybag 1`); await until('another', () => has(rob, 'robbery_moneybag') === 1);
  await sleep(650); rob.emit('xel:ui:result', b.args[0], true);
  await rob.told(/don't have that bag/, from);
  from = await use(rob, 'robbery_moneybag'); await rob.told(/nothing in this bag/, from);
  same(dirty(rob), before, 'dirty money');
  await s.run(`removeitem ${rob.id} robbery_moneybag 1`);
});

await test('a bag keeps what is in it through a restart; without a pack it only pays', async () => {
  await settings('Config.kinds.bank.steps.cash.dye = 0');
  await robBank();
  await s.run('restart xel_robbery'); await sleep(1200);
  const before = dirty(rob);
  let from = rob.events.length;
  await go(rob, OUT); await sleep(3000);
  if (rob.notices(from).some(t => /tick/.test(t))) throw new Error('ticks');
  from = await use(rob, 'robbery_moneybag'); await yes(rob); await fillBar(rob, from);
  await until('the money', () => dirty(rob) === before + 1000);
});

await test('the hardware store sells the jammer', async () => {
  const tools = await put([0, 600, 10], 'shop tools', { stock: 'hardware' });
  await go(rob, [0, 600, 10]); await hold(rob, BARE);
  const look = async () => {
    await until('the shop', () => rob.places?.find(x => x.id === tools)); await sleep(800);
    rob.ui = {}; rob.emit('xel:place:use', tools);
    const ui = await until('the menu', () => rob.ui.kind === 'menu' && rob.ui);
    rob.ui = {}; rob.emit('xel:ui:result', ui.id, false);
    return ui.def.items.some(i => i.label === 'Dye pack jammer');
  };
  same(await look(), true, 'sold');
  // Bought, it is theirs.
  await s.run(`addmoney ${rob.id} cash 1500`); await sleep(800);
  rob.ui = {}; rob.emit('xel:place:use', tools);
  await rob.choose('Dye pack jammer'); await rob.fill({ count: 1, account: 'cash' });
  await until('bought', () => has(rob, 'dyejammer') === 1);
});

await test('without hold-ups there is nothing to jam: the store doesn\'t show it', async () => {
  await settings('Config.holdups = false');
  await s.run('restart xel_core'); await sleep(2500);
  rob.data = null; rob.characters = null;
  await rob.hello(); if (!rob.data) await rob.select(0);
  await s.run(`giveitem ${rob.id} robbery_goldbar 1`); await until('a gold bar', () => has(rob, 'robbery_goldbar') === 1);
  await s.run(`giveitem ${rob.id} dyejammer 1`, /no such item|unknown/i);
});

await test('nothing went wrong on the server', async () => {
  if (s.errors().length) throw new Error(s.errors().join('\n'));
});
await s.remove();
finish();
