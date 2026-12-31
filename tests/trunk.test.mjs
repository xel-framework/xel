/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// xel_trunk: trunks and gloveboxes. Who may open them, from where, how big, and that what is inside goes with the plate.
// `node tests/trunk.test.mjs [part of a name]`
import { test, finish, until, sleep } from './harness.mjs';
import { boot, play, own, out, sit, getOut } from './cars.mjs';

const TULIP = '3d45e1e69ec09232', BURRITO = '6d2e53bdc0867be1', BMX = '70d54e4d43616bcb', THRAX = '98616824b640027a';
// The platform since build 197 says which way a car faces and who sits in which seat (`heading` and `occupants` in object()
// and objects()). For a server that doesn't, the test says it, as the players' games would; `t_seats <car> hide` keeps from
// xel_trunk who sits where, as such a server would.
const HEADINGS = `local real_object, real_objects = object, objects
local headings, seats = {}, {}
register_command("t_heading", function(_, w) headings[tonumber(w[1])] = tonumber(w[2]) print("t_heading: ok") end)
register_command("t_seats", function(_, w)
	local list = nil
	for i = 2, w[2] == "hide" and 0 or #w do
		local who, seat = w[i]:match("^(%d+):(-?%d+)$")
		list = list or {}
		table.insert(list, { player = tonumber(who), seat = tonumber(seat) })
	end
	seats[tonumber(w[1])] = if w[2] == "hide" then false else list
	print("t_seats: ok")
end)
-- car_lock and car_locked came after p11.201 too.
local locks = {}
if type(car_locked) ~= "function" then car_locked = function(id) return locks[id] == true end end
register_command("t_lock", function(_, w)
	locks[tonumber(w[1])] = w[2] == "on"
	if type(car_lock) == "function" then car_lock(tonumber(w[1]), w[2] == "on") end
	print("t_lock: true")
end)
local function turn(o)
	if type(o) == "table" then
		if o.heading == nil then o.heading = headings[o.id] end
		if seats[o.id] == false then o.occupants = nil elseif o.occupants == nil then o.occupants = seats[o.id] end
	end
	return o
end
object = function(id) return turn(real_object(id)) end
objects = function() local list = real_objects() for _, o in list do turn(o) end return list end
`;
const s = await boot({
  ours: ['xel_core', 'xel_keys', 'xel_trunk'],
  files: { 'xel_trunk/server.luau': t => HEADINGS + t },
  probe: `
go("t_street", function(w) return spawn_car(tonumber(w[1]), w[2] or "${TULIP}", { handoff = true }) end)
go("t_gone", function(w) return remove_object(tonumber(w[1])) end)
go("t_obj", function(w) local o = object(tonumber(w[1])) return o and \`{o.pos.x} {o.pos.y} h{tostring(o.heading)}\` end)
go("t_stash", function(w)
	local inv = XEL.call("inventory.get", table.concat(w, " "))
	local out = {}
	for _, i in inv and inv.items or {} do table.insert(out, i.name .. "=" .. i.count) end
	return "[" .. table.concat(out, ",") .. "]"
end)
go("t_put", function(w) return XEL.call("inventory.add", table.concat(w, " ", 2), w[1], 1) end)
go("t_empty", function(w) return XEL.call("inventory.clear", table.concat(w, " ")) end)
`,
});
const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
const list = box => Object.values(box?.items ?? {});
const items = box => Object.fromEntries(list(box).map(i => [i.name, i.count]));
const slot = (box, name) => list(box).find(i => i.name === name)?.slot;
const stand = (p, x, y, heading = 0) => { p.move([x, y, 10]); p.order({ do: 'face', heading }); };
// The holder's game says where the car is: at (x, y), its nose to `heading` (degrees counter-clockwise from the north).
// The driver's game says where its car is, as a real one does: at (x, y), its nose to `heading` (degrees counter-clockwise
// from the north). Then they get out.
const turned = new Map();
const park = async (p, object, x, y, heading = 0, model = TULIP) => {
  p.order({ do: 'seat', object, seat: -1, model }); stand(p, x, y, heading); await sleep(150);
  p.order({ do: 'object', id: object }); await sleep(300);
  p.order({ do: 'seat', object: 0 });
  turned.set(object, heading);
  await s.run(`t_heading ${object} ${heading}`, /t_heading: ok/);
  await sleep(400);
};
// A restart of xel_trunk forgets what the test said of the cars.
const change = async fn => {
  await s.change('xel_trunk', fn);
  for (const [object, heading] of turned) await s.run(`t_heading ${object} ${heading}`, /t_heading: ok/);
};
const shut = async p => { p.emit('xel:inv:close'); p.inventory = null; await sleep(300); };
// Asks with a command; resolves with what opened beside the pockets.
const ask = async (p, line, label) => {
  await shut(p);
  await sleep(1000); // the server takes one try a second
  p.say(line);
  const from = p.events.length;
  return until(`${p.name} to see ${label}`, () => p.inventory?.other && label.test(p.inventory.other.label) && p.inventory.other)
    .catch(e => { throw new Error(`${e.message}, told ${JSON.stringify(p.notices(from))}`); });
};
// Asks and expects a refusal: nothing beside the pockets, and these words.
const refused = async (p, line, words) => {
  await shut(p);
  const from = p.events.length;
  await sleep(1100); // the server takes one try a second
  p.say(line);
  await p.told(words, from).catch(e => { throw new Error(`${e.message}, told ${JSON.stringify(p.notices(from))}`); });
  await sleep(300);
  if (p.inventory?.other) throw new Error(`${p.name} sees ${p.inventory.other.label}`);
};
const stash = async id => (await s.run(`t_stash ${id}`, /t_stash: (\[.*\])/))[1];

