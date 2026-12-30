/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_garage: the menu comes at once, also while the database is slow to answer, and it shows what each one owns now.
// `node tests/garage.test.mjs`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, own, usePlace } from './cars.mjs';

// From `t_slow` on, each read of the database waits that long first: a busy server, or one far from its database.
const SLOW = 2500, QUICK = 1500;
const READ = 'local function read(kind: string, sql: string, values)';
const ASK = 'db[kind](sql, values';
const s = await boot({
  ours: ['xel_core', 'xel_garage'],
  files: {
    'xel_core/server/db.luau': t => {
      if (!t.includes(READ)) throw new Error('db.luau: read() was not found');
      if (!t.includes(ASK)) throw new Error('db.luau: the read itself was not found');
      t = t.replace(ASK, '(function(...) if gone > 0 then gone -= 1 return select(3, ...)(nil, "read queue expired") end return db[kind](...) end)(sql, values');
      return t.replace(READ, 'local gone = 0\nregister_command("t_gone", function(_, w) gone = tonumber(w[1]) or 0 print("t_gone: " .. gone) end)\nlocal slow = 0\nregister_command("t_slow", function(_, w) slow = tonumber(w[1]) or 0 print("t_slow: " .. slow) end)\n'
        + READ + '\n\tif slow > 0 then XEL.wait(slow) end');
    },
  },
  probe: `
go("t_spot", function(w) return XEL.addPlace({ type = "vehiclespawn", name = w[1], x = tonumber(w[2]), y = tonumber(w[3]), z = 10 }) ~= nil end)
go("t_at", function(w) for _, v in XEL.getPlayer(tonumber(w[1])):getVehicles() do if v.state == "out" then return string.format("%.0f", v.position.x) end end return "none" end)
go("t_place", function(w)
	local p = XEL.getPlayer(tonumber(w[3])):position()
	local made, why = XEL.addPlace({ type = w[1], name = w[2], x = p.x + 1, y = p.y, z = p.z })
	return made and made.id or why
end)
`,
});

const ann = await play(s, 'ann', [0, 0, 10]), bob = await play(s, 'bob', [3, 0, 10]);
await s.run(`t_place garage central ${ann.id}`, /t_place: \d+/);
const car = await own(s, ann); // a Tulip, waiting in "central"

// The key at the garage: its menu, the labels in it, and how long it took to come.
const open = async (p) => {
  await usePlace(p, 'garage');
  const from = Date.now();
  const ui = await until(`${p.name}'s garage`, () => p.ui.kind === 'menu' && p.ui, SLOW * 4);
  return { ui, ms: Date.now() - from, labels: ui.def.items.map(i => i.label) };
};
const shut = async (p, m) => { p.ui = {}; p.emit('xel:ui:result', m.ui.id, false); await sleep(300); };
const quick = (m) => { if (m.ms > QUICK) throw new Error(`the menu took ${m.ms} ms with a database that takes ${SLOW} ms`); };

await test('the first look reads what they own; after that the menu comes at once, however slow the database', async () => {
  await s.run(`t_slow ${SLOW}`, new RegExp(`t_slow: ${SLOW}`));
  let m = await open(ann);
  if (!m.labels.includes('Tulip')) throw new Error(m.labels.join(', '));
  await shut(ann, m);
  for (let i = 0; i < 3; i++) {
    m = await open(ann);
    quick(m);
    if (!m.labels.includes('Tulip')) throw new Error(m.labels.join(', '));
    await shut(ann, m);
  }
});

