/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_jobs' alerts (call("xel_jobs", "alert", ...)): who is asked, the answer with a key, the GPS route, the others
// told, one question at a time, too late, and the lies. `node tests/dispatch.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_jobs'],
  settings: { xel_jobs: t => t + '\nConfig.dispatch.alerts.ask = 3\nConfig.dispatch.crimes.on = true\n' },
  // Another resource raising alerts, as a robbery's alarm does.
  probe: `
local function raise(w)
	return call("xel_jobs", "alert", {
		x = tonumber(w[1]), y = tonumber(w[2]), z = 10,
		place = w[3], text = "Alarm at " .. w[3] .. ".", label = "Alarm",
		icon = "blip_cash_robbery", colour = "red",
		jobs = w[4] and { w[4] } or nil, key = w[5], seconds = 60, radius = 40,
	})
end
go("t_alert", function(w) local id, n = raise(w) return tostring(id) .. " " .. tostring(n) end)
go("t_badalert", function() local id, why = call("xel_jobs", "alert", { x = "here", y = 1, z = 1 }) return tostring(id) .. " " .. tostring(why) end)
go("t_end", function(w) return call("xel_jobs", "alertEnd", tonumber(w[1]) or w[1], tonumber(w[2])) end)
`,
});
const go = async (p, at) => { p.move(at); await sleep(300); };
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const duty = async (p, job) => { await s.run(`setjob ${p.id} ${job} 0`, new RegExp(job, 'i')); await s.run(`t_duty ${p.id}`, /t_duty/); await until('on duty', () => p.data.job.name === job && p.data.job.onDuty); };
const offers = (p, from) => p.events.slice(from).filter(e => e.name === 'xel_jobs:offer');
const lastMap = p => { const e = [...p.events].reverse().find(e => e.name === 'xel_jobs:alerts'); return e ? Object.values(e.args[0] ?? {}) : []; };
// Raises one; its number.
const alert = async (line) => Number((await s.run(`t_alert ${line}`, /t_alert: (\S+) /))[1]);

const cop = await play(s, 'cop', [0, 0, 10]), kim = await play(s, 'kim', [10, 0, 10]), off = await play(s, 'off', [20, 0, 10]);
const doc = await play(s, 'doc', [30, 0, 10]), bob = await play(s, 'bob', [40, 0, 10]);
await duty(cop, 'police');
await duty(kim, 'police');
await s.run(`setjob ${off.id} police 0`, /police/i);
await duty(doc, 'ambulance');

let first;
await test('an alert: police on duty are asked and see it on their map; off duty, other jobs and nobody else nothing', async () => {
  const from = Object.fromEntries([cop, kim, off, doc, bob].map(p => [p.name, p.events.length]));
  first = await alert('500 0 Grove');
  for (const p of [cop, kim]) {
    const o = await p.next('xel_jobs:offer', a => a[0] && a[0].id === first, 3000, from[p.name]);
    same([o.args[0].yes, o.args[0].no, o.args[0].seconds], ['y', 'n', 3], 'the keys');
    await p.told(/Alarm at Grove\. Respond\? \[Y\] yes \/ \[N\] no/, from[p.name]);
    await until(`${p.name}'s map`, () => lastMap(p).some(a => a.id === first && a.radius === 40 && a.icon === 'blip_cash_robbery' && a.flash > 0));
  }
  await sleep(500);
  for (const p of [off, doc, bob]) {
    if (offers(p, from[p.name]).some(e => e.args[0])) throw new Error(`${p.name} was asked`);
    if (lastMap(p).length) throw new Error(`${p.name} sees it`);
  }
});

await test('yes: the GPS route there, told so, and the other officer told who goes', async () => {
  const from = cop.events.length, kimFrom = kim.events.length;
  cop.emit('xel_jobs:answer', first, true);
  const r = await cop.next('xel_jobs:route', () => true, 3000, from);
  same([r.args[0].x, r.args[0].y], [500, 0], 'where');
  await cop.told(/You respond: GPS set to Grove/, from);
  await kim.told(/Cop Dale responds to Grove/, kimFrom);
});

await test('no: put away, no route; asked again about the same alert, nothing', async () => {
  const from = kim.events.length;
  kim.emit('xel_jobs:answer', first, false);
  await kim.told(/^Declined\.$/, from);
  await sleep(400);
  if (kim.events.slice(from).some(e => e.name === 'xel_jobs:route')) throw new Error('a route');
  kim.emit('xel_jobs:answer', first, true);
  await sleep(400);
  if (kim.events.slice(from).some(e => e.name === 'xel_jobs:route')) throw new Error('a route after no');
});