const bob = await play(s, 'bob', [0, 0, 10]), ann = await play(s, 'ann', [3, 3, 10]), cop = await play(s, 'cop', [200, 0, 10]);
const car = await own(s, bob);
await out(s, bob, car);
await park(bob, car.object, 0, 0, 0);
const trunkLabel = new RegExp(`^Trunk: Tulip ${car.plate}$`);

await test('the owner opens the trunk from the back, as big as a car', async () => {
  stand(bob, 0, -2.6); await sleep(400);
  const t = await ask(bob, '/trunk', trunkLabel);
  same([t.slots, t.maxWeight], [20, 50000], 'the size');
});

await test('not from the front, nor the side, nor from far, nor from inside', async () => {
  stand(bob, 0, 2.6); await sleep(400);
  await refused(bob, '/trunk', /Go round to the back/);
  stand(bob, 2.6, 0); await sleep(400);
  await refused(bob, '/trunk', /Go round to the back/);
  stand(bob, 0, -30); await sleep(400);
  await refused(bob, '/trunk', /no vehicle here/);
  stand(bob, 0, 0); sit(bob, car); await sleep(600);
  await refused(bob, '/trunk', /Get out of the vehicle/);
  getOut(bob); await sleep(400);
  // Turned round, its back is to the north now.
  await park(bob, car.object, 0, 0, 180);
  stand(bob, 0, 2.6); await sleep(400);
  await ask(bob, '/trunk', trunkLabel);
  stand(bob, 0, -2.6); await sleep(400);
  await refused(bob, '/trunk', /Go round to the back/);
  await park(bob, car.object, 0, 0, 0);
});

await test('somebody without a key is refused; a lent key opens it, and no more once taken back', async () => {
  stand(ann, 0.5, -2.6); stand(bob, 3, 0); await sleep(400);
  await refused(ann, '/trunk', /locked, and you have no key/);
  bob.ui = {}; bob.say('/keys'); await bob.choose('.'); await bob.choose('^Lend'); await bob.choose('^Ann');
  await ann.told(/lends you a key/);
  await ask(ann, '/trunk', trunkLabel);
  await sleep(200); await bob.choose('^Take back the key of Ann'); await bob.shut();
  await refused(ann, '/trunk', /locked/);
});

