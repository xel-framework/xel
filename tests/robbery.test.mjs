// xel_robbery: a clerk held up, registers, cases, a vault, the police told, cooldowns through restarts, a fence; and
// the ways round them. `node tests/robbery.test.mjs [part of a name]`. The test player says what it holds ({do: 'hold'}).
import { mkdirSync, writeFileSync } from 'node:fs';
import { Server, Player, test, finish, until, sleep } from './harness.mjs';

const PISTOL = '362c337e', BARE = '5595784f';
const s = new Server({
  ours: ['xel_core', 'xel_jobs', 'xel_shops', 'xel_robbery'],
  config: 'Config.debug = true\nConfig.start.money = { cash = 0, bank = 0, dirty = 0 }',
  files: {
    // Short bars, the alarm at once, a vault door of two seconds, one police officer is enough everywhere.
    'xel_robbery/config.luau': t => t + `
Config.pause = 0.2
Config.kinds.store.alarm = 0
Config.kinds.store.steps.register.ms = 600
Config.kinds.store.steps.register.dirty = { 100, 200 }
Config.kinds.jewellery.police = 1
Config.kinds.jewellery.steps.case.ms = 600
Config.kinds.bank.police = 1
Config.kinds.bank.alarm = 0
Config.kinds.bank.steps.register = nil
Config.kinds.bank.steps.vault = { ms = 600, opens = 2 }
Config.kinds.bank.steps.cash = { ms = 600, after = "vault", dirty = { 1000, 1000 } }
`,
  },
});
// A bridge of the game's own robberies, as another resource would be one: it passes on what its player's game says.
mkdirSync(s.dir + '/resources/zz_bridge');
writeFileSync(s.dir + '/resources/zz_bridge/resource.toml', 'server_scripts = ["bridge.luau"]\n');
writeFileSync(s.dir + '/resources/zz_bridge/bridge.luau', 'net.on("t_native", function(source, ...) print("bridge", call("xel_robbery", "nativeRobbery", source, ...)) end)\n');
await s.start();
const SHOP = [0, 0, 10], SHOP2 = [0, 300, 10], JEWEL = [100, 0, 10], CASE1 = [102, 0, 10], CASE2 = [104, 0, 10];
const BANK = [200, 0, 10], VAULT = [203, 0, 10], CASH = [206, 0, 10], FENCE = [300, 0, 10], AWAY = [0, 60, 10];

const go = async (p, at) => { p.move(at); await sleep(150); };
const hold = async (p, w) => { p.order({ do: 'hold', weapon: w }); await sleep(150); };
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const dirty = p => p.data.money.dirty;
const count = (p, item) => p.data.items[item] ?? 0;
const play = async (name, at) => {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
};
// A place where ann stands; its number.
const put = async (at, line, settings = {}) => {
  await go(ann, at);
  let from = ann.events.length;
  ann.say('/place add ' + line);
  const told = await ann.told(/^place \d+:/, from);
  const id = Number(told.match(/^place (\d+):/)[1]);
  for (const [k, v] of Object.entries(settings)) {
    from = ann.events.length;
    ann.say(`/place set ${id} ${k} ${v}`);
    await ann.told(new RegExp(k), from);
  }
  return id;
};
// One try a second for each player: the rest is dropped.
const start = async (p, id) => { await sleep(1050); p.emit('xel_robbery:start', id); };
// Works a spot: the bar, held to its end (or answered after `ms`).
const work = async (p, id, ms = 650) => {
  await sleep(250); // one thing at a time: what comes sooner is dropped
  const from = p.events.length;
  p.emit('xel_robbery:act', id);
  const bar = await p.next('xel:ui:progress', () => true, 3000, from);
  await sleep(ms);
  p.emit('xel:ui:result', bar.args[0], true);
  return from;
};
const state = p => { const e = [...p.events].reverse().find(e => e.name === 'xel_robbery:state'); return e && e.args[0]; };

await s.line(/XEL .* ready/);
// A failure says what they were told instead.
const told0 = Player.prototype.told;
Player.prototype.told = async function (p, from = 0, ms = 8000) { try { return await told0.call(this, p, from, ms); } catch (e) { throw new Error(e.message + " GOT: " + JSON.stringify(this.notices(from))); } };
const ann = await play('ann', SHOP), rob = await play('rob', AWAY), cop = await play('cop', [0, -500, 10]), bob = await play('bob', AWAY);
await s.run(`setgroup ${ann.id} admin`, /group admin/);
const shop = await put(SHOP, 'shop corner', { stock: 'general' });
const shop2 = await put(SHOP2, 'shop pier', { stock: 'general' });
const jewel = await put(JEWEL, 'robbery jewels', { kind: 'jewellery' });
const case1 = await put(CASE1, 'robbery_spot c1', { robbery: 'jewels', what: 'case' });
const case2 = await put(CASE2, 'robbery_spot c2', { robbery: 'jewels', what: 'case' });
const bank = await put(BANK, 'robbery central', { kind: 'bank' });
const vault = await put(VAULT, 'robbery_spot v1', { robbery: 'central', what: 'vault' });
const cash = await put(CASH, 'robbery_spot m1', { robbery: 'central', what: 'cash' });
const fence = await put(FENCE, 'fence docks');
await go(ann, [0, -900, 10]);

