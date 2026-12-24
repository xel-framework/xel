/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// /putin and /takeout of xel_jobs: who may, where from, and games that don't do as asked.
// `node tests/seats.test.mjs [part of a name]`
import { execFileSync } from 'node:child_process';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { Server, test, finish, until, sleep, root, OWN_SEATS } from './harness.mjs';

const s = await new Server({
  ours: ['xel_core', 'xel_jobs'],
  config: 'Config.debug = true\nConfig.death.seconds = 60',
  files: {
    'xel_jobs/config.luau': t => OWN_SEATS + t + '\nConfig.seat.ms, Config.seat.seconds, Config.cuffs.ms, Config.reach = 300, 2, 300, 3\n',
    // A platform after build 196, that hangs one player on another: a stand-in that says what it was asked.
    'xel_jobs/escort.luau': t => 'attach_player = function(id, to, o) print(`t_attach {id} {to} {o.mode}`) return true end\n'
      + 'detach_player = function(id) print(`t_detach {id}`) return true end\n'
      + 'register_command("t_detached", function(_, w) emit("player_detached", tonumber(w[1]), tonumber(w[2]), w[3]) end)\n' + t,
    'xel_jobs/seats.luau': t => t + '\nregister_command("testcar", function(src) spawn_car(src, "3d45e1e69ec09232", { handoff = true, at = { player(src).pos.x, player(src).pos.y, player(src).pos.z } }) end)\nregister_command("cargone", function(src, words) remove_object(tonumber(words[1])) end)\n',
  },
}).start();
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const play = async (name, at) => {
  const p = await s.join(name, at);
  await p.hello();
  await p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
  // What its game does when asked: 'obey', 'no' with a reason, 'lie' or nothing.
  p.does = 'obey'; p.asked = [];
  const take = p.take.bind(p);
  p.take = e => {
    take(e);
    const put = e.name === 'xel_jobs:putIn';
    if (!put && e.name !== 'xel_jobs:takeOut') return;
    p.asked.push(e);
    if (p.does === 'obey') p.order(put ? { do: 'seat', object: e.args[2], seat: e.args[3][0], model: '3d45e1e69ec09232' } : { do: 'seat', object: 0 });
    else if (p.does !== 'nothing') p.emit('xel_jobs:seat', e.args[0], p.does);
  };
  return p;
};
const bar = async (p, from, ms = 350) => {
  const b = await p.next('xel:ui:progress', () => true, 4000, from);
  await sleep(ms);
  p.emit('xel:ui:result', b.args[0], true);
};
// Types a command, waits out the bar, and is told something.
const act = async (p, line, told) => {
  const from = p.events.length;
  p.say(line);
  await bar(p, from);
  return p.told(told, from).catch(e => { throw new Error(e.message + JSON.stringify(p.notices(from))); });
};
const refused = async (p, line, told) => {
  const from = p.events.length;
  p.say(line);
  await p.told(told, from).catch(e => { throw new Error(e.message + JSON.stringify(p.notices(from))); });
  if (p.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar all the same');
};

await s.line(/XEL .* ready/);
const cop = await play('cop', [0, 0, 10]), bob = await play('bob', [1, 0, 10]), doc = await play('doc', [0, 1, 10]);
let car;

await test('not without the job, on duty, and not on oneself', async () => {
  await refused(bob, `/putin ${cop.id}`, /isn't your job/);
  await s.run(`setjob ${cop.id} police 1`, /police/); await s.run(`setjob ${doc.id} ambulance 1`, /ambulance/);
  await refused(cop, `/takeout ${bob.id}`, /off duty/);
  cop.say('/duty'); doc.say('/duty');
  await until('duty', () => cop.data.job.onDuty && doc.data.job.onDuty);
  await refused(cop, `/putin ${cop.id}`, /Not on yourself/);
  await refused(cop, `/takeout ${bob.id}`, /isn't in a vehicle/);
});

await test('no vehicle here; one that nobody has sat in is found all the same', async () => {
  await refused(cop, `/putin ${bob.id}`, /No vehicle next to you/);
  cop.say('/testcar');
  car = await until('the car', () => [...cop.objects.values()].find(o => o.owner === cop.id));
  // The server knows where it is (object, build 196): past the vehicle, to the next check.
  await refused(cop, `/putin ${bob.id}`, /Bob Dale isn't in handcuffs/);
  cop.order({ do: 'seat', object: car.id, seat: -1, model: car.model });
  await sleep(1500);
  cop.order({ do: 'seat', object: 0 });
  await sleep(1200);
});

await test('the police need handcuffs on them', async () => {
  await refused(cop, `/putin ${bob.id}`, /isn't in handcuffs/);
  await s.run(`giveitem ${cop.id} handcuffs 1`, /handcuffs/i);
  await act(cop, `/cuff ${bob.id}`, /is in handcuffs/);
});

await test('in, and out again', async () => {
  const from = bob.events.length;
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  same(bob.asked.length, 1, 'asked'); same(bob.asked[0].args.slice(1), [2, car.id, [1, 2, 3, 0], false], 'what');
  await bob.told(/Cop Dale put you into/, from);
  await refused(cop, `/putin ${bob.id}`, /in a vehicle already/);
  const mark = cop.events.length;
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out of the vehicle/);
  // Their game is told who took them out, to stand a step from them.
  if (bob.asked.findLast(e => e.name === 'xel_jobs:takeOut')?.args[2] !== cop.id) throw new Error('not told the officer: ' + JSON.stringify(bob.asked.at(-1)?.args));
  await sleep(1300);
  if (cop.notices(mark).some(t => /got out/.test(t))) throw new Error('taken for an escape');
});

await test('too far from the vehicle, from the officer, and walking away during the bar', async () => {
  cop.move([5, 0, 10]); bob.move([8, 0, 10]); await sleep(200);
  await refused(cop, `/putin ${bob.id}`, /Bob Dale is too far from the vehicle/);
  bob.move([-5, 0, 10]); await sleep(200);
  await refused(cop, `/putin ${bob.id}`, /Bob Dale is too far from you/);
  cop.move([20, 0, 10]); bob.move([21, 0, 10]); await sleep(200);
  await refused(cop, `/putin ${bob.id}`, /No vehicle next to you/);
  cop.move([0, 0, 10]); bob.move([1, 0, 10]); await sleep(200);
  const from = cop.events.length, n = bob.asked.length;
  cop.say(`/putin ${bob.id}`);
  const b = await cop.next('xel:ui:progress', () => true, 4000, from);
  cop.move([50, 0, 10]);
  await sleep(350);
  cop.emit('xel:ui:result', b.args[0], true);
  await cop.told(/No vehicle next to you/, from);
  same(bob.asked.length, n, 'asked');
  cop.move([0, 0, 10]); await sleep(200);
});

await test('a game that can\'t, has no seat, lies or says nothing', async () => {
  bob.does = 'missing'; await act(cop, `/putin ${bob.id}`, /version of the multiplayer client can't/);
  bob.does = 'full'; await act(cop, `/putin ${bob.id}`, /No free seat/);
  bob.does = 'nothing'; await act(cop, `/putin ${bob.id}`, /couldn't get in/);
  // Somebody else's answer counts for nothing.
  const from = cop.events.length;
  cop.say(`/putin ${bob.id}`);
  await bar(cop, from);
  await until('bob to be asked', () => bob.asked.length >= 4 && bob.events.slice(-40).some(e => e.name === 'xel_jobs:putIn' && bob.asked.at(-1) === e));
  await sleep(200);
  for (let i = 0; i < 30; i++) doc.emit('xel_jobs:seat', i, 'full');
  await cop.told(/couldn't get in/, from);
  bob.does = 'obey';
});

await test('two at once', async () => {
  await s.run(`setjob ${bob.id} unemployed`, /unemployed/);
  const from = [cop.events.length, doc.events.length], n = bob.asked.length;
  cop.say(`/putin ${bob.id}`);
  await cop.next('xel:ui:progress', () => true, 4000, from[0]);
  doc.say(`/putin ${bob.id}`);
  await doc.told(/already doing that/, from[1]);
  await bar(cop, from[0]);
  await cop.told(/is in the vehicle/, from[0]);
  same(bob.asked.length, n + 1, 'asked');
});

await test('someone in handcuffs who gets out by himself: the officer hears of it', async () => {
  await sleep(1200);
  const from = cop.events.length;
  bob.order({ do: 'seat', object: 0 });
  await cop.told(/Bob Dale got out of the vehicle!/, from, 3000);
  await act(cop, `/uncuff ${bob.id}`, /is free/);
});

await test('the ambulance asks, and takes no for an answer', async () => {
  let from = doc.events.length;
  doc.say(`/putin ${bob.id}`);
  await until('the question', () => bob.ui.kind === 'dialog' && /Get into the vehicle/.test(bob.ui.def.title));
  bob.emit('xel:ui:result', bob.ui.id, false); bob.ui = {};
  await doc.told(/doesn't want to/, from);
  await sleep(5000);
  from = doc.events.length;
  doc.say(`/putin ${bob.id}`);
  await bob.fill({});
  await bar(doc, from);
  await doc.told(/Bob Dale is in the vehicle/, from);
  // Nobody pulls a free man out: not the police, and the ambulance asks again.
  await refused(cop, `/takeout ${bob.id}`, /isn't in handcuffs/);
  await sleep(5000);
  from = doc.events.length;
  doc.say(`/takeout ${bob.id}`);
  await bob.fill({});
  await bar(doc, from);
  await doc.told(/Bob Dale is out of the vehicle/, from);
});

await test('someone down isn\'t asked', async () => {
  bob.order({ do: 'died', weapon: '362c337e' });
  await until('bob down', () => bob.data.metadata.isDead);
  await sleep(400);
  bob.ui = {};
  await act(doc, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await act(doc, `/takeout ${bob.id}`, /Bob Dale is out of the vehicle/);
  if (bob.ui.kind) throw new Error('asked');
  await s.run(`revive ${bob.id}`);
  await until('bob up', () => !bob.data.metadata.isDead);
});

await test('not while it moves; from the wheel; not into one that is gone', async () => {
  await act(cop, `/cuff ${bob.id}`, /is in handcuffs/);
  cop.order({ do: 'seat', object: car.id, seat: -1, model: car.model });
  for (let i = 1; i <= 12; i++) { cop.move([i, 0, 10]); bob.move([i + 1, 0, 10]); await sleep(200); }
  await refused(cop, `/putin ${bob.id}`, /Stop the vehicle/);
  await sleep(2100);
  await act(cop, `/putin ${bob.id}`, /Bob Dale is in the vehicle/);
  await act(cop, `/takeout ${bob.id}`, /Bob Dale is out/);
  cop.order({ do: 'seat', object: 0 });
  await sleep(200);
  cop.say(`/cargone ${car.id}`);
  await until('it to be gone', () => !cop.objects.has(car.id));
  await refused(cop, `/putin ${bob.id}`, /No vehicle next to you/);
});

await test('gone in the middle of it', async () => {
  cop.say('/testcar');
  const next = await until('a car', () => [...cop.objects.values()].find(o => o.owner === cop.id && o.id !== car.id));
  cop.order({ do: 'seat', object: next.id, seat: -1, model: next.model });
  await sleep(1300);
  bob.does = 'nothing';
  const from = cop.events.length, n = bob.asked.length;
  cop.say(`/putin ${bob.id}`);
  await bar(cop, from);
  await until('bob to be asked', () => bob.asked.length > n);
  await bob.leave();
  await cop.told(/not here any more|couldn't get in/, from);
  await sleep(300);
});

await test('escort on a platform that attaches players: attached, let go, and let go by the platform', async () => {
  // Bob has left, and the cop drove off: on foot, with Eve.
  cop.order({ do: 'seat', object: 0 }); cop.move([0, 0, 10]); await sleep(300);
  const eve = await play('eve', [1, 0, 10]);
  await act(cop, `/cuff ${eve.id}`, /is in handcuffs/);
  let from = cop.events.length, mark = s.lines.length;
  cop.say(`/escort ${eve.id}`);
  await cop.told(/You lead Eve Dale/, from);
  await s.line(new RegExp(`t_attach ${eve.id} ${cop.id} escort`), 4000, mark);
  if (eve.events.slice(from).some(e => e.name === 'xel_jobs:escort')) throw new Error('its game asked to follow as well');
  cop.say(`/escort`);
  await cop.told(/You let go of Eve Dale/, from);
  await s.line(new RegExp(`t_detach ${eve.id}`), 4000, mark);
  // The platform lets go by itself (they were kept apart): the officer hears why.
  from = cop.events.length;
  cop.say(`/escort ${eve.id}`);
  await cop.told(/You lead Eve Dale/, from);
  await s.run(`t_detached ${eve.id} ${cop.id} apart`);
  await cop.told(/no longer lead Eve Dale: too far apart/, from);
  from = cop.events.length;
  cop.say(`/escort ${eve.id}`);
  await cop.told(/You lead Eve Dale/, from);
  await act(cop, `/uncuff ${eve.id}`, /is free/);
  await cop.told(/they are out of handcuffs/, from);
});

await test('rubbish from a player\'s game, and no script error', async () => {
  for (const junk of [null, -1, 1.5, 'x', {}, [], true]) doc.emit('xel_jobs:seat', junk, junk);
  await sleep(400);
  if (s.errors().length) throw new Error(s.errors().join('\n      '));
});

// The half in the player's game, with a stand-in for what it uses of the platform.
if (process.env.LUAU) await test('the game\'s half: a free seat, an old version, the way out in handcuffs, being led', async () => {
  const file = join(s.dir, 'seats_client.luau');
  writeFileSync(file, `
local clock, inside, sent, calls, handlers, listeners = 0, false, {}, {}, {}, {}
local works = true
function now() return clock end
local seated = {} -- where it says it sat, for the server's console
local asked = 0 -- the handcuff settings, asked of the server at each start
net = { on = function(n, f) handlers[n] = f end, emit = function(n, ...) if n == "xel_jobs:cuffsAsk" then asked += 1 return end table.insert(n == "xel_jobs:seated" and seated or sent, { ... }) end }
function set_interval() end
local answers = {}
XEL = { registerCallback = function(n, f) answers[n] = f end, on = function(n, f) local before = listeners[n] listeners[n] = function(...) if before then before(...) end f(...) end end, thread = function(f) f() end, wait = function(ms) clock += ms / 1000 end }
car = { health = function() return inside and {} or nil end }
input = { block = function(n, on) table.insert(calls, n .. tostring(on)) end }
seat = {
	put = function(object, n) table.insert(calls, "put" .. tostring(object) .. tostring(n)) if object and works then inside = true end return true end,
	leave = function() table.insert(calls, "leave") if not works then works = true return false, "ragdoll" end inside = false return true end,
}
local ticks = {}
function on(n, f) if n == "tick" then table.insert(ticks, f) end end
local function load_it()
${readFileSync(root + '/resources/xel_jobs/client.luau', 'utf8')}
end
local function is(wanted) local got = table.concat(calls, " ") assert(got == wanted, got) calls = {} end
load_it()
handlers["xel_jobs:putIn"](1, 12, 7, { 2, 0 })
is("put72 putnilnil") assert(inside and #sent == 0 and #seated == 1 and seated[1][1] == 1)
works = false
handlers["xel_jobs:takeOut"](2, 12)
is("putnilnil leave leave") assert(not inside and #sent == 0)
works = false
handlers["xel_jobs:putIn"](3, 12, 7, { 2, 0 })
is("put72 put70 put7nil putnilnil") assert(sent[1][1] == 3 and sent[1][2] == "not seated in time")
-- Every seat is known: none but those.
handlers["xel_jobs:putIn"](4, 12, 7, { 0 }, true)
is("put70 putnilnil") assert(table.remove(sent)[1] == 4)
assert(answers.seats(7) == nil, "a platform that can't tell")
seat.passengers = function(object) return object, 5 end
assert(answers.seats(1) == 1 and select("#", answers.seats(1)) == 1 and answers.seats("1") == nil)
XEL.player = { metadata = { cuffed = true } }
listeners.playerUpdated() listeners.playerUpdated()
XEL.player = nil
listeners.playerUnloaded()
-- Until the server says otherwise, the full hold: the way out first, then the game's fists, its actions on people...
local held, freed = {}, {}
for _, n in { "INPUT_VEH_EXIT", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY", "INPUT_MELEE_BLOCK", "INPUT_INTERACT_LOCKON",
	"INPUT_INTERACT_LOCKON_NEG", "INPUT_INTERACT_LOCKON_NEG_ALTERNATE", "INPUT_INTERACT_LOCKON_Y", "INPUT_INTERACT_LOCKON_A",
	"INPUT_INTERACT_LOCKON_POS", "INPUT_PICKUP", "INPUT_CONTEXT_A", "INPUT_SELECT_NEXT_WHEEL", "INPUT_COVER", "INPUT_SPRINT",
	"INPUT_INTERACT_LOCKON_VEH" } do
	table.insert(held, n .. "true") table.insert(freed, n .. "false")
end
is(table.concat(held, " ") .. " " .. table.concat(freed, " "))
assert(asked == 1, "settings asked " .. asked)
seat = nil
load_it()
handlers["xel_jobs:putIn"](5, 12, 7, { 1 }) assert(sent[2][2] == "missing")
-- Led on build 196: a step from the officer, by exact moves, never in a car; an old game says so.
seat = { put = function() return true end, leave = function() return true end }
local moves, faced = {}, nil
teleport = { to = function(x, y, z, _, o) table.insert(moves, { x, y, z, o and o.exact }) end, busy = function() return false end }
skin = { make = function() end }
ped = { face = function(h) faced = h return true end }
local spots = { [3] = { x = 0, y = 0, z = 10 }, [9] = { x = 5, y = 0, z = 10.5 } }
function me() return { id = 3 } end
function player(id) return spots[id] and { id = id, pos = spots[id] } end
ticks = {}
load_it()
local function tick() clock += 0.2 for _, f in ticks do f() end end
XEL.player = { metadata = { cuffed = true } }
handlers["xel_jobs:escort"](10, 9)
assert(sent[#sent][1] == 10 and sent[#sent][2] == "ok", "answered")
tick()
assert(#moves == 1 and moves[1][1] == 4 and moves[1][2] == 0 and moves[1][3] == 10.5 and moves[1][4] == true, "a step from him")
assert(faced == 270, "facing him: " .. tostring(faced))
spots[3] = { x = 4, y = 0, z = 10.5 } tick() assert(#moves == 1, "close enough")
spots[9] = { x = 9, y = 0, z = 10 } inside = true tick() assert(#moves == 1, "in a car") inside = false
tick() assert(#moves == 2 and moves[2][1] == 8, "after him")
spots[9] = { x = 40, y = 0, z = 10 } tick() assert(#moves == 2, "far off: the server lets go")
spots[9] = { x = 9, y = 0, z = 10 }
XEL.player = { metadata = {} } listeners.playerUpdated() tick() assert(#moves == 2, "uncuffed")
XEL.player = { metadata = { cuffed = true } }
handlers["xel_jobs:escort"](11, 9) handlers["xel_jobs:escort"](0, nil) tick() assert(#moves == 2, "let go")
-- Taken out by the officer (9), standing 5 m off on the far side of the car: set down a step from him, facing him.
handlers["xel_jobs:escort"](0, nil)
moves, faced, inside, works = {}, nil, true, true
seat = { put = function() return true end, leave = function() inside = false return true end }
spots[3], spots[9] = { x = 0, y = 5, z = 10 }, { x = 0, y = 0, z = 10 }
handlers["xel_jobs:takeOut"](13, 12, 9)
assert(#moves == 1 and moves[1][1] == 0 and moves[1][2] == 1 and moves[1][4] == true, "beside the officer: " .. #moves)
assert(faced == 180, "facing him: " .. tostring(faced))
-- Already within a step: left where they are. No officer said (an older server): nowhere.
inside = true spots[3] = { x = 0, y = 1, z = 10 } handlers["xel_jobs:takeOut"](14, 12, 9) assert(#moves == 1, "moved, though close")
inside = true spots[3] = { x = 0, y = 5, z = 10 } handlers["xel_jobs:takeOut"](15, 12) assert(#moves == 1, "moved, with no officer")
skin = nil
load_it()
handlers["xel_jobs:escort"](12, 9) assert(sent[#sent][1] == 12 and sent[#sent][2] == "missing", "old game")
print("fine")
`);
  const out = execFileSync(process.env.LUAU, [file], { encoding: 'utf8' });
  if (!/^fine/m.test(out)) throw new Error(out);
});
await s.remove();
finish();