await test('the police on duty search it, off duty they don\'t; staff open it', async () => {
  await s.run(`setjob ${cop.id} police 1`, /job police/);
  stand(cop, -0.5, -2.6); await sleep(400);
  await until('off duty', () => cop.data.job.onDuty === false);
  await refused(cop, '/trunk', /locked/);
  await s.run(`t_duty ${cop.id}`); await until('on duty', () => cop.data.job.onDuty === true);
  await ask(cop, '/trunk', trunkLabel);
  await shut(cop); stand(cop, 200, 0);
  await s.run(`setgroup ${ann.id} admin`, /group admin/);
  await ask(ann, '/trunk', trunkLabel);
  await s.run(`setgroup ${ann.id} user`, /group user/);
  await refused(ann, '/trunk', /locked/);
});

await test('what is put in stays with the plate: stored, taken out again, and after a restart of xel_trunk', async () => {
  await s.run(`giveitem ${bob.id} water 3`, /water/);
  stand(bob, 0, -2.6); await sleep(400);
  await ask(bob, '/trunk', trunkLabel);
  bob.emit('xel:inv:move', 'player', slot(bob.inventory.player, 'water'), 'other', 0, 3);
  await until('the water in the trunk', () => items(bob.inventory.other).water === 3 && items(bob.inventory.player).water === 2);
  same(await stash(`trunk:${car.plate}`), '[water=3]', 'saved under the plate');
  await shut(bob);
  const before = car.object;
  await s.run(`t_recall ${car.id}`, /t_recall: in/);
  await out(s, bob, car);
  if (car.object === before) throw new Error('the same car');
  await park(bob, car.object, 0, 0, 0);
  stand(bob, 0, -2.6); await sleep(400);
  same(items(await ask(bob, '/trunk', trunkLabel)), { water: 3 }, 'taken out again');
  await shut(bob);
  await change(t => t);
  same(items(await ask(bob, '/trunk', trunkLabel)), { water: 3 }, 'after a restart');
  // Back to the pockets, through the core: nothing made twice.
  bob.emit('xel:inv:move', 'other', slot(bob.inventory.other, 'water'), 'player', 0, 3);
  await until('the water back', () => items(bob.inventory.player).water === 5 && !items(bob.inventory.other).water);
  await shut(bob);
});

await test('driven away with the trunk open: closed, and nothing gets in from where it stood', async () => {
  await s.run(`giveitem ${cop.id} water 1`, /water/);
  stand(cop, 0, -2.6); await sleep(400);
  await ask(cop, '/trunk', trunkLabel);
  const water = slot(cop.inventory.player, 'water');
  await park(bob, car.object, 60, 0, 0); // its owner drives it off
  cop.emit('xel:inv:move', 'player', water, 'other', 0, 1);
  await until('the trunk closed', () => !cop.inventory?.other);
  await sleep(300);
  same(await stash(`trunk:${car.plate}`), '[]', 'put in from afar');
  await shut(cop); stand(cop, 200, 0);
  await park(bob, car.object, 0, 0, 0);
});

await test('open, and they get in: closed; standing at it they stay put', async () => {
  stand(bob, 0, -2.6); await sleep(400);
  await ask(bob, '/trunk', trunkLabel);
  same(bob.inventory.still, true, 'held where they are');
  const from = bob.events.length;
  await sit(bob, car);
  await bob.next('xel:client:inventory', a => a[0].open === false, 4000, from);
  await getOut(bob); await sleep(400);
  await shut(bob);
  bob.emit('xel:inv:open');
  same((await until('the pockets', () => bob.inventory)).still, undefined, 'the pockets alone');
  await shut(bob);
});

