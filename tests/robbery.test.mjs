/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_robbery: a clerk held up, registers, cases, a vault, the police told, cooldowns through restarts, a fence; and
// the ways round them. `node tests/robbery.test.mjs [part of a name]`. The test player says what it holds ({do: 'hold'}).
import { mkdirSync, readFileSync, writeFileSync, appendFileSync } from 'node:fs';
import { Server, Player, test, finish, until, sleep } from './harness.mjs';

const PISTOL = '362c337e', BARE = '5595784f';
const s = new Server({
  ours: ['xel_core', 'xel_jobs', 'xel_shops', 'xel_robbery'],
  ambient: true, // The platform's server follows the game's own shop robberies only with the game's people on
  config: 'Config.debug = true\nConfig.start.money = { cash = 0, bank = 0, dirty = 0 }\nConfig.inventory.slots, Config.inventory.maxWeight = 30, 30000',
  files: {
    // Short bars, the alarm at once, a vault door of two seconds, one police officer is enough everywhere.
    // XEL's own hold-ups on (off by default), and the game's robberies only at places, until a test turns that on.
    'xel_robbery/config.luau': t => t + `
Config.bag = false
Config.holdups = true
Config.native.anywhere = false
Config.native.money = true
Config.native.pay = "item"
Config.native.perHour = 0
Config.native.bundle = { 300, 300 }
Config.native.register = { 50, 50 }
Config.pause = 0.2
Config.alertAfter = 2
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
const BANK = [200, 0, 10], VAULT = [203, 0, 10], CASH = [206, 0, 10], FENCE = [300, 0, 10], BAGSHOP = [0, 2400, 10], AWAY = [0, 60, 10];

const go = async (p, at) => { p.move(at); await sleep(150); };
const hold = async (p, w) => { p.order({ do: 'hold', weapon: w }); await sleep(150); };
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const dirty = p => p.data.money.dirty;
const bills = p => p.data.items.markedbills ?? 0;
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

await test('their game asks again for what it needs to show a prompt: it gets it', async () => {
  const from = rob.events.length;
  rob.emit('xel_robbery:hello');
  const c = await rob.next('xel_robbery:config', () => true, 3000, from);
  same(c.args[0].holdUp, 'Hold up', 'the prompt');
  await rob.next('xel_robbery:places', a => Object.values(a[0] ?? {}).some(x => x.id === shop), 3000, from);
});

await test('no gun in hand: they are told it takes one', async () => {
  await go(rob, SHOP);
  await hold(rob, BARE);
  const from = rob.events.length;
  await start(rob, shop);
  await rob.told(/You need a gun in your hand/, from);
});

await test('a knife in hand: not a gun, and they are told so', async () => {
  await hold(rob, '6b992eee');
  const from = rob.events.length;
  await start(rob, shop);
  await rob.told(/won't scare anyone/, from);
});

await test('a gun in hand that isn\'t in the pockets doesn\'t count, and they are told it isn\'t theirs', async () => {
  await hold(rob, PISTOL);
  const from = rob.events.length;
  await start(rob, shop);
  await rob.told(/That gun isn't yours/, from);
});

await test('any gun of the server does it, not only the first ones', async () => {
  const DRX = '9fcad864';
  await hold(rob, DRX);
  let from = rob.events.length;
  await start(rob, shop);
  await rob.told(/That gun isn't yours/, from);
  await s.run(`giveitem ${rob.id} pistol_drx 1`, /DRX/i);
  await until('the DRX', () => count(rob, 'pistol_drx') === 1);
  from = rob.events.length;
  await start(rob, shop);
  await rob.told(/not enough police on duty/, from);
  await hold(rob, PISTOL);
});

await test('somewhere that can\'t be held up: they are told', async () => {
  const from = rob.events.length;
  await start(rob, fence);
  await rob.told(/nothing to hold up here/, from);
});

await test('no police on duty: too quiet, with how many are needed', async () => {
  await s.run(`giveitem ${rob.id} pistol 1`, /pistol/i);
  await until('the pistol', () => count(rob, 'pistol') === 1);
  const from = rob.events.length;
  await start(rob, shop);
  await rob.told(/not enough police on duty \(0 of 1 needed\)/, from);
});

await test('a shop held up: the crew is told, the clerk raises their hands, the police get the dispatch\'s alarm, zone and question', async () => {
  await s.run(`setjob ${cop.id} police 0`, /police/i);
  cop.say('/duty');
  await until('on duty', () => cop.data.job.onDuty);
  const from = rob.events.length, copFrom = cop.events.length;
  await start(rob, shop);
  await rob.told(/Hold-up: /, from);
  const st = await rob.next('xel_robbery:state', a => a[0] && a[0].id === shop, 3000, from);
  same(st.args[0].spots.length, 1, 'spots');
  same(st.args[0].spots[0].id, shop, 'the counter is the register');
  await cop.told(/Alarm: hold-up at Shop\. Respond\? \[Y\] yes \/ \[N\] no/, copFrom);
  const zone = await cop.next('xel_jobs:alerts', a => Object.values(a[0] ?? {}).length === 1, 3000, copFrom);
  const a = Object.values(zone.args[0])[0];
  same(`${a.x},${a.y} ${a.icon} ${a.colour} ${a.radius}`, `${SHOP[0]},${SHOP[1]} blip_cash_robbery red 60`, 'the zone');
  const offer = await cop.next('xel_jobs:offer', x => x[0] && x[0].id === a.id, 3000, copFrom);
  cop.emit('xel_jobs:answer', offer.args[0].id, true);
  const route = await cop.next('xel_jobs:route', () => true, 3000, copFrom);
  same(route.args[0].x, SHOP[0], 'the GPS route');
  if (cop.events.slice(copFrom).some(e => e.name === 'xel_robbery:alerts' && Object.values(e.args[0] ?? {}).length)) throw new Error('our own mark too');
  await until('the clerk\'s hands up in the games', () => rob.places?.find(x => x.id === shop)?.pose === 'hands_up');
});

await test('a robbery under way: someone from afar can\'t join it, and is told', async () => {
  const from = bob.events.length;
  await start(bob, shop);
  await bob.told(/Too far/, from);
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

await test('leaving the zone ends it: the clerk stands again, and it leaves the police\'s map soon after', async () => {
  const from = rob.events.length, copFrom = cop.events.length;
  await go(rob, AWAY);
  await rob.told(/hold-up is over for you/, from, 4000);
  await rob.next('xel_robbery:state', a => a[0] === false, 3000, from);
  await until('the clerk standing', () => rob.places?.find(x => x.id === shop) && !rob.places.find(x => x.id === shop).pose);
  await cop.next('xel_jobs:alerts', a => { const l = Object.values(a[0] ?? {}); return l.length === 1 && l[0].seconds <= 2; }, 3000, copFrom);
  await cop.next('xel_jobs:alerts', a => Object.values(a[0] ?? {}).length === 0, 5000, copFrom);
});

await test('the same shop again: nothing to take yet, also after a restart of the resource', async () => {
  await go(rob, SHOP);
  let from = rob.events.length;
  await start(rob, shop);
  await rob.told(/nothing to take here yet\. Come back in \d+ min/, from);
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

await test('the game\'s own robbery, passed on by another resource: one of ours, its loot paid in marked bills up to the most', async () => {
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
  const before = bills(rob);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 500);
  await sleep(600);
  same(bills(rob), before, 'bills before the robbery');
  from = rob.events.length;
  rob.emit('t_native', 'start', SHOP3[0] + 2, SHOP3[1], SHOP3[2]);
  await rob.told(/Hold-up: /, from);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 1500);
  await until('paid', () => bills(rob) === before + 1500);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 1500);
  await until('paid up to the most', () => bills(rob) === before + 2000);
  rob.emit('t_native', 'loot', SHOP3[0] + 2, SHOP3[1], SHOP3[2], 1500);
  await sleep(600);
  same(bills(rob), before + 2000, 'bills after the most');
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

await test('a robbery place put down while they play: their game has it within seconds, and the game\'s own robbery there holds it up', async () => {
  const SHOP4 = [0, 900, 10];
  await go(ann, SHOP4);
  let from = rob.events.length;
  const mark = ann.events.length;
  ann.say('/place add robbery corner4 Corner store');
  const id = Number((await ann.told(/^place \d+:/, mark)).match(/^place (\d+):/)[1]);
  await go(ann, [0, -900, 10]);
  // Nobody asked (no hello): the server sends it by itself.
  await rob.next('xel_robbery:places', a => Object.values(a[0] ?? {}).some(x => x.id === id), 8000, from);
  await go(rob, SHOP4);
  await hold(rob, PISTOL);
  await sleep(1100);
  // Their game heard of the game's own robbery far from any place: nothing.
  from = rob.events.length;
  rob.emit('xel_robbery:site', SHOP4[0] + 40, SHOP4[1], SHOP4[2]);
  await sleep(800);
  if (rob.notices(from).length) throw new Error('told something: ' + rob.notices(from).join(', '));
  await sleep(1300);
  rob.emit('xel_robbery:site', SHOP4[0] + 1, SHOP4[1], SHOP4[2]);
  await rob.told(/Hold-up: Corner store/, from);
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

await test('the game\'s own robbery begins with a gun drawn at the door, further from the clerk than our prompt', async () => {
  const SHOP7 = [300, 900, 10];
  await go(ann, SHOP7);
  let from = ann.events.length;
  ann.say('/place add robbery doorway Door shop');
  await ann.told(/^place \d+:/, from);
  await go(ann, [0, -900, 10]);
  await hold(rob, PISTOL);
  await go(rob, [SHOP7[0] + 20, SHOP7[1], SHOP7[2]]);
  await sleep(2100);
  // Too far even for the game's: nothing.
  from = rob.events.length;
  rob.emit('xel_robbery:site', ...SHOP7);
  await sleep(800);
  if (rob.notices(from).length) throw new Error('told something: ' + rob.notices(from).join(', '));
  await go(rob, [SHOP7[0] + 12, SHOP7[1], SHOP7[2]]);
  await sleep(1300);
  from = rob.events.length;
  rob.emit('xel_robbery:site', ...SHOP7);
  await rob.told(/Hold-up: Door shop/, from);
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

// What the game gives in its own robbery, as the robber's game says it (the platform's money_changed): only for one of the
// crew, near the site, during the robbery, up to the most. Each claim below is one a changed game could make.
await test('the cash the game gave in its own robbery: marked bills, only for the robber, near, up to the most', async () => {
  const SHOP5 = [0, 1200, 10];
  await go(ann, SHOP5);
  const mark = ann.events.length;
  ann.say('/place add robbery corner5 Night shop');
  await ann.told(/^place \d+:/, mark);
  await go(ann, [0, -900, 10]);
  await go(rob, SHOP5);
  await hold(rob, PISTOL);
  await sleep(2100);
  const before = bills(rob), dirtyBefore = dirty(rob);
  const took = (p, amount, at = SHOP5) => p.emit('xel_robbery:took', amount, at[0] + 1, at[1], at[2]);
  took(rob, 300); // no robbery yet
  await sleep(700);
  same(bills(rob), before, 'bills before the robbery');
  let from = rob.events.length;
  const copFrom = cop.events.length;
  rob.emit('xel_robbery:site', SHOP5[0] + 1, SHOP5[1], SHOP5[2]);
  await rob.told(/Hold-up: Night shop/, from);
  await cop.told(/Alarm: hold-up at Night shop/, copFrom);
  took(rob, 300);
  await until('paid in bills', () => bills(rob) === before + 300);
  await rob.told(/in marked bills/, from);
  took(rob, 500, [SHOP5[0], SHOP5[1] + 200, SHOP5[2]]); // a site across town
  for (const bad of [-50, 0, 2.5, 'lots', null]) took(rob, bad);
  await go(bob, [SHOP5[0] + 2, SHOP5[1], SHOP5[2]]);
  took(bob, 400); // walked in after it began, never in the crew
  await sleep(900);
  same(bills(rob), before + 300, 'bills after the claims that don\'t hold');
  same(bills(bob), 0, 'bob\'s bills');
  await go(bob, AWAY);
  took(rob, 5000);
  await until('paid up to the most', () => bills(rob) === before + 2000, 12000);
  await sleep(600);
  same(bills(rob), before + 2000, 'bills after the most');
  same(dirty(rob), dirtyBefore, 'dirty money');
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

// Refused (here: no police on duty), the game's robbery still goes on: the robber is told why, once, and that it brings
// nothing; police who come on duty meanwhile change nothing for it, and what their game claims it gave isn't paid.
await test('the game\'s own robbery refused: said once, worth nothing, and nothing paid while it lasts', async () => {
  const SHOP6 = [0, 1500, 10];
  await go(ann, SHOP6);
  const mark = ann.events.length;
  ann.say('/place add robbery corner6 Late shop');
  await ann.told(/^place \d+:/, mark);
  await go(ann, [0, -900, 10]);
  cop.say('/duty');
  await until('off duty', () => !cop.data.job.onDuty);
  await go(rob, SHOP6);
  await sleep(2100);
  const before = bills(rob), dirtyBefore = dirty(rob), copFrom = cop.events.length;
  const from = rob.events.length;
  rob.emit('xel_robbery:site', SHOP6[0] + 1, SHOP6[1], SHOP6[2]);
  await rob.told(/^Too quiet: not enough police on duty \(0 of 1 needed\)\. Nothing you take here will be worth anything\.$/, from);
  await sleep(10200); // /duty once in 10 s; the game's robbery is heard again meanwhile
  rob.emit('xel_robbery:site', SHOP6[0] + 1, SHOP6[1], SHOP6[2]);
  cop.say('/duty');
  await until('on duty', () => cop.data.job.onDuty);
  await sleep(2100);
  rob.emit('xel_robbery:site', SHOP6[0] + 1, SHOP6[1], SHOP6[2]); // the same robbery of the game's, heard again
  rob.emit('xel_robbery:took', 300, SHOP6[0] + 1, SHOP6[1], SHOP6[2]);
  await sleep(1200);
  same(rob.notices(from).filter(t => /worth anything|Hold-up/.test(t)).length, 1, 'things said');
  same(bills(rob), before, 'bills');
  same(dirty(rob), dirtyBefore, 'dirty money');
  if (cop.notices(copFrom).some(t => /Alarm/.test(t))) throw new Error('the police were told');
  await go(rob, AWAY);
});

// A server that keeps the game's shops and has no place of ours at each (and another shop after a refused one): any shop of the game's is a store of ours,
// with the police told and a cooldown kept through restarts.
await test('the game\'s own robbery far from any place of ours: a store there, alarm, bills and cooldown', async () => {
  appendFileSync(s.dir + '/resources/xel_robbery/config.luau', '\nConfig.native.anywhere = true\n');
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  const SITE = [619, 1519, 10], NEXT = [625, 1525, 10]; // 8 m apart, in two squares of 20 m
  await go(rob, SITE);
  await sleep(2100);
  const before = bills(rob);
  let from = rob.events.length;
  const copFrom = cop.events.length;
  rob.emit('xel_robbery:site', ...SITE);
  await rob.told(/Hold-up: Store/, from);
  await cop.told(/Alarm: hold-up at Store/, copFrom);
  rob.emit('xel_robbery:took', 450, ...SITE);
  await until('paid in bills', () => bills(rob) === before + 450);
  const st = await rob.next('xel_robbery:state', a => a[0] && a[0].label === 'Store', 3000, from);
  same(Object.values(st.args[0].spots ?? {}).length, 0, 'spots of ours'); // an empty list comes as an empty table
  const asked = rob.events.length;
  rob.emit('xel_robbery:hello');
  const sent = await rob.next('xel_robbery:places', () => true, 3000, asked);
  if (Object.values(sent.args[0] ?? {}).some(p => p.id < 0)) throw new Error('the game\'s shop sent as a place of ours');
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
  // Again, a step away, after a restart: still cooling.
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  await go(rob, NEXT);
  await sleep(2100);
  from = rob.events.length;
  rob.emit('xel_robbery:site', ...NEXT);
  await rob.told(/nothing to take here yet/, from);
  await go(rob, AWAY);
});

// One of the city's shops, by its position in xel_robbery/shops.luau.
const STORE = readFileSync(new URL('../resources/xel_robbery/shops.luau', import.meta.url), 'utf8').match(/\n\t\{ (-?\d+), (-?\d+) \}/).slice(1).map(Number);

// Open in 1.1.0: a changed game that says "a shop is robbed here" in an empty field, step after step, was paid each time.
await test('robberies made up in empty fields: no more than one character\'s hour, kept through a restart; nothing by default', async () => {
  const file = s.dir + '/resources/xel_robbery/config.luau';
  appendFileSync(file, '\nConfig.native.perHour = 2500\nConfig.native.elsewhere = 0\n');
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  const before = bills(rob) + dirty(rob);
  const field = async i => {
    const at = [3000 + i * 100, 3000, 10];
    await go(rob, at); await sleep(2100);
    const from = rob.events.length;
    rob.emit('xel_robbery:site', ...at);
    await rob.told(/Hold-up: Store/, from);
    rob.emit('xel_robbery:took', 2000, ...at);
    await sleep(900);
    return from;
  };
  await field(0);
  same(bills(rob) + dirty(rob) - before, 2000, 'the first');
  await field(1);
  same(bills(rob) + dirty(rob) - before, 2500, 'the second');
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  const from = await field(2);
  await rob.told(/all you can use for now/, from);
  same(bills(rob) + dirty(rob) - before, 2500, 'the third, after a restart');
  // As it comes: what their game says it was given is worth nothing.
  appendFileSync(file, '\nConfig.native.perHour = 0\nConfig.native.money = false\n');
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  await field(3);
  same(bills(rob) + dirty(rob) - before, 2500, 'with native.money off');
  // Nor does the alarm ring in one field after another: once, then only at the city's shops.
  appendFileSync(file, '\nConfig.native.elsewhere = 3600\n');
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  await field(4);
  const made = [3500, 3000, 10], store = [STORE[0], STORE[1], 10];
  await go(rob, made); await sleep(2100);
  let at = rob.events.length, copFrom = cop.events.length;
  rob.emit('xel_robbery:site', ...made);
  await rob.told(/worth anything/, at);
  await go(rob, store); await sleep(2100);
  at = rob.events.length;
  rob.emit('xel_robbery:site', ...store);
  await rob.told(/Hold-up: Store/, at);
  await cop.told(/Alarm: hold-up at Store/, copFrom);
  same(cop.notices(copFrom).filter(n => /Alarm/.test(JSON.stringify(n))).length, 1, 'alarms');
  await go(rob, AWAY);
});

await test('without xel_jobs running: the alarm and our own mark on the police\'s map, as before', async () => {
  const SHOP7 = [0, 2100, 10];
  await go(ann, SHOP7);
  const mark = ann.events.length;
  ann.say('/place add robbery corner7 Back shop');
  const id = Number((await ann.told(/^place \d+:/, mark)).match(/^place (\d+):/)[1]);
  await go(ann, [0, -900, 10]);
  await s.run('stop xel_jobs', /xel_jobs/);
  await sleep(500);
  try {
    await go(rob, SHOP7);
    await hold(rob, PISTOL);
    const from = rob.events.length, copFrom = cop.events.length;
    await start(rob, id);
    await rob.told(/Hold-up: Back shop/, from);
    await cop.told(/^Alarm: hold-up at Back shop\.$/, copFrom);
    await cop.next('xel_robbery:alerts', a => Object.values(a[0] ?? {}).some(x => x.label === 'Hold-up'), 3000, copFrom);
    await go(rob, AWAY);
    await rob.told(/over for you/, from, 4000);
  } finally {
    await s.run('start xel_jobs', /xel_jobs/);
  }
});

// The platform's server tells the game's own robberies itself (`shop_robbery`): the start goes the
// way of the game's signal, each thing taken is paid once in dirty money, and from then on the players' own cash claims
// aren't paid (nothing twice). Only a server built with it can pass: skipped on one without (the pinned build, until it is
// released). Last of the game's own robberies, since it ends those claims for the rest of the run.
const shopRobbery = readFileSync(process.env.SERVER_PROGRAM).includes('shop_robbery');
if (!shopRobbery) console.log('skip  the game\'s own robbery, as the platform\'s server tells it (this server has no shop_robbery)');
// As it comes (`native.money` off, left so by the made-up robberies above): the start and the alarm stay, the things
// taken are worth nothing, since that there is a shop at all is only their game's word.
if (shopRobbery) await test('as the platform\'s server tells it, with native.money off: the alarm, and nothing paid', async () => {
  const SHOP9 = [0, 2700, 10];
  await go(ann, SHOP9);
  const mark = ann.events.length;
  ann.say('/place add robbery corner9 Last shop');
  await ann.told(/^place \d+:/, mark);
  await go(ann, [0, -900, 10]);
  await go(rob, SHOP9);
  await hold(rob, PISTOL);
  await sleep(2100);
  const before = bills(rob) + dirty(rob);
  const from = rob.events.length, copFrom = cop.events.length;
  rob.emit('sixm:robbery', 'start', SHOP9[0] + 2, SHOP9[1], SHOP9[2], 5);
  await rob.told(/Hold-up: Last shop/, from);
  await cop.told(/Alarm: hold-up at Last shop/, copFrom);
  rob.emit('sixm:robbery', 'loot', [['b1', SHOP9[0] + 3, SHOP9[1], SHOP9[2], 3], ['b2', SHOP9[0] + 1, SHOP9[1] + 1, SHOP9[2], 2]]);
  await sleep(1500);
  same(bills(rob) + dirty(rob), before, 'money');
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
  appendFileSync(s.dir + '/resources/xel_robbery/config.luau', '\nConfig.native.money = true\nConfig.native.pay = "dirty"\n'); // for the next one, paid as it comes
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
});

if (shopRobbery) await test('the game\'s own robbery, as the platform\'s server tells it: dispatch, notes and a register paid once each in dirty money', async () => {
  const SHOP8 = [0, 2400, 10];
  await go(ann, SHOP8);
  const mark = ann.events.length;
  ann.say('/place add robbery corner8 Late shop');
  await ann.told(/^place \d+:/, mark);
  await go(ann, [0, -900, 10]);
  await go(rob, SHOP8);
  await hold(rob, PISTOL);
  await sleep(2100);
  const before = dirty(rob), noBills = bills(rob);
  const from = rob.events.length, copFrom = cop.events.length;
  // What the robber's game tells the server, and the server checks: the shop where they threaten the clerk, then what they took.
  rob.emit('sixm:robbery', 'start', SHOP8[0] + 2, SHOP8[1], SHOP8[2], 5);
  await rob.told(/Hold-up: Late shop/, from);
  await cop.told(/Alarm: hold-up at Late shop/, copFrom);
  const notes = ['a1', SHOP8[0] + 3, SHOP8[1], SHOP8[2], 3];
  const till = ['a2', SHOP8[0] + 1, SHOP8[1] + 1, SHOP8[2], 2];
  const far = ['a1', SHOP8[0] + 3, SHOP8[1] + 200, SHOP8[2], 3];
  rob.emit('sixm:robbery', 'loot', [notes, till, far]);
  await until('the notes and the register', () => dirty(rob) === before + 350);
  rob.emit('sixm:robbery', 'loot', [notes]); // said again: not news, not paid
  rob.emit('xel_robbery:took', 400, SHOP8[0] + 1, SHOP8[1], SHOP8[2]); // the game's cash, claimed too: the server pays now
  await sleep(900);
  same(dirty(rob), before + 350, 'dirty money');
  same(bills(rob), noBills, 'bills');
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

// The notes in the drawers of the game's banks are marked, and those of its shops aren't: by where it is.
if (shopRobbery) await test('the game\'s own robbery of one of the city\'s banks: marked bills, where a shop\'s is dirty money', async () => {
  const BANK = [...readFileSync(new URL('../resources/xel_robbery/shops.luau', import.meta.url), 'utf8').split('Banks = {')[1].match(/\{ (-?\d+), (-?\d+) \}/).slice(1).map(Number), 10];
  appendFileSync(s.dir + '/resources/xel_robbery/config.luau', '\nConfig.native.anywhere = true\n');
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  await go(rob, BANK);
  await hold(rob, PISTOL);
  await sleep(2100);
  const before = bills(rob), noDirty = dirty(rob), from = rob.events.length;
  rob.emit('sixm:robbery', 'start', ...BANK, 5);
  await rob.told(/Hold-up: /, from);
  rob.emit('sixm:robbery', 'loot', [['a1', BANK[0] + 1, BANK[1], BANK[2], 3]]);
  await until('the notes', () => bills(rob) === before + 300);
  same(dirty(rob), noDirty, 'dirty money');
  await go(rob, AWAY);
  await rob.told(/over for you/, from, 4000);
});

// Jewels, in the pockets: with `native.money` off, since the server itself knows where the city's jewellers are.
if (shopRobbery) await test('the game\'s own robbery of one of the city\'s jewellers: jewels in the pockets, once each and up to the most', async () => {
  const shops = readFileSync(new URL('../resources/xel_robbery/shops.luau', import.meta.url), 'utf8');
  const all = shops.split('Jewellers = {')[1].match(/\{ (-?\d+), (-?\d+) \}/g).map(x => [...x.match(/-?\d+/g).map(Number), 10]);
  const jewels = () => count(rob, 'robbery_jewels');
  appendFileSync(s.dir + '/resources/xel_robbery/config.luau', `
Config.native.money, Config.native.tell, Config.native.maxThings, Config.native.elsewhere = false, true, 5, 0
Config.native.anywhere, Config.kinds.store.police = true, 0
Config.native.takes.jewellery.count = { 2, 2 }
Config.native.takes.b00c, Config.native.takes["0x00FF1CE"] = "money", false
`);
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  const rob_at = async at => {
    await go(rob, at); await hold(rob, PISTOL); await sleep(2100);
    const from = rob.events.length;
    // The platform lets one player have two shops, and a shop left empty is theirs for ten more seconds.
    for (let left = 7; ; left--) {
      rob.emit('sixm:robbery', 'start', ...at, 5);
      try { await rob.told(/Hold-up: /, from, 2000); return from; } catch (e) { if (!left) throw e; }
    }
  };
  const thing = (model, at, dx, done = 3) => [model, at[0] + dx, at[1], at[2], done];
  const take = async (...things) => { rob.emit('sixm:robbery', 'loot', things); await sleep(1300); };
  const leave = async from => { await go(rob, [rob.at?.[0] ?? 0, -900, 10]); await rob.told(/over for you/, from, 4000); };
  if (!count(rob, 'pistol')) await s.run(`giveitem ${rob.id} pistol 1`);
  let had = jewels();
  const money = dirty(rob) + bills(rob);
  let from = await rob_at(all[0]);
  const lines = s.lines.length;
  // As the game does it: a tray is two things, used then emptied; the till is emptied, its notes emptied then taken.
  const TRAY = 'a1d4316986f67948', HALF = '3c9505901757566a', NOTES = '4ac0c875d0ca22b7', TILL = '7b6fee9fca26241b';
  await take(thing(TRAY, all[0], 8, 1), thing(HALF, all[0], 8.2, 1), thing(TILL, all[0], 9, 2), thing(NOTES, all[0], 9.1, 2), thing(NOTES, all[0], 9.1));
  same(jewels() - had, 0, 'a tray only looked at, the till and its notes');
  await take(thing(TRAY, all[0], 8, 2), thing(HALF, all[0], 8.2, 2)); same(jewels() - had, 2, 'a tray emptied');
  await rob.told(/2 Jewels/, from); await s.line(/emptied a1d4316986f67948 at .*: robbery_jewels/, 2000, lines);
  await leave(from); had = jewels(); from = await rob_at(all[2]); all[0] = all[2];
  await take(thing('b1', all[0], 1, 2), thing('b1', all[0], 1), thing('b00c', all[0], 3), thing('ff1ce', all[0], 4));
  same(jewels() - had, 2, 'one thing, emptied then taken: notes and what is worth nothing give no jewels');
  await rob.told(/2 Jewels/, from);
  await s.line(/emptied b1 at .*: robbery_jewels/, 2000, lines);
  await take(thing('b1', all[0], 1)); same(jewels() - had, 2, 'said again');
  await take(thing('b3', all[0], 5), thing('b4', all[0], 6)); same(jewels() - had, 5, 'the most one robbery gives');
  await take(thing('b5', all[0], 7)); same(jewels() - had, 5, 'over the most');
  await rob.told(/all you can use/, from);
  same(dirty(rob) + bills(rob), money, 'money, with native.money off');
  await leave(from);
  // Another shop of the city: what is taken there is no jewels.
  had = jewels();
  const other = [...shops.split('Banks = {')[0].match(/\{ (-?\d+), (-?\d+) \}/g).at(-1).match(/-?\d+/g).map(Number), 10];
  from = await rob_at(other); await take(thing('b1', other, 1, 2), thing('b2', other, 2)); same(jewels(), had, 'in another shop'); await leave(from);
  // Nobody robs there as far as we know: nothing.
  await go(rob, all[5]); await take(thing('b1', all[5], 1)); same(jewels(), had, 'without a robbery');
  // Full pockets: what fits, and they are told.
  from = await rob_at(all[9]);
  for (const [item, most] of [['robbery_goldbar', 32], ['robbery_jewels', 16]]) for (let n = most; n >= 1; n /= 2) await s.run(`giveitem ${rob.id} ${item} ${n}`);
  await s.run(`removeitem ${rob.id} robbery_jewels 1`);
  await sleep(400); had = jewels();
  await take(thing('b1', all[9], 1)); same(jewels(), had + 1, 'room for one'); await rob.told(/pockets are full: 1 Jewels left/, from);
  await s.run(`clearinventory ${rob.id}`); await leave(from);
  await s.run(`giveitem ${rob.id} robbery_jewels 2`);
});

await test('a fence buys the jewels and the marked bills for dirty money', async () => {
  await go(rob, FENCE);
  const jewels = count(rob, 'robbery_jewels'), notes = bills(rob), before = dirty(rob);
  rob.ui = {};
  rob.emit('xel:place:use', fence);
  await rob.fill({});
  await until('sold', () => count(rob, 'robbery_jewels') === 0);
  await until('sold the bills', () => bills(rob) === 0);
  await until('paid', () => dirty(rob) === before + jewels * 180 + notes);
});

// Last: with the bag a robbery takes by default. What is in it, as the page shows it.
const room = async p => {
  const from = p.events.length;
  p.emit('xel:inv:open');
  await sleep(500);
  const sum = side => Object.values(side?.items ?? {}).reduce((n, i) => (n[i.name] = (n[i.name] ?? 0) + i.count, n), {});
  const inside = sum(p.inventory?.other);
  p.emit('xel:inv:close');
  return inside;
};
await test('no bag, no robbery: they are told to buy one, and nothing taken there is paid', async () => {
  appendFileSync(s.dir + '/resources/xel_robbery/config.luau', '\nConfig.bag = true\nConfig.native.money = true\nConfig.native.anywhere = false\nConfig.native.pay = "item"\nConfig.native.max = 2000\nConfig.native.perHour = 0\n');
  await s.run('restart xel_robbery', /xel_robbery/);
  await sleep(2500);
  await go(ann, BAGSHOP);
  const mark = ann.events.length;
  ann.say('/place add robbery corner10 Bag shop');
  await ann.told(/^place \d+:/, mark);
  await go(ann, [0, -900, 10]);
  if (!cop.data.job.onDuty) { cop.say('/duty'); await until('on duty', () => cop.data.job.onDuty); }
  await go(rob, BAGSHOP);
  if (!count(rob, 'pistol')) await s.run(`giveitem ${rob.id} pistol 1`);
  await hold(rob, PISTOL);
  await sleep(2100);
  const before = bills(rob), from = rob.events.length, copFrom = cop.events.length;
  rob.emit('t_native', 'start', BAGSHOP[0] + 1, BAGSHOP[1], BAGSHOP[2]);
  await rob.told(/^You need a bag to rob a place\. Shops sell them\.$/, from);
  rob.emit('t_native', 'loot', BAGSHOP[0] + 1, BAGSHOP[1], BAGSHOP[2], 300);
  await sleep(800);
  same(bills(rob), before, 'bills');
  if (cop.notices(copFrom).some(t => /Alarm/.test(t))) throw new Error('the police were told');
});

await test('with a bag: what they take goes into it, then the pockets, and a fence buys from both', async () => {
  await s.run(`giveitem ${rob.id} duffelbag 1`, /duffelbag|Duffel/i);
  await sleep(1200); // one try a second; the refusal goes with the bag, no restart needed
  const before = bills(rob), from = rob.events.length;
  rob.emit('t_native', 'start', BAGSHOP[0] + 1, BAGSHOP[1], BAGSHOP[2]);
  await rob.told(/Hold-up: /, from);
  rob.emit('t_native', 'loot', BAGSHOP[0] + 1, BAGSHOP[1], BAGSHOP[2], 700);
  await rob.told(/700/, from);
  same(bills(rob), before + 700, 'bills counted, with those in the bag');
  same((await room(rob)).markedbills, 700, 'bills in the bag');
  await s.run(`giveitem ${rob.id} markedbills 40`);
  const dirtyBefore = dirty(rob);
  await go(rob, FENCE);
  rob.ui = {};
  rob.emit('xel:place:use', fence);
  await rob.fill({});
  await until('paid for both', () => dirty(rob) === dirtyBefore + before + 740);
  same(bills(rob), 0, 'bills left');
  same((await room(rob)).markedbills ?? 0, 0, 'bills left in the bag');
});

await test('a bag taken off them in the middle: nothing more is paid, and they are told once', async () => {
  await go(rob, BAGSHOP);
  const from = rob.events.length, dirtyBefore = dirty(rob);
  await s.run(`removeitem ${rob.id} duffelbag 1`);
  await until('no bag', () => count(rob, 'duffelbag') === 0);
  for (let i = 0; i < 2; i++) { rob.emit('t_native', 'loot', BAGSHOP[0] + 1, BAGSHOP[1], BAGSHOP[2], 100); await sleep(500); }
  same(bills(rob) + dirty(rob), dirtyBefore, 'money');
  same(rob.notices(from).filter(t => /need a bag/.test(t)).length, 1, 'said');
});

await test('nothing went wrong on the server', async () => {
  const bad = s.errors();
  if (bad.length) throw new Error(bad.join('\n'));
});

await s.remove();
finish();