await test('an alert for the ambulance: only them', async () => {
  const from = doc.events.length, copFrom = cop.events.length;
  const id = await alert('0 500 Pier medical');
  await doc.next('xel_jobs:offer', a => a[0] && a[0].id === id, 3000, from);
  await sleep(400);
  if (offers(cop, copFrom).some(e => e.args[0])) throw new Error('the police were asked');
  doc.emit('xel_jobs:answer', id, false);
});

await test('two at once: one question at a time, the second after the first is answered', async () => {
  const from = cop.events.length;
  const a = await alert('100 100 Bank'), b = await alert('200 200 Docks');
  await cop.next('xel_jobs:offer', x => x[0] && x[0].id === a, 3000, from);
  await sleep(300);
  if (offers(cop, from).some(e => e.args[0] && e.args[0].id === b)) throw new Error('asked about both at once');
  cop.emit('xel_jobs:answer', a, false);
  await cop.next('xel_jobs:offer', x => x[0] && x[0].id === b, 3000, from);
  // Kim was asked about the bank too: answered for her later.
  kim.emit('xel_jobs:answer', a, false);
});

await test('no answer in time: taken back, and the key does nothing after', async () => {
  const from = cop.events.length;
  const b = offers(cop, 0).map(e => e.args[0]).filter(Boolean).pop().id;
  await cop.next('xel_jobs:offer', x => x[0] === false, 5000, from);
  cop.emit('xel_jobs:answer', b, true);
  await sleep(500);
  if (cop.events.slice(from).some(e => e.name === 'xel_jobs:route')) throw new Error('a route too late');
});

await test('lies: an answer to an alert they were not asked about, or not a yes or no, does nothing', async () => {
  await sleep(3500); // kim's question about the docks runs out
  const from = bob.events.length, copFrom = cop.events.length;
  bob.emit('xel_jobs:answer', first, true);
  cop.emit('xel_jobs:answer', 999, true);
  const c = await alert('300 300 Mall');
  await cop.next('xel_jobs:offer', x => x[0] && x[0].id === c, 3000, copFrom);
  cop.emit('xel_jobs:answer', c, 'yes');
  await sleep(500);
  if (bob.events.slice(from).some(e => e.name === 'xel_jobs:route')) throw new Error('bob got a route');
  if (cop.events.slice(copFrom).some(e => e.name === 'xel_jobs:route')) throw new Error('a route on a lie');
  cop.emit('xel_jobs:answer', c, false);
  kim.emit('xel_jobs:answer', c, false);
});

await test('off duty while asked: the question goes, and yes does nothing', async () => {
  await sleep(300);
  const from = kim.events.length;
  const d = await alert('400 400 Park');
  await kim.next('xel_jobs:offer', x => x[0] && x[0].id === d, 3000, from);
  kim.say('/duty');
  await until('off duty', () => !kim.data.job.onDuty);
  await kim.next('xel_jobs:offer', x => x[0] === false, 3000, from);
  kim.emit('xel_jobs:answer', d, true);
  await sleep(500);
  if (kim.events.slice(from).some(e => e.name === 'xel_jobs:route')) throw new Error('a route off duty');
  await until('off the map', () => !lastMap(kim).length);
  cop.emit('xel_jobs:answer', d, false);
});

await test('the same key again: moved, not asked twice; ended early, off the map', async () => {
  await sleep(300);
  const from = cop.events.length;
  const a = await alert('600 0 Shop law shop1');
  await cop.next('xel_jobs:offer', x => x[0] && x[0].id === a, 3000, from);
  const again = await alert('610 0 Shop law shop1');
  same(again, a, 'the same alert');
  await until('moved', () => lastMap(cop).some(x => x.id === a && x.x === 610));
  same(offers(cop, from).filter(e => e.args[0] && e.args[0].id === a).length, 1, 'questions');
  await s.run('t_end shop1', /t_end: true/);
  await until('off the map', () => !lastMap(cop).some(x => x.id === a));
  await cop.next('xel_jobs:offer', x => x[0] === false, 3000, from);
});

await test('ended in a few seconds: still on the map, then off it by itself', async () => {
  await sleep(300);
  const a = await alert('600 0 Shop law shop2');
  await until('on the map', () => lastMap(cop).some(x => x.id === a && x.seconds > 30));
  await s.run('t_end shop2 2', /t_end: true/);
  await until('two seconds left', () => lastMap(cop).some(x => x.id === a && x.seconds <= 2));
  await until('off the map', () => !lastMap(cop).some(x => x.id === a), 4000);
  await s.run('t_end shop2 300', /t_end: false/);
});

