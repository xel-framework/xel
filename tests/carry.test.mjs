/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Carrying someone who is awake: who is asked, who isn't, how it ends, and what it never does.
// `node tests/carry.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, bar, own, out, sit, getOut } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_emotes', 'xel_carry'],
  config: 'Config.death.seconds = 60',
  settings: { xel_carry: t => t + '\nConfig.ms, Config.askSeconds, Config.pause, Config.askedPause = 300, 2, 0.2, 0.2\nConfig.shoulder = false\nConfig.hold.offset = { x = 0.3, y = 0.1, z = 0.6 }\n' },
  probe: `
go("t_onto", function(w) local to, mode = attached_to(tonumber(w[1])) return to and to .. " " .. mode or "nobody" end)
go("t_cuff", function(w) return (XEL.getPlayer(tonumber(w[1])):setMeta("cuffed", w[2] == "1" and "rope" or false)) end)
go("t_busy", function(w) return call("xel_carry", "busy", tonumber(w[1])) end)
`,
});
const same = (a, b, what) => { if (a !== b) throw new Error(`${what}: ${a} instead of ${b}`); };
const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), cat = await play(s, 'cat', [30, 0, 10]);
const onto = async p => (await s.run(`t_onto ${p.id}`, /t_onto: (.*)/))[1].trim();
const carried = (p, by) => until(by ? `${p.name} carried by ${by.name}` : `${p.name} let go`, async () => (await onto(p)) === (by ? `${by.id} carry` : 'nobody'), 4000);
const say = async (p, text) => { await sleep(600); const from = p.events.length; p.say(text); return from; };
const role = p => p.events.findLast(e => e.name === 'xel_carry:held')?.args[0] ?? false;
const cuff = async (p, on) => { await s.run(`t_cuff ${p.id} ${on ? 1 : 0}`, /t_cuff: true/); await until('the mark', () => (p.data.metadata.cuffed || false) === (on ? 'rope' : false)); };
// `ann` carries whoever stands next to her; `answer`: what they say when asked, null for nothing.
const ask = async (answer, by = ann, who = bob) => {
  who.ui = {}; await sleep(300);
  const from = await say(by, '/carry');
  const q = await until('the question', () => who.ui.kind === 'dialog' && who.ui);
  if (!/Let yourself be carried/.test(q.def.title) || !/Ann/.test(q.def.text)) throw new Error(JSON.stringify(q.def));
  if (answer !== null) who.emit('xel:ui:result', q.id, answer);
  return from;
};