await test('the glovebox: from the front seats only, small', async () => {
  stand(bob, 0, -2.6); await sleep(400);
  await refused(bob, '/glovebox', /Sit in a vehicle first/);
  try {
    sit(bob, car); await sleep(600);
    const g = await ask(bob, '/glovebox', new RegExp(`^Glovebox: Tulip ${car.plate}$`));
    same([g.slots, g.maxWeight], [5, 4000], 'the size');
    stand(bob, 40, 0); bob.order({ do: 'object', id: car.object }); await sleep(1500);
    if (!bob.inventory?.other) throw new Error('closed on the road');
    await shut(bob);
    stand(bob, 0, 0); bob.order({ do: 'object', id: car.object }); await sleep(600);
    stand(ann, 0, 0); sit(ann, car, 1);
    await s.run(`t_seats ${car.object} ${bob.id}:-1 ${ann.id}:1`, /t_seats: ok/); await sleep(700);
    await refused(ann, '/glovebox', /Only from the front seats/);
    sit(ann, car, 0);
    await s.run(`t_seats ${car.object} ${bob.id}:-1 ${ann.id}:0`, /t_seats: ok/); await sleep(700);
    await refused(ann, '/glovebox', /locked/);
    // A platform build that doesn't say who sits where: the driver alone.
    await s.run(`t_seats ${car.object} hide`, /t_seats: ok/);
    await refused(ann, '/glovebox', /Only from the front seats/);
  } finally {
    getOut(ann); getOut(bob); await sleep(700);
    stand(ann, 3, 3);
  }
});

await test('the actions menu (F5) has both lines, and opens the trunk at hand', async () => {
  stand(bob, 0, -2.6); await sleep(400); await shut(bob);
  let at = 0;
  const def = (await until('the actions menu', () => {
    if (bob.ui.kind === 'menu') return bob.ui;
    if (!bob.ui.kind && Date.now() - at > 700) { at = Date.now(); bob.emit('xel:actions'); }
  })).def;
  for (const line of ['The trunk here', 'The glovebox']) if (!def.items.some(i => i.label === line)) throw new Error(def.items.map(i => i.label));
  await bob.choose('^The trunk here$');
  await until('the trunk', () => trunkLabel.test(bob.inventory?.other?.label ?? ''));
  await shut(bob);
});

await test('the button in an open boot: checked on the server', async () => {
  let from = bob.events.length;
  stand(bob, 0, -20); await sleep(1200);
  bob.emit('xel_trunk:hello');
  same((await bob.next('xel_trunk:words', () => true, 4000, from)).args, ['Open the trunk'], 'the words');
  stand(bob, 0, -2.6);
  const [id, at] = (await bob.next('xel_trunk:at', a => a[0] === car.object, 4000, from)).args;
  same([Math.round(at.x), Math.round(at.y)], [0, -2], 'where the button goes'); // heading 0: its nose to the north
  from = bob.events.length;
  stand(bob, 0, 2.6);
  await bob.next('xel_trunk:at', a => a[0] === false, 4000, from);
  const sent = bob.events.filter(e => e.name === 'xel:client:actions').at(-1);
  if (sent?.args[0].find(x => x.id === 'xel_trunk/trunk')) throw new Error('still an action one aims at');
  stand(bob, 0, -2.6); await sleep(400); await shut(bob); await sleep(1100);
  bob.emit('xel_trunk:open', car.object);
  await until('the trunk', () => trunkLabel.test(bob.inventory?.other?.label ?? ''));
  await shut(bob);
  // From the front, whatever their game says; a car that isn't there; rubbish.
  stand(bob, 0, 2.6); await sleep(1100);
  from = bob.events.length;
  bob.emit('xel_trunk:open', car.object);
  await bob.told(/Go round to the back/, from);
  await sleep(1100); from = bob.events.length;
  bob.emit('xel_trunk:open', 999999);
  await bob.told(/no vehicle here/, from);
  for (const junk of [null, -1, 'x', {}, 1.5]) bob.emit('xel_trunk:open', junk);
  await sleep(500);
  if (bob.inventory?.other) throw new Error('opened');
});

await test('the boot opens in the game that runs the car, and shuts when they walk away', async () => {
  stand(bob, 0, -2.6); await sleep(400);
  const from = bob.events.length;
  await ask(bob, '/trunk', trunkLabel);
  await bob.next('xel_trunk:boot', a => a[0] === car.object && a[1] === true, 4000, from);
  stand(bob, 0, -20);
  await bob.next('xel_trunk:boot', a => a[0] === car.object && a[1] === false, 4000, from);
  await shut(bob);
});

