/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// Every resource together, as on an evening of play: an admin puts the map
// together, people buy, sell, work, get hurt. `node tests/evening.test.mjs [part of a name]`
import { Server, test, finish, until, sleep, root } from './harness.mjs';
import { readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const ALL = ['xel_core', 'xel_chat', 'xel_banking', 'xel_garage', 'xel_shops', 'xel_society', 'xel_jobs', 'xel_emotes', 'xel_clothing', 'xel_character', 'xel_id', 'xel_radio', 'xel_report', 'xel_keys', 'xel_repair', 'xel_fuel', 'xel_fishing', 'xel_grow', 'xel_delivery', 'xel_bills', 'xel_jail', 'xel_taxi', 'xel_rope', 'xel_ads', 'xel_dice', 'xel_template', 'xel_loading'];
const s = await new Server({
  ours: ALL,
  config: 'Config.debug = true\nConfig.weapons.wheel = false\nConfig.death.seconds = 60\nConfig.start.money = { cash = 1000, bank = 50000, dirty = 0 }'
    // The test players don't read the paint of a car as a game does: each new one has its own here, read after a second. A
    // paint put on before is lost.
    + `
local paint, made = {}, {}
local make = spawn_car
spawn_car = function(...) local object, why = make(...) if object then made[object] = now() end return object, why end
local function read(object) return now() - (made[object] or 0) > 1 end
car_looks = function(object)
	if not read(object) then return { kit = "0", parts = {} } end
	return paint[object] or { kit = "5", parts = { { "fdb508cb", string.format("%x", object) } } }
end
set_car_looks = function(object, looks) if not read(object) then return false, "too early" end paint[object] = looks print("LOOKS " .. object .. " " .. looks.parts[1][2]) return true end`,
  stocks: ['weapons'], // xel_chat takes the place of the platform's chat
  files: {
    'xel_template/resource.toml': t => t.replace('autostart = false', 'autostart = true'),
    // A car nobody has papers for, as other scripts make them.
    'xel_template/server.luau': t => t + '\nregister_command("freecar", function(src) spawn_car(src, "3d45e1e69ec09232", { handoff = true }) end)\n',
  },
}).start();
let ann, bob, cop, doc;
const at = { bank: [0, 0, 10], garage: [50, 0, 10], impound: [100, 0, 10], shop: [150, 0, 10], dealer: [200, 0, 10], office: [250, 0, 10], duty: [300, 0, 10], armoury: [350, 0, 10], stand: [400, 0, 10], ink: [450, 60, 10], cuts: [450, 120, 10], clothes: [450, 0, 10], spot: [212, 0, 10] };

const go = async (p, where) => { p.move(at[where]); await sleep(150); };
const use = async (p, type) => {
  const place = await until(`${p.name} to know of a ${type}`, () => p.places?.find(x => x.type === type));
  await sleep(750);
  p.ui = {};
  p.emit('xel:place:use', place.id);
};
const close = async p => { const ui = await until(p.name + ' to have a menu', () => p.ui.id && p.ui); p.ui = {}; p.emit('xel:ui:result', ui.id, false); };
// One step back, for a menu that says there is one; `close` leaves them all.
const back = async p => {
  const ui = await until(p.name + ' to have a menu under another', () => p.ui.kind === 'menu' && p.ui);
  if (ui.def.back !== true) throw new Error(`no way back from ${ui.def.title}`);
  p.ui = {}; p.emit('xel:ui:result', ui.id, 'back');
};
const nothing = async p => { await sleep(500); if (p.ui.id) throw new Error(`${p.ui.def.title} came back after it was closed`); };

await test('everything starts without a word of complaint', async () => {
  await s.line(/XEL .* ready/);
  await sleep(500);
  const out = await s.run('resources', /\d+ resources in/);
  for (const name of ALL) await s.line(new RegExp(`${name} .*running`));
  if (s.errors().length) throw new Error(s.errors().join('\n'));
});

await test('four people arrive', async () => {
  for (const [name, first] of [['ann', 'Ann'], ['bob', 'Bob'], ['cop', 'Carla'], ['doc', 'Dora']]) {
    const p = await s.join(name, at.bank);
    await p.hello();
    await p.create(first, 'Moss');
    if (name === 'ann') ann = p; else if (name === 'bob') bob = p; else if (name === 'cop') cop = p; else doc = p;
  }
  await s.run(`setgroup ${ann.id} admin`, /group admin/);
  await s.run(`setjob ${cop.id} police 4`, /job police, grade 4/);
  await s.run(`setjob ${doc.id} ambulance 2`, /job ambulance/);
});

await test('the admin builds the map by walking it', async () => {
  for (const [where, line, settings] of [
    ['bank', 'bank central Central bank'], ['garage', 'garage central Central garage'], ['impound', 'impound city City impound'],
    ['shop', 'shop corner Corner shop', ['stock general']], ['dealer', 'dealership north North cars', ['garage central']],
    // Where the dealership hands over what is bought: a car needs the room, so the admin doesn't end the walk on it.
    ['spot', 'vehiclespawn north In front'],
    ['office', 'office police Police office', ['job police']], ['duty', 'duty station Front desk', ['job police']],
    ['armoury', 'armoury station Armoury', ['job police']], ['stand', 'flyerstand first Flyers'],
    ['clothes', 'clothing main Wardrobe'], ['ink', 'tattoo main Ink'], ['cuts', 'barber main Cuts'],
  ]) {
    await go(ann, where);
    const from = ann.events.length;
    ann.say('/place add ' + line);
    const told = await ann.told(/^place (\d+):/, from);
    for (const x of settings ?? []) {
      const f = ann.events.length;
      ann.say(`/place set ${told.match(/\d+/)[0]} ${x}`);
      await ann.told(/= /, f);
    }
  }
  await until('bob to have the map', () => bob.places?.length === 12);
});

await test('bank: in, out, to someone else, and what happened', async () => {
  await go(bob, 'bank');
  await use(bob, 'bank');
  await bob.choose('^Deposit'); await bob.fill({ amount: 400 });
  await until('the deposit', () => bob.data.money.cash === 600 && bob.data.money.bank === 50400);
  await sleep(1000);
  await bob.choose('^Withdraw'); await bob.fill({ amount: 100 });
  await until('the withdrawal', () => bob.data.money.cash === 700 && bob.data.money.bank === 50300);
  await sleep(1000);
  await bob.choose('^Transfer'); await bob.fill({ to: ann.data.citizenid.toLowerCase(), amount: 300 });
  await bob.fill({});
  await until('the transfer', () => bob.data.money.bank === 50000 && ann.data.money.bank === 50300);
  await bob.choose('movements');
  const list = await until('the list', () => bob.ui.kind === 'menu' && /movements/.test(bob.ui.def.title) && bob.ui.def.items);
  if (!/Transfer/.test(list[0].label) || list[0].right !== '-$300') throw new Error(JSON.stringify(list[0]));
  await back(bob); await close(bob);
});

await test('bank: lies in the form change nothing', async () => {
  for (const lie of [{ amount: -50 }, { amount: 1e15 }, { amount: 0.5 }, { amount: 'x' }, { amount: null }, 'x', {}, { amount: { x: 1 } }, [1]]) {
    await use(bob, 'bank');
    await bob.choose('^Deposit'); await bob.fill(lie);
    await close(bob);
  }
  if (bob.data.money.bank !== 50000 || bob.data.money.cash !== 700) throw new Error(JSON.stringify(bob.data.money));
});

await test('bank: walking away with the form open', async () => {
  await use(bob, 'bank');
  await bob.choose('^Deposit');
  await until('the form', () => bob.ui.kind === 'dialog'); // leaving before it is there is another case: no form at all
  await go(bob, 'stand');
  const from = bob.events.length;
  await bob.fill({ amount: 100 });
  await bob.told(/walked away/i, from);
  if (bob.data.money.bank !== 50000) throw new Error('paid in from afar');
  await use(bob, 'bank');
  await bob.told(/Too far/, from);
});

await test('shop: pays once, gets the goods', async () => {
  await go(bob, 'shop');
  await use(bob, 'shop');
  await bob.choose('^Food and drink$'); await bob.choose('^Burger'); await bob.choose('^Take several$'); await bob.fill({ count: 3, account: 'cash' });
  await until('three burgers', () => bob.data.items.burger === 3 && bob.data.money.cash === 700 - 36);
  await sleep(1100); // the shop's pause; its list is open again
  await bob.choose('^Burger'); await bob.choose('^Pay in cash$');
  await until('one more, without a form', () => bob.data.items.burger === 4 && bob.data.money.cash === 700 - 48);
  await bob.shut();
});

await test('dealership to garage: buy, take out, drive, store', async () => {
  await go(bob, 'dealer');
  await sleep(1100); // a shop's pause between two purchases (found by BlackPhantomm)
  await use(bob, 'dealership');
  await bob.choose('sedans');
  const menu = await until('the cars', () => bob.ui.kind === 'menu' && /sedans/i.test(bob.ui.def.title) && bob.ui.def);
  const i = menu.items.findIndex(x => Number(x.right.replace(/\D/g, '')) <= 30000);
  const price = Number(menu.items[i].right.replace(/\D/g, '')), label = menu.items[i].label;
  const bank = bob.data.money.bank;
  bob.emit('xel:ui:result', bob.ui.id, i + 1); bob.ui = {};
  await bob.choose('bank');
  // Its papers name the garage the dealership picked.
  await bob.told(/is yours\. Its garage: Central garage \(central\)/);
  if (bob.data.money.bank !== bank - price) throw new Error('charged ' + (bank - bob.data.money.bank));
  // Handed over on the spot.
  const car = await until('the car', () => [...bob.objects.values()].find(o => o.owner === bob.id));
  await go(bob, 'garage');
  bob.order({ do: 'seat', object: car.id, seat: -1, model: car.model });
  bob.order({ do: 'object', id: car.id });
  bob.car = label;
  await sleep(3500); // the garage takes one thing at a time
  const mark = bob.events.length;
  await use(bob, 'garage');
  await until('the car to be gone, with its driver put down', () => !bob.objects.has(car.id), 3000);
  await bob.told(/is stored/, mark);
  await sleep(3500);
});

await test('a car parked at the garage is stored on foot', async () => {
  await use(bob, 'garage');
  await bob.choose(bob.car.replace(/[^\w ]/g, '.'));
  const car = await until('the car', () => [...bob.objects.values()].find(o => o.owner === bob.id));
  await sleep(3500);
  const mark = bob.events.length;
  await use(bob, 'garage');
  await bob.choose('^Store');
  await until('the car to be gone', () => !bob.objects.has(car.id), 4000);
  await bob.told(/is stored/, mark);
  await sleep(3500);
});

await test('/dv: the car next to you, the one you sit in, one without papers', async () => {
  let mark = bob.events.length;
  bob.say('/dv');
  await bob.told(/not allowed/, mark);
  await s.run(`setgroup ${bob.id} mod`, /group mod/);
  mark = bob.events.length;
  bob.say('/dv');
  await bob.told(/No car here/, mark);
  const out = async () => {
    await use(bob, 'garage');
    await bob.choose(bob.car.replace(/[^\w ]/g, '.'));
    return until('the car', () => [...bob.objects.values()].find(o => o.owner === bob.id));
  };
  let car = await out();
  mark = bob.events.length;
  bob.say('/dv');
  await bob.told(/back in its garage \(central\)/, mark);
  await until('it to be gone', () => !bob.objects.has(car.id));
  await sleep(3500);
  car = await out();
  bob.order({ do: 'seat', object: car.id, seat: -1, model: car.model });
  await sleep(400);
  mark = bob.events.length;
  bob.say('/dv');
  await bob.told(/back in its garage/, mark);
  await until('it to be gone, with someone in it', () => !bob.objects.has(car.id));
  await sleep(400);
  bob.say('/freecar');
  car = await until('a car without papers', () => [...bob.objects.values()].find(o => o.owner === bob.id));
  bob.order({ do: 'seat', object: car.id, seat: -1, model: car.model });
  await sleep(400);
  mark = bob.events.length;
  bob.say('/dv');
  await bob.told(/The car is taken away/, mark);
  await until('it to be gone', () => !bob.objects.has(car.id));
  bob.order({ do: 'seat', object: 0 });
  await s.run(`setgroup ${bob.id} user`, /group user/);
  await sleep(3500);
});

await test('/car, /dv with a radius, /suicide, /openinv me', async () => {
  let mark = ann.events.length;
  ann.say('/car thrxa'); await ann.told(/No vehicle is called/, mark);
  ann.say('/car maverick');
  let car = await until('the helicopter', () => [...ann.objects.values()].find(o => o.owner === ann.id));
  await ann.told(/Maverick brought here/, mark);
  await sleep(3500);
  ann.say('/car thrax');
  const next = await until('the next one', () => [...ann.objects.values()].find(o => o.owner === ann.id && o.id !== car.id));
  // Staff have as many as they ask for: the first one stays.
  await sleep(500);
  if (!ann.objects.has(car.id)) throw new Error('the first one went');
  mark = ann.events.length;
  ann.say('/dv 50'); await ann.told(/^2 vehicles taken away/, mark);
  await until('both to be gone', () => !ann.objects.has(next.id) && !ann.objects.has(car.id));
  mark = ann.events.length;
  ann.say('/dv 50'); await ann.told(/No car here/, mark);
  mark = ann.events.length; ann.street = 7;
  ann.say('/dv 50'); await ann.told(/^7 vehicles taken away/, mark); ann.street = 0;
  ann.say('/suicide'); await ann.next('xel:body:kill', () => true, 4000, mark);
  mark = ann.events.length;
  ann.say('/ped nobody_at_all'); await ann.told(/Nobody is called/, mark);
  ann.say('/ped a_m_x_aa_daywear_casual_mixed_mid_00'); await ann.next('xel:body:look', l => l[0] === '1daa0fb76a94fc2c', 3000, mark);
  ann.say('/openinv me'); await until('their own pockets', () => ann.inventory?.player && !ann.inventory.other);
  ann.emit('xel:inv:close');
});

await test('/car beside a vehicle of their own in use; a player still takes out one of theirs at a time', async () => {
  const annWas = ann.at, copWas = cop.at;
  await go(ann, 'garage'); await go(bob, 'garage'); await go(cop, 'garage');
  await s.run(`givevehicle ${ann.id} tulip Ann car`, /owns Ann car/);
  await use(ann, 'garage'); await ann.choose('^Ann car');
  const own = await until('her car', () => [...ann.objects.values()].find(o => o.owner === ann.id));
  ann.order({ do: 'seat', object: own.id, seat: -1, model: own.model });
  await sleep(1500);
  for (let i = 0; i < 2; i++) {
    const mark = ann.events.length;
    ann.say('/car thrax'); await ann.told(/Thrax brought here/, mark);
  }
  await until('her own and two more', () => [...ann.objects.values()].filter(o => o.owner === ann.id).length === 3);
  if (!ann.objects.has(own.id)) throw new Error('her own car went');
  ann.order({ do: 'seat', object: 0 });
  let mark = ann.events.length;
  ann.say('/dv 50'); await ann.told(/^3 vehicles taken away/, mark);
  await until('all of them to be gone', () => ![...ann.objects.values()].some(o => o.owner === ann.id));
  // A player: someone sits in the one they took out, and the next stays in.
  await s.run(`givevehicle ${bob.id} tulip Spare`, /owns Spare/);
  await sleep(3500);
  await use(bob, 'garage'); await bob.choose(bob.car.replace(/[^\w ]/g, '.'));
  const first = await until('his car', () => [...bob.objects.values()].find(o => o.owner === bob.id));
  cop.order({ do: 'seat', object: first.id, seat: -1, model: first.model });
  await sleep(3500);
  mark = bob.events.length;
  await use(bob, 'garage'); await bob.choose('^Spare');
  await bob.told(/Another vehicle of yours is in use/, mark);
  if ([...bob.objects.values()].filter(o => o.owner === bob.id).length !== 1) throw new Error('a second one came out');
  cop.order({ do: 'seat', object: 0 });
  mark = ann.events.length;
  ann.say('/dv 50'); await ann.told(/vehicles taken away/, mark);
  await until('his car to be gone', () => !bob.objects.has(first.id));
  ann.move(annWas); cop.move(copWas); await sleep(3500);
});

await test('/admin: a menu that does what the commands do, for those who may', async () => {
  let mark = bob.events.length;
  bob.say('/admin'); await bob.told(/not allowed/, mark);
  mark = ann.events.length;
  ann.say('/admin');
  await ann.choose('^Players'); await ann.choose('^Bob'); await ann.choose('^Pockets'); await ann.choose('^Give an item');
  // More than 60 things: the rest is on the next page.
  await ann.choose('^61-\\d+ / \\d+$'); await ann.choose('^Lockpick'); await ann.fill({ n: 2 });
  await until('two lockpicks', () => bob.data.items.lockpick === 2);
  const news = await bob.next('xel:client:items', l => l[0].some(i => i.name === 'lockpick' && i.by === 2 && i.label), 4000, 0);
  if (!news) throw new Error('not told');
  await back(ann);
  // The grades of a job are under the list of jobs, under the player's work, under the player, under the
  // players, under it all.
  await ann.choose('^Job, gang and group'); await ann.choose('^Set the job'); await ann.choose('^Police');
  await back(ann);
  const jobs = await until('the jobs again', () => ann.ui.kind === 'menu' && ann.ui.def);
  if (!/^Police/.test(jobs.items[jobs.at - 1].label)) throw new Error('not on the row they came from: ' + jobs.at);
  await back(ann); await back(ann); await back(ann); await back(ann);
  const first = await until('the first', () => ann.ui.kind === 'menu' && ann.ui.def);
  if (first.back) throw new Error('a way back from the first menu');
  await ann.choose('^Players'); await ann.choose('^Bob');
  await close(ann); await nothing(ann);
});

await test('/admin in parts: freeze, a message, the world, the staff log, other tools, a kick', async () => {
  ann.say('/admin');
  const top = await until('the parts', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Staff' && ann.ui.def);
  for (const part of ['Me', 'Players', 'Vehicles', 'Map', 'World', 'Server', 'Other tools']) {
    if (!top.items.some(i => i.label === part && i.description)) throw new Error('no ' + part + ': ' + top.items.map(i => i.label));
  }
  // Frozen: his game is told, he is told, the menu says it, and he may not do it himself.
  let mark = bob.events.length;
  await ann.choose('^Players'); await ann.choose('^Bob'); await ann.choose('^Freeze');
  await bob.next('xel:body:freeze', l => l[0] === true, 4000, mark); await bob.told(/froze you/, mark);
  const his = await until('his menu again', () => ann.ui.kind === 'menu' && /^Bob/.test(ann.ui.def.title) && ann.ui.def);
  if (!his.items.some(i => i.label === 'Let them move')) throw new Error('not shown frozen');
  mark = bob.events.length;
  bob.say(`/freeze ${ann.id}`); await bob.told(/not allowed/, mark);
  await ann.choose('^Let them move'); await bob.next('xel:body:freeze', l => l[0] === false, 4000, mark);
  mark = bob.events.length;
  await ann.choose('^Send a message'); await ann.fill({ text: 'Come to the desk' });
  await bob.told(/^Staff: Come to the desk$/, mark);
  await bob.next('chat:add', l => l[0]?.text === 'Staff: Come to the desk', 4000, mark);
  await close(ann); await nothing(ann);
  // The world, for everyone.
  ann.say('/admin'); await ann.choose('^World'); await ann.choose('^Time'); await ann.choose('^21:00');
  await ann.told(/Done, for everyone/);
  const world = await until('the world again', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'World' && ann.ui.def);
  if (!/^21:0/.test(world.items.find(i => i.label === 'Time').right)) throw new Error('time: ' + world.items.find(i => i.label === 'Time').right);
  // Another time, and no time given after all: that is no time badly written.
  mark = ann.events.length;
  await ann.choose('^Time'); await ann.choose('^Another time'); await close(ann);
  await until('the world once more', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'World');
  if (ann.events.slice(mark).some(e => /A time is written/.test(JSON.stringify(e)))) throw new Error('told how a time is written');
  await back(ann);
  // What staff did, newest first, and nothing to choose in it.
  await ann.choose('^Server'); await ann.choose('^Staff log');
  const log = await until('the log', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Staff log' && ann.ui.def.items);
  if (!/world: time 21:00/.test(log[0].label) || !log.some(l => /Bob .*: frozen/.test(l.label)) || !log.every(l => l.disabled)) throw new Error(JSON.stringify(log.slice(0, 3)));
  await back(ann); await back(ann);
  // Another resource's tool runs in her own game, and the menus go.
  mark = ann.events.length;
  await ann.choose('^Other tools');
  const tools = await until('the tools', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Other tools' && ann.ui.def.items);
  if (tools.some(i => i.label === '/me' || i.label === '/roll' || i.label === '/heal')) throw new Error('not tools of the staff: ' + tools.map(i => i.label));
  await ann.choose('^/reports$');
  await ann.next('xel:client:run', l => l[0] === 'reports', 4000, mark);
  await nothing(ann);
  // A kick, with what they are told. Someone of their own: whoever joins under a name again has its characters.
  const kim = await s.join('kim', at.bank);
  await kim.hello(); await kim.create('Kim', 'Rook');
  ann.say('/admin'); await ann.choose('^Players'); await ann.choose('^Kim'); await ann.choose('^Kick');
  await ann.fill({ reason: 'Read the rules' });
  await until('kim to be kicked', () => kim.gone);
  if (!/Read the rules/.test(kim.gone)) throw new Error('told: ' + kim.gone);
  await ann.told(/was kicked/);
  await nothing(ann);
});

await test('/place: a menu to put down, change, move and remove', async () => {
  ann.say('/place');
  await ann.choose('^Banks'); await ann.choose('^Cash machine'); await ann.choose('^Put one here');
  const form = await ann.fill({ name: 'corner', label: 'Corner machine', job: 'police' });
  if (!form.def.fields.some(f => f.name === 'job' && f.options.length > 3)) throw new Error('no jobs to choose');
  const place = await until('the machine', () => ann.places.find(p => p.label === 'Corner machine'));
  if (place.job !== 'police') throw new Error(JSON.stringify(place));
  await ann.choose('^Corner machine'); await ann.choose('^Change its settings');
  await ann.fill({ label: 'Pier machine', job: '', radius: '3' });
  await until('the change', () => ann.places.some(p => p.id === place.id && p.label === 'Pier machine' && !p.job && p.radius === 3));
  ann.move([ann.at[0] + 5, ann.at[1], ann.at[2]]); await sleep(400);
  await ann.choose('^Move it here');
  await until('the move', () => ann.places.some(p => p.id === place.id && Math.abs(p.x - ann.at[0]) < 0.5));
  await ann.choose('^Remove it'); await ann.fill({});
  await until('it to be gone', () => !ann.places.some(p => p.id === place.id));
  await close(ann);
  ann.move([ann.at[0] - 5, ann.at[1], ann.at[2]]);
});

await test('blips: made in /admin with an icon and a colour, only on the map, for everyone or one job', async () => {
  ann.say('/admin');
  await ann.choose('^Map'); await ann.choose('^Blips'); await ann.choose('^New blip here');
  const families = await ann.choose('^Shops');
  if (families.def.items.length !== 13 || !families.def.items.every(i => i.blip)) throw new Error('families: ' + JSON.stringify(families.def.items[0]));
  const icons = await ann.choose('^Gun shop');
  if (icons.def.title !== 'Shops' || !icons.def.items.every(i => i.blip)) throw new Error('icons without their picture');
  // A pin takes black, not grey: that is for icons without one.
  const colours = await ann.choose('^Red');
  if (colours.def.items.some(i => i.label === 'Grey') || !colours.def.items.some(i => i.label === 'Black')) throw new Error('colours of the other kind');
  await ann.fill({ label: 'Gun store', job: '' });
  const blip = await until('the blip', () => ann.places.find(p => p.label === 'Gun store'));
  if (!blip.mapOnly || blip.icon !== 'blip_store_gun' || blip.colour !== 'red' || blip.pin !== true || blip.job) throw new Error(JSON.stringify(blip));
  const list = await until('the blips again', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Blips' && ann.ui.def);
  if (list.items.find(i => i.label === 'Gun store')?.blip !== 'blip_store_gun') throw new Error('listed without its picture');
  await ann.choose('^Gun store'); await ann.choose('^Name and who sees it');
  await ann.fill({ label: 'Police armoury', job: 'police' });
  await until('the change', () => ann.places.some(p => p.id === blip.id && p.label === 'Police armoury' && p.job === 'police'));
  await ann.choose('^Colour'); await ann.choose('^Teal');
  await until('the colour', () => ann.places.some(p => p.id === blip.id && p.colour === 'teal'));
  // Another kind of icon: a colour it can't take becomes white.
  await ann.choose('^Colour'); await ann.choose('^Black');
  await ann.choose('^Icon'); await ann.choose('^Emojis'); await ann.choose('.');
  await until('the icon', () => ann.places.some(p => p.id === blip.id && p.icon.startsWith('blip_emoji') && p.pin === false && p.colour === 'white'));
  // Nothing to use there: the server says no to a game that tries.
  let mark = ann.events.length;
  ann.emit('xel:place:use', blip.id); await sleep(500);
  if (ann.events.slice(mark).some(e => e.name === 'xel:ui:menu' || e.name === 'xel:ui:dialog')) throw new Error('a blip was used');
  await ann.choose('^Remove it'); await ann.fill({});
  await until('it to be gone', () => !ann.places.some(p => p.id === blip.id));
  await close(ann);
  // The places' menu has none.
  ann.say('/place');
  const places = await until('the places', () => ann.ui.kind === 'menu' && ann.ui.def.title === 'Places' && ann.ui.def);
  if (places.items.some(i => i.label === 'Gun store' || i.label === 'Police armoury')) throw new Error('a blip among the places');
  await close(ann);
});

await test('gestures: the menu, a name, a word; eating has its own', async () => {
  let mark = bob.events.length;
  bob.say('/e dance_rock_high');
  let e = await bob.next('xel_emotes:play', () => true, 3000, mark);
  if (!/^ambient@scenarios@stand@dance@rock@high@(fe)?male_a@average@base$/.test(e.args[0]) || e.args[1] !== 'base') throw new Error(JSON.stringify(e.args));
  mark = bob.events.length;
  bob.say('/e no_such_thing'); await bob.told(/No gesture is called/, mark);
  bob.say('/e stop'); await bob.next('xel_emotes:stop', () => true, 3000, mark);
  bob.say('/emotes');
  let ui = await until('the menu', () => bob.ui.kind === 'menu' && bob.ui.def.title === 'Gestures' && bob.ui);
  if (!ui.def.items.some(i => i.label === 'Last ones')) throw new Error('no last ones');
  await bob.choose('^Dances'); await bob.choose('^Techno$'); await bob.choose('^Techno, wild');
  await bob.next('xel_emotes:play', l => /techno@max/.test(l[0]), 3000, mark);
  ui = await until('the list again', () => bob.ui.kind === 'menu' && bob.ui);
  if (!/^Techno, wild/.test(ui.def.items[ui.def.at - 1].label)) throw new Error('lost its place: ' + ui.def.at);
  if (ui.def.hold || ui.def.near) throw new Error('held, or tied to a place');
  await back(bob); await back(bob);
  await bob.choose('^Search'); await bob.fill({ text: 'yoga' });
  await bob.choose('yoga'); await bob.next('xel_emotes:play', l => /yoga/.test(l[0]), 3000, mark);
  await back(bob);
  // A big group opens on its parts; what is done one time says for how long.
  await bob.choose('^Talking with the hands'); await bob.choose('^Happy'); await bob.choose('^Happy, waving');
  e = await bob.next('xel_emotes:play', l => /^gameplay@gestures@/.test(l[0]), 3000, mark);
  if (e.args[2] !== 4000) throw new Error('no end: ' + JSON.stringify(e.args));
  await back(bob); await back(bob);
  await bob.choose('^Search'); await bob.fill({ text: 'dance WILD techno' });
  await bob.choose('^Techno, wild$');
  await close(bob); await nothing(bob);
  // A clip named for each sex is the one of who plays it, or the only one there is.
  mark = bob.events.length; await sleep(600);
  bob.say('/e tied'); e = await bob.next('xel_emotes:play', () => true, 3000, mark);
  if (!/@cower@male@normal@direct@zip_tied@1@idle$/.test(e.args[0]) || e.args[1] !== 'idle' || e.args[2] != null) throw new Error(JSON.stringify(e.args));
  // The key of the hands: up, then down again.
  mark = bob.events.length; await sleep(600);
  bob.emit('xel_emotes:hands'); await bob.next('xel_emotes:play', l => /^gameplay@locomotion@(fe)?male_type@arrest@handsup@unarmed@normal$/.test(l[0]) && l[1] === 'loop', 3000, mark);
  await sleep(600); if (bob.events.slice(mark).some(e => e.name === 'xel_emotes:stop')) throw new Error('down by itself');
  bob.emit('xel_emotes:hands'); await bob.next('xel_emotes:stop', () => true, 3000, mark);
  bob.emit('xel_emotes:ended'); await sleep(600);
  await s.run(`giveitem ${bob.id} burger 1`, /burger/);
  bob.emit('xel:inv:open'); const slot = (await until('the burger', () => bob.inventory?.player.items.find(i => i.name === 'burger'))).slot;
  mark = bob.events.length;
  bob.emit('xel:inv:use', slot); await bob.next('xel:body:anim', l => l[0] === 'burger', 3000, mark);
  bob.emit('xel:inv:close');
});

await test('clothes: tried on at once, paid once, put back when not paid', async () => {
  await go(bob, 'clothes');
  let from = bob.events.length;
  await use(bob, 'clothing'); await bob.told(/can't change clothes yet/, from);
  bob.emit('xel_clothing:hello', true);
  // A look from the street needs another body first.
  from = bob.events.length;
  await use(bob, 'clothing'); await bob.fill({});
  await bob.next('xel:body:look', l => l[0] === 'fbf1dae41545b75d', 3000, from);
  const cash = bob.data.money.cash;
  const worn = () => bob.events.filter(e => e.name === 'xel_clothing:wear').at(-1)?.args;
  await bob.choose('^Tops'); await bob.choose('^T-shirt 1$');
  await until('a T-shirt', () => worn()?.[1].length === 1);
  const tee = worn()[1][0];
  await bob.choose('^Colour 3'); await until('another colour', () => worn()[1][0] !== tee && worn()[1].length === 1);
  const third = worn()[1][0];
  const { near, reach } = (await until('the colours', () => bob.ui.def)).near ? bob.ui.def : {};
  if (!near || Math.abs(near.x - at.clothes[0]) > 1 || !(reach >= 3 && reach < 10)) throw new Error('a shop that stays open from afar: ' + JSON.stringify([near, reach]));
  await back(bob); await back(bob);
  await bob.choose('^Trousers'); await bob.choose('^Jeans 1$'); await until('jeans', () => worn()[1].length === 2);
  await back(bob); await back(bob);
  await bob.choose('^Pay \\$95'); await bob.fill({ account: 'cash' });
  await until('the money', () => bob.data.money.cash === cash - 95);
  if (bob.data.metadata.clothes.top !== third) throw new Error(JSON.stringify(bob.data.metadata.clothes));
  // A hat, not paid: everything as before, and the body set again to take it off.
  await use(bob, 'clothing'); await bob.choose('^Hats'); await bob.choose('^Cap 1$'); await until('a cap', () => worn()[1].length === 3);
  await close(bob);
  await until('the cap gone', () => worn()[1].length === 2 && worn()[2] === true);
  if (bob.data.money.cash !== cash - 95) throw new Error('charged for a hat that was put back');
  // Taking off is free, and kept.
  await use(bob, 'clothing'); await bob.choose('^Tops'); await bob.choose('^Take off'); await back(bob);
  await bob.choose('^Keep it'); await until('no top', () => bob.data.metadata.clothes.top === undefined && bob.data.metadata.clothes.legs);
  if (bob.data.money.cash !== cash - 95) throw new Error('charged for taking off');
  // Socks and gloves each have their place: both are worn, and each has its price.
  await use(bob, 'clothing'); await bob.choose('^Socks'); await bob.choose('^[A-Z].* 1$'); await until('socks', () => worn()[1].length === 2);
  await back(bob); await back(bob);
  await bob.choose('^Gloves'); await bob.choose('^[A-Z].* 1$'); await until('gloves too', () => worn()[1].length === 3);
  await back(bob); await back(bob);
  await bob.choose('^Pay \\$38'); await bob.fill({ account: 'cash' });
  await until('38 less', () => bob.data.money.cash === cash - 133);
  const { socks, gloves } = bob.data.metadata.clothes;
  if (!socks || !gloves) throw new Error(JSON.stringify(bob.data.metadata.clothes));
});

await test('a face of one\'s own: chosen once, checked by the server, worn again after coming back', async () => {
  const eve = await s.join('eve', at.bank);
  await eve.hello();
  let from = eve.events.length;
  await eve.create('Eve', 'Stone', { sex: 'f', model: 'face' });
  eve.emit('xel_character:hello', true);
  const open = (await eve.next('xel_character:open', () => true, 5000, from)).args[0];
  if (open.sex !== 'f' || open.name !== 'Eve Stone' || !open.look.face || !open.look.top) throw new Error(JSON.stringify(open.look));
  // A piece of nobody's list, a man's part and nonsense: what stays is whole and dressed.
  await sleep(1100);
  from = eve.events.length;
  eve.emit('xel_character:done', { ...open.look, top: 'deadbeef', beard: 'deadbeef', skin: 12, zzz: 'a' });
  const kept = (await eve.next('xel_character:close', l => l[1], 5000, from)).args[1];
  if (kept.top !== open.look.top || kept.beard || kept.zzz || typeof kept.skin !== 'string') throw new Error(JSON.stringify(kept));
  await until('the look', () => eve.data.metadata.look?.face === kept.face);
  // Any colour of a style is one of its choices, a part of the body may be left as it is, and a dress keeps
  // the top for when it comes off.
  const [first, second] = readFileSync(join(root, 'resources/xel_character/looks.luau'), 'utf8').split('\n\tf = {')[1].match(/top = \{.*?"([0-9a-f]{8}) ([0-9a-f]{8})/).slice(1);
  if (!first) throw new Error('no style');
  from = eve.events.length;
  await s.run('face ' + eve.id); await eve.next('xel_character:open', () => true, 5000, from);
  await sleep(1100);
  from = eve.events.length;
  eve.emit('xel_character:done', { ...kept, top: second, butt: 'deadbeef' });
  const coloured = (await eve.next('xel_character:close', l => l[1], 5000, from)).args[1];
  if (coloured.top !== second || coloured.butt) throw new Error(JSON.stringify(coloured));
  // The clothes shop keeps their face: it opens the same screen, for clothes only, and they pay for what is new.
  await go(eve, 'clothes');
  eve.emit('xel_clothing:hello', true);
  const shop = async () => { from = eve.events.length; await use(eve, 'clothing'); const o = (await eve.next('xel_character:open', () => true, 5000, from)).args[0]; await sleep(1100); return o; };
  const visit = await shop();
  if (visit.prices.socks !== 8 || visit.prices.gloves !== 30) throw new Error('socks and gloves: ' + JSON.stringify(visit.prices));
  if (visit.prices?.top !== 35 || visit.look.face !== kept.face) throw new Error(JSON.stringify(visit.prices));
  const cash = eve.data.money.cash;
  from = eve.events.length;
  eve.emit('xel_character:done', { ...coloured, top: first, hair: undefined });
  const bought = (await eve.next('xel_character:close', l => l[1], 5000, from)).args[1];
  if (bought.top !== first || bought.hair !== coloured.hair) throw new Error('a shop changed more than clothes');
  await until('the money', () => eve.data.money.cash === cash - 35);
  // Out again without a thing: nothing changed, nothing paid, and what comes after is not listened to.
  await shop();
  from = eve.events.length;
  eve.emit('xel_character:leave');
  await eve.next('xel_character:close', l => !l[1], 5000, from);
  eve.emit('xel_character:done', { ...bought, top: second });
  await sleep(400);
  if (eve.data.metadata.look.top !== first || eve.data.money.cash !== cash - 35) throw new Error('changed after leaving');
  // A tattoo parlour sells tattoos, a barber hair: whatever else is sent stays as it was. Taking off is free.
  const women = readFileSync(join(root, 'resources/xel_character/looks.luau'), 'utf8').split('\n\tf = {')[1];
  const [ink] = women.match(/tattooleft = \{.*?"([0-9a-f]{8})/s).slice(1);
  const visitTo = async type => { from = eve.events.length; await use(eve, type); const o = (await eve.next('xel_character:open', () => true, 5000, from)).args[0]; await sleep(1100); from = eve.events.length; return o; };
  const done = async look => { eve.emit('xel_character:done', look); return (await eve.next('xel_character:close', l => l[1], 5000, from)).args[1]; };
  await go(eve, 'ink');
  const parlour = await visitTo('tattoo');
  if (parlour.prices.tattooleft !== 300 || parlour.prices.top || parlour.prices.hair) throw new Error(JSON.stringify(parlour.prices));
  const inked = await done({ ...bought, tattooleft: ink, top: second, hair: undefined });
  if (inked.tattooleft !== ink || inked.top !== first || inked.hair !== bought.hair) throw new Error('a tattoo parlour changed more than tattoos');
  const wealth = () => eve.data.money.cash + eve.data.money.bank;
  await until('the tattoo is paid', () => eve.data.metadata.look.tattooleft === ink);
  const left = wealth();
  await go(eve, 'cuts');
  const chair = await visitTo('barber');
  if (chair.prices.hair !== 40 || chair.prices.tattooleft || chair.prices.top) throw new Error(JSON.stringify(chair.prices));
  const shaved = await done({ ...inked, hair: undefined, tattooleft: undefined, top: second });
  if (shaved.hair || shaved.tattooleft !== ink || shaved.top !== first) throw new Error('a barber changed more than hair: ' + JSON.stringify(shaved));
  await visitTo('barber');
  const again = await done({ ...shaved, hair: kept.hair });
  if (again.hair !== kept.hair) throw new Error('no hair');
  await until('the hair is paid, not the shave', () => wealth() === left - 40);
  // A hat bought is a thing in the pockets, worn; used, it comes off and goes on; dropped, it is gone from the head. Full pockets buy nothing.
  {
    const hats = women.match(/\n\t\t\that = \{([\s\S]*?)\n\t\t\t\}|\that = \{([^}]*)\}/).slice(1).find(Boolean).match(/[0-9a-f]{8}/g);
    const hat = hats.find(h => h !== eve.data.metadata.look.hat), thing = () => eve.inventory?.player.items.find(i => i.name === 'wear_hat');
    const look = async () => { eve.emit('xel:inv:close'); await sleep(600); eve.inventory = null; eve.emit('xel:inv:open'); return until('the pockets', () => eve.inventory?.player); };
    const before = eve.data.metadata.look, rich = wealth();
    await go(eve, 'clothes'); await shop(); from = eve.events.length; await done({ ...before, hat });
    await until('the hat', () => eve.data.metadata.look.hat === hat && eve.data.items.wear_hat === 1);
    if (wealth() >= rich) throw new Error('a hat for nothing');
    await look(); if (!thing()?.worn || thing().wear !== 'hat' || thing().metadata?.piece) throw new Error(JSON.stringify(thing()));
    eve.emit('xel:inv:use', thing().slot); await until('off', () => !eve.data.metadata.look.hat && thing() && !thing().worn);
    await sleep(700); eve.emit('xel:inv:use', thing().slot); await until('on', () => eve.data.metadata.look.hat === hat && thing().worn);
    await sleep(700); eve.move([650, 0, 10]); await sleep(300); eve.emit('xel:inv:drop', thing().slot, 1); await until('gone from the head', () => !eve.data.metadata.look.hat && !eve.data.items.wear_hat);
    eve.emit('xel:inv:close');
    if (JSON.stringify({ ...before, hat: 0 }) !== JSON.stringify({ ...eve.data.metadata.look, hat: 0 }) && Object.keys(before).some(k => k !== 'hat' && before[k] !== eve.data.metadata.look[k])) throw new Error('something else came off');
    await sleep(1100);
  }
  // On duty they wear the uniform over their own clothes, off duty their own: what is kept never changes.
  const own = eve.data.metadata.look, clothes = async () => { const [, look, donor] = (await eve.next('xel_character:wear', () => true, 5000, from)).args; return { ...look, donor }; };
  from = eve.events.length;
  await s.run(`setjob ${eve.id} police 0`, /job police/);
  if (!eve.data.job.onDuty) eve.say('/duty');
  const uniform = await clothes();
  if (uniform.uniform1 !== 'be70fc2b' || !uniform.donor || uniform.hair !== own.hair || uniform.top || uniform.shoes) throw new Error(JSON.stringify(uniform));
  await sleep(1100);
  from = eve.events.length; eve.ui = {}; eve.emit('xel:jobmenu'); await eve.choose('uniform');
  if ((await clothes()).top !== own.top) throw new Error('the uniform stays on');
  await sleep(1100);
  from = eve.events.length; eve.ui = {}; eve.emit('xel:jobmenu'); await eve.choose('uniform');
  if ((await clothes()).uniform1 !== 'be70fc2b') throw new Error('no uniform any more');
  from = eve.events.length;
  await s.run(`setjob ${eve.id} unemployed`, /unemployed/);
  const after = await clothes();
  if (after.top !== own.top || after.uniform1 || after.donor || JSON.stringify(eve.data.metadata.look) !== JSON.stringify(own)) throw new Error('the uniform was kept');
  // The staff put a uniform together on the same screen: for a job, from a grade, and their own clothes stay.
  await s.run(`setgroup ${eve.id} admin`, /group admin/);
  await sleep(1100);
  const compose = async line => { from = eve.events.length; eve.say(line); const o = (await eve.next('xel_character:open', () => true, 5000, from)).args[0]; await sleep(1100); from = eve.events.length; return o; };
  const bench = await compose('/uniform mechanic 1');
  if (!bench.work || bench.prices.top !== 0 || bench.prices.glasses !== undefined || bench.prices.hair !== undefined) throw new Error(JSON.stringify(bench.prices));
  const wealthy = wealth();
  eve.emit('xel_character:done', { ...bench.look, top: second, hair: undefined, glasses: undefined });
  await eve.told(/The uniform is kept/, from);
  if (JSON.stringify(eve.data.metadata.look) !== JSON.stringify(own) || wealth() !== wealthy) throw new Error('the staff changed clothes, or paid');
  await sleep(300);
  let asked = 0; // going on and off has a pause of its own
  const onDuty = () => until('on duty', () => { if (eve.data.job.onDuty) return true; if (Date.now() - asked > 2500) { asked = Date.now(); eve.say('/duty'); } }, 20000);
  // An apprentice has none; a mechanic has it, and after a restart of the resource too.
  await s.run(`setjob ${eve.id} mechanic 0`, /job mechanic/);
  await until('the job', () => eve.data.job.name === 'mechanic' && eve.data.job.grade.level === 0); await sleep(300);
  await onDuty(); await sleep(500);
  if (eve.events.slice(from).some(e => e.name === 'xel_character:wear')) throw new Error('a uniform below its grade');
  from = eve.events.length;
  await s.run(`setjob ${eve.id} mechanic 1`, /job mechanic/);
  await until('the job', () => eve.data.job.name === 'mechanic' && eve.data.job.grade.level === 1); await sleep(300);
  await onDuty();
  const overall = await clothes();
  if (overall.top !== second || overall.hair !== own.hair || overall.glasses !== own.glasses || overall.uniform1) throw new Error(JSON.stringify(overall));
  await s.run('restart xel_character', /xel_character/); await sleep(1500);
  from = eve.events.length; eve.emit('xel_character:hello', true);
  if ((await clothes()).top !== second) throw new Error('forgotten by a restart');
  from = eve.events.length; eve.say('/uniform mechanic 1 off');
  if ((await clothes()).top !== own.top) throw new Error('still in uniform');
  from = eve.events.length; eve.say('/uniform mechanic 9'); await eve.told(/no such grade/, from);
  await s.run(`setgroup ${eve.id} user`, /group user/);
  from = eve.events.length; eve.say('/uniform police'); await sleep(600);
  if (eve.events.slice(from).some(e => e.name === 'xel_character:open')) throw new Error('open to everyone');
  await s.run(`setjob ${eve.id} unemployed`, /unemployed/);
  await go(eve, 'bank');
  // Nobody asked for the screen: nothing more is taken.
  await sleep(1100);
  eve.emit('xel_character:done', { ...kept, hair: undefined });
  await sleep(400);
  if (eve.data.metadata.look.hair !== kept.hair) throw new Error('changed with no screen open');
  // Away and back.
  eve.say('/logout');
  await until('the list', () => eve.characters && !eve.data);
  await sleep(1100);
  from = eve.events.length;
  await eve.select();
  eve.emit('xel_character:hello', true);
  const worn = (await eve.next('xel_character:wear', () => true, 5000, from)).args;
  if (worn[0] !== 'f' || worn[1].face !== kept.face) throw new Error(JSON.stringify(worn));
  await eve.leave();
});

await test('clothes only one of the street people has: taken when the owner says so, never sent to the core, gone when it is off again', async () => {
  const [, tops] = readFileSync(join(root, 'resources/xel_character/street_f.luau'), 'utf8').match(/\ttop = \[\[\n([\s\S]*?)\]\]/);
  const piece = tops.match(/@[1-9]\d* ([0-9a-f]{8})/)[1], file = join(s.dir, 'resources/xel_character/config.luau');
  const setting = async on => {
    writeFileSync(file, readFileSync(file, 'utf8').replace(/\tstreet = \w+,/, `\tstreet = ${on},`));
    await s.run('restart xel_character'); await sleep(1500);
  };
  const fay = await s.join('fay', at.bank);
  await fay.hello(); await fay.create('Fay', 'Reed', { sex: 'f', model: 'face' });
  let from;
  const face = async () => {
    from = fay.events.length; fay.emit('xel_character:hello', true); await sleep(1200);
    if (!fay.events.slice(from).some(e => e.name === 'xel_character:open')) await s.run('face ' + fay.id);
    const o = (await fay.next('xel_character:open', () => true, 5000, from)).args[0]; await sleep(1100); from = fay.events.length; return o;
  };
  const done = async look => { fay.emit('xel_character:done', look); return (await fay.next('xel_character:close', l => l[1], 5000, from)).args[1]; };
  const off = await face();
  if (off.street !== false) throw new Error('on by default');
  const usual = off.look.top;
  if ((await done({ ...off.look, top: piece })).top !== usual) throw new Error('taken while it is off');
  await setting(true);
  const on = await face();
  if (on.street !== true || (await done({ ...on.look, top: piece })).top !== piece) throw new Error('not taken');
  await until('it is kept', () => fay.data.metadata.look?.top === piece);
  // What the core makes them from, in the list of characters: a whole person, without what it can't show.
  fay.say('/logout'); await until('the list', () => fay.characters && !fay.data);
  const { pieces, whole } = fay.characters.list[0];
  if (pieces.some(p => p.startsWith(piece)) || !pieces.some(p => p.startsWith(usual))) throw new Error('what the core makes: ' + pieces);
  // And the same with the piece on, and who has it, for a game that can bring them.
  if (!whole?.pieces.some(p => p.startsWith(piece)) || whole.donors.length !== 1 || !/^[0-9a-f]{16}$/.test(whole.donors[0])) throw new Error('with the piece on: ' + JSON.stringify(whole));
  await sleep(1100); from = fay.events.length;
  await fay.select(); fay.emit('xel_character:hello', true);
  if ((await fay.next('xel_character:wear', () => true, 5000, from)).args[1].top !== piece) throw new Error('not worn after coming back');
  await setting(false);
  from = fay.events.length; fay.emit('xel_character:hello', true);
  if ((await fay.next('xel_character:wear', () => true, 5000, from)).args[1].top !== usual) throw new Error('bare, or still worn, once it is off');
  await fay.leave();
});

await test('a boss sees the company money, and a call to 911 reaches its caller on duty', async () => {
  let mark = bob.events.length;
  await s.run(`setjob ${bob.id} police 4`, /police/);
  await bob.next('xel:client:society', l => typeof l[0] === 'number', 4000, mark);
  if (!bob.data.job.onDuty) { bob.say('/duty'); await until('duty', () => bob.data.job.onDuty); }
  mark = bob.events.length;
  bob.say('/call911 smoke on the pier'); await bob.told(/smoke on the pier/, mark); await bob.told(/call went out/, mark);
  mark = bob.events.length;
  await s.run(`setjob ${bob.id} unemployed`, /unemployed/);
  await bob.next('xel:client:society', l => typeof l[0] !== 'number', 4000, mark);
});

await test('two characters never have the same name; needs are there again after coming back, and the hands are empty', async () => {
  const carl = await s.join('carl', at.bank);
  await carl.hello();
  carl.emit('xel:char:create', { firstname: 'bob', lastname: 'MOSS', dob: '1990-05-17', sex: 'm', nationality: 'American', model: 'casual' });
  await carl.next('xel:client:charactersError', l => /already has that name/.test(l[0]), 4000, 0);
  await sleep(1100);
  await carl.create('Carl', 'Moss');
  // Without the wheel, guns are in the pockets with the rest.
  await s.run(`clearinventory ${carl.id}`);
  await s.run(`giveitem ${carl.id} pistol`, /pistol/);
  await s.run(`addmoney ${carl.id} cash 1`, /cash/);
  carl.emit('xel:inv:open');
  const gun = await until('the pistol', () => carl.inventory?.player.items.find(i => i.name === 'pistol'));
  if (gun.drawn) throw new Error('out already');
  carl.emit('xel:inv:use', gun.slot);
  await until('it to be out', () => carl.inventory?.player.items.find(i => i.name === 'pistol')?.drawn);
  // One out at a time: a second one puts it back in the pockets, and a click on the one out puts that away.
  await s.run(`giveitem ${carl.id} rifle`, /rifle/); await sleep(600);
  const items = async () => { carl.inventory = null; carl.emit('xel:inv:open'); return (await until('the pockets', () => carl.inventory)).player.items; };
  const drawn = async () => (await items()).filter(i => i.drawn).map(i => i.name).join();
  const slot = (await items()).find(i => i.name === 'rifle').slot, from = carl.events.length;
  carl.emit('xel:inv:use', slot);
  await until('the pistol taken back', () => carl.events.slice(from).some(x => (x.name ?? x.event) === 'xel:body:disarm' && JSON.stringify(x.args).includes('362c337e')));
  await sleep(500); if (await drawn() !== 'rifle') throw new Error('out: ' + await drawn());
  carl.emit('xel:inv:use', slot); await sleep(700); if (await drawn() !== '') throw new Error('not put away: ' + await drawn());
  carl.emit('xel:inv:use', gun.slot); await sleep(700); if (await drawn() !== 'pistol') throw new Error('not out again: ' + await drawn());
  carl.say('/logout');
  await until('the list', () => carl.characters && !carl.data);
  const mark = carl.events.length;
  await carl.select();
  await sleep(7000); // weapons were given back from 5 s after the spawn, one each 3 s
  if (carl.events.slice(mark).some(x => x.event === 'weapons:apply')) throw new Error('a weapon put back in the hand');
  carl.inventory = null; // the one seen before the logout
  carl.emit('xel:inv:open');
  const kept = await until('the pistol kept', () => carl.inventory?.player.items.find(i => i.name === 'pistol'));
  if (kept.drawn) throw new Error('still marked as out');
  if (typeof carl.data.metadata.hunger !== 'number') throw new Error('no hunger kept');
  await carl.leave();
});

await test('a car left somewhere is fetched by the impound, for money', async () => {
  await go(bob, 'garage');
  await use(bob, 'garage');
  await bob.choose(bob.car.replace(/[^\w ]/g, '.'));
  const car = await until('the car', () => [...bob.objects.values()].find(o => o.owner === bob.id));
  await go(bob, 'impound');
  await sleep(3500);
  const money = bob.data.money.bank + bob.data.money.cash;
  await use(bob, 'impound');
  await bob.choose(bob.car.replace(/[^\w ]/g, '.'));
  await bob.choose('bank');
  await until('the old one to be gone', () => !bob.objects.has(car.id));
  if (bob.data.money.bank + bob.data.money.cash >= money) throw new Error('free of charge');
});

await test('a car keeps its paint from one outing to the next', async () => {
  // The same car came out of the garage, and again from the impound.
  const seen = s.lines.filter(l => /LOOKS /.test(l)).map(l => l.match(/LOOKS (\d+) (\w+)/).slice(1)).slice(-2);
  if (seen.length !== 2 || seen[0][1] !== seen[1][1] || seen[0][0] === seen[1][0]) throw new Error(JSON.stringify(seen));
});

await test('the impound brings a paid car out at once, at the spot the player picks or the nearest free one', async () => {
  // Two spots of the impound: its name, then its name and -2.
  for (const [name, x] of [['city', 110], ['city-2', 120]]) {
    ann.move([x, 0, 10]); await sleep(150);
    const from = ann.events.length;
    ann.say(`/place add vehiclespawn ${name}`);
    await ann.told(/^place \d+:/, from);
  }
  const xOf = o => Array.isArray(o.pos) ? o.pos[0] : o.pos?.x;
  const fetch = async () => {
    await go(bob, 'impound');
    await sleep(3500);
    const before = [...bob.objects.values()].find(o => o.owner === bob.id);
    await use(bob, 'impound');
    await bob.choose(bob.car.replace(/[^\w ]/g, '.'));
    await bob.choose('bank');
    const ui = await until('where it comes out', () => bob.ui.kind === 'menu' && bob.ui.def.title === 'Where should it be brought?' && bob.ui);
    return { before, ui };
  };
  // Ann stands on the second spot: it says so, and still comes first when picked.
  let { before, ui } = await fetch();
  const labels = ui.def.items.map(i => i.label);
  if (labels.join('|') !== 'Spot 1|Spot 2|Leave it at: Central garage') throw new Error(JSON.stringify(labels));
  if (ui.def.items[0].description || !/Somebody is there/.test(ui.def.items[1].description)) throw new Error(JSON.stringify(ui.def.items));
  const told = bob.events.length;
  await bob.choose('^Spot 2');
  let car = await until('the car at the second spot', () => [...bob.objects.values()].find(o => o.owner === bob.id && o.id !== before?.id && Math.abs(xOf(o) - 120) < 3));
  await bob.told(/is ready/, told);
  // Closed: the nearest free one. Ann now stands on the first.
  ann.move([110, 0, 10]);
  ({ before, ui } = await fetch());
  await close(bob);
  car = await until('the car at the free spot', () => [...bob.objects.values()].find(o => o.owner === bob.id && o.id !== before?.id && Math.abs(xOf(o) - 120) < 3));
  // Left in the garage: it doesn't come out.
  ann.move(at.bank);
  ({ before, ui } = await fetch());
  const mark = bob.events.length;
  await bob.choose('^Leave it at');
  await bob.told(/is yours again\. It waits at: Central garage$/, mark);
  await sleep(600);
  if ([...bob.objects.values()].some(o => o.owner === bob.id && o.id !== before?.id)) throw new Error('it came out all the same');
});

await test('company: hiring, the account, and no acting above one\'s grade', async () => {
  await s.run(`setjob ${cop.id} police 4`, /police/);
  await go(cop, 'office'); bob.move([251, 0, 10]); await sleep(200);
  await use(cop, 'office');
  await cop.choose('Pay in'); await cop.fill({ amount: 2000, account: 'bank' });
  await until('the money', () => cop.data.money.bank === 48000);
  await sleep(1000);
  await cop.choose('Hire'); await cop.choose('Bob');
  const ask = await until('the offer', () => bob.ui.kind === 'dialog' && bob.ui);
  if (!/Job offer/.test(ask.def.title)) throw new Error(ask.def.title);
  await bob.fill({});
  await until('bob to be hired', () => bob.data.job.name === 'police');
  bob.ui = {};
  const from = bob.events.length;
  await sleep(800);
  bob.say('/company');
  await bob.told(/Only the boss/, from);
});

await test('police: duty, cuffs, a search, a fine', async () => {
  await go(cop, 'duty');
  if (cop.data.job.onDuty) throw new Error('on duty already');
  await use(cop, 'duty');
  await until('on duty', () => cop.data.job.onDuty === true);
  await go(cop, 'armoury'); await use(cop, 'armoury');
  await cop.choose('^Equipment$'); await cop.choose('Handcuffs');
  await until('handcuffs', () => cop.data.items.handcuffs >= 1);
  ann.move([350.5, 0, 10]); await sleep(200);
  const progress = async (p, ms) => { const e = await p.next('xel:ui:progress', () => true, 5000, 0); p.events = p.events.filter(x => x !== e); await sleep(ms); p.emit('xel:ui:result', e.args[0], true); };
  // Handcuffs at once, without a bar.
  // A pistol of her own in her hand, which nothing takes away on its own.
  await s.run(`giveitem ${ann.id} pistol 1`, /pistol/i);
  ann.order({ do: 'hold', weapon: '362c337e' });
  let hand = ann.events.length;
  await sleep(600);
  const emptied = e => (e.name === 'xel:body:putaway' && e.args[0] === '362c337e') || (e.name === 'weapons:apply' && e.args[0] === '5595784f');
  if (ann.events.slice(hand).some(emptied)) throw new Error('the hand emptied before the handcuffs');
  let from = cop.events.length;
  hand = ann.events.length;
  cop.say(`/cuff ${ann.id}`);
  await until('ann in handcuffs', () => ann.data.metadata.cuffed === true);
  if (cop.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar for handcuffs');
  // The officer's gesture; her game's settings and her empty hand.
  await cop.next('xel_jobs:gesture', a => a[0]?.clip === 'base' && a[0].ms === 2500, 4000, from);
  await until('her hand emptied', () => ann.events.slice(hand).some(emptied), 4000);
  ann.order({ do: 'hold', weapon: '5595784f' });
  await s.run(`removeitem ${ann.id} pistol 1`, /pistol/i);
  const asked = ann.events.length;
  ann.emit('xel_jobs:cuffsAsk');
  await ann.next('xel_jobs:cuffs', a => a[0]?.freeze === true && a[0].pose?.clip === 'idle', 4000, asked);
  // Her fists and shoves hurt nobody, whatever her game lets through.
  let hits = cop.events.length;
  ann.order({ do: 'hit', target: cop.id, weapon: '5595784f', kind: 'melee' });
  ann.order({ do: 'hit', target: cop.id, weapon: '5595784f', kind: 'push' });
  ann.order({ do: 'hit', target: cop.id, weapon: '362c337e' });
  await sleep(600);
  if (cop.events.slice(hits).some(e => e.event === 'impact')) throw new Error('a hit from someone in handcuffs');
  ann.inventory = null; ann.emit('xel:inv:open'); await sleep(400);
  if (ann.inventory) throw new Error('reaches into her pockets in handcuffs');
  const tied = ann.events.length;
  ann.say(`/givecash ${cop.id} 5`);
  await ann.told(/hands cuffed/, tied);
  cop.say(`/search ${ann.id}`);
  await progress(cop, 4100);
  await until('her pockets', () => cop.inventory?.other?.items.some(i => i.name === 'phone'));
  const phone = cop.inventory.other.items.find(i => i.name === 'phone');
  cop.emit('xel:inv:move', 'other', phone.slot, 'player', 0, 1);
  await until('the phone to change hands', () => !ann.data.items.phone && cop.data.items.phone === 2);
  cop.emit('xel:inv:close');
  from = cop.events.length;
  cop.say(`/uncuff ${ann.id}`);
  await until('ann free', () => !ann.data.metadata.cuffed);
  if (cop.events.slice(from).some(e => e.name === 'xel:ui:progress')) throw new Error('a bar for handcuffs');
  hits = cop.events.length;
  ann.order({ do: 'hit', target: cop.id, weapon: '5595784f', kind: 'melee' });
  await until('a fist to land, once free', () => cop.events.slice(hits).some(e => e.event === 'impact'));
  const bank = ann.data.money.bank;
  ann.ui = {};
  cop.say(`/fine ${ann.id} 250 parked on the beach`);
  await ann.fill({});
  await until('the fine paid', () => ann.data.money.bank === bank - 250);
  // Refused: nothing is taken, and it is in their bills. (Ten seconds between two fines of one officer.)
  await sleep(10200);
  ann.ui = {};
  cop.say(`/fine ${ann.id} 90 loud music`);
  const paper = await until('the second fine', () => ann.ui.kind === 'dialog' && ann.ui);
  ann.emit('xel:ui:result', paper.id, false);
  await cop.told(/won't pay now: .*90.* is in their bills/);
  if (ann.data.money.bank !== bank - 250) throw new Error('taken all the same');
  ann.ui = {}; ann.say('/bills');
  const owed = await until('the bills', () => ann.ui.kind === 'menu' && ann.ui);
  if (!JSON.stringify(owed.def).includes('90')) throw new Error(JSON.stringify(owed.def));
  await ann.shut();
  // Too early to be true.
  cop.inventory = null;
  ann.ui = {};
  cop.say(`/search ${ann.id}`);
  await ann.fill({}); // free: asked first
  await sleep(200);
  await progress(cop, 100);
  await sleep(400);
  if (cop.inventory?.other) throw new Error('searched in no time');
});

await test('someone goes down: the call, the rescue', async () => {
  doc.say('/duty');
  await until('the doctor on duty', () => doc.data.job.onDuty === true);
  const from = doc.events.length;
  bob.order({ do: 'died', weapon: '362c337e' });
  await until('bob down', () => bob.data.metadata.isDead === true);
  await until('the doctor to hear of it', () => doc.notices(from).length > 0);
  await s.run(`giveitem ${doc.id} medkit 1`, /medkit/);
  doc.move([bob.at[0] + 0.5, bob.at[1], bob.at[2]]); await sleep(200);
  const mark = doc.events.length;
  doc.say(`/rescue ${bob.id}`);
  const bar = await doc.next('xel:ui:progress', () => true, 5000, mark);
  await sleep(bar.args[1].ms + 50);
  const b = bob.events.length;
  doc.emit('xel:ui:result', bar.args[0], true);
  await bob.next('xel:body:revive', () => true, 5000, b);
  await until('bob up', () => bob.data.metadata.isDead === false);
  await sleep(300); // on their feet in their game too
});

await test('down is down until we say so', async () => {
  let from = bob.events.length;
  bob.order({ do: 'died', weapon: '362c337e' });
  await bob.next('xel:client:death', l => l[0].visible && l[0].seconds > 0, 4000, from);
  await sleep(2200);
  if (bob.data.metadata.isDead !== true) throw new Error('up by themselves');
  from = bob.events.length;
  bob.order({ do: 'died', weapon: '362c337e' }); // hurt again on the ground
  await sleep(500);
  if (bob.events.slice(from).some(e => e.name === 'xel:client:death')) throw new Error('the wait began again');
  ann.say(`/revive ${bob.id}`);
  await bob.next('xel:client:death', l => l[0].visible === false, 3000, from);
  await until('bob up', () => bob.data.metadata.isDead === false);
  bob.order({ do: 'respawned' }); await sleep(300);
});

await test('chat: those around hear you, by your character\'s name; the others don\'t', async () => {
  const heard = (p, from, kind, text) => p.events.slice(from).find(e => e.name === 'chat:add' && e.args[0].kind === kind && text.test(e.args[0].text))?.args[0];
  const hears = (p, from, kind, text) => until(`${p.name} to hear ${text}`, () => heard(p, from, kind, text));
  const PAUSE = 2050; // xel_chat's pause between two lines of a player, 2 s, and a little
  ann.move([500, 0, 10]); bob.move([505, 0, 10]); doc.move([600, 0, 10]);
  await sleep(300);
  const from = { ann: ann.events.length, bob: bob.events.length, doc: doc.events.length };
  ann.emit('xel_chat:say', '  Nice evening.  ');
  const line = await hears(bob, from.bob, 'near', /^Nice evening\.$/);
  if (line.author !== 'Ann Moss') throw new Error(JSON.stringify(line));
  await hears(ann, from.ann, 'near', /Nice/);
  await sleep(PAUSE);
  ann.say('/me looks at the sea');
  await hears(bob, from.bob, 'me', /looks at the sea/);
  await sleep(PAUSE);
  ann.say('/do The sea is calm');
  await hears(bob, from.bob, 'do', /calm/);
  await sleep(PAUSE);
  if (heard(doc, from.doc, 'near', /./) || heard(doc, from.doc, 'me', /./) || heard(doc, from.doc, 'do', /./)) throw new Error('heard 100 metres away');
  ann.say('/ooc back in five');
  const far = await hears(doc, from.doc, 'say', /back in five/);
  if (far.tag?.text !== 'Admin') throw new Error('tag: ' + JSON.stringify(far.tag));
  await sleep(PAUSE);
  ann.say(`/w ${doc.id} come over`);
  if ((await hears(doc, from.doc, 'whisper', /come over/)).author !== 'Ann Moss') throw new Error('who');
  if (heard(bob, from.bob, 'whisper', /./)) throw new Error('bob heard the whisper');
  doc.say('/r on my way');
  await hears(ann, from.ann, 'whisper', /on my way/);
  // The staff's tag: out of character and in whispers, in its group's colour; never in what is said in character.
  if (line.tag) throw new Error('a tag in character: ' + JSON.stringify(line.tag));
  if (far.tag.staff !== true || JSON.stringify(far.tag.color) !== '[226,86,63]') throw new Error('tag: ' + JSON.stringify(far.tag));
  if (heard(doc, from.doc, 'whisper', /come over/).tag?.text !== 'Admin') throw new Error('no tag in the whisper');
  // /tag hides it, and shows it again; who has no staff group has none to hide.
  let at = ann.events.length;
  ann.say('/tag');
  await hears(ann, at, 'system', /hidden/);
  await sleep(PAUSE);
  at = doc.events.length;
  ann.say('/ooc no tag now');
  if ((await hears(doc, at, 'say', /no tag now/)).tag) throw new Error('the tag was hidden');
  at = ann.events.length;
  ann.say('/tag');
  await hears(ann, at, 'system', /shows again/);
  at = bob.events.length;
  bob.say('/tag');
  await hears(bob, at, 'system', /no tag/);
  // /twt: everyone reads it, far away too, as @Firstname_Lastname with its tag; not twice in a row.
  await sleep(PAUSE);
  at = doc.events.length;
  ann.say('/twt Sunset at the pier');
  const post = await hears(doc, at, 'system', /Sunset at the pier/);
  if (post.author !== '@Ann_Moss' || post.tag?.text !== 'Twt') throw new Error('twt: ' + JSON.stringify(post));
  await sleep(PAUSE);
  at = ann.events.length;
  ann.say('/twt again');
  await hears(ann, at, 'system', /Wait a moment/);
  // Spam: shouting is lowered, a flood is cut, a repeat and a web address are refused, and too many lines in a few
  // seconds hold them for a while. The staff are never held.
  await sleep(PAUSE);
  at = doc.events.length;
  doc.emit('xel_chat:say', 'THIS IS A VERY LOUD LINE');
  await hears(doc, at, 'near', /^This is a very loud line$/);
  await sleep(PAUSE);
  doc.emit('xel_chat:say', 'noooooooooo way 1000000');
  await hears(doc, at, 'near', /^nooooo way 1000000$/);
  await sleep(PAUSE);
  doc.emit('xel_chat:say', 'Nooooooooooooo WAY 1000000');
  await hears(doc, at, 'system', /just said that/);
  await sleep(PAUSE);
  doc.emit('xel_chat:say', 'join discord.gg/abc');
  await hears(doc, at, 'system', /web addresses/);
  // Every try counts, so the mute comes within seven lines at most: no need to send all of them.
  for (let i = 1; i <= 7 && !heard(doc, at, 'system', /write again in/); i++) {
    await sleep(PAUSE);
    doc.emit('xel_chat:say', `line ${i}`);
  }
  await hears(doc, at, 'system', /write again in/);
  const through = doc.events.slice(at).filter(e => e.name === 'chat:add' && e.args[0].kind === 'near' && /^line \d$/.test(e.args[0].text)).length;
  if (through > 6) throw new Error(`${through} lines in a few seconds`);
  at = doc.events.length;
  ann.say('/ooc SAME AGAIN FOR EVERYONE');
  await sleep(PAUSE);
  ann.say('/ooc SAME AGAIN FOR EVERYONE');
  await until('the staff said it twice', () => doc.events.slice(at).filter(e => e.name === 'chat:add' && e.args[0].text === 'SAME AGAIN FOR EVERYONE').length === 2);
  await s.run('say Restart in ten minutes', /\[say\] console/);
  await hears(doc, from.doc, 'server', /ten minutes/);
  const mark = bob.events.length;
  bob.emit('xel_chat:say', 'a'.repeat(5000));
  await bob.told(/too long/, mark);
  for (const junk of [null, 5, {}, [], '', '   ', '\u0000']) bob.emit('xel_chat:say', junk);
});

await test('chat: people are offered only the commands they may use', async () => {
  const offered = async p => {
    const from = p.events.length;
    await sleep(1100);
    p.emit('xel_chat:hello');
    return (await p.next('chat:suggestions', () => true, 4000, from)).args[0].map(c => c.name);
  };
  const a = await offered(ann), b = await offered(bob);
  for (const name of ['setjob', 'dv', 'place', 'givecash', 'me', 'ooc']) if (!a.includes(name)) throw new Error(`ann isn't offered /${name}`);
  for (const name of ['setjob', 'dv', 'place', 'say', 'addmoney']) if (b.includes(name)) throw new Error(`bob is offered /${name}`);
  if (!b.includes('givecash') || !b.includes('me')) throw new Error('bob: ' + b);
  const from = bob.events.length;
  await s.run(`setgroup ${bob.id} mod`, /group mod/);
  await bob.next('chat:suggestions', l => l[0].some(c => c.name === 'dv') && !l[0].some(c => c.name === 'setjob'), 4000, from);
  await s.run(`setgroup ${bob.id} user`, /group user/);
});

await test('chat: story mode and free roam are kept apart', async () => {
  let at = s.lines.length;
  bob.emit('sixm:mode', true);
  await s.line(new RegExp(`#${bob.id} is in zone 1$`), 4000, at);
  bob.emit('sixm:scene', true);
  await s.line(new RegExp(`#${bob.id} is in zone ${1000 + bob.id}$`), 4000, at);
  bob.emit('sixm:scene', false);
  await sleep(300);
  at = s.lines.length;
  bob.emit('sixm:mode', false);
  await s.line(new RegExp(`#${bob.id} is in zone 0$`), 4000, at);
});

await test('the template works as it stands, callback included', async () => {
  // His six places are taken by now: the flyer goes into his bag, and counts.
  await s.run(`giveitem ${bob.id} duffelbag`, /duffelbag/);
  await go(bob, 'stand');
  await use(bob, 'flyerstand');
  await bob.fill({});
  await until('a flyer', () => bob.data.items.flyer === 1);
  const from = bob.events.length;
  bob.emit('xel:cb:xel_template', 'x1', 'count');
  const e = await bob.next('xel:cbr:xel_template', () => true, 4000, from);
  if (e.args[1] !== true || !/1/.test(e.args[2])) throw new Error(JSON.stringify(e.args));
});

await test('the server half of a resource starts again: every game is asked what it can do', async () => {
  for (const name of ['xel_character', 'xel_taxi']) {
    const mark = bob.events.length;
    await s.run('restart ' + name);
    await bob.next('xel:client:again:' + name, () => true, 8000, mark);
  }
});

await test('resources restart alone and find everyone again', async () => {
  let mark = 0;
  for (const name of ['xel_banking', 'xel_jobs', 'xel_core']) {
    mark = bob.events.length;
    const n = s.lines.length;
    await s.run('restart ' + name);
    await s.line(name === 'xel_core' ? /XEL .* ready/ : new RegExp(name), 10000, n);
  }
  // A game whose scripts did not change is not started again: it waits to be told.
  await bob.next('xel:client:again', () => true, 5000, mark);
  bob.data = null; bob.places = null; bob.characters = null;
  bob.emit('xel:hello:player', false);
  await until('bob to go on', () => bob.data && bob.places?.length === 12);
  await go(bob, 'bank');
  await use(bob, 'bank');
  await bob.choose('^Deposit'); await bob.fill({ amount: 1 });
  await close(bob);
});

await test('a player who sends rubbish breaks nothing', async () => {
  const eve = await s.join('eve', at.bank);
  await eve.hello();
  await eve.create('Eve', 'Moss');
  const names = ['xel:inv:move', 'xel:inv:use', 'xel:inv:give', 'xel:inv:destroy', 'xel:place:use', 'xel:ui:result', 'xel:char:select', 'xel:char:create', 'xel:char:delete', 'xel:respawn', 'xel:spawned', 'xel:body:heading', 'xel:body:trace', 'xel:hello:player', 'xel:client:hello', 'xel:cb:xel_template', 'xel:cb:xel_core', 'xel:cb:xel_jobs', 'xel_chat:say', 'xel_chat:hello', 'sixm:mode', 'sixm:scene'];
  const junk = [null, -1, 1.5, 1e300, '', 'x'.repeat(5000), {}, [], [[[]]], { slot: 1 }, true, '\u0000', -0];
  let n = 0;
  for (const name of names) for (let i = 0; i < junk.length; i++) {
    eve.emit(name, junk[i], junk[(i + 3) % junk.length], junk[(i + 5) % junk.length], junk[(i + 7) % junk.length], junk[(i + 1) % junk.length]);
    if (++n % 15 === 0) await sleep(800); // the server's own limit is 20 a second
  }
  await sleep(500);
  if (!eve.data || eve.data.money.bank !== 50000) throw new Error('something changed');
});

await test('no script error all evening', async () => {
  const odd = s.lines.filter(l => /refused: |which this version|left out/.test(l));
  if (s.errors().length || odd.length) throw new Error([...s.errors(), ...odd].slice(0, 15).join('\n      '));
});
await s.remove();
finish();