await test('what changes is in it at once: taken out, brought back, given to someone else', async () => {
  await usePlace(ann, 'garage');
  await ann.choose('^Tulip$');
  await ann.told(/Tulip is ready/);
  await sleep(500);
  let m = await open(ann);
  quick(m);
  if (m.labels.includes('Tulip') || !m.labels.includes('Store: Tulip')) throw new Error('out: ' + m.labels.join(', '));
  await shut(ann, m);

  await s.run(`t_recall ${car.id}`, /t_recall: in/);
  m = await open(ann);
  quick(m);
  if (!m.labels.includes('Tulip')) throw new Error('back: ' + m.labels.join(', '));
  await shut(ann, m);

  await s.run(`t_sell ${car.id} ${bob.id}`, /t_sell: sold/);
  m = await open(ann);
  quick(m);
  if (m.labels.some(l => /Tulip/.test(l)) || m.labels.some(l => /other vehicles/.test(l))) throw new Error('sold: ' + m.labels.join(', '));
  await shut(ann, m);
  // Bob's first look reads the database, which has it by then.
  m = await open(bob);
  if (!m.labels.includes('Tulip')) throw new Error('bob: ' + m.labels.join(', '));
  await shut(bob, m);
});

await test('a disk that held everything up: who comes in then is not left at the door', async () => {
  await s.run('t_slow 0', /t_slow: 0/);
  await s.run('t_gone 3', /t_gone: 3/); // the platform gives three reads up, as it does after five seconds
  const from = s.lines.length;
  const cid = await play(s, 'cid', [6, 0, 10]);
  if (!cid.data) throw new Error('not in');
  const said = s.lines.slice(from).filter(l => /read queue expired/.test(l));
  if (said.length) throw new Error(said.join('\n'));
});

await test('several places to appear: the nearest free one, and in front of the player when all are taken', async () => {
  await s.run('t_slow 0', /t_slow: 0/);
  const at = async (p) => (await s.run(`t_at ${p.id}`, /t_at: (.*)/))[1];
  const people = [];
  for (const name of ['eva', 'fin', 'gil']) people.push(await play(s, name, [600, 0, 10]));
  await s.run(`t_place garage yard ${people[0].id}`, /t_place: \d+/);
  await s.run('t_spot yard 640 0', /t_spot: true/);
  await s.run('t_spot yard-2 620 0', /t_spot: true/);
  await s.change('xel_garage', t => t + '\nConfig.anyGarage = true\n'); // a car given waits in the first garage
  const seen = [];
  for (const p of people) {
    await own(s, p);
    await usePlace(p, 'garage', [601, 0]);
    const from = p.events.length;
    await p.choose('^Tulip$');
    await p.told(/Tulip is ready/, from);
    seen.push(await at(p));
  }
  if (seen[0] !== '620' || seen[1] !== '640' || ['620', '640'].includes(seen[2])) throw new Error(seen.join(', '));
});

// The app in the game's phone: what xel_phone asks and gets.
let asks = 0;
const phone = async (p, resource, ...go) => { await sleep(520); const id = `t${++asks}`, from = p.events.length; p.emit(`xel:cb:${resource}`, id, 'phone', ...go); return (await p.next(`xel:cbr:${resource}`, x => x[0] === id, 8000, from)).args[2]; };
await test('the app in the phone: their vehicles, the way to a garage, and nothing of one that is out', async () => {
  await s.run('t_slow 0', /t_slow: 0/);
  for (const p of [ann, bob]) {
    const home = await phone(p, 'xel_garage');
    if (home.name !== 'Vehicles' || home.route) throw new Error(JSON.stringify(home));
    for (const row of home.rows) {
      if (/ out/.test(row.text ?? '') && row.go) throw new Error(row.text);
      if (row.go && !(await phone(p, 'xel_garage', row.go)).route) throw new Error(`no way to ${row.text}`);
    }
  }
  const near = await phone(ann, 'xel_garage', 'nearest');
  if (typeof near.route?.x !== 'number') throw new Error(JSON.stringify(near));
  for (const junk of [7, {}, '-1', '999999', 'x']) if ((await phone(ann, 'xel_garage', junk)).route) throw new Error(`a way for ${JSON.stringify(junk)}`);
});

await test('no script error', async () => {
  await s.run('t_slow 0', /t_slow: 0/);
  const bad = s.errors();
  if (bad.length) throw new Error(bad.slice(0, 4).join('\n'));
});
await s.remove();
finish();