await test('a boot in front: from there alone, its button there', async () => {
  const at = from => bob.next('xel_trunk:at', a => typeof a[0] === 'number', 4000, from).then(e => e.args);
  const make = async (model, x, heading) => {
    const id = Number((await s.run(`t_street ${bob.id} ${model}`, /t_street: (\d+)/))[1]);
    await park(bob, id, x, 0, heading, model);
    stand(bob, x, -30); await sleep(1200);
    return id;
  };
  const spot = a => [a[0], Math.round(a[1].x * 10) / 10, Math.round(a[1].y * 10) / 10];
  const thrax = await make(THRAX, 100, 0);
  let from = bob.events.length;
  stand(bob, 100, 2.6);
  same(spot(await at(from)), [thrax, 100, 1.6], 'the button in front');
  await sleep(1100); from = bob.events.length;
  bob.emit('xel_trunk:open', thrax);
  await until('its trunk', () => /^Trunk: Thrax$/.test(bob.inventory?.other?.label ?? ''));
  await bob.next('xel_trunk:boot', a => a[0] === thrax && a[1] === true, 4000, from);
  await shut(bob);
  await ask(bob, '/trunk', /^Trunk: Thrax$/);
  await shut(bob);
  from = bob.events.length;
  stand(bob, 100, -2.6);
  await bob.next('xel_trunk:at', a => a[0] === false, 4000, from);
  await bob.next('xel_trunk:boot', a => a[0] === thrax && a[1] === false, 4000, from);
  await refused(bob, '/trunk', /Go round to the front/);
  stand(bob, 102.6, 0); await sleep(400);
  await refused(bob, '/trunk', /Go round to the front/);
  // Turned a quarter: its nose to the west.
  await park(bob, thrax, 100, 0, 90, THRAX);
  stand(bob, 100, -30); await sleep(1200); from = bob.events.length;
  stand(bob, 97.4, 0);
  same(spot(await at(from)), [thrax, 98.4, 0], 'the button, turned');
  await s.run(`t_gone ${thrax}`);
});

await test('a config.luau from before: the boot in front still works, and has its words', async () => {
  await change(t => t.replace(/\tfront = \{[^}]*\},\n/, '').replace(/\t\tnotFront = .*\n/g, ''));
  const thrax = Number((await s.run(`t_street ${bob.id} ${THRAX}`, /t_street: (\d+)/))[1]);
  await park(bob, thrax, 100, 0, 0, THRAX);
  stand(bob, 100, -2.6); await sleep(400);
  await refused(bob, '/trunk', /Go round to the front/);
  stand(bob, 100, 2.6); await sleep(400);
  await ask(bob, '/trunk', /^Trunk: Thrax$/);
  await shut(bob);
  await s.run(`t_gone ${thrax}`);
  await change(t => t);
});

