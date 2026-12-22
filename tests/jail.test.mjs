/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_jail: who may send whom, staying in, the time that counts, and getting out.
// `node tests/jail.test.mjs [part of a name]`
import { Server, test, finish, until, sleep } from './harness.mjs';

const MINUTE = 6; // seconds, here
const s = await new Server({
  ours: ['xel_core', 'xel_jail'],
  config: 'Config.debug = true',
  files: {
    'xel_jail/config.luau': t => t + '\nConfig.pause = 0\n',
    // What is in their hands, which the test player can't say: `t_hand`.
    'xel_jail/server.luau': t => t.replace('local record = player', `local hands = {}
local function record(id) local p = player(id) if p and hands[id] then p = table.clone(p) p.weapon = hands[id] end return p end`).replaceAll('* 60', `* ${MINUTE}`).replaceAll('/ 60', `/ ${MINUTE}`).replace('local SAVE = 15', 'local SAVE = 2').replace('local AGAIN = 5', 'local AGAIN = 1') + `
XEL.registerCommand("t_cuff", { args = { { name = "p", type = "player" } } }, function(_, a) print("t_cuff", a.p:setMeta("cuffed", true)) end)
XEL.registerCommand("t_duty", { args = { { name = "p", type = "player" } } }, function(_, a) print("t_duty", a.p:setDuty(true)) end)
XEL.registerCommand("t_add", { args = { { name = "type", type = "string" }, { name = "x", type = "int" } } }, function(_, a)
	local p, why = XEL.addPlace({ type = a.type, name = a.type .. a.x, x = a.x, y = 0, z = 10 })
	print("t_add", p and p.id or why)
	jails_read()
end)
XEL.registerCommand("t_remove", { args = { { name = "id", type = "int" } } }, function(_, a) print("t_remove", XEL.removePlace(a.id)) jails_read() end)
function jails_read() read_places() end
register_command("t_hand", function(_, w) hands[tonumber(w[1])] = w[2] end)
register_command("t_zone", function(_, w) set_zone(tonumber(w[1]), tonumber(w[2])) end)
`,
  },
}).start();
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
// Goes where the server sends them, as a game does. Also for someone who comes back: they are a new player here.
function obeys(p) {
  const take = p.take.bind(p);
  p.take = e => { take(e); if (e.name === 'xel:body:teleport' && !p.stubborn) p.move([e.args[0].x, e.args[0].y, e.args[0].z]); };
  return p;
}
const play = async (name, at) => {
  const p = await s.join(name, at);
  await p.hello();
  await p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
  // Its game goes where it is told, unless the test says otherwise.
  obeys(p);
  return p;
};
const told = async (p, line, pattern) => { const from = p.events.length; p.say(line); await p.told(pattern, from); };
const sentence = p => p.data.metadata.xel_jail || null;
const cuff = async p => { await s.run(`t_cuff ${p.id}`, /t_cuff/); await until('handcuffs', () => p.data.metadata.cuffed); };
const JAIL = 1000, EXIT = 2000;

await s.line(/XEL .* ready/);
let cop = await play('cop', [0, 0, 10]), bob = await play('bob', [1, 0, 10]), ann = await play('ann', [2, 0, 10]);

