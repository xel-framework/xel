/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// What the suites of xel_farm share: a server with it on, a resource of the tests' own beside it, and players who work.
// farm.test.mjs has the rules; farm_templates.test.mjs and farm_templates_more.test.mjs place and work every template.
import { mkdirSync, writeFileSync, copyFileSync } from 'node:fs';
import { Server, test, until, sleep, root } from './harness.mjs';

export const s = new Server({
  ours: ['xel_core', 'xel_society', 'xel_farm'],
  config: `Config.debug = true
Config.start.money = { cash = 500, bank = 1000, dirty = 0 }
Config.start.items = {}`,
  files: {
    'xel_core/config/places.luau': () => `
Config.places = {
	{ type = "shop", name = "a", label = "Shop A", x = 300, y = 0, z = 10 },
	{ type = "bank", name = "b", label = "Bank B", x = 0, y = 300, z = 10 },
	{ type = "garage", name = "c", label = "Garage C", x = -300, y = 0, z = 10 },
	{ type = "garage", name = "p", label = "Police only", x = 0, y = -300, z = 10, data = { job = "police" } },
}`,
    // Players of a test get anywhere in no time: the test of that sets it back.
    'xel_farm/config.luau': t => t + '\nConfig.maxSpeed, Config.carStays = 100000, 1\n',
    'xel_farm/editor.luau': t => t + '\nregister_command("t_speed", function(_, w) Config.maxSpeed = tonumber(w[1]) print("speed set") end)\n',
  },
});
const probe = s.dir + '/resources/zz_probe';
mkdirSync(probe);
copyFileSync(root + '/resources/xel_core/sdk/xel.luau', probe + '/xel.luau');
writeFileSync(probe + '/resource.toml', 'server_scripts = ["xel.luau", "probe.luau"]\n');
writeFileSync(probe + '/probe.luau', `
on("xel_farm:finished", function(r) print("FINISHED " .. r.job .. " round " .. r.round .. " with " .. #r.members .. (r.test and " test" or "")) end)
provide("farmStep", function(a)
	print("STEP " .. a.kind .. " " .. tostring(a.own.bet) .. " " .. tostring(a.own.lucky))
	if a.own.bet == 13 then return false, "Not today." end
	return true
end)
register_command("t_kind", function()
	print("kind: " .. tostring(call("xel_farm", "addStepKind", { resource = "zz_probe", name = "deal", label = "Deal cards", fields = {
		{ name = "bet", label = "Bet", type = "number", min = 0, max = 100, default = 5 }, { name = "lucky", label = "Lucky", type = "check" } } })))
end)
register_command("t_about", function(_, w)
	local r = call("xel_farm", "round", XEL.getPlayer(tonumber(w[1])).citizenid)
	print("about: " .. (r and r.job .. " " .. r.step or "nothing"))
end)
local function go(name, fn)
	register_command(name, function(_, w) XEL.thread(function() print(name .. ": " .. fn(w)) end) end)
end
go("t_give", function(w) return tostring(XEL.getPlayer(tonumber(w[1])):addItem(w[2], tonumber(w[3]))) end)
go("t_society", function(w) return tostring(XEL.society.balance(w[1])) end)
go("t_job", function(w) return tostring(XEL.getPlayer(tonumber(w[1])):setJob(w[2], tonumber(w[3]) or 0)) end)
go("t_duty", function(w) return tostring(XEL.getPlayer(tonumber(w[1])):setDuty(w[2] == "on")) end)
go("t_stow", function(w)
	local n, why = XEL.getPlayer(tonumber(w[1])):stow(w[2], tonumber(w[3]))
	return tostring(n) .. " " .. tostring(why)
end)
go("t_bag", function(w)
	local bag, why = XEL.getPlayer(tonumber(w[1])):getBag()
	local n = 0
	for _, item in bag and bag.items or {} do if item.name == w[2] then n += item.count end end
	return bag and tostring(n) or tostring(why)
end)
go("t_take", function(w) return tostring(XEL.getPlayer(tonumber(w[1])):removeItem(w[2], tonumber(w[3]))) end)
go("t_deal", function(w)
	local ok, why = XEL.getPlayer(tonumber(w[1])):exchange(json.decode(table.concat(w, " ", 2)), "Test")
	return tostring(ok) .. " " .. tostring(why)
end)
`);
await s.start();
await s.line(/XEL .* ready/);