let street;
await test('sizes: a van is bigger, a bicycle has none, a model of its own', async () => {
  const van = Number((await s.run(`t_street ${bob.id} ${BURRITO}`, /t_street: (\d+)/))[1]);
  await park(bob, van, 20, 0, 0, BURRITO);
  stand(bob, 20, -3.5); await sleep(400);
  const t = await ask(bob, '/trunk', /^Trunk: Burrito$/);
  same([t.slots, t.maxWeight], [50, 250000], 'a van');
  await shut(bob);
  await s.run(`t_gone ${van}`);
  const bike = Number((await s.run(`t_street ${bob.id} ${BMX}`, /t_street: (\d+)/))[1]);
  await park(bob, bike, 40, 0, 0, BMX);
  stand(bob, 40, -1.5); await sleep(400);
  await refused(bob, '/trunk', /has no trunk/);
  await s.run(`t_gone ${bike}`);
  await change(t => t.replace('-- stanier = { slots = 25, maxWeight = 70000 },', 'tulip = { slots = 7, maxWeight = 9000, glovebox = false },'));
  stand(bob, 0, -2.6); await sleep(400);
  const own = await ask(bob, '/trunk', trunkLabel);
  same([own.slots, own.maxWeight], [7, 9000], 'its own');
  await shut(bob);
  sit(bob, car); await sleep(600);
  await refused(bob, '/glovebox', /has no glovebox/);
  getOut(bob); await sleep(400);
  // A glovebox alone: no trunk, unless something was left in it, which can only be taken out.
  await change(t => t.replace('tulip = { slots = 7, maxWeight = 9000, glovebox = false },', 'tulip = { trunk = false },'));
  stand(bob, 0, -2.6); await sleep(400);
  const before = await stash(`trunk:${car.plate}`);
  if (before === '[]') await s.run(`t_put water trunk:${car.plate}`, /t_put: true/);
  const left = await ask(bob, '/trunk', trunkLabel);
  same([left.slots, left.maxWeight], [1, 1], 'only to be emptied');
  await shut(bob);
  await s.run(`t_empty trunk:${car.plate}`, /t_empty: true/);
  await refused(bob, '/trunk', /has no trunk/);
  sit(bob, car); await sleep(600);
  await ask(bob, '/glovebox', /^Glovebox/);
  await shut(bob);
  getOut(bob); await sleep(400);
  await change(t => t.replace('tulip = { trunk = false },', '-- stanier = { slots = 25, maxWeight = 70000 },'));
});

await test('a vehicle without papers: a trunk as long as it lasts, shut by the platform\'s lock', async () => {
  street = Number((await s.run(`t_street ${bob.id}`, /t_street: (\d+)/))[1]);
  await park(bob, street, 60, 0, 0);
  await s.run(`giveitem ${bob.id} water 2`, /water/);
  stand(bob, 60, -2.6); await sleep(400);
  await ask(bob, '/trunk', /^Trunk: Tulip$/);
  bob.emit('xel:inv:move', 'player', slot(bob.inventory.player, 'water'), 'other', 0, 2);
  await until('the water in it', () => items(bob.inventory.other).water === 2);
  await shut(bob);
  same(await stash(`trunk:tmp:${street}`), '[water=2]', 'kept by its number');
  await s.run(`t_lock ${street} on`, /t_lock: true/);
  stand(ann, 60.5, -2.6); await sleep(400);
  await refused(ann, '/trunk', /locked/);
  await s.run(`t_lock ${street} off`, /t_lock: true/);
  same(items(await ask(ann, '/trunk', /^Trunk: Tulip$/)), { water: 2 }, 'anyone, unlocked');
  await shut(ann);
  // Kept through a restart of xel_trunk while the vehicle is still there.
  await change(t => t);
  same(await stash(`trunk:tmp:${street}`), '[water=2]', 'after a restart');
  await s.run(`t_gone ${street}`);
  for (let i = 0; ; i++) {
    if ((await stash(`trunk:tmp:${street}`)) === '[]') break;
    if (i > 10) throw new Error('still full once the vehicle is gone');
    await sleep(500);
  }
});

await test('without street trunks, a vehicle without papers has none', async () => {
  await change(t => t.replace('street = true', 'street = false'));
  const other = Number((await s.run(`t_street ${bob.id}`, /t_street: (\d+)/))[1]);
  await park(bob, other, 80, 0, 0);
  stand(bob, 80, -2.6); await sleep(400);
  await refused(bob, '/trunk', /has no trunk/);
  await s.run(`t_gone ${other}`);
  await change(t => t.replace('street = false', 'street = true'));
});

await test('French', async () => {
  await change(t => t.replace('locale = nil', 'locale = "fr"'));
  stand(bob, 0, 2.6); await sleep(400);
  await refused(bob, '/trunk', /Passez à l'arrière du véhicule/);
  await change(t => t.replace('locale = "fr"', 'locale = nil'));
});

await test('not a word of complaint', async () => { if (s.errors().length) throw new Error(s.errors().join('\n')); });
await s.remove();
finish();
