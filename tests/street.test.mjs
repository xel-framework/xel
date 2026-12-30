/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// vehicles.onLeave = "street": a vehicle stays where its driver left it, locked, once, through a restart too.
// `node tests/street.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, own, out, sit, getOut } from './cars.mjs';

const s = await boot({
  ours: ['xel_core', 'xel_garage', 'xel_keys'],
  probe: `
go("t_car", function(w)
	local v = XEL.vehicles.get(tonumber(w[1]))
	local at = v.position or {}
	return string.format("%s %s %s %.0f %s", v.state, tostring(v.street), tostring(v.object), at.x or -1, tostring(v.object ~= nil and car_locked(v.object)))
end)
go("t_world", function() local n = 0 for _ in world_car.list() do n += 1 end return n end)
go("t_gone", function(w) return remove_object(tonumber(w[1])) end)
`,
});
const car_of = async (c) => {
  const m = await s.run(`t_car ${c.id}`, /t_car: (\S+) (\S+) (\S+) (\S+) (\S+)/);
  return { state: m[1], street: m[2] === 'true', object: Number(m[3]), x: Number(m[4]), locked: m[5] === 'true' };
};
const world = async () => Number((await s.run('t_world', /t_world: (\d+)/))[1]);
const parked = (c) => until('it to stand in the street', async () => { const v = await car_of(c); return v.street && v; }, 15000);

let ann = await play(s, 'ann', [0, 0, 10]);
const bob = await play(s, 'bob', [30, 0, 10]);
const first = await own(s, ann), second = await own(s, ann);

await test('its driver leaves: it stands there, locked, and is still theirs when they are back', async () => {
  await out(s, ann, first);
  sit(ann, first);
  await sleep(2500);
  getOut(ann);
  await sleep(1500);
  await ann.leave();
  const v = await parked(first);
  if (v.state !== 'out' || !v.locked || v.object === first.object) throw new Error(JSON.stringify(v));
  if (await world() !== 1) throw new Error('not one car: ' + await world());
  ann = await s.join('ann', [10, 0, 10]);
  await ann.hello();
  const from = ann.events.length;
  await ann.select();
  await ann.told(/still where you left it/, from);
  await sleep(3500);
  if (ann.events.slice(from).some(e => e.name === 'xel_garage:mine' && e.args[0]?.length)) throw new Error('a mark on the one they stand at');
  ann.move([60, 0, 10]);
  const mark = await ann.next('xel_garage:mine', a => a[0]?.length === 1, 8000, from);
  if (mark.args[0][0].label !== 'Tulip') throw new Error(JSON.stringify(mark.args));
  if ((await car_of(first)).object !== v.object) throw new Error('another one');
});

await test('one for each person: the next one left sends the first to its garage', async () => {
  await out(s, ann, second);
  if ((await car_of(first)).state !== 'out') throw new Error('taking another out put it away');
  await sleep(1500);
  await ann.leave();
  await parked(second);
  await sleep(500);
  const one = await car_of(first);
  if (one.state !== 'stored' || await world() !== 1) throw new Error(JSON.stringify(one) + ' ' + await world());
});

await test('the core starts again: it is there once, locked, in the same place', async () => {
  const before = await car_of(second);
  const from = s.lines.length;
  await s.run('restart xel_core');
  await s.line(/XEL .* ready/, 20000, from);
  await sleep(1500);
  const after = await parked(second);
  if (!after.locked || Math.abs(after.x - before.x) > 1 || await world() !== 1) throw new Error(JSON.stringify([before, after]) + ' ' + await world());
  if ((await car_of(first)).state !== 'stored') throw new Error('the other one came out');
});

// More than the platform keeps for one resource (1024), written straight into the papers: none may stay "out" with no car.
await test('5000 left there: the start waits for none, each stands or is in its garage, and one asked for early comes at once', async () => {
  const MANY = 5000, now = Math.floor(Date.now() / 1000), late = now - 49 * 3600;
  await s.run('stop xel_core', /xel_core stopped/); await sleep(1000);
  let disk = await s.disk();
  const c = disk.get(`SELECT citizenid, model FROM xel_vehicles WHERE id = ${first.id}`);
  const from = disk.get('SELECT max(id) AS n FROM xel_vehicles').n;
  disk.run(`INSERT INTO xel_vehicles(id, plate, citizenid, model, label, garage, state, fee, created_at, place)
    WITH RECURSIVE n(i) AS (SELECT 1 UNION ALL SELECT i + 1 FROM n WHERE i < ${MANY})
    SELECT ${from} + i, 'T' || i, 'NOBODY' || i, '${c.model}', 'Tulip', 'central', 'out', 0, ${now},
      '{"x":' || (3000 + i) || ',"y":5000,"z":10,"heading":0,"at":' || (CASE WHEN i <= 10 THEN ${late} ELSE ${now} END) || '}' FROM n`);
  disk.close();
  const at = s.lines.length, began = Date.now();
  await s.run('start xel_core'); await s.line(/XEL .* ready/, 20000, at);
  const ready = Date.now() - began;
  // Far down the list: its turn is many seconds away. Asked for, it stands there; and its turn makes no second one.
  const early = await car_of({ id: from + 900 });
  if (!early.street || early.x !== 3900 || !early.locked) throw new Error('asked for early: ' + JSON.stringify(early));
  if (await world() > 700) throw new Error('all put back at once');
  if (ready > 10000) throw new Error(`the start took ${ready} ms`);
  await s.line(/had no room there any more/, 90000, at);
  await sleep(6000); // written
  disk = await s.disk();
  const count = where => Number(disk.get(`SELECT count(*) AS n FROM xel_vehicles WHERE id > ${from} AND ${where}`).n);
  const [stand, stored, impound, lost] = [count(`state = 'out' AND place IS NOT NULL`), count(`state = 'stored' AND place IS NULL`), count(`state = 'impound'`), count(`state = 'out' AND place IS NULL`)];
  disk.close();
  const there = await world();
  console.log(`      ready in ${ready} ms; ${stand} stand, ${stored} in their garage, ${impound} in the impound; ${there} in the world; all done in ${Math.round((Date.now() - began) / 1000)} s`);
  if (stand + stored + impound !== MANY || lost || impound !== 10) throw new Error('forgotten: ' + (MANY - stand - stored - impound));
  // With the one of the test before.
  if (stand + 1 !== there) throw new Error(`${stand} in the papers, ${there} in the world`);
  if ((await car_of({ id: from + 900 })).object !== early.object) throw new Error('there twice');
});

await test('no script error', async () => {
  const bad = s.errors();
  if (bad.length) throw new Error(bad.slice(0, 4).join('\n'));
});
await s.remove();
finish();
