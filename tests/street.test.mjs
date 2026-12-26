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

await test('no script error', async () => {
  const bad = s.errors();
  if (bad.length) throw new Error(bad.slice(0, 4).join('\n'));
});
await s.remove();
finish();
