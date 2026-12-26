/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The job menu (Config.keys.jobmenu) and the actions menu (Config.keys.actions): who gets them, which lines, who an action
// is done to, and the ways round it.
// `node tests/jobmenu.test.mjs [part of a name]`
import { test, finish, until, sleep, OWN_SEATS } from './harness.mjs';
import { boot, play, own, out, sit, getOut } from './cars.mjs';
import { readFileSync, writeFileSync } from 'node:fs';

const s = await boot({
  ours: ['xel_core', 'xel_jobs', 'xel_bills', 'xel_taxi'],
  settings: {
    // Handcuffs keep their default, 0: at once, without a bar.
    xel_jobs: t => OWN_SEATS + t + '\nConfig.search.ms, Config.rescue.ms, Config.treat.ms = 300, 300, 300\nConfig.search.pause = 0\n',
    xel_bills: t => t + '\nConfig.pause = 0\n',
  },
  // A line of a resource of someone else's, through the SDK as anyone would.
  probe: `
XEL.registerJobAction("t_wave", { label = "Wave", jobs = { "mechanic" }, target = true, reach = 5, order = 1 }, function(p, t)
	print("t_wave: " .. p.fullname .. " to " .. t.fullname)
end)
XEL.registerJobAction("t_bad", { jobs = { "mechanic" } }, function() print("t_bad ran") end)
-- Kinds the job menu shows in their place only, or never: the game's targeting.
XEL.registerAction("t_yard", { label = "Count the cars", jobs = { "mechanic" }, target = "zone", zone = { x = 500, y = 0, z = 10, radius = 5 }, reach = 2 }, function(p, t)
	print("t_yard: " .. p.fullname .. " in the " .. t.kind)
end)
XEL.registerAction("t_atm", { label = "Check the machine", jobs = { "mechanic" }, target = "model", model = "12A9C71EF5A236F6", reach = 2 }, function(p, t)
	print("t_atm: " .. p.fullname .. " at " .. t.model .. " " .. t.x)
end)
go("t_unatm", function() XEL.removeAction("t_atm") return "gone" end)
-- An action of everyone, put there and taken away by the test: the key does nothing for a job without lines otherwise.
go("t_all_on", function()
	XEL.registerAction("t_all", { label = "Wave to all", everyone = true, target = "player", reach = 5 }, function(p, t)
		print("t_all: " .. p.fullname .. " to " .. t.fullname)
	end)
	return "on"
end)
-- The outfit tab: its places are the parts items are worn as; the clothes come off by the action "fold".
XEL.registerItem("t_hat", { label = "Cap", wear = "hat" })
XEL.registerItem("t_set", { label = "Folded set", wear = "clothes" })
go("t_fold_on", function()
	XEL.registerAction("fold", { label = "Fold", everyone = true }, function(p) print("t_fold: " .. p.fullname) end)
	return "on"
end)
go("t_all_off", function() XEL.removeAction("t_all") return "off" end)
-- Who someone hangs on, as the platform says it.
go("t_onto", function(w) local to, mode = attached_to(tonumber(w[1])) return to and to .. " " .. mode or "nobody" end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
// The key, as the game sends it: nothing but its name.
const press = (p, key = 'xel:jobmenu') => { p.ui = {}; p.emit(key); };
// Pressed again after a while: the server takes one press in half a second.
const menu = async (p, title, key = 'xel:jobmenu') => {
  let at = 0;
  return (await until(`${p.name}'s ${key}`, () => {
    if (p.ui.kind === 'menu' && p.ui.def.title === title) return p.ui;
    if (!p.ui.kind && Date.now() - at > 700) { at = Date.now(); press(p, key); }
  })).def;
};
// The actions menu, everyone's: F5 unless the server changes it.
const actions = p => menu(p, 'Actions', 'xel:actions');
const labels = def => def.items.map(i => i.label);
const nothing = async (p, from) => {
  await sleep(700);
  if (p.ui.kind) throw new Error(`a menu all the same: ${p.ui.def?.title}`);
  if (p.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar all the same');
};
// Chooses a line of the job menu.
const pick = async (p, title, line) => { await menu(p, title); const from = p.events.length; await p.choose(line); return from; };
const bar = async (p, from, done = true) => {
  const b = await p.next('xel:ui:progress', () => true, 4000, from);
  await sleep(350);
  p.emit('xel:ui:result', b.args[0], done);
};
const duty = async (p, job, grade) => { await s.run(`setjob ${p.id} ${job} ${grade}`, new RegExp(job, 'i')); await s.run(`t_duty ${p.id}`, /t_duty/); await until('on duty', () => p.data.job.name === job && p.data.job.onDuty); };
const cuffed = p => p.data.metadata.cuffed === true;
const noBar = (p, from) => { if (p.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar for handcuffs'); };

const cop = await play(s, 'cop', [0, 0, 10]), bob = await play(s, 'bob', [1, 0, 10]), ann = await play(s, 'ann', [2, 0, 10]);
const doc = await play(s, 'doc', [100, 0, 10]), mia = await play(s, 'mia', [200, 0, 10]), tom = await play(s, 'tom', [300, 0, 10]);

await test('no job with lines: the key does nothing', async () => {
  const from = bob.events.length;
  press(bob);
  await nothing(bob, from);
  same(bob.notices(from), [], 'notices');
});

await test('no action of a script for everyone: the actions menu has the core\'s own, giving money', async () => {
  const from = bob.events.length;
  same(labels(await actions(bob)), ['Give money'], 'lines');
  await bob.shut();
  same(bob.notices(from), [], 'notices');
});

await test('off duty: told to go on duty, and no menu', async () => {
  await s.run(`setjob ${cop.id} police 0`, /police/i);
  const from = cop.events.length;
  press(cop);
  await cop.told(/Go on duty first/, from);
  await nothing(cop, from);
});

await test('on duty: the lines of the job and its grade, nobody else\'s', async () => {
  await duty(cop, 'police', 0);
  let def = await menu(cop, 'Police');
  same(labels(def), ['Handcuff', 'Remove handcuffs', 'Search', 'Fine', 'Escort', 'Stop escorting', 'Put into the vehicle', 'Take out of the vehicle'], 'grade 0');
  await cop.shut();
  await duty(cop, 'police', 2);
  def = await menu(cop, 'Police');
  if (!labels(def).includes('Licences')) throw new Error('no licences at grade 2');
  // Fine is the police's; bills by the police are written with /bill (xel_bills' menu = false).
  if (labels(def).includes('Give a bill')) throw new Error('a bill line for the police');
  if (labels(def).some(l => /Revive|Wave|Calls/.test(l))) throw new Error('lines of other jobs: ' + labels(def));
  await cop.shut();
});

await test('nobody close enough: told so, and nothing done', async () => {
  bob.move([20, 0, 10]); ann.move([25, 0, 10]); await sleep(200);
  const from = await pick(cop, 'Police', 'Handcuff');
  await cop.told(/Nobody is close enough/, from);
  await nothing(cop, from);
  bob.move([1, 0, 10]); ann.move([2, 0, 10]); await sleep(200);
});

await test('no handcuffs: the command\'s own refusal', async () => {
  const from = await pick(cop, 'Police', 'Handcuff');
  await cop.told(/You need: Handcuffs/, from);
  await nothing(cop, from);
  if (cuffed(bob)) throw new Error('cuffed without handcuffs');
});

await test('two near: the nearest is the one, whichever it is', async () => {
  await s.run(`giveitem ${cop.id} handcuffs 1`, /handcuffs/i);
  let from = await pick(cop, 'Police', 'Handcuff');
  await cop.told(/Bob Dale is in handcuffs/, from);
  await until('bob cuffed', () => cuffed(bob));
  noBar(cop, from);
  same(cuffed(ann), false, 'ann');
  // Ann comes nearer: she is the one now.
  ann.move([0.5, 0, 10]); bob.move([2, 0, 10]); await sleep(200);
  const hers = ann.events.length;
  from = await pick(cop, 'Police', 'Search');
  await ann.fill({}); // free: asked first
  await ann.told(/Cop Dale is searching you/, hers);
  await bar(cop, from, false);
  await cop.told(/Stopped/, from);
  if (bob.notices(from).some(t => /searching you/.test(t))) throw new Error('bob searched');
  ann.move([2, 0, 10]); bob.move([1, 0, 10]); await sleep(200);
});

await test('the one acted on walks away during the bar: refused, as the command does', async () => {
  const from = await pick(cop, 'Police', 'Search');
  const b = await cop.next('xel:ui:progress', () => true, 4000, from);
  bob.move([30, 0, 10]); ann.move([40, 0, 10]);
  await sleep(350);
  cop.emit('xel:ui:result', b.args[0], true);
  await cop.told(/You have to stand next to them/, from);
  if (cop.events.slice(from).some(e => e.name === 'xel:client:inventory' && e.args[0]?.open)) throw new Error('pockets opened');
  bob.move([1, 0, 10]); ann.move([2, 0, 10]); await sleep(200);
});

await test('the wrong job, a lie about who or what, and a job lost while the menu is open: nothing', async () => {
  // Someone without the job, sending more than the key.
  let from = bob.events.length;
  bob.ui = {}; bob.emit('xel:jobmenu', cop.id, 'xel_jobs', 'uncuff');
  await nothing(bob, from);
  // The event between resources, sent from a game: never heard.
  from = cop.events.length;
  ann.emit('xel:jobAction', cop.id, 'xel_jobs', 'uncuff', bob.id);
  await nothing(cop, from);
  same(cuffed(bob), true, 'bob');
  // Somebody else's answer, and answers that are no line.
  const ui = (await menu(cop, 'Police'), cop.ui);
  ann.emit('xel:ui:result', ui.id, 2);
  await sleep(400);
  same(cuffed(bob), true, 'answered by ann');
  cop.ui = {};
  cop.emit('xel:ui:result', ui.id, 'xel_jobs/uncuff');
  await nothing(cop, from);
  for (const wrong of [99, 0, -1, 1.5, { id: 2 }]) {
    const def = await menu(cop, 'Police');
    if (!def) throw new Error('no menu');
    const id = cop.ui.id; cop.ui = {};
    cop.emit('xel:ui:result', id, wrong);
    await nothing(cop, from);
  }
  same(cuffed(bob), true, 'bob after the lies');
  // Fired with the menu open.
  await menu(cop, 'Police');
  const id = cop.ui.id;
  await s.run(`setjob ${cop.id} unemployed`, /unemployed/i);
  await until('fired', () => cop.data.job.name === 'unemployed');
  cop.ui = {};
  cop.emit('xel:ui:result', id, 2);
  await nothing(cop, from);
  same(cuffed(bob), true, 'uncuffed by someone fired');
  await duty(cop, 'police', 2);
});

await test('the command and the line are one: /uncuff works as before', async () => {
  const from = cop.events.length;
  cop.say(`/uncuff ${bob.id}`);
  await until('bob free', () => !bob.data.metadata.cuffed);
  noBar(cop, from);
});

await test('licences from the menu: give, then take away', async () => {
  let from = await pick(cop, 'Police', 'Licences');
  await until('the licences', () => cop.ui.kind === 'menu' && cop.ui.def.subtitle === 'Bob Dale');
  const row = cop.ui.def.items.find(i => i.label === 'driving');
  same(row.right, 'Give', 'driving before');
  await cop.choose('driving');
  await cop.told(/Bob Dale now has a licence: driving/, from);
  from = await pick(cop, 'Police', 'Licences');
  await until('the licences', () => cop.ui.kind === 'menu' && cop.ui.def.subtitle === 'Bob Dale');
  same(cop.ui.def.items.find(i => i.label === 'driving').right, 'Take away', 'driving after');
  await cop.choose('driving');
  await cop.told(/Bob Dale no longer has a licence: driving/, from);
});

await test('/licence: staff to anybody and to themselves, whatever their job; the police to others only', async () => {
  let from = cop.events.length;
  cop.say(`/licence give ${cop.id} weapon`);
  await cop.told(/yourself/i, from);
  if (cop.data.metadata.licences?.weapon) throw new Error('a licence of their own making');
  from = ann.events.length;
  ann.say(`/licence give ${bob.id} weapon`);
  await ann.told(/./, from);
  if (bob.data.metadata.licences?.weapon) throw new Error('a licence from anybody');
  const group = ann.data.group;
  await s.run(`setgroup ${ann.id} admin`, /admin/i);
  ann.say('/licence give me weapon');
  await until('her licence', () => ann.data.metadata.licences?.weapon);
  ann.say('/licence remove me weapon');
  await until('none', () => !ann.data.metadata.licences?.weapon);
  ann.say(`/licence give ${bob.id} weapon`);
  await until('his licence', () => bob.data.metadata.licences?.weapon);
  ann.say(`/licence remove ${bob.id} weapon`);
  await until('none', () => !bob.data.metadata.licences?.weapon);
  await s.run(`setgroup ${ann.id} ${group ?? 'user'}`, /./);
});

await test('ambulance: revive the nearest who is down, treat the nearest', async () => {
  for (const p of [bob, ann]) p.move([100, 1 + p.at[0], 10]);
  await duty(doc, 'ambulance', 0);
  await s.run(`giveitem ${doc.id} medkit 2`, /medkit/i);
  const def = await menu(doc, 'Ambulance');
  same(labels(def), ['Revive', 'Treat wounds', 'Put into the vehicle', 'Take out of the vehicle', 'Give a bill'], 'lines');
  await doc.shut();
  let from = await pick(doc, 'Ambulance', 'Revive');
  await doc.told(/Nobody is down next to you/, from);
  ann.order({ do: 'died', weapon: '362c337e' });
  await until('ann down', () => ann.data.metadata.isDead);
  from = await pick(doc, 'Ambulance', 'Revive');
  await bar(doc, from);
  await doc.told(/Ann Dale is back on their feet/, from);
  await until('ann up', () => !ann.data.metadata.isDead);
  from = await pick(doc, 'Ambulance', 'Treat wounds');
  await bar(doc, from);
  await doc.told(/Bob Dale feels better/, from);
});

await test('another resource\'s line, and a bill for the nearest without choosing anyone', async () => {
  for (const p of [bob, ann]) p.move([200, 1 + (p === ann ? 2 : 0), 10]);
  await sleep(200);
  await duty(mia, 'mechanic', 1);
  const def = await menu(mia, 'Mechanic');
  same(labels(def), ['Wave', 'Give a bill'], 'lines');
  await mia.choose('Wave');
  await s.line(/t_wave: Mia Dale to Bob Dale/);
  await pick(mia, 'Mechanic', 'Give a bill');
  const form = await until('the form', () => mia.ui.kind === 'dialog' && mia.ui);
  same(form.def.fields.map(f => f.name), ['amount', 'what'], 'fields');
  bob.ui = {};
  await mia.fill({ amount: 250, what: 'Tyres' });
  await until('the bill', () => bob.ui.kind === 'menu' && /^Bill: /.test(bob.ui.def.title));
  await bob.choose('Refuse');
});

await test('taxi: the calls, from the menu', async () => {
  await duty(tom, 'taxi', 0);
  const def = await menu(tom, 'Taxi');
  same(labels(def), ['Calls and fares', 'Give a bill'], 'lines');
  await tom.choose('Calls and fares');
  await until('the calls', () => tom.ui.kind === 'menu' && tom.ui.def.title === 'Fares');
  await tom.shut();
});

// A pick of the game's targeting, as a newer game would send it.
const aim = (p, id, what) => { p.emit('xel:target', id, what); return sleep(300); };
await test('everyone: in the actions menu for every character, on duty or not, and never in the job menu', async () => {
  await s.run('t_all_on', /on/);
  // Bob has no job: the actions menu, titled Actions (no job's name), with the one line. The nearest player, within 5 m, is Mia.
  let def = await actions(bob);
  same(def.title, 'Actions', 'title');
  same(def.subtitle ?? null, null, 'subtitle');
  same(labels(def), ['Give money', 'Wave to all'], 'lines of a character without a job');
  await bob.choose('Wave to all');
  await s.line(/t_all: Bob Dale to Mia Dale/);
  // His job menu stays shut: an action of everyone is not a job's.
  let from = bob.events.length;
  press(bob);
  await nothing(bob, from);
  // Ann has a job and is off duty: the actions menu has the line of everyone; her job menu tells her to go on duty.
  await s.run(`setjob ${ann.id} police 0`, /police/i);
  await until('ann a cop', () => ann.data.job.name === 'police');
  same(ann.data.job.onDuty, false, 'ann on duty');
  same(labels(await actions(ann)), ['Give money', 'Wave to all'], 'lines off duty');
  await ann.shut();
  from = ann.events.length;
  press(ann);
  await ann.told(/Go on duty first/, from);
  await nothing(ann, from);
  // On duty, a job's lines are in the job menu only, and everyone's in the actions menu only.
  def = await menu(mia, 'Mechanic');
  if (!labels(def).includes('Wave')) throw new Error('no line of the job: ' + labels(def));
  if (labels(def).includes('Wave to all')) throw new Error('a line of everyone in the job menu');
  await mia.shut();
  same(labels(await actions(mia)), ['Give money', 'Wave to all'], 'the actions menu of a mechanic');
  await mia.shut();
  // The game's targeting: the list says it is everyone's, and a pick is done off duty; the police's own is still refused.
  const sent = ann.events.filter(e => e.name === 'xel:client:actions').at(-1);
  same(sent?.args[0].find(a => a.id === 'zz_probe/t_all')?.everyone, true, 'sent as everyone');
  const ran = s.lines.filter(l => /t_all: Ann/.test(l)).length;
  await aim(ann, 'zz_probe/t_all', { kind: 'player', player: bob.id, x: 200, y: 1, z: 10 });
  await s.line(/t_all: Ann Dale to Bob Dale/);
  same(s.lines.filter(l => /t_all: Ann/.test(l)).length, ran + 1, 'ran once');
  from = ann.events.length;
  await aim(ann, 'xel_jobs/cuff', { kind: 'player', player: bob.id, x: 200, y: 1, z: 10 });
  await nothing(ann, from);
  same(cuffed(bob), false, 'cuffed by an officer off duty');
  // Taken away: only the core's own is left.
  await s.run('t_all_off', /off/);
  await s.run(`setjob ${ann.id} unemployed`, /unemployed/i);
  await until('ann without a job', () => ann.data.job.name === 'unemployed');
  same(labels(await actions(bob)), ['Give money'], 'lines once it is gone');
  await bob.shut();
});

// The game's targeting (Config.interaction = "native", the default): their game says which action on what; the server
// asks everything again. Build 196 has no targeting, so the picks are sent as a newer game would send them.
await test('native: their game is given the actions, the self ones left out', async () => {
  const sent = cop.events.filter(e => e.name === 'xel:client:actions').at(-1);
  if (!sent) throw new Error('no list of actions');
  const ids = sent.args[0].map(a => a.id);
  for (const id of ['xel_jobs/cuff', 'xel_jobs/treat', 'xel_jobs/rescue', 'xel_bills/bill', 'xel_core/givecash', 'zz_probe/t_wave', 'zz_probe/t_atm']) if (!ids.includes(id)) throw new Error(`${id} missing: ${ids}`);
  for (const id of ['xel_taxi/fares', 'zz_probe/t_bad']) if (ids.includes(id)) throw new Error(`${id} sent`);
  same(sent.args[0].find(a => a.id === 'xel_jobs/cuff').kind, 'player', 'kind of handcuffs');
});

await test('native: a pick on the one looked at runs the same function; too far, lies and the wrong job do nothing', async () => {
  cop.move([0, 0, 10]); bob.move([1, 0, 10]); ann.move([40, 0, 10]); await sleep(300);
  let from = cop.events.length;
  await aim(cop, 'xel_jobs/cuff', { kind: 'player', player: bob.id, x: 1, y: 0, z: 10 });
  await cop.told(/Bob Dale is in handcuffs/, from);
  await until('bob cuffed', () => cuffed(bob));
  // Ann stands 40 m away, whatever their game says of where she is.
  from = cop.events.length;
  await aim(cop, 'xel_jobs/cuff', { kind: 'player', player: ann.id, x: 1, y: 0, z: 10 });
  await cop.told(/Too far away/, from);
  // Nobody of that number, themselves, the wrong kind, an action of no one, a self action: nothing.
  for (const [id, what] of [
    ['xel_jobs/cuff', { kind: 'player', player: 999 }], ['xel_jobs/cuff', { kind: 'player', player: cop.id }],
    ['xel_jobs/cuff', { kind: 'car', car: 5, player: bob.id }], ['xel_jobs/nothing', { kind: 'player', player: bob.id }],
    ['xel_taxi/fares', { kind: 'self' }], ['xel_jobs/cuff', 'bob'],
  ]) await aim(cop, id, what);
  await nothing(cop, from);
  same(cuffed(ann), false, 'ann');
  // Someone without the job, and a taxi driver: never the police's handcuffs.
  from = bob.events.length;
  await aim(ann, 'xel_jobs/uncuff', { kind: 'player', player: bob.id });
  await aim(tom, 'xel_jobs/uncuff', { kind: 'player', player: bob.id });
  await sleep(300);
  same(cuffed(bob), true, 'uncuffed by the wrong job');
  // The licences need grade 2: the cop has it; a grade lost is a line lost.
  await s.run(`setjob ${cop.id} police 0`, /police/i);
  await until('grade 0', () => cop.data.job.grade.level === 0);
  from = cop.events.length;
  await aim(cop, 'xel_jobs/licence', { kind: 'player', player: bob.id });
  await nothing(cop, from);
  await duty(cop, 'police', 2);
  from = cop.events.length;
  await aim(cop, 'xel_jobs/uncuff', { kind: 'player', player: bob.id });
  await until('bob free', () => !cuffed(bob));
});

await test('native: a zone where they stand, an object where their game says, and an action taken away', async () => {
  mia.move([200, 0, 10]); await sleep(300);
  let from = mia.events.length;
  // Not in the zone: refused, and the job menu leaves it out.
  await aim(mia, 'zz_probe/t_yard', { kind: 'zone', x: 500, y: 0, z: 10 });
  await mia.told(/Too far away/, from);
  if (labels(await menu(mia, 'Mechanic')).includes('Count the cars')) throw new Error('a zone far away in the menu');
  await mia.shut();
  mia.move([503, 0, 10]); await sleep(300);
  await aim(mia, 'zz_probe/t_yard', { kind: 'zone' });
  await s.line(/t_yard: Mia Dale in the zone/);
  same(labels(await menu(mia, 'Mechanic')), ['Wave', 'Give a bill', 'Count the cars'], 'in the zone');
  from = s.lines.length;
  await mia.choose('Count the cars');
  await s.line(/t_yard: Mia Dale in the zone/, 8000, from);
  // An object: the model must be the action's, and the place their game gives next to them.
  from = mia.events.length;
  await aim(mia, 'zz_probe/t_atm', { kind: 'model', model: 'ffff', x: 504, y: 0, z: 10 });
  await aim(mia, 'zz_probe/t_atm', { kind: 'model', model: '12a9c71ef5a236f6', x: 530, y: 0, z: 10 });
  await mia.told(/Too far away/, from);
  if (s.lines.some(l => /t_atm:/.test(l))) throw new Error('ran on a lie');
  await aim(mia, 'zz_probe/t_atm', { kind: 'model', model: '12a9c71ef5a236f6', x: 504, y: 0, z: 10 });
  await s.line(/t_atm: Mia Dale at 12a9c71ef5a236f6 504/);
  // Taken away: gone from their game's list, and a pick does nothing.
  from = mia.events.length;
  await s.run('t_unatm', /gone/);
  const list = await mia.next('xel:client:actions', () => true, 4000, from);
  if (list.args[0].some(a => a.id === 'zz_probe/t_atm')) throw new Error('still sent');
  const ran = s.lines.filter(l => /t_atm:/.test(l)).length;
  await aim(mia, 'zz_probe/t_atm', { kind: 'model', model: '12a9c71ef5a236f6', x: 504, y: 0, z: 10 });
  await sleep(300);
  same(s.lines.filter(l => /t_atm:/.test(l)).length, ran, 'ran once removed');
});

// A bar waited out to its end, as the vehicle's takes longer.
const full = async (p, from) => {
  const b = await p.next('xel:ui:progress', () => true, 4000, from);
  await sleep(b.args[1].ms + 60);
  p.emit('xel:ui:result', b.args[0], true);
};
// What bob's game does when xel_jobs asks it to take a seat or leave it: as it is told.
const obey = p => {
  p.asked = [];
  const take = p.take.bind(p);
  p.take = e => {
    take(e);
    // Led without attach_player (the old way, below): its game answers, and follows whom the server names.
    if (e.name === 'xel_jobs:escort') {
      p.led = typeof e.args[1] === 'number' ? e.args[1] : null;
      if (p.led !== null) p.emit('xel_jobs:escorting', e.args[0], p.escortAnswer ?? 'ok');
      if (p.escortAnswer === 'missing') p.led = null;
      return;
    }
    const put = e.name === 'xel_jobs:putIn';
    if (!put && e.name !== 'xel_jobs:takeOut') return;
    p.asked.push(e);
    p.order(put ? { do: 'seat', object: e.args[2], seat: e.args[3][0], model: '3d45e1e69ec09232' } : { do: 'seat', object: 0 });
  };
};

// Who leads bob: `who`, or nobody (null). The platform says it, who hangs one player on another for every game (attach_player);
// without that (`oldWay`), it is whom his own game was told to follow.
let oldWay = false;
const leads = who => until(who ? `bob to follow ${who.name}` : 'bob let go', async () => {
  if (oldWay) return bob.led === (who ? who.id : null);
  return (await s.run(`t_onto ${bob.id}`, /t_onto: (.*)/))[1].trim() === (who ? `${who.id} escort` : 'nobody');
});

await test('F6 into the vehicle: the nearest in handcuffs, not the nearest; from beside it and from the wheel', async () => {
  cop.move([0, 0, 10]); bob.move([1.5, 0, 10]); ann.move([40, 0, 10]); doc.move([100, 0, 10]); await sleep(200);
  obey(bob);
  let from = await pick(cop, 'Police', 'Put into the vehicle');
  await cop.told(/Nobody in handcuffs or down next to you/, from);
  from = await pick(cop, 'Police', 'Handcuff');
  await until('bob cuffed', () => cuffed(bob));
  // Ann, free, stands nearer than bob: before, the line took her ("isn't in handcuffs").
  ann.move([0.5, 0, 10]); await sleep(300);
  from = await pick(cop, 'Police', 'Put into the vehicle');
  await cop.told(/No vehicle next to you/, from);
  // A car nobody has sat in: the server finds it by where its game says it is (build 196).
  const car = await own(s, cop);
  await out(s, cop, car);
  await sleep(1200);
  // Led to it: the lead lets go without a word when they are put in.
  from = cop.events.length;
  cop.say(`/escort ${bob.id}`);
  await cop.told(/You lead Bob Dale/, from);
  await leads(cop);
  from = await pick(cop, 'Police', 'Put into the vehicle');
  await full(cop, from);
  await cop.told(/Bob Dale is in the vehicle/, from);
  same(bob.asked.at(-1).args[2], car.object, 'the car');
  await leads(null);
  if (cop.notices(from).some(t => /no longer lead/.test(t))) throw new Error('told of a lost lead');
  if (cop.notices(from).some(t => /Ann Dale/.test(t))) throw new Error('ann was the one');
  from = await pick(cop, 'Police', 'Take out of the vehicle');
  await full(cop, from);
  await cop.told(/Bob Dale is out of the vehicle/, from);
  // From the wheel.
  sit(cop, car); await sleep(1300);
  from = await pick(cop, 'Police', 'Put into the vehicle');
  await full(cop, from);
  await cop.told(/Bob Dale is in the vehicle/, from);
  from = await pick(cop, 'Police', 'Take out of the vehicle');
  await full(cop, from);
  await cop.told(/Bob Dale is out of the vehicle/, from);
  from = await pick(cop, 'Police', 'Take out of the vehicle');
  await cop.told(/Nobody in a vehicle next to you/, from);
  getOut(cop); await sleep(1300);
  // Too far from the vehicle, the one in handcuffs.
  ann.move([40, 0, 10]); bob.move([7, 0, 10]); cop.move([5.5, 0, 10]); await sleep(300);
  from = await pick(cop, 'Police', 'Put into the vehicle');
  await cop.told(/Bob Dale is too far from the vehicle/, from);
  bob.move([1, 0, 10]); cop.move([0, 0, 10]); await sleep(300);
  cop.say(`/uncuff ${bob.id}`);
  await until('bob free', () => !cuffed(bob));
});

const escorting = async () => {
  cop.move([0, 0, 10]); bob.move([1.5, 0, 10]); ann.move([0.8, 0, 10]); await sleep(300);
  let from = await pick(cop, 'Police', 'Escort');
  await cop.told(/Nobody in handcuffs next to you/, from);
  cop.say(`/cuff ${bob.id}`);
  await until('bob cuffed', () => cuffed(bob));
  // Ann, free, stands nearer: bob is the one.
  const mark = bob.events.length;
  from = await pick(cop, 'Police', 'Escort');
  await cop.told(/You lead Bob Dale/, from);
  await leads(cop);
  await bob.told(/Cop Dale leads you/, mark);
  // They walk together: it goes on.
  ann.move([40, 0, 10]); cop.move([4, 0, 10]); bob.move([3, 0, 10]); await sleep(1200);
  if (cop.notices(from).some(t => /no longer lead/.test(t))) throw new Error('let go while walking together');
  from = await pick(cop, 'Police', 'Escort');
  await cop.told(/already leading Bob Dale/, from);
  // Let go from the menu, and once more with nobody.
  from = await pick(cop, 'Police', 'Stop escorting');
  await cop.told(/You let go of Bob Dale/, from);
  await leads(null);
  from = await pick(cop, 'Police', 'Stop escorting');
  await cop.told(/You aren't leading anyone/, from);
  // Too far apart: the officer drove or ran off.
  from = cop.events.length;
  cop.say(`/escort ${bob.id}`);
  await cop.told(/You lead Bob Dale/, from);
  await leads(cop);
  cop.move([30, 0, 10]); await sleep(200);
  await cop.told(/no longer lead Bob Dale: too far apart/, from);
  await leads(null);
  // Out of handcuffs: over.
  cop.move([4, 0, 10]); await sleep(300);
  from = cop.events.length;
  cop.say(`/escort ${bob.id}`);
  await cop.told(/You lead Bob Dale/, from);
  await leads(cop);
  cop.say(`/uncuff ${bob.id}`);
  await cop.told(/no longer lead Bob Dale: they are out of handcuffs/, from).catch(e => { throw new Error(e.message + JSON.stringify(cop.notices(from))); });
  await leads(null);
  // Nobody else may: not someone without the job, nor a free person.
  from = ann.events.length;
  ann.move([5, 0, 10]); await sleep(300);
  ann.say(`/escort ${bob.id}`);
  await ann.told(/isn't your job/, from);
  from = cop.events.length;
  cop.say(`/escort ${bob.id}`);
  await cop.told(/Bob Dale isn't in handcuffs/, from);
  ann.move([40, 0, 10]);
};

await test('F6 escort: the one in handcuffs hangs on the officer; it ends when let go, apart, out of handcuffs', async () => {
  bob.led = undefined;
  await escorting();
  same(bob.led, undefined, 'his own game told to follow as well');
});

await test('native escort and put in: the one looked at, whoever stands nearest; the same refusals', async () => {
  cop.move([0, 0, 10]); bob.move([1.5, 0, 10]); ann.move([0.8, 0, 10]); await sleep(300);
  cop.say(`/cuff ${bob.id}`);
  await until('bob cuffed', () => cuffed(bob));
  // Ann, free and nearer, looked at: refused as /escort refuses her.
  let from = cop.events.length;
  await aim(cop, 'xel_jobs/escort', { kind: 'player', player: ann.id });
  await cop.told(/Ann Dale isn't in handcuffs/, from);
  await aim(cop, 'xel_jobs/escort', { kind: 'player', player: bob.id });
  await cop.told(/You lead Bob Dale/, from);
  await leads(cop);
  from = await pick(cop, 'Police', 'Stop escorting');
  await cop.told(/You let go of Bob Dale/, from);
  await leads(null);
  // Put in, on ann, free: the command's own refusal, and her game is never asked to sit.
  from = ann.events.length;
  await aim(cop, 'xel_jobs/putin', { kind: 'player', player: ann.id });
  await sleep(600);
  if (ann.events.slice(from).some(e => e.name === 'xel_jobs:putIn')) throw new Error('ann put in');
  ann.move([40, 0, 10]);
  cop.say(`/uncuff ${bob.id}`);
  await until('bob free', () => !cuffed(bob));
});

// Before build 197 there is no attach_player: the led person's own game keeps them beside the officer. xel_jobs still has
// that way, tested here with the platform's hidden from it.
await test('F6 escort without attach_player: the led person\'s own game does it; an old game', async () => {
  const file = `${s.dir}/resources/xel_jobs/escort.luau`, text = readFileSync(file, 'utf8');
  const hidden = text.replace('type(attach_player) == "function"', 'false');
  if (hidden === text) throw new Error('nothing to hide');
  const jobs = async t => { writeFileSync(file, t); const at = s.lines.length; await s.run('restart xel_jobs'); await s.line(/xel_jobs .*(started|running)/i, 8000, at); await sleep(700); };
  await jobs(hidden);
  oldWay = true;
  try {
    await escorting();
    // A game too old to be led.
    cop.say(`/cuff ${bob.id}`);
    await until('bob cuffed', () => cuffed(bob));
    bob.escortAnswer = 'missing';
    const from = await pick(cop, 'Police', 'Escort');
    await cop.told(/can't be led yet/, from);
    bob.escortAnswer = 'ok';
    // An answer nobody asked for.
    ann.emit('xel_jobs:escorting', 1, 'ok'); ann.emit('xel_jobs:escorting', 'x', {});
    cop.say(`/uncuff ${bob.id}`);
    await until('bob free', () => !cuffed(bob));
    same((await s.run(`t_onto ${bob.id}`, /t_onto: (.*)/))[1].trim(), 'nobody', 'the platform');
  } finally { oldWay = false; await jobs(text); }
});

await test('handcuffs and /freeze: neither undoes the other; still in handcuffs after a rejoin', async () => {
  cop.move([0, 0, 10]); bob.move([1, 0, 10]); ann.move([40, 0, 10]); await sleep(200);
  let from = cop.events.length;
  cop.say(`/cuff ${bob.id}`);
  await cop.told(/Bob Dale is in handcuffs/, from);
  await until('bob cuffed', () => cuffed(bob));
  noBar(cop, from);
  // An admin lets a man in handcuffs move: the handcuffs stay on.
  let mark = bob.events.length;
  await s.run(`freeze ${bob.id}`, /: frozen/);
  await bob.next('xel:body:freeze', l => l[0] === true, 4000, mark);
  await s.run(`freeze ${bob.id}`, /free to move again/);
  await bob.next('xel:body:freeze', l => l[0] === false, 4000, mark);
  same(cuffed(bob), true, 'still in handcuffs once unfrozen');
  // Handcuffs off someone frozen: the freeze stays.
  await s.run(`freeze ${bob.id}`, /: frozen/);
  mark = bob.events.length;
  from = cop.events.length;
  cop.say(`/uncuff ${bob.id}`);
  await until('bob free', () => !bob.data.metadata.cuffed);
  await sleep(400);
  if (bob.events.slice(mark).some(e => e.name === 'xel:body:freeze')) throw new Error('unfrozen by the handcuffs coming off');
  await s.run(`freeze ${bob.id}`, /free to move again/);
  // Leaving in handcuffs: the game is told again on return, with the character.
  from = cop.events.length;
  cop.say(`/cuff ${bob.id}`);
  await until('bob cuffed', () => cuffed(bob));
  await bob.leave(); await sleep(600);
  const back = await s.join('bob', [1, 0, 10]);
  await back.hello();
  if (!back.data) await back.select(0);
  same(back.data.metadata.cuffed, true, 'back in handcuffs');
  from = cop.events.length;
  cop.say(`/uncuff ${back.id}`);
  await until('bob free again', () => back.data.metadata.cuffed !== true);
  noBar(cop, from);
});

await test('no script error', async () => {
  await s.line(/t_bad.*(label|jobs)/);
  const errors = s.errors().filter(l => !/t_bad/.test(l));
  if (errors.length) throw new Error(errors.join('\n      '));
  if (s.lines.some(l => /t_bad ran/.test(l))) throw new Error('a line without a label');
});

await test('the outfit tab: a place for each part an item is worn as, and the clothes folded by the action of that name', async () => {
  const lou = await play(s, 'lou', [900, 0, 10]);
  const wear = async () => {
    lou.inventory = null;
    lou.emit('xel:inv:open');
    const seen = await until('the inventory', () => lou.inventory);
    lou.emit('xel:inv:close');
    await sleep(600);
    return seen.wear.map(p => [p.part, p.item]);
  };
  const before = await wear();
  if (!before.some(p => p[0] === 'hat')) throw new Error(JSON.stringify(before));
  if (before.some(p => p[0] === 'clothes')) throw new Error('clothes though nothing folds them');
  lou.emit('xel:inv:fold'); // nothing to do it
  await s.run('t_fold_on', /on/);
  await sleep(600);
  same((await wear()).at(-1), ['clothes', 't_set'], 'last');
  lou.emit('xel:inv:fold');
  await s.line(/t_fold: /);
});

await s.remove();

// An older config.luau that still says jobmenu = "f5": the defaults give actions = "f5" too. One key, one menu with both,
// as before: the job's name when a line of the job is in it, else Actions.
const old = await boot({
  ours: ['xel_core'],
  config: 'Config.keys.jobmenu = "f5"\n',
  probe: `
XEL.registerJobAction("t_wave", { label = "Wave", jobs = { "mechanic" }, target = true, reach = 5, order = 1 }, function() end)
XEL.registerAction("t_all", { label = "Wave to all", everyone = true, target = "self" }, function(p) print("t_all: " .. p.fullname) end)
`,
});
const kim = await play(old, 'kim', [0, 0, 10]), lea = await play(old, 'lea', [1, 0, 10]);
await test('one key for both menus (an older config): the job menu has everyone\'s lines too', async () => {
  await old.run(`setjob ${kim.id} mechanic 0`, /mechanic/i); await old.run(`t_duty ${kim.id}`, /t_duty/);
  await until('kim on duty', () => kim.data.job.name === 'mechanic' && kim.data.job.onDuty);
  same(labels(await menu(kim, 'Mechanic')), ['Wave', 'Give money', 'Wave to all'], 'a mechanic\'s one menu');
  await kim.shut();
  const def = await menu(lea, 'Actions');
  same(labels(def), ['Give money', 'Wave to all'], 'without a job');
  await lea.choose('Wave to all');
  await old.line(/t_all: Lea Dale/);
  const errors = old.errors();
  if (errors.length) throw new Error(errors.join('\n      '));
});
await old.remove();

// Config.interaction = "native": the button on a person opens one list with what anyone can do, and a row for what one's job adds.
const w = await boot({
  ours: ['xel_core', 'xel_jobs'],
  settings: { xel_jobs: t => OWN_SEATS + t },
  probe: `
XEL.registerAction("t_hug", { label = "Hug", everyone = true, target = "player", when = { "up", "afoot" }, order = 1 }, function(p, t) print("t_hug: " .. p.fullname .. " to " .. t.fullname) end)
go("t_free", function(w) return (XEL.getPlayer(tonumber(w[1])):setMeta("cuffed", false)) end)
XEL.registerAction("t_lone", { label = "Lone", jobs = { "taxi" }, target = "player", when = "down" }, function(p, t) print("t_lone: " .. p.fullname .. " to " .. t.fullname) end)
XEL.registerAction("t_odd", { label = "Odd", everyone = true, target = "player", when = "asleep" }, function() end)
`,
});
const pam = await play(w, 'pam', [0, 0, 10]), rob = await play(w, 'rob', [1, 0, 10]), zoe = await play(w, 'zoe', [60, 0, 10]);
const on = async (p, who) => {
  let at = 0;
  return (await until(`${p.name}'s list on ${who.name}`, () => {
    if (p.ui.kind === 'menu') return p.ui;
    if (Date.now() - at > 700) { at = Date.now(); p.emit('xel:person', who.id); }
  })).def;
};
const serve = async (p, job, grade) => { await w.run(`setjob ${p.id} ${job} ${grade}`, new RegExp(job, 'i')); await w.run(`t_duty ${p.id}`, /t_duty/); await until('on duty', () => p.data.job.name === job && p.data.job.onDuty); };
const jobs_row = def => def.items.find(i => / actions$/.test(i.label));

await test('the menu on a person: what anyone can do, and no row of a job for who has none', async () => {
  const def = await on(pam, rob);
  same(labels(def), ['Hug', 'Give money'], 'without a job');
  same(def.game, true, 'the game\'s own list');
  await pam.choose('Hug');
  await w.line(/t_hug: Pam Dale to Rob Dale/);
});

await test('the menu on a person: money handed over, never more than one has', async () => {
  const [mine, theirs] = [pam.data.money.cash, rob.data.money.cash];
  const give = async amount => { await on(pam, rob); await pam.choose('Give money'); await pam.fill({ amount }); };
  await give(120);
  await until('the money over there', () => rob.data.money.cash === theirs + 120 && pam.data.money.cash === mine - 120);
  await sleep(1100);
  await give(mine * 10);
  await sleep(500);
  await give(-50);
  await sleep(500);
  same([pam.data.money.cash, rob.data.money.cash], [mine - 120, theirs + 120], 'after too much and less than nothing');
});

await test('the menu on a person: a job adds one row that opens its own, and back returns to everyone\'s', async () => {
  await serve(pam, 'police', 2);
  await w.run(`giveitem ${pam.id} handcuffs 1`);
  const def = await on(pam, rob);
  same(def.items.length, 3, 'rows');
  same(def.items[0].label, 'Hug', 'everyone\'s stays');
  if (!jobs_row(def)) throw new Error(`no row of the job: ${labels(def)}`);
  await pam.choose(' actions$');
  const inside = await until('the job\'s list', () => pam.ui.kind === 'menu' && pam.ui.def);
  if (labels(inside).includes('Hug')) throw new Error('everyone\'s in the job\'s list');
  same(inside.back, true, 'a way back');
  same((await pam.back()).def.items[0].label, 'Hug', 'back');
  await pam.shut();
});

await test('one step back from an action\'s own list: the list it was chosen in, on its row; closing it closes all', async () => {
  const chief = async () => { await w.run(`setjob ${pam.id} police 4`, /police/i); await w.run(`t_duty ${pam.id}`, /t_duty/); await until('chief on duty', () => pam.data.job.grade.level === 4 && pam.data.job.onDuty); };
  await chief();
  const licences = async () => { await pam.choose('licen[cs]e'); return until('the licences', () => pam.ui.kind === 'menu' && !labels(pam.ui.def).some(l => /search/i.test(l)) && pam.ui.def); };
  await on(pam, rob); await pam.choose(' actions$');
  same((await licences()).back, true, 'a way back');
  const again = (await pam.back()).def;
  if (!labels(again).some(l => /search/i.test(l))) throw new Error(`not the job's list: ${labels(again)}`);
  if (!/licen[cs]e/i.test(again.items[again.at - 1].label)) throw new Error(`on another row: ${again.at}`);
  same(again.back, true, 'and everyone\'s before it');
  const first = (await pam.back()).def;
  same([first.items[0].label, / actions$/.test(first.items[first.at - 1].label)], ['Hug', true], 'everyone\'s, on the job\'s row');
  await pam.choose(' actions$'); await until('the job\'s list', () => pam.ui.kind === 'menu' && labels(pam.ui.def).some(l => /search/i.test(l)));
  await licences();
  await pam.shut(); await sleep(700);
  if (pam.ui.kind === 'menu') throw new Error('a list after closing it all');
  await serve(pam, 'police', 2);
});

await test('the menu on a person: what can\'t be done now isn\'t there', async () => {
  const police = async () => { await on(pam, rob); await pam.choose(' actions$'); return labels(await until('the job\'s list', () => pam.ui.kind === 'menu' && pam.ui.def)); };
  const free = await police();
  if (!free.some(l => /^handcuff/i.test(l)) || free.some(l => /remove|uncuff|escort|take out/i.test(l))) throw new Error(`free: ${free}`);
  await pam.choose('^handcuff');
  await until('rob cuffed', () => cuffed(rob));
  const held = await police();
  if (held.some(l => /^handcuff/i.test(l)) || !held.some(l => /escort/i.test(l))) throw new Error(`in handcuffs: ${held}`);
  await pam.shut();
  // In handcuffs, one opens nothing.
  rob.ui = {}; rob.emit('xel:person', pam.id);
  await nothing(rob, rob.events.length);
});

await test('someone who lies there: the word for the game\'s prompt, and what it does', async () => {
  const ask = async (p, who) => { await sleep(150); const from = p.events.length; p.emit('xel:near', who.id); return (await p.next('xel:near', () => true, 3000, from)).args; };
  await w.run(`t_free ${rob.id}`, /t_free/); await until('rob free', () => !cuffed(rob));
  same((await ask(pam, rob)).slice(0, 2), [rob.id, false], 'on his feet');
  rob.order({ do: 'died', weapon: '362c337e' }); await until('rob down', () => rob.data.metadata.isDead === true);
  same(await ask(pam, rob), [rob.id, true, 'Interact'], 'the police: several');
  const def = await on(pam, rob);
  if (labels(def).some(l => /Hug|money/.test(l)) || jobs_row(def) || !labels(def).includes('Search')) throw new Error(`down, the job's own at once: ${labels(def)}`);
  same(def.back, false, 'nothing to go back to');
  await pam.shut();
  await w.run(`setjob ${pam.id} unemployed 0`); await until('no job', () => pam.data.job.name === 'unemployed');
  const none = await ask(pam, rob);
  same([none[1], none[2] ?? null], [true, null], 'nothing to do');
  await serve(pam, 'taxi', 0);
  same(await ask(pam, rob), [rob.id, true, 'Lone'], 'one thing: its name');
  pam.ui = {}; await sleep(600); pam.emit('xel:person', rob.id);
  await w.line(/t_lone: Pam Dale to Rob Dale/);
  if (pam.ui.kind) throw new Error('a list for one thing');
  const from = zoe.events.length; zoe.emit('xel:near', rob.id); await sleep(400);
  if (zoe.events.slice(from).some(e => e.name === 'xel:near')) throw new Error('told from afar');
});

await test('the menu on a person: nobody far away, oneself, a stranger\'s number or nonsense', async () => {
  for (const who of [zoe.id, pam.id, 9999, -1, 'x', { id: 1 }, null]) {
    await sleep(550);
    pam.ui = {}; pam.emit('xel:person', who);
    await sleep(350);
    if (pam.ui.kind) throw new Error(`a list for ${JSON.stringify(who)}`);
  }
  await w.line(/t_odd.*when is/);
  const errors = w.errors().filter(l => !/t_odd/.test(l));
  if (errors.length) throw new Error(errors.join('\n      '));
});
await w.remove();
finish();