await test('the counter of a robbery: someone stands there, no key, no mark', async () => {
  const p = await until('the place on the map of the game', () => rob.places?.find(x => x.id === jewel));
  same(p.prompt, false, 'prompt');
  same(p.marker, false, 'marker');
  if (!p.ped) throw new Error('nobody stands there');
  const from = rob.events.length;
  await go(rob, JEWEL);
  rob.emit('xel:place:use', jewel);
  await sleep(500);
  if (rob.events.slice(from).some(e => e.name === 'xel:ui:dialog' || e.name === 'xel:ui:menu')) throw new Error('the key did something');
  same(rob.shared.config.interaction, 'native', 'the owner\'s choice, for resources');
});

await test('no gun in hand: nothing happens', async () => {
  await go(rob, SHOP);
  await hold(rob, BARE);
  const from = rob.events.length;
  await start(rob, shop);
  await rob.told(/gun in your hand/, from);
});

await test('a gun in hand that isn\'t in the pockets doesn\'t count', async () => {
  await hold(rob, PISTOL);
  const from = rob.events.length;
  await start(rob, shop);
  await rob.told(/gun in your hand/, from);
});

await test('no police on duty: too quiet', async () => {
  await s.run(`giveitem ${rob.id} pistol 1`, /pistol/i);
  await until('the pistol', () => count(rob, 'pistol') === 1);
  const from = rob.events.length;
  await start(rob, shop);
  await rob.told(/not enough police/, from);
});

await test('a shop held up: the crew is told, the clerk raises their hands, the police get the alarm and a mark', async () => {
  await s.run(`setjob ${cop.id} police 0`, /police/i);
  cop.say('/duty');
  await until('on duty', () => cop.data.job.onDuty);
  const from = rob.events.length, copFrom = cop.events.length;
  await start(rob, shop);
  await rob.told(/Hold-up: /, from);
  const st = await rob.next('xel_robbery:state', a => a[0] && a[0].id === shop, 3000, from);
  same(st.args[0].spots.length, 1, 'spots');
  same(st.args[0].spots[0].id, shop, 'the counter is the register');
  await cop.told(/Alarm: hold-up/, copFrom);
  await cop.next('xel_robbery:alerts', a => a[0].length === 1, 3000, copFrom);
  await until('the clerk\'s hands up in the games', () => rob.places?.find(x => x.id === shop)?.pose === 'hands_up');
});

await test('the register: a bar, then dirty money; the same register twice gives nothing', async () => {
  const before = dirty(rob);
  const from = await work(rob, shop);
  await rob.told(/Done\. You got/, from);
  await until('dirty money', () => dirty(rob) >= before + 100 && dirty(rob) <= before + 200);
  const now = dirty(rob), mark = rob.events.length;
  rob.emit('xel_robbery:act', shop);
  await sleep(600);
  if (rob.events.slice(mark).some(e => e.name === 'xel:ui:progress')) throw new Error('a second bar');
  same(dirty(rob), now, 'dirty money');
});

await test('leaving the zone ends it: the clerk stands again', async () => {
  const from = rob.events.length;
  await go(rob, AWAY);
  await rob.told(/hold-up is over for you/, from, 4000);
  await rob.next('xel_robbery:state', a => a[0] === false, 3000, from);
  await until('the clerk standing', () => rob.places?.find(x => x.id === shop) && !rob.places.find(x => x.id === shop).pose);
});

await test('the same shop again: nothing to take yet, also after a restart of the resource', async () => {
  await go(rob, SHOP);
  let from = rob.events.length;
  await start(rob, shop);
  await rob.told(/nothing to take here yet/, from);
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  from = rob.events.length;
  await start(rob, shop);
  await rob.told(/nothing to take here yet/, from);
});

await test('the police on duty can\'t hold up a place', async () => {
  await s.run(`giveitem ${cop.id} pistol 1`, /pistol/i);
  await go(cop, SHOP2);
  await hold(cop, PISTOL);
  const from = cop.events.length;
  await start(cop, shop2);
  await cop.told(/Not while on duty/, from);
  await go(cop, [0, -500, 10]);
});

