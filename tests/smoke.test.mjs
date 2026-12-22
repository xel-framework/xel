/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_smoke: the tobacconist, packs, lighting up, burning out, rolling weed by purity, the police's nose, passing it on,
// the munchies, going down; and games that lie about what was chosen.
// `node tests/smoke.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';
import { useItem } from './cars.mjs';

// Short bars, and a cigarette that burns down in 4 s.
const SETTINGS = `
Config.pause, Config.lightMs, Config.rollMs = 0.2, 300, 300
Config.smokes[1].seconds = 4
Config.smokes[5].hunger = 600 -- a joint: munchies from a few seconds of it
Config.smokes[5].heal, Config.smokes[5].armour = 330, 640 -- at 80 %: 4.4 health and 8.5 armour a second
`;
const s = await new Server({
  ours: ['xel_core', 'xel_smoke'],
  config: 'Config.debug = true\nConfig.start.money = { cash = 0, bank = 0, dirty = 0 }\nConfig.money.max = 100000',
  files: {
    'xel_smoke/config.luau': t => t + SETTINGS,
    // /duty is xel_jobs': a stand-in, so this test needs only the core.
    // The test player reports no armour: everyone is at 100 of 200 health and 10 armour, whatever they are told to set.
    'xel_smoke/server.luau': t => t.replace('local record = player ', () => `local record = function(id)
	local r = player(id)
	return r and setmetatable({ health = 100, max_health = 200, armour = 10 }, { __index = function(_, k) return r[k] end })
end `) + '\nregister_command("t_duty", function(_, w) XEL.thread(function() print("t_duty", XEL.getPlayer(tonumber(w[1])):setDuty(true)) end) end)\n'
      // What xel_grow's drying tables give: weed with its purity, and its mixer's effects.
      + 'register_command("t_pure", function(_, w) XEL.thread(function() print("t_pure", XEL.getPlayer(tonumber(w[1])):addItem(w[2], tonumber(w[4]) or 1, { purity = tonumber(w[3]), mix = w[5], effects = w[5] })) end) end)\n',
  },
}).start();
const SHOP = [0, 0, 10], NEAR = [4, 0, 10], AWAY = [300, 0, 10];
const go = async (p, at) => { p.move(at); await sleep(150); };
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const has = (p, item) => p.data.items[item] ?? 0;
const habit = p => p.data.metadata.xel_smoke?.habit ?? 0;
const play = async (name, at = SHOP) => {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
};
const shop = async p => {
  const place = await until(`${p.name} to know of a tobacconist`, () => p.places?.find(x => x.type === 'tobacconist'));
  await sleep(750);
  p.ui = {};
  p.emit('xel:place:use', place.id);
};
// The bar of `label` that came after `from`: filled, or stopped.
const bar = async (p, label, from, answer = true) => {
  const e = await p.next('xel:ui:progress', l => label.test(l[1].label), 5000, from);
  await sleep(answer ? e.args[1].ms + 60 : 50);
  p.emit('xel:ui:result', e.args[0], answer);
};
// Lights `item`: the bar, filled.
const light = async (p, item, answer = true) => {
  const from = p.events.length;
  await useItem(p, item);
  await bar(p, /^Lighting/, from, answer);
  return from;
};
const stacks = async (p, name) => {
  await sleep(300);
  p.inventory = null;
  p.emit('xel:inv:open');
  const inv = await until('the pockets', () => p.inventory);
  p.emit('xel:inv:close');
  p.inventory = null;
  return inv.player.items.filter(i => i.name === name);
};

await s.line(/XEL .* ready/);
const ann = await play('ann'), bob = await play('bob'), cop = await play('cop', NEAR);
await s.run(`setgroup ${ann.id} admin`, /group admin/);
{
  const from = ann.events.length;
  ann.say('/place add tobacconist corner');
  await ann.told(/^place \d+:/, from);
}
await s.run(`setjob ${cop.id} police 1`, /police/i);
await until('the job', () => cop.data.job.name === 'police');
await s.run(`t_duty ${cop.id}`, /t_duty true/);
await until('duty', () => cop.data.job.onDuty);