export const START = [0, 0, 10];
export const same = (a, b, what) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: ${JSON.stringify(a)} instead of ${JSON.stringify(b)}`); };
export const cash = p => p.data.money.cash, has = (p, item) => p.data.items[item] ?? 0;
export const state = p => p.events.filter(e => e.name === 'xel_farm:state').at(-1)?.args[0] || null;
export const spotsOf = p => Object.values(state(p)?.spots ?? {});
export const points = p => spotsOf(p).map(x => x.slice(0, 3));
export const play = async (name, at = START) => {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
};
// Pastes a job as the server's window does, and switches it on. Gives its id.
export const make = async (job, on = true) => {
  const id = (await s.run('farm import XELFARM1:' + JSON.stringify({ start: [START], ...job }), /(\w+): .* is here, switched off/))[1];
  if (on) {
    await s.run(`farm on ${id}`, /is on:/);
    await sleep(400);
  }
  return id;
};
export const use = async (p, label) => {
  const place = await until(`${p.name} to know of ${label}`, () => p.places?.find(x => x.type === 'farm' && x.label === label));
  await sleep(750);
  p.ui = {};
  p.emit('xel:place:use', place.id);
};
export const quit = async p => {
  if (!state(p)) return;
  p.ui = {};
  p.say('/work');
  await p.choose('^End the round|^Leave the crew');
  await until('no work', () => !state(p));
};
export const begin = async (p, label) => {
  // What a test that failed left behind. Asked of the server: after a restart of the resource, the last state is stale.
  if ((await s.run(`t_about ${p.id}`, /about: (.*)/))[1].trim() !== 'nothing') await quit(p);
  p.move(START); await sleep(150);
  await use(p, label);
  const from = p.events.length;
  await p.choose('^Start$');
  await p.next('xel_farm:state', a => a[0] && a[0].spots, 8000, from);
};
// The key at the point they stand at, and the bar to its end. `early`: says it is full before.
export const act = async (p, { early = false, answer = true } = {}) => {
  await sleep(450);
  const from = p.events.length;
  p.emit('xel_farm:use');
  const b = await p.next('xel:ui:progress', () => true, 4000, from);
  await sleep(early ? 50 : b.args[1].ms + 60);
  p.emit('xel:ui:result', b.args[0], answer);
  return from;
};
export const work = async (p, spot, how) => { p.move([spot[0] + 1, spot[1], spot[2]]); await sleep(150); return act(p, how); };
export const carOf = p => [...p.objects.values()].find(o => o.owner === p.id);

// The templates of xel_farm, between two suites, so that neither of them is long: farm_templates and farm_templates_more.
// The first one also looks that there is no template beside these.
export const TEMPLATES = [['County Water and Sewage', 'Postal round'], ['Miner', 'Baggage handler', 'Pizza delivery']];

// One of them, placed with the walk of /farm as staff would, then worked to the end of a round. `ann` is in the staff.
const template = (ann, name) => test(`the template "${name}": placed while walking, then a round of it`, async () => {
  ann.move([0, 50, 10]); ann.ui = {}; await sleep(200);
  ann.say('/farm');
  await ann.choose('^New job');
  await ann.choose('^' + name);
  let from = ann.events.length, quiet = 0;
  await ann.choose('^Place its points');
  for (let i = 0; quiet < 20; ) {
    const e = ann.events.slice(from).find(x => x.name === 'xel_farm:placing');
    if (!e) { quiet++; await sleep(25); continue; }
    quiet = 0;
    from = ann.events.indexOf(e) + 1;
    if (e.args[0] === false) continue;
    ann.move([i++ * 6, 50, 10]); await sleep(350);
    ann.emit('xel_farm:spot', /point 5 here/.test(e.args[0]) ? 'next' : 0);
  }
  await ann.choose('^Switch it on');
  await ann.shut();
  const place = await until('its place', () => ann.places.find(p => p.type === 'farm' && p.label.startsWith(name)));
  await s.run(`setmoney ${ann.id} cash 2000`);
  await until('money', () => cash(ann) === 2000);
  ann.move([place.x, place.y, place.z]); await sleep(800); ann.ui = {};
  ann.emit('xel:place:use', place.id);
  if (name === 'Miner') {
    await ann.choose('^Buy: Pickaxe');
    await until('it', () => has(ann, 'pickaxe') > 0);
    await sleep(700); ann.ui = {};
    // What a round brings is more than the pockets take: the job sells a bag as well.
    ann.emit('xel:place:use', place.id);
    await ann.choose('^Buy: Duffel bag');
    await until('a bag', () => has(ann, 'duffelbag') > 0);
    await sleep(700); ann.ui = {};
    ann.emit('xel:place:use', place.id);
  }
  from = ann.events.length;
  await ann.choose('^Start$');
  await until('the round', () => state(ann));
  const car = name === 'Miner' ? null : await until('the vehicle', () => carOf(ann));
  const round = () => ann.notices(from).some(t => /Round 2 begins/.test(t));
  for (let i = 0; i < 60 && !round(); i++) {
    const st = state(ann);
    if (!st) throw new Error('over: ' + ann.notices(from).slice(-3).join(' / '));
    const spot = spotsOf(ann)[0].slice(0, 3);
    // Driven there: the vehicle is where someone sat in it last.
    if (car) { ann.order({ do: 'seat', object: car.id, seat: -1, model: car.model }); await sleep(300); }
    ann.move(spot);
    if (car) ann.order({ do: 'object', id: car.id }); // the driver's game moves the vehicle too
    if (car) { await sleep(1100); if (st.prompt) ann.order({ do: 'seat', object: 0 }); }
    if (!st.prompt) { await sleep(700); continue; }
    await sleep(400); ann.ui = {};
    const mark = ann.events.length;
    ann.emit('xel_farm:use');
    const e = await until(`something to happen at "${st.text}"`, () => ann.events.slice(mark).find(x => /^xel:ui:(progress|menu|notify)$/.test(x.name)), 4000);
    if (e.name === 'xel:ui:notify') throw new Error(`${st.text}: ${e.args[0].text}`);
    if (e.name === 'xel:ui:menu') {
      if (e.args[1].items[0].label !== 'Sell everything') throw new Error('no Sell everything: ' + e.args[1].items.map(i => i.label));
      await ann.choose('^Sell everything'); await sleep(400); continue;
    }
    await sleep(e.args[1].ms + 60);
    ann.emit('xel:ui:result', e.args[0], true);
    await until('it to count', () => ann.events.slice(mark).some(x => x.name === 'xel_farm:state'), 8000)
      .catch(() => { throw new Error(`${st.text}: nothing counted. ${ann.notices(mark).join(' / ')}`); });
  }
  if (car) ann.order({ do: 'seat', object: 0 });
  if (!round()) throw new Error('no end: ' + JSON.stringify(state(ann)));
  if (name === 'Miner') {
    // As in the game: a fresh player, ten blows. What is found is said; a furnace they have nothing for is said too.
    const told = ann.notices(from);
    if (!told.some(t => /You find: /.test(t))) throw new Error('nothing said of what was found: ' + told.join(' / '));
    const melted = ann.events.slice(from).some(x => x.name === 'xel_farm:state' && x.args[0]?.text === 'Melt the ore in the furnace');
    if (!melted && !told.some(t => /Melt the ore in the furnace: you have nothing for it/.test(t))) throw new Error('the furnace went without a word');
  }
  console.log(`      ${cash(ann) - 2000} in cash, with the deposit out; in the pockets: ${JSON.stringify(ann.data.items)}`);
  await quit(ann);
  await sleep(1300);
});
export const templates = async (ann, names) => { for (const name of names) await template(ann, name); };