await test('someone awake is asked: no, or no answer, and nothing happens', async () => {
  let from = await ask(false); await ann.told(/doesn't let you/, from);
  from = await ask(null); await ann.told(/doesn't let you/, from);
  same(await onto(bob), 'nobody', 'refused');
});

await test('yes: over the shoulder for every game, with the key told to both', async () => {
  const mine = bob.events.length, from = await ask({});
  await bar(ann, from); await carried(bob, ann);
  await ann.told(/You carry Bob .*\[X\]/, from); await bob.told(/Ann .* carries you\. \[X\]/, mine);
  const h = bob.events.findLast(e => e.name === 'xel_carry:held').args;
  same(h[0], 'carried', 'his game'); same(h[1], 'x', 'the key'); if (!h[2].dict || h[2].clip !== 'base') throw new Error('no pose');
  same(role(ann), 'carrier', 'her game');
  same((await s.run(`t_busy ${bob.id}`, /t_busy: (.*)/))[1].trim(), 'true', 'busy');
});

await test('carried: no gesture takes the place of the pose; somebody else can carry neither', async () => {
  let from = await say(bob, '/e handsup'); await bob.told(/Not now/, from);
  if (bob.events.slice(from).some(e => e.name === 'xel_emotes:play')) throw new Error('a gesture all the same');
  cat.move([0.5, 0.5, 10]); await sleep(300);
  from = await say(cat, `/carry ${bob.id}`); await cat.told(/held already/, from);
  from = await say(cat, `/carry ${ann.id}`); await cat.told(/held already/, from);
  from = await say(bob, `/carry ${cat.id}`); await bob.told(/in your state/, from);
  cat.emit('xel_carry:down'); await sleep(400); same(await onto(bob), `${ann.id} carry`, 'a third one ends nothing');
  cat.move([30, 0, 10]);
});

await test('who agreed gets down when they like; and who carries puts down, by key or command', async () => {
  let from = ann.events.length; bob.emit('xel_carry:down'); await carried(bob, null); await ann.told(/Bob .* gets down/, from);
  same(role(bob), false, 'his game'); same(role(ann), false, 'her game');
  from = await ask({}); await bar(ann, from); await carried(bob, ann);
  ann.emit('xel_carry:down'); await carried(bob, null);
  from = await ask({}); await bar(ann, from); await carried(bob, ann);
  await say(ann, '/carry'); await carried(bob, null);
});

await test('hands up: not asked, and down again when they like', async () => {
  await sleep(600); const mine = bob.events.length; bob.ui = {}; bob.say('/e handsup'); await bob.next('xel_emotes:play', () => true, 3000, mine);
  const from = await say(ann, '/carry'); await bar(ann, from); await carried(bob, ann);
  if (bob.ui.kind === 'dialog') throw new Error('asked');
  bob.emit('xel_emotes:ended'); bob.emit('xel_carry:down'); await carried(bob, null);
});

await test('hands down again while being picked up: not without being asked', async () => {
  await sleep(600); const mine = bob.events.length; bob.say('/e handsup'); await bob.next('xel_emotes:play', () => true, 3000, mine);
  const from = await say(ann, '/carry'); await ann.next('xel:ui:progress', () => true, 3000, from);
  bob.emit('xel_emotes:ended'); await bar(ann, from); await ann.told(/doesn't let you/, from); same(await onto(bob), 'nobody', 'carried');
});

await test('tied up: not asked, and can\'t get down by themselves', async () => {
  await cuff(bob, true); bob.ui = {};
  const from = await say(ann, '/carry'); await bar(ann, from); await carried(bob, ann);
  if (bob.ui.kind === 'dialog') throw new Error('asked');
  const mine = bob.events.length; bob.emit('xel_carry:down'); await bob.told(/can't get down/, mine);
  same(await onto(bob), `${ann.id} carry`, 'still there');
  await cuff(bob, false); await sleep(1000); bob.emit('xel_carry:down'); await carried(bob, null);
});

await test('it ends with whoever carries: tied up, or in a vehicle', async () => {
  let from = await ask({}); await bar(ann, from); await carried(bob, ann);
  await cuff(ann, true); await carried(bob, null); await ann.told(/no longer carry/, from);
  from = await say(ann, '/carry'); await ann.told(/in your state/, from); await cuff(ann, false);
  from = await ask({}); await bar(ann, from); await carried(bob, ann);
  const car = await own(s, ann); await out(s, ann, car); sit(ann, car);
  await carried(bob, null); await until('told', () => role(bob) === false && role(ann) === false);
  from = await say(ann, '/carry'); await ann.told(/Not in a vehicle/, from); getOut(ann); await sleep(300);
});

await test('someone down is for the game\'s own pick-up', async () => {
  bob.order({ do: 'died', weapon: '362c337e' }); await until('bob down', () => bob.data.metadata.isDead === true);
  const from = await say(ann, '/carry'); await ann.told(/is down: the game/, from); same(await onto(bob), 'nobody', 'carried');
  await s.run(`revive ${bob.id}`); await until('bob up', () => bob.data.metadata.isDead === false); bob.order({ do: 'respawned' }); await sleep(300);
});

await test('the resource restarted while somebody is carried: let go, and it can be done again', async () => {
  let from = await ask({}); await bar(ann, from); await carried(bob, ann);
  await s.change('xel_carry', t => t); await carried(bob, null);
  from = await ask({}); await bar(ann, from); await carried(bob, ann); bob.emit('xel_carry:down'); await carried(bob, null);
});

await test('the game\'s own carry forbidden on this server: carried the other way', async () => {
  await s.change('xel_carry', t => t + `
Config.shoulder = true
local real = attach_player
attach_player = function(id, to, o)
	if o.mode == "shoulder" then
		return false, "the game's own carry is forbidden here"
	end
	return real(id, to, o)
end
`);
  const mine = bob.events.length, from = await ask({}); await bar(ann, from); await carried(bob, ann);
  const h = bob.events.slice(mine).findLast(e => e.name === 'xel_carry:held').args;
  if (!h[2] || h[2].clip !== 'base') throw new Error('no pose');
  bob.emit('xel_carry:down'); await carried(bob, null);
});

await test('the game\'s own carry, where the platform has it: no pose of ours with it; elsewhere ours', async () => {
  await s.change('xel_carry', t => t.replace('return false, "the game\'s own carry is forbidden here"', 'local ok, why = real(id, to, o) print("t_mode: " .. tostring(ok) .. " " .. tostring(why)) return ok, why'));
  const mine = bob.events.length, from = await ask({}); await bar(ann, from);
  const how = await until('held', async () => { const w = await onto(bob); return w !== 'nobody' && w; }, 4000);
  const h = bob.events.slice(mine).findLast(e => e.name === 'xel_carry:held').args;
  if (how === `${ann.id} shoulder` ? h[2] : how !== `${ann.id} carry` || h[2].clip !== 'base') throw new Error(`${how} ${JSON.stringify(h)}`);
  bob.emit('xel_carry:down'); await carried(bob, null);
  await s.change('xel_carry', t => t + '\nConfig.shoulder = false\n');
});

await test('nobody near, oneself, gone before the end: nothing, and it can be done again', async () => {
  let from = await say(cat, '/carry'); await cat.told(/nobody close/, from);
  from = await say(ann, `/carry ${ann.id}`); await ann.told(/in your state/, from);
  from = await say(ann, `/carry ${cat.id}`); await ann.told(/isn't close/, from);
  from = await ask({}); await ann.next('xel:ui:progress', () => true, 3000, from); bob.move([12, 0, 10]); await bar(ann, from);
  await ann.told(/isn't close/, from); same(await onto(bob), 'nobody', 'from afar'); bob.move([1, 0, 10]);
  from = await ask({}); await bar(ann, from); await carried(bob, ann);
  await bob.leave(); await until('her game', () => role(ann) === false);
});

await test('no script error', async () => { if (s.errors().length) throw new Error(s.errors().join("\n      ")); });
await s.remove();
finish();