await test('no money, no cigars', async () => {
  const from = bob.events.length;
  await shop(bob);
  await bob.choose('^Cigar$');
  await bob.fill({ count: 1 });
  await bob.told(/don't have the money/, from);
  same(has(bob, 'cigar'), 0, 'cigar');
  await bob.shut(); // the menu comes back after each try
});

await test('a pack and a lighter, at our price', async () => {
  await s.run(`addmoney ${bob.id} cash 100`, /./);
  await until('his cash', () => bob.data.money.cash === 100);
  const from = bob.events.length;
  await shop(bob);
  await bob.choose('Pack of cigarettes');
  await bob.fill({ count: 1 });
  await bob.told(/bought 1 x Pack of cigarettes for \$12/, from);
  await bob.choose('Lighter');
  await bob.fill({ count: 1 });
  await bob.told(/bought 1 x Lighter for \$3/, from);
  await until('a pack, a lighter and $85', () => has(bob, 'cigarette_pack') === 1 && has(bob, 'lighter') === 1 && bob.data.money.cash === 85);
  await bob.shut();
});

await test('a count the form never allowed buys nothing', async () => {
  await shop(bob);
  await bob.choose('Blunt wrap');
  await bob.fill({ count: 500 });
  await sleep(600);
  same(has(bob, 'blunt_wrap'), 0, 'wraps');
  same(bob.data.money.cash, 85, 'cash');
  await bob.shut();
});

await test('walking away with the form open', async () => {
  const from = bob.events.length;
  await shop(bob);
  await bob.choose('Rolling papers');
  await until('the form', () => bob.ui.kind === 'dialog');
  await go(bob, AWAY);
  await bob.fill({ count: 1 });
  await bob.told(/walked away/, from);
  same(has(bob, 'rolling_papers'), 0, 'papers');
  await go(bob, SHOP);
});

await test('a pack opens into twenty', async () => {
  const from = bob.events.length;
  await useItem(bob, 'cigarette_pack');
  await bob.told(/open it: 20 x Cigarette/, from);
  await until('20 cigarettes, no pack', () => has(bob, 'cigarette') === 20 && has(bob, 'cigarette_pack') === 0);
});

await test('no lighter, no light', async () => {
  await s.run(`giveitem ${cop.id} cigarette 1`, /./);
  await until('his cigarette', () => has(cop, 'cigarette') === 1);
  const from = cop.events.length;
  await useItem(cop, 'cigarette');
  await cop.told(/something to light it/, from);
  await sleep(300);
  same(has(cop, 'cigarette'), 1, 'cigarette');
  if (cop.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar without a lighter');
});

await test('a bar stopped lights nothing', async () => {
  const from = await light(bob, 'cigarette', false);
  await bob.told(/put it away/, from);
  await sleep(300);
  same(has(bob, 'cigarette'), 20, 'cigarettes');
  same(habit(bob), 0, 'habit');
});

await test('lit, smoked down, and the habit', async () => {
  const from = await light(bob, 'cigarette');
  await bob.told(/A drag of smoke/, from);
  await until('19 cigarettes and a habit of 4', () => has(bob, 'cigarette') === 19 && habit(bob) === 4);
  await bob.next('xel_smoke:act', l => /stand@smoke@male_a/.test(l[0]) || /stand@smoke@\{sex\}_a/.test(l[0]), 3000, from);
  await bob.told(/Cigarette burnt out/, from, 8000);
  await bob.next('xel_smoke:act', l => l[0] === false, 3000, from);
});

await test('one at a time, and /putout', async () => {
  let from = await light(bob, 'cigarette');
  await bob.told(/A drag of smoke/, from);
  from = bob.events.length;
  await useItem(bob, 'cigarette');
  await bob.told(/already smoking/, from);
  same(has(bob, 'cigarette'), 18, 'cigarettes');
  bob.say('/putout');
  await bob.told(/put out the Cigarette/, from);
  from = bob.events.length;
  bob.say('/putout');
  await bob.told(/aren't smoking anything/, from);
});

await test('rolling a joint keeps the purity of the weed picked', async () => {
  await s.run(`t_pure ${bob.id} weed 80 3 giggly`, /t_pure true/);
  await s.run(`t_pure ${bob.id} weed 40 1`, /t_pure true/);
  await s.run(`giveitem ${bob.id} rolling_papers 3`, /./);
  await until('weed and papers', () => has(bob, 'weed') === 4 && has(bob, 'rolling_papers') === 3);
  const from = bob.events.length;
  await useItem(bob, 'rolling_papers');
  await bob.choose('80% pure');
  const form = await bob.fill({ count: 2 });
  same(form.def.fields[0].max, 3, 'the most the form allows');
  await bar(bob, /^Rolling/, from);
  await bob.told(/rolled 2 x Joint/, from);
  await until('2 joints, 2 weed, 1 paper', () => has(bob, 'joint') === 2 && has(bob, 'weed') === 2 && has(bob, 'rolling_papers') === 1);
  const joints = await stacks(bob, 'joint');
  same(joints.length, 1, 'stacks of joints');
  same(joints[0].metadata?.purity, 80, 'purity');
  const weed = await stacks(bob, 'weed');
  same(weed.map(w => `${w.metadata?.purity}:${w.count}`).sort().join(' '), '40:1 80:1', 'weed left');
});

await test('a count the roll form never allowed rolls nothing', async () => {
  await s.run(`t_pure ${bob.id} weed 40 2`, /t_pure true/);
  await s.run(`giveitem ${bob.id} rolling_papers 2`, /./);
  await until('weed and papers', () => has(bob, 'weed') === 4 && has(bob, 'rolling_papers') === 3);
  const from = bob.events.length;
  await useItem(bob, 'rolling_papers');
  await bob.choose('40% pure');
  await bob.fill({ count: 50 });
  await sleep(800);
  if (bob.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar for 50');
  same(has(bob, 'joint'), 2, 'joints');
  same(has(bob, 'weed'), 4, 'weed');
  same(has(bob, 'rolling_papers'), 3, 'papers');
});

const list = async (p, name) => (await stacks(p, name)).map(w => `${w.metadata?.purity}:${w.count}`).sort().join(' ');

await test('stacks swapped during the bar: neither rolled nor lit', async () => {
  await s.run(`t_pure ${ann.id} weed 95 2`, /t_pure true/);
  await s.run(`t_pure ${ann.id} weed 5 2`, /t_pure true/);
  await s.run(`giveitem ${ann.id} rolling_papers 2`, /./);
  await s.run(`giveitem ${ann.id} lighter 1`, /./);
  await s.run(`giveitem ${ann.id} pipe 1`, /./);
  await until('weed, papers, a lighter and a pipe', () => has(ann, 'weed') === 4 && has(ann, 'rolling_papers') === 2 && has(ann, 'lighter') === 1 && has(ann, 'pipe') === 1);
  for (const [tool, label] of [['rolling_papers', /^Rolling/], ['pipe', /^Lighting/]]) {
    const weed = await stacks(ann, 'weed');
    const good = weed.find(w => w.metadata.purity === 95), bad = weed.find(w => w.metadata.purity === 5);
    const from = ann.events.length;
    await useItem(ann, tool);
    await ann.choose('95% pure');
    if (tool === 'rolling_papers') await ann.fill({ count: 2 });
    const e = await ann.next('xel:ui:progress', l => label.test(l[1].label), 5000, from);
    ann.emit('xel:inv:move', 'player', good.slot, 'player', bad.slot, good.count);
    await sleep(e.args[1].ms + 60);
    ann.emit('xel:ui:result', e.args[0], true);
    await ann.told(/don't have that any more/, from);
    const now = await stacks(ann, 'weed');
    same(now.find(w => w.slot === good.slot)?.metadata.purity, 5, 'purity in the slot picked, after the swap');
    same(await list(ann, 'weed'), '5:2 95:2', `weed after the ${tool}`);
    same(has(ann, 'joint'), 0, 'joints');
    same(has(ann, 'rolling_papers'), 2, 'papers');
  }
});

await test('armour and health come as it burns, not when it is lit', async () => {
  await s.run(`t_pure ${cop.id} joint 80 1`, /t_pure true/);
  await s.run(`giveitem ${cop.id} lighter 1`, /./);
  await until('a joint and a lighter', () => has(cop, 'joint') === 1 && has(cop, 'lighter') === 1);
  const from = await light(cop, 'joint');
  await cop.told(/Mellow/, from);
  const plates = await cop.next('xel_smoke:armour', () => true, 4000, from);
  const health = await cop.next('xel_smoke:health', () => true, 4000, from);
  // One second of it at most, not the whole 50 it could reach.
  if (plates.args[0] <= 10 || plates.args[0] > 20) throw new Error('armour ' + plates.args[0]);
  if (health.args[0] <= 100 || health.args[0] > 106) throw new Error('health ' + health.args[0]);
  cop.say('/putout');
  await cop.told(/put out the Joint/, from);
  const after = cop.events.length;
  await sleep(1500);
  if (cop.events.slice(after).some(e => /^xel_smoke:(armour|health)$/.test(e.name))) throw new Error('still given once out');
});

await test("xel_grow's effects count: dreamy and drowsy", async () => {
  await s.run(`t_pure ${cop.id} joint 80 1 dreamy+drowsy`, /t_pure true/);
  await until('a joint', () => has(cop, 'joint') === 1);
  const from = await light(cop, 'joint');
  // 0.3 x 80 %, and 0.15 of dreamy; drowsy tires 1.3 times as fast.
  await cop.next('xel_smoke:fx', l => l[0] === 'MKU_drugtrip_intro' && Math.abs(l[1] - 0.39) < 0.001 && Math.abs(l[2] - 1.3) < 0.001, 3000, from);
  cop.say('/putout');
  await cop.told(/put out the Joint/, from);
});

await test('a joint: as strong as its weed, and the police on duty smell it', async () => {
  const heard = cop.events.length, annHeard = ann.events.length;
  const from = await light(bob, 'joint');
  await bob.told(/Mellow\. \(80% pure, giggly\)/, from);
  await cop.told(/smell weed/, heard);
  await bob.next('xel_smoke:fx', l => l[0] === 'MKU_drugtrip_intro' && Math.abs(l[1] - 0.24) < 0.001, 3000, from);
  await until('1 joint', () => has(bob, 'joint') === 1);
  if (ann.notices(annHeard).some(t => /smell weed/.test(t))) throw new Error('told someone off duty');
});

await test('passing it: asked first, and it burns on for them', async () => {
  // Ann stands closest; the cop, further.
  await go(ann, [1, 0, 10]);
  let from = bob.events.length, asked = ann.events.length;
  bob.say('/pass');
  let ask = await until('the question', () => ann.ui.kind === 'dialog' && ann.ui);
  if (!/Bob passes you a Joint/.test(ask.def.title)) throw new Error('asked: ' + ask.def.title);
  ann.ui = {};
  ann.emit('xel:ui:result', ask.id, false);
  await bob.told(/don't want it/, from);
  from = bob.events.length;
  await sleep(300);
  bob.say('/pass');
  ask = await until('the question again', () => ann.ui.kind === 'dialog' && ann.ui);
  await ann.fill({});
  await bob.told(/passed the Joint/, from);
  await ann.told(/took the Joint/, asked);
  await ann.next('xel_smoke:fx', l => l[0] === 'MKU_drugtrip_intro', 3000, asked);
  from = bob.events.length;
  bob.say('/putout');
  await bob.told(/aren't smoking anything/, from);
  await sleep(2000); // a few puffs of her own
  from = ann.events.length;
  ann.say('/putout');
  await ann.told(/put out the Joint/, from);
  await ann.told(/could eat something/, from);
  await go(ann, SHOP);
});

await test('nobody to pass it to', async () => {
  await go(bob, AWAY);
  await light(bob, 'cigarette');
  const from = bob.events.length;
  bob.say('/pass');
  await bob.told(/nobody to pass it to/, from);
  bob.say('/putout');
  await go(bob, SHOP);
});

await test('a pipe of weed, picked by purity', async () => {
  await s.run(`giveitem ${bob.id} pipe 1`, /./);
  await s.run(`giveitem ${bob.id} pipe_tobacco 1`, /./);
  await until('a pipe', () => has(bob, 'pipe') === 1 && has(bob, 'pipe_tobacco') === 1);
  const from = bob.events.length;
  await useItem(bob, 'pipe');
  await bob.choose('Bowl');
  await bob.choose('40% pure');
  await bar(bob, /^Lighting/, from);
  await bob.told(/Mellow\. \(40% pure\)/, from);
  await until('one 40 gone, the pipe kept', () => has(bob, 'weed') === 3 && has(bob, 'pipe') === 1);
  const weed = await stacks(bob, 'weed');
  same(weed.map(w => `${w.metadata?.purity}:${w.count}`).sort().join(' '), '40:2 80:1', 'weed left');
  bob.say('/putout');
});

await test('going down puts it out', async () => {
  const from = await light(bob, 'cigarette');
  await bob.told(/A drag of smoke/, from);
  bob.order({ do: 'died', weapon: '362c337e' }); // their game reports the death
  await until('bob down', () => bob.data.metadata.isDead);
  await bob.next('xel_smoke:act', l => l[0] === false, 3000, from);
  await s.run(`revive ${bob.id}`);
  await until('bob up', () => !bob.data.metadata.isDead);
  const after = bob.events.length;
  bob.say('/putout');
  await bob.told(/aren't smoking anything/, after);
});

await test('the habit lasts through leaving', async () => {
  const before = habit(bob);
  if (before < 12) throw new Error('habit ' + before);
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await sleep(1100);
  await bob.select();
  if (Math.abs(habit(bob) - before) > 0.5) throw new Error(`habit ${habit(bob)} after ${before}`);
});

for (const [when, first] of [['while high', '/putout'], ['while it burns', null]]) {
  await test(`leaving ${when}: the screen and the gesture don't follow to the next character`, async () => {
    await s.run(`t_pure ${cop.id} joint 80 1`, /t_pure true/);
    await until('a joint', () => has(cop, 'joint') === 1);
    let from = await light(cop, 'joint');
    await cop.told(/Mellow/, from);
    if (first) {
      cop.say(first);
      await cop.told(/put out the Joint/, from);
    }
    from = cop.events.length;
    cop.say('/logout');
    await until('the list', () => cop.characters && !cop.data);
    await cop.next('xel_smoke:fx', l => l[0] === false && l[2] === false, 3000, from);
    await cop.next('xel_smoke:act', l => l[0] === false, 3000, from);
    await sleep(1100);
    await cop.select();
    await sleep(1500);
    if (cop.events.slice(from).some(e => e.name === 'xel_smoke:fx' && e.args[0])) throw new Error('the screen changed again');
  });
}

await test('no errors', async () => {
  const errors = s.errors().filter(l => /xel_smoke/.test(l));
  if (errors.length) throw new Error(errors.join('\n'));
});

await s.stop();
finish();