await test('/code4: whoever is there on duty ends it for everybody; not from afar, nor by someone it did not reach', async () => {
  await sleep(300);
  const a = await alert('700 0 Quay law');
  await until('on the map', () => lastMap(cop).some(x => x.id === a));
  let from = cop.events.length;
  cop.say('/code4');
  await cop.told(/There is no alert here/, from);
  await go(bob, [700, 0, 10]);
  from = bob.events.length;
  bob.say('/code4');
  await bob.told(/There is no alert here/, from);
  if (!lastMap(cop).some(x => x.id === a)) throw new Error('ended');
  await go(cop, [710, 0, 10]);
  from = cop.events.length;
  cop.say('/code4');
  await cop.told(/Cop Dale: all clear at Quay/, from);
  await until('off the map', () => !lastMap(cop).some(x => x.id === a));
});

await test('a bad alert: nil and why, nobody told', async () => {
  const m = await s.run('t_badalert', /t_badalert: (.*)/);
  same(m[1], 'nil x, y and z must be numbers', 'answer');
});

// The app in the game's phone: what xel_phone asks and gets.
let asks = 0;
const phone = async (p, resource, ...go) => { await sleep(520); const id = `t${++asks}`, from = p.events.length; p.emit(`xel:cb:${resource}`, id, 'phone', ...go); return (await p.next(`xel:cbr:${resource}`, x => x[0] === id, 8000, from)).args[2]; };
await test('the app in the phone: a theft to the police only, their own words to both, and not how many are on duty', async () => {
  const home = await phone(bob, 'xel_jobs');
  same(home.name, 'Emergency', 'the app');
  if (/\d/.test(home.under)) throw new Error(home.under);
  const [c, d] = [cop.events.length, doc.events.length];
  await phone(bob, 'xel_jobs', home.rows.find(r => r.text === 'A theft').go);
  await cop.told(/A theft/, c);
  await sleep(300);
  if (doc.notices(d).some(n => /A theft/.test(JSON.stringify(n)))) throw new Error('the ambulance was told too');
  await phone(kim, 'xel_jobs', 'other');
  await until('the form', () => kim.ui.kind === 'dialog');
  await kim.fill({ text: 'A boat on fire' });
  await Promise.all([cop.told(/A boat on fire/, c), doc.told(/A boat on fire/, d)]);
  for (const junk of [7, {}, '0', '99', 'x']) if (!(await phone(off, 'xel_jobs', junk))?.name) throw new Error(`no answer to ${JSON.stringify(junk)}`);
});

await test('a crime the people saw: the police on duty are told, about where, once; a stopped call, a word that is none and shots nobody saw: nothing', async () => {
  await sleep(400);
  const maps = () => lastMap(cop).filter(x => x.label === 'Witness');
  await go(bob, [1200, 0, 10]);
  const from = cop.events.length, bobFrom = bob.events.length;
  for (const what of ['heard', 'x', 5, { stage: 'reported' }]) bob.emit('xel_jobs:crime', what);
  bob.emit('xel_jobs:crime', 'calling');
  await sleep(200);
  bob.emit('xel_jobs:crime', 'stopped');
  await sleep(500);
  same(maps().length, 0, 'told for nothing');
  // They drive off while the witness calls: the alert is where it was.
  bob.emit('xel_jobs:crime', 'calling');
  await go(bob, [1900, 0, 10]);
  bob.emit('xel_jobs:crime', 'reported');
  await cop.told(/Someone called: a crime/, from);
  await until('on the map', () => maps().length === 1);
  const [a] = maps(), far = Math.hypot(a.x - 1200, a.y);
  if (far > 40.01 || a.radius !== 80) throw new Error(JSON.stringify(a));
  if (bob.notices(bobFrom).some(t => /Someone called/.test(t))) throw new Error('they were told');
  if (cop.notices(from).some(t => /Bob/.test(t))) throw new Error('the name was said');
  // Another word right after: too soon. Another person near the same place: they know already.
  bob.emit('xel_jobs:crime', 'reported');
  await go(off, [1250, 0, 10]);
  off.emit('xel_jobs:crime', 'reported');
  await sleep(500);
  same(maps().length, 1, 'alerts');
  // The police on duty themselves: nothing.
  await go(cop, [2600, 0, 10]);
  cop.emit('xel_jobs:crime', 'reported');
  await sleep(500);
  same(maps().length, 1, 'alerts');
});

await test('no script error', async () => {
  const errors = s.errors();
  if (errors.length) throw new Error(errors.join('\n'));
});

await s.remove();
finish();
