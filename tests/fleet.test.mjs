/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_jobs: service vehicles. Taken at a "fleet" place on duty, nobody's, started with xel_keys, always brought back.
// `node tests/fleet.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, getOut, usePlace, held } from './cars.mjs';

// In the driver's seat of a Police Buffalo.
const sit = (p, object) => p.order({ do: 'seat', object, seat: -1, model: '006fb8715d528cae' });

const s = await boot({
  ours: ['xel_core', 'xel_jobs', 'xel_keys', 'xel_garage'],
  settings: { xel_jobs: t => t.replace('alone = 600', 'alone = 4') },
  probe: `
go("t_place", function(w)
	local p = XEL.getPlayer(tonumber(w[3])):position()
	local made, why = XEL.addPlace({ type = w[1], name = w[2], x = p.x + (tonumber(w[5]) or 1), y = p.y, z = p.z, data = { job = w[4] } })
	return made and made.id or why
end)
go("t_off", function(w) return XEL.getPlayer(tonumber(w[1])):setDuty(false) end)
go("t_owned", function(w) return #(XEL.getPlayer(tonumber(w[1])):getVehicles() or {}) end)
`,
});
const HOLD = 'xel_keys:hold';
const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [3, 0, 10]);
await s.run(`setjob ${ann.id} police 0`, /police/);
await s.run(`t_duty ${ann.id}`, /t_duty: true/);
await s.run(`t_place fleet hq ${ann.id} police`, /t_place: \d+/);
await s.run(`t_place vehiclespawn hq ${ann.id}`, /t_place: \d+/);

// Takes one: the object number the console gives.
const take = async (label) => {
  const from = s.lines.length;
  await usePlace(ann, 'fleet');
  await ann.choose(label);
  return Number((await s.line(/\[fleet\] .* took \w+ \(object (\d+)\)/, 8000, from))[1]);
};
const back = (why) => s.line(new RegExp(`\\[fleet\\] .* back: ${why}`), 12000);

await test('on duty, by grade: one comes out, nobody\'s, and starts for them only', async () => {
  await usePlace(ann, 'fleet');
  const ui = await until('the list', () => ann.ui.kind === 'menu' && ann.ui);
  const coquette = ui.def.items.find(i => i.label === 'Police Coquette');
  if (!coquette?.disabled || !/grade/.test(coquette.right)) throw new Error(JSON.stringify(ui.def.items));
  await ann.choose('^Police Buffalo$');
  const object = Number((await s.line(/took policebuffalo \(object (\d+)\)/))[1]);
  await ann.told(/is out/);
  await s.run(`t_owned ${ann.id}`, /t_owned: 0/);
  let from = bob.events.length;
  sit(bob, object); await until('bob held off', () => held(bob, HOLD, from) === true, 4000); getOut(bob);
  from = ann.events.length;
  sit(ann, object); await sleep(2200);
  if (ann.events.slice(from).some(e => e.name === HOLD && e.args[0])) throw new Error('held for the one who took it');
  getOut(ann);
  // One at a time.
  from = ann.events.length;
  await usePlace(ann, 'fleet'); await ann.choose('^Police Stanier$');
  await ann.told(/Bring back the one you have first/, from);
  // Put back at the place.
  await usePlace(ann, 'fleet'); await ann.choose('^Put it back');
  await back('brought back');
});

await test('no vehicle made inside another: the next spot, and none at all when both are taken', async () => {
  await s.run(`setjob ${bob.id} police 0`, /police/);
  await s.run(`t_duty ${bob.id}`, /t_duty: true/);
  const first = await take('^Police Buffalo$');
  let from = bob.events.length;
  await usePlace(bob, 'fleet'); await bob.choose('^Police Buffalo$');
  await bob.told(/No room for it here/, from);
  await s.run(`t_place vehiclespawn hq-2 ${bob.id} police 5`, /t_place: \d+/); // 7 m from the first
  from = s.lines.length;
  await usePlace(bob, 'fleet'); await bob.choose('^Police Buffalo$');
  const second = Number((await s.line(/took policebuffalo \(object (\d+)\)/, 8000, from))[1]);
  if (first === second) throw new Error('the same vehicle');
  await usePlace(bob, 'fleet'); await bob.choose('^Put it back'); await back('brought back');
  await usePlace(ann, 'fleet'); await ann.choose('^Put it back'); await back('brought back');
  await s.run(`t_off ${bob.id}`, /t_off: true/);
});

await test('it goes back off duty, alone too long, and when they leave', async () => {
  await take('^Police Stanier$');
  await s.run(`t_off ${ann.id}`, /t_off: true/);
  await back('off duty');
  await s.run(`t_duty ${ann.id}`, /t_duty: true/);
  await take('^Police Buffalo$');
  await back('left alone');
  await take('^Police Buffalo$');
  ann.leave();
  await back('they left');
  if (s.errors().length) throw new Error(s.errors().join('\n'));
});

await s.remove();
finish();