await test('only the police, on duty, of a grade', async () => {
  await told(bob, `/jail ${cop.id} 1 x`, /isn't your job/);
  await s.run(`setjob ${cop.id} police 1`, /police/i);
  await told(cop, `/jail ${bob.id} 1 x`, /off duty/);
  await s.run(`setjob ${cop.id} police 0`, /police/i); await s.run(`t_duty ${cop.id}`, /t_duty/);
  await told(cop, `/jail ${bob.id} 1 x`, /grade doesn't allow/);
  await s.run(`setjob ${cop.id} police 1`, /police/i); await s.run(`t_duty ${cop.id}`, /t_duty/);
});

await test('what they type: minutes, a reason, someone in handcuffs and near', async () => {
  await told(cop, '/jail', /Like this/); await told(cop, '/jail 5', /Like this/); await told(cop, `/jail ${bob.id} 5`, /Like this/);
  for (const n of [0, -1, 61, 1.5, 'inf', 1e9]) await told(cop, `/jail ${bob.id} ${n} x`, /From 1 to 60|Like this/);
  await told(cop, `/jail ${bob.id} 1 ${'x'.repeat(61)}`, /too long/);
  await told(cop, `/jail 99 1 x`, /No single player/);
  await told(cop, `/jail ${cop.id} 1 x`, /Not yourself/);
  await told(cop, `/jail ${bob.id} 1 x`, /isn't in handcuffs/);
  await told(cop, '/jail 1 x', /Nobody in handcuffs/);
  await cuff(bob);
  bob.move([20, 0, 10]); await sleep(150);
  await told(cop, `/jail ${bob.id} 1 x`, /stand next to Bob Dale/);
  bob.move([1, 0, 10]); await sleep(150);
  same(sentence(bob), null, 'sentence');
});

await test('no jail on the map: the officer is told, and nothing happens', async () => {
  await told(cop, `/jail ${bob.id} 1 Theft`, /no jail on this server's map/);
  same([sentence(bob), bob.at[0], bob.data.metadata.cuffed], [null, 1, true], 'bob');
  await s.run(`t_add jail ${JAIL}`, /t_add\s+\d/);
});

await test('sent there without a name: the nearest in handcuffs. Handcuffs off, and once', async () => {
  const from = bob.events.length;
  cop.say('/jail 3 Broke a window'); cop.say(`/jail ${bob.id} 3 again`);
  await bob.told(/Cop Dale sent you to jail for 3 min: Broke a window/, from);
  await until('bob in jail', () => bob.at[0] === JAIL && !bob.data.metadata.cuffed);
  same([sentence(bob).reason, sentence(bob).by], ['Broke a window', 'Cop Dale'], 'sentence');
  await sleep(200);
  same(bob.notices(from).filter(t => /sent you to jail/.test(t)).length, 1, 'times');
  await told(bob, '/jailtime', /Jail: 3 min left\. Broke a window/);
  await told(cop, '/jailtime', /aren't in jail/);
  same(ann.at[0], 2, 'ann');
});

await test('walking away, or into another world: brought back; the time outside doesn\'t count', async () => {
  let from = bob.events.length;
  bob.move([JAIL + 39, 0, 10]); await sleep(1500);
  if (bob.notices(from).some(t => /can't leave/.test(t))) throw new Error('brought back from inside');
  bob.move([JAIL + 60, 0, 10]);
  await bob.told(/you can't leave/, from); await until('him back', () => bob.at[0] === JAIL);
  await s.run(`t_zone ${bob.id} 7`);
  from = bob.events.length;
  await bob.told(/you can't leave/, from);
  // A game that doesn't do it: nothing gained, and the police hear of it.
  await sleep(1500);
  bob.stubborn = true; bob.move([0, 500, 10]);
  from = cop.events.length;
  await sleep(1200);
  const before = sentence(bob).left;
  await cop.told(/Bob Dale is out of jail/, from, 9000);
  await sleep(2500);
  same(sentence(bob).left, before, 'left');
  bob.stubborn = false;
  await until('him back', () => bob.at[0] === JAIL);
});

await test('a weapon in hand is taken, hits with one don\'t count, and it stays in the pockets', async () => {
  await s.run(`giveitem ${bob.id} pistol 1`, /pistol/i);
  ann.move([JAIL + 3, 0, 10]); await sleep(200);
  const from = ann.events.length;
  bob.order({ do: 'hit', target: ann.id, weapon: '362c337e' });
  await sleep(300);
  if (ann.events.slice(from).some(e => e.event === 'impact')) throw new Error('it hit');
  bob.order({ do: 'hit', target: ann.id, weapon: '5595784f', kind: 'melee' });
  await until('a fist to land', () => ann.events.slice(from).some(e => e.event === 'impact'));
  const mark = bob.events.length;
  await s.run(`t_hand ${bob.id} 00000000362c337e`);
  const asked = await bob.next('weapons:remove', () => true, 4000, mark);
  same(asked.args[0], '362c337e', 'the weapon');
  await s.run(`t_hand ${bob.id} 5595784f`);
  same(bob.data.items.pistol, 1, 'pistols');
});

await test('down in jail: the time goes on; up in a hospital: back', async () => {
  const before = sentence(bob).left;
  bob.order({ do: 'died', weapon: '362c337e' });
  await until('bob down', () => bob.data.metadata.isDead);
  await until('time to pass', () => sentence(bob).left < before, 4000);
  await sleep(2500); // the core takes a move right after the fall for the game's own hospital
  bob.move([300, 0, 10]);
  await sleep(1500);
  same(bob.at[0], 300, 'moved while down');
  await s.run(`revive ${bob.id}`);
  await until('him back', () => bob.at[0] === JAIL);
});

await test('logging out stops the clock; restarts of the resource and of the core keep it', async () => {
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await sleep(1100);
  const from = bob.events.length;
  await bob.select();
  const left = sentence(bob).left;
  await bob.told(/Jail: \d min left/, from);
  bob.say('/logout');
  await until('the list', () => bob.characters && !bob.data);
  await sleep(3000);
  await bob.select();
  if (left - sentence(bob).left > 2) throw new Error(`${left}, then ${sentence(bob).left}`);
  const n = s.lines.length;
  await s.run('restart xel_jail'); await s.line(/xel_jail/, 8000, n); await sleep(500);
  await told(bob, '/jailtime', /Jail: \d min left/);
  if (left - sentence(bob).left > 5) throw new Error('lost by the restart: ' + sentence(bob).left);
  const m = s.lines.length;
  await s.run('restart xel_core');
  await s.line(/XEL .* ready/, 10000, m);
  for (const p of [bob, cop, ann]) { p.data = null; p.characters = null; p.emit('xel:hello:player', false); }
  await until('all back', () => bob.data && cop.data && ann.data);
  await told(bob, '/jailtime', /Jail: \d min left/);
});

await test('the end: to the way out, once, and the mark is gone', async () => {
  await s.run(`t_add jail_exit ${EXIT}`, /t_add\s+\d/);
  const from = bob.events.length;
  await bob.told(/You have served your time/, from, 20000);
  await until('him out', () => bob.at[0] === EXIT);
  await until('no sentence', () => sentence(bob) === null);
  await sleep(1500);
  same([bob.at[0], bob.notices(from).filter(t => /served your time/.test(t)).length], [EXIT, 1], 'bob');
});

const lock = async (p, length = 60) => {
  await s.run(`revive ${p.id}`);
  cop.move([0, 0, 10]); p.move([1, 0, 10]); await sleep(150);
  await cuff(p);
  await told(cop, `/jail ${p.id} ${length} Again`, /is in jail for/);
  await until('them in jail', () => p.at[0] === JAIL);
};

await test('let out: by the police of a grade and by staff, not by others', async () => {
  await lock(bob);
  await told(ann, `/unjail ${bob.id}`, /isn't your job/);
  await told(bob, `/unjail ${bob.id}`, /isn't your job/);
  await told(cop, `/unjail ${bob.id}`, /grade doesn't allow/);
  await told(cop, `/unjail ${ann.id}`, /grade doesn't allow/);
  await s.run(`setjob ${cop.id} police 2`, /police/i); await s.run(`t_duty ${cop.id}`, /t_duty/);
  await told(cop, `/unjail ${ann.id}`, /Ann Dale isn't in jail/);
  await told(cop, `/unjail ${bob.id}`, /Bob Dale is free/);
  await until('him out', () => bob.at[0] === EXIT && sentence(bob) === null);
  await lock(bob);
  await s.run(`setgroup ${ann.id} admin`, /admin/i);
  const from = bob.events.length;
  await told(ann, `/unjail ${bob.id}`, /Bob Dale is free/);
  await bob.told(/The staff let you out/, from);
  await lock(bob);
  await s.run(`unjail ${bob.id}`, /Bob Dale is free/);
});

await test('an officer in jail can\'t do police work there', async () => {
  await s.run(`setjob ${ann.id} police 4`, /police/i); await s.run(`t_duty ${ann.id}`, /t_duty/);
  ann.move([0, 1, 10]);
  await s.run(`setgroup ${ann.id} user`, /user/i);
  await lock(ann);
  await told(ann, `/unjail ${ann.id}`, /can't do that in your state/);
  await s.run(`unjail ${ann.id}`, /Ann Dale is free/);
});

await test('gone while they are being sent: the sentence waits for them', async () => {
  cop.move([0, 0, 10]); bob.move([1, 0, 10]); await sleep(150);
  await cuff(bob);
  cop.say(`/jail ${bob.id} 60 Run`);
  // Nobody logs out in handcuffs: he leaves the game, and comes back.
  await bob.leave();
  await sleep(1100);
  bob = obeys(await s.join('bob', [1, 0, 10]));
  await bob.hello();
  if (!bob.data) await bob.select(0);
  if (sentence(bob)) await until('him in jail', () => bob.at[0] === JAIL, 14000);
  else if (!bob.data.metadata.cuffed) throw new Error('neither in jail nor in handcuffs');
});

await test('all jails taken off the map: nobody is moved, and no script error', async () => {
  const { get, close } = await s.disk();
  const { id } = get(`SELECT id FROM xel_places WHERE type = 'jail'`);
  close();
  await s.run(`t_remove ${id}`, /t_remove/);
  const from = bob.events.length;
  bob.move([JAIL + 500, 0, 10]);
  await sleep(2500);
  if (bob.notices(from).some(t => /can't leave/.test(t))) throw new Error('brought back to nowhere');
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});
await s.remove();
finish();
