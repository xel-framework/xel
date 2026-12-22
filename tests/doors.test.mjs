/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_doors: a door locked by the staff and opened by a job, an item or a code; what a game shows; guesses, lies, a restart.
// `node tests/doors.test.mjs`
import { appendFileSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { Server, test, finish, until, sleep } from './harness.mjs';

const A = { id: '6812ab5a722ab8ad', x: 1, y: 0, z: 10 }, B = { id: '6812ab5a722ab8ae', x: 3, y: 0, z: 10 }, C = { id: '7000000000000001', x: 60, y: 0, z: 10 };
const PROBE = `
register_command("t_door", function(_, w)
	local ok, on_ = pcall(SixM.IsDoorLocked, w[1])
	print("t_door:", ok and tostring(on_) or "off")
end)
register_command("t_set", function(_, w)
	local ok, why = call("xel_doors", "setDoor", w[1], w[2] == "on")
	print("t_set:", tostring(ok), tostring(why), #call("xel_doors", "doors"))
end)
register_command("t_duty", function(_, w) XEL.thread(function() XEL.getPlayer(tonumber(w[1])):setDuty(w[2] ~= "off") print("t_duty: done") end) end)
on("xel_doors:changed", function(id, name, locked, source) print("t_changed:", id, name, locked, source) end)
`;
const SPY = `
do
	local real = SixM
	SixM = setmetatable({
		SetDoorOpen = real.SetDoorOpen and function(id, ratio) print("t_swing:", id, tostring(ratio)) return real.SetDoorOpen(id, ratio) end,
		SetDoorLocked = real.SetDoorLocked and function(id, on_) print("t_lock:", id, tostring(on_)) return real.SetDoorLocked(id, on_) end,
	}, { __index = real })
end
`;
const boot = async (empty = true) => {
  const s = new Server({ ours: ['xel_core', 'xel_doors'], config: 'Config.paycheck.minutes = 0' });
  if (empty) writeFileSync(join(s.dir, 'server.toml'), 'empty_world = true\n');
  // Before the rest of the script: what it asks the platform for, in order.
  const file = join(s.dir, 'resources/xel_doors/server.luau'); writeFileSync(file, SPY + readFileSync(file, 'utf8'));
  appendFileSync(file, PROBE);
  appendFileSync(join(s.dir, 'resources/xel_doors/config.luau'), '\nConfig.code.wait = 2\n');
  await s.start(); await s.line(/XEL .* ready/);
  s.locked = async d => (await s.run(`t_door ${d.id}`, /t_door:\s+(\w+)/))[1];
  s.play = async (name, at) => { const p = await s.join(name, at); await p.hello(); await p.create(name[0].toUpperCase() + name.slice(1), 'Dale'); return p; };
  return s;
};
const same = (a, b, what) => { if (String(a) !== String(b)) throw new Error(`${what}: ${a} instead of ${b}`); };
// What the platform's world.doors gives this player's game.
const sees = (p, ...doors) => { p.doors = doors; if (p.wired) return; p.wired = true; const take = p.take.bind(p); p.take = e => {
  take(e);
  if (e.name === 'xel_doors:look') p.emit('xel_doors:seen', e.args[0], p.doors);
  if (e.name === 'xel_doors:near') p.near = Object.values(e.args[0]);
}; };
const answer = (p, value) => { const id = p.ui.id; p.ui = {}; p.emit('xel:ui:result', id, value); };
const menu = p => until(p.name + "'s menu", () => p.ui.kind === 'menu' && p.ui.def, 4000);
const form = p => until(p.name + "'s form", () => p.ui.kind === 'dialog' && p.ui.def, 4000);
const pick = async (p, label) => {
  const m = await menu(p), i = Object.values(m.items).findIndex(x => label.test(x.label));
  if (i < 0) throw new Error(`no line ${label} in ${JSON.stringify(m.items).slice(0, 400)}`);
  answer(p, i + 1);
};
const fill = async (p, values) => { await form(p); answer(p, values); };
const prompt = p => (p.near ?? []).map(d => d.text).join('; ');
const press = async (p, id) => { await sleep(450); const from = p.events.length; p.emit('xel_doors:use', id); return from; };

let s = await boot(), ann = await s.play('ann', [0, 0, 10]), bob = await s.play('bob', [0, 1, 10]);
sees(ann, A, B, C); sees(bob, A, B);
await s.run(`setgroup ${ann.id} admin`, /admin/);

await test('/door: staff only', async () => {
  const from = bob.events.length; bob.say('/door'); await sleep(500);
  if (bob.events.slice(from).some(e => e.name === 'xel_doors:look')) throw new Error('looked');
});

await test('a new lock, both leaves: shut for everyone, nobody has a prompt', async () => {
  same(await s.locked(A), false, 'before');
  ann.say('/door');
  const f = await form(ann); same(Object.values(f.fields).map(x => x.name), 'name,both', 'asked');
  answer(ann, { name: 'Evidence', both: true });
  await until('locked', async () => await s.locked(A) === 'true'); same(await s.locked(B), true, 'its other leaf'); same(await s.locked(C), false, 'another door');
  same((await menu(ann)).title, 'Evidence', 'the menu'); await sleep(1200);
  same(prompt(bob), '', 'bob'); same(prompt(ann), '', 'ann');
  await press(bob, 1); await bob.told(/won't open/); same(await s.locked(A), true, 'pressed all the same');
});

await test('a job opens it: from the grade, on duty, and from here only', async () => {
  await pick(ann, /Add a job/); await fill(ann, { name: 'police', grade: 1 }); await menu(ann);
  await s.run(`setjob ${bob.id} police 1`); await until('hired', () => bob.data.job.name === 'police' && bob.data.job.grade.level === 1);
  await sleep(1200); same(prompt(bob), '', 'off duty');
  await s.run(`t_duty ${bob.id}`, /t_duty: done/);
  await until("bob's prompt", () => /^Unlock: Evidence; Unlock: Evidence$/.test(prompt(bob)), 4000);
  let from = await press(bob, 1); await bob.told(/Evidence: unlocked/, from); same(await s.locked(A), false, 'A'); same(await s.locked(B), false, 'B');
  await until('the other prompt', () => /^Lock: Evidence/.test(prompt(bob)), 3000);
  await press(bob, 1); await until('locked again', async () => await s.locked(A) === 'true');
  bob.move([12, 0, 10]); await sleep(300); await press(bob, 1); await sleep(300); same(await s.locked(A), true, 'from 9 m away');
  bob.move([0, 1, 10]);
  await s.run(`setjob ${bob.id} police 0`); await until('no prompt', () => prompt(bob) === '', 4000);
  await press(bob, 1); await sleep(300); same(await s.locked(A), true, 'below the grade');
  // Taken off the list, and put back.
  await s.run(`setjob ${bob.id} police 1`); await s.run(`t_duty ${bob.id}`, /t_duty: done/); await until('the prompt again', () => /^Unlock/.test(prompt(bob)), 4000);
  await pick(ann, /^Job: Police/); await until('no prompt', () => prompt(bob) === '', 4000);
  if (Object.values((await menu(ann)).items).some(x => /^Job/.test(x.label))) throw new Error('still in the menu');
  await s.run(`setjob ${bob.id} police 0`);
});

await test('an item is a key', async () => {
  await pick(ann, /The key/); await fill(ann, { value: 'nothing_like_it' }); await ann.told(/No item has that name/);
  await pick(ann, /The key/); await fill(ann, { value: 'repairkit' }); await menu(ann);
  await s.run(`giveitem ${bob.id} repairkit 1`, /repairkit/); await until("bob's prompt", () => /^Unlock/.test(prompt(bob)), 4000);
  await press(bob, 1); await until('open', async () => await s.locked(A) === 'false');
  await s.run(`removeitem ${bob.id} repairkit 1`); await until('no prompt', () => prompt(bob) === '', 4000);
  await press(bob, 1); await sleep(300); same(await s.locked(A), false, 'without the key');
  await pick(ann, /^Unlock it/); await menu(ann); same(await s.locked(A), false, 'what the line said'); // a menu older than bob's visit
  await pick(ann, /^Lock it/); await until('locked', async () => await s.locked(A) === 'true');
});

await test('a code: asked, wrong three times, a pause, right; remembered until it changes', async () => {
  await pick(ann, /^Code/); await fill(ann, { value: '12-34' }); await ann.told(/Letters and digits/);
  await pick(ann, /^Code/); await fill(ann, { value: '1234' }); await menu(ann);
  await until("bob's prompt", () => /^Type the code/.test(prompt(bob)), 4000);
  for (const guess of ['1', '12345', '4321']) { const from = await press(bob, 1); await fill(bob, { code: guess }); await bob.told(/Wrong code/, from); }
  let from = await press(bob, 1); await bob.told(/Too many wrong codes/, from); same(await s.locked(A), true, 'guessed');
  await sleep(2100); await press(bob, 1); await fill(bob, { code: '1234' }); await until('open', async () => await s.locked(A) === 'false');
  await press(bob, 1); await until('locked, not asked', async () => await s.locked(A) === 'true');
  await pick(ann, /^Code/); await fill(ann, { value: '9999' }); await menu(ann);
  await until('asked again', () => /^Type the code/.test(prompt(bob)), 4000);
  // Typed right, but from far away by then.
  await press(bob, 1); await form(bob); bob.move([40, 0, 10]); await sleep(300); await fill(bob, { code: '9999' }); await sleep(400);
  same(await s.locked(A), true, 'from far away'); bob.move([0, 1, 10]); await sleep(300);
});

await test('it locks itself after a while', async () => {
  await pick(ann, /Locks itself/); await fill(ann, { value: 2 }); await menu(ann);
  await until('known', () => /^Unlock/.test(prompt(bob)), 4000);
  await press(bob, 1); await until('open', async () => await s.locked(A) === 'false');
  await sleep(1000); same(await s.locked(A), false, 'too soon'); await until('locked by itself', async () => await s.locked(A) === 'true', 4000);
});

await test('down: no prompt, and nothing opens', async () => {
  bob.order({ do: 'died', weapon: '362c337e' }); await until('down', () => bob.data.metadata.isDead); await until('no prompt', () => prompt(bob) === '', 3000);
  await press(bob, 1); await bob.told(/can't do that/); same(await s.locked(A), true, 'opened');
  await s.run(`revive ${bob.id}`); await until('up', () => !bob.data.metadata.isDead);
});

await test('scripts: by name; what is said is right', async () => {
  const from = s.lines.length;
  same((await s.run('t_set Evidence off', /t_set:\s+(.*)$/))[1].trim().split(/\s+/), 'true,nil,1', 'open');
  await s.line(/t_changed:\s+1\s+Evidence\s+false/, 3000, from); same(await s.locked(B), false, 'B');
  same((await s.run('t_set Nowhere off', /t_set:\s+(.*)$/))[1].trim().split(/\s+/), 'nil,unknown,1', 'unknown');
});

await test('rubbish from a game: no door made of it', async () => {
  answer(ann, null); await sleep(400);
  for (const bad of [[{ ...A, id: 'zz' }], [{ ...C }], [{ id: C.id, x: 'a', y: 0, z: 0 }], [{ id: '0000000000000000', x: 0, y: 0, z: 10 }], [5, 'x'], { x: 1 }]) {
    ann.doors = bad; const from = ann.events.length; ann.say('/door'); await ann.told(/No door here/, from); await sleep(150);
  }
  ann.doors = false; let from = ann.events.length; ann.say('/door'); await ann.told(/can't tell doors/, from);
  for (const id of ['1', 99, null, {}, -1]) bob.emit('xel_doors:use', id);
  await sleep(300);
});

await test('a lock swings the leaves shut first, and gives them back when it goes', async () => {
  const asked = async (on, n) => {
    const from = s.lines.length, start = Date.now(); let last = 0;
    await s.run(`t_set Evidence ${on}`, /t_set/);
    const list = () => s.lines.slice(from).filter(l => /t_(swing|lock):/.test(l)).map(l => l.match(/t_(swing|lock):\s+\S*(\w)\s+(\S+)/).slice(1).join(' '));
    await until('asked of the platform', () => { if (list().length >= n) last ||= Date.now() - start; return last; }, 3000);
    return [list().join(', '), last];
  };
  const [shut, ms] = await asked('on', 4);
  same(shut, 'swing d 0, swing e 0, lock d true, lock e true', 'locked'); if (ms < 700) throw new Error(`locked after ${ms} ms: the door is still wide open`);
  const [open] = await asked('off', 4);
  same(open, 'lock d false, lock e false, swing d nil, swing e nil', 'unlocked');
  // Unlocked again before it was shut: it stays so.
  await s.run('t_set Evidence on', /t_set/); await s.run('t_set Evidence off', /t_set/); await sleep(1200); same(await s.locked(A), false, 'changed their mind');
});

await test('a restart: still there, still locked; taken off, the door is the game\'s again', async () => {
  await s.run('t_set Evidence on', /t_set/); await sleep(300); await s.crash(); await s.start(); await s.line(/XEL .* ready/);
  await until('locked again', async () => await s.locked(A) === 'true'); same(await s.locked(B), true, 'B');
  ann = await s.join('ann', [0, 0, 10]); sees(ann, B); await ann.hello(); if (!ann.data) await ann.select(0);
  ann.say('/doors'); await pick(ann, /Evidence/).catch(async () => { answer(ann, 1); }); 
  await until('the door', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Evidence', 4000);
  await pick(ann, /Take the lock off/); await fill(ann, {});
  await until('released', async () => await s.locked(A) === 'false'); same(await s.locked(B), false, 'B');
});

await test('no script error', async () => { if (s.errors().length) throw new Error(s.errors().join('\n')); });
await s.remove();

s = await boot(false);
await test('without empty_world: said, and nothing breaks', async () => {
  const cat = await s.play('cat', [0, 0, 10]); sees(cat, A); await s.run(`setgroup ${cat.id} admin`, /admin/);
  same(await s.locked(A), 'off', 'the platform'); cat.say('/door'); await cat.told(/empty_world/);
  if (s.errors().length) throw new Error(s.errors().join('\n'));
});
await s.remove();
finish();