await test('aiming at the clerk holds the shop up, as the game says it (and not with bare hands)', async () => {
  await go(rob, SHOP2);
  await hold(rob, BARE);
  let from = rob.events.length;
  rob.emit('xel:place:aimed', shop2);
  await sleep(800);
  if (rob.notices(from).some(t => /Hold-up/.test(t))) throw new Error('held up with bare hands');
  await hold(rob, PISTOL);
  from = rob.events.length;
  rob.emit('xel:place:aimed', shop2);
  await rob.told(/Hold-up: /, from);
  // From across the street the game's claim isn't believed.
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

await test('cases: one after the other, never one from afar, jewels for each', async () => {
  await go(rob, JEWEL);
  let from = rob.events.length;
  await start(rob, jewel);
  await rob.told(/Hold-up: /, from);
  const st = await rob.next('xel_robbery:state', a => a[0] && a[0].id === jewel, 3000, from);
  same(st.args[0].spots.map(x => x.what).join(), 'case,case', 'spots');
  from = rob.events.length;
  rob.emit('xel_robbery:act', case2);
  await rob.told(/Too far/, from);
  await go(rob, CASE1);
  await work(rob, case1);
  await until('jewels', () => count(rob, 'robbery_jewels') >= 2);
  const had = count(rob, 'robbery_jewels');
  await go(rob, CASE2);
  from = await work(rob, case2);
  await rob.told(/nothing left/, from);
  await until('more jewels', () => count(rob, 'robbery_jewels') > had);
});

await test('a bar full too early, and walking away with the bar running, give nothing', async () => {
  // A new robbery: the bank. Alone, it can't be done.
  await go(rob, BANK);
  let from = rob.events.length;
  await start(rob, bank);
  await rob.told(/You need 2 people/, from);
  await go(bob, [201, 0, 10]);
  from = rob.events.length;
  await start(rob, bank);
  await rob.told(/Hold-up: /, from);
  await go(rob, VAULT);
  // Too early.
  from = await work(rob, vault, 100);
  await sleep(300);
  same(state(rob).spots.find(x => x.id === vault).state, 'ready', 'the vault after a bar answered too early');
  // Walking away with the bar running.
  await sleep(250);
  from = rob.events.length;
  rob.emit('xel_robbery:act', vault);
  const bar = await rob.next('xel:ui:progress', () => true, 3000, from);
  await go(rob, [195, 0, 10]);
  await sleep(500);
  rob.emit('xel:ui:result', bar.args[0], true);
  await sleep(300);
  same(state(rob).spots.find(x => x.id === vault).state, 'ready', 'the vault after walking away');
});

await test('the vault first, then its door, then the cash', async () => {
  await go(rob, CASH);
  let from = rob.events.length;
  rob.emit('xel_robbery:act', cash);
  await rob.told(/Not yet: the vault first/, from);
  await go(rob, VAULT);
  from = await work(rob, vault);
  await rob.told(/vault door will open in 2 s/, from);
  await go(rob, CASH);
  from = rob.events.length;
  rob.emit('xel_robbery:act', cash);
  await rob.told(/The door opens in/, from);
  await rob.told(/vault door is open/, from, 4000);
  const before = dirty(rob);
  // Two at once: one bar.
  from = rob.events.length;
  rob.emit('xel_robbery:act', cash);
  await sleep(250);
  rob.emit('xel_robbery:act', cash);
  const bar = await rob.next('xel:ui:progress', () => true, 3000, from);
  await sleep(650);
  rob.emit('xel:ui:result', bar.args[0], true);
  await until('the cash', () => dirty(rob) === before + 1000);
  await sleep(500);
  same(rob.events.slice(from).filter(e => e.name === 'xel:ui:progress').length, 1, 'bars');
  same(dirty(rob), before + 1000, 'dirty money');
});

await test('the game\'s own robbery, passed on by another resource: one of ours, its loot paid once and no more', async () => {
  await s.run('restart xel_robbery', /xel_robbery/); // its cooldowns are kept: shop2's is still running
  await sleep(2500);
  const SHOP3 = [0, 600, 10];
  await go(ann, SHOP3);
  let from = ann.events.length;
  ann.say('/place add shop harbour');
  const shop3 = Number((await ann.told(/^place \d+:/, from)).match(/^place (\d+):/)[1]);
  await go(ann, [0, -900, 10]);
  await go(rob, SHOP3);
  await sleep(1100);
  // Loot before any robbery: nothing.
  const before = dirty(rob);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 500);
  await sleep(600);
  same(dirty(rob), before, 'dirty money before the robbery');
  from = rob.events.length;
  rob.emit('t_native', 'start', SHOP3[0] + 2, SHOP3[1], SHOP3[2]);
  await rob.told(/Hold-up: /, from);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 1500);
  await until('paid', () => dirty(rob) === before + 1500);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 1500);
  await until('paid up to the most', () => dirty(rob) === before + 2000);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 1500);
  await sleep(600);
  same(dirty(rob), before + 2000, 'dirty money after the most');
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

await test('a fence buys the jewels for dirty money', async () => {
  await go(rob, FENCE);
  const jewels = count(rob, 'robbery_jewels'), before = dirty(rob);
  rob.ui = {};
  rob.emit('xel:place:use', fence);
  await rob.fill({});
  await until('sold', () => count(rob, 'robbery_jewels') === 0);
  await until('paid', () => dirty(rob) === before + jewels * 180);
});

await test('nothing went wrong on the server', async () => {
  const bad = s.errors();
  if (bad.length) throw new Error(bad.join('\n'));
});

await s.remove();
finish();
