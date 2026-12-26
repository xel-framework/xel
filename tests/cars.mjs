/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// What the tests of keys, repairs and fuel share: a server with a resource of the tests' own that
// brings vehicles out, and players who get in and out of them.
import { mkdirSync, writeFileSync, readFileSync, copyFileSync, rmSync } from 'node:fs';
import { spawnSync } from 'node:child_process';
import { Server, until, sleep, root } from './harness.mjs';

const PROBE = `
local function go(name, fn)
	register_command(name, function(_, words) XEL.thread(function() print(name .. ": " .. tostring(fn(words))) end) end)
end
go("t_out", function(w)
	local p = XEL.getPlayer(tonumber(w[1]))
	local v, why = XEL.vehicles.takeOut(p, tonumber(w[2]), { at = p:position() })
	return v and v.object or why
end)
go("t_recall", function(w) local v, why = XEL.vehicles.recall(tonumber(w[1])) return v and "in" or why end)
go("t_sell", function(w) local v, why = XEL.vehicles.transfer(tonumber(w[1]), XEL.getPlayer(tonumber(w[2]))) return v and "sold" or why end)
go("t_duty", function(w) return XEL.getPlayer(tonumber(w[1])):setDuty(true) end)
go("t_money", function(w) return XEL.society.balance(w[1]) end)
`;

// `settings`: {'xel_keys': text => text}, changes to the config of a resource. `files`: the same for any file,
// by its path under resources: {'xel_core/server/db.luau': text => text}.
export async function boot({ ours, settings = {}, config = '', probe = '', files: more = {} }) {
  const files = { ...Object.fromEntries(Object.entries(settings).map(([name, change]) => [`${name}/config.luau`, change])), ...more };
  const s = new Server({ ours, files, config: 'Config.debug = true\nConfig.start.money = { cash = 1000, bank = 5000, dirty = 0 }\n' + config });
  const d = s.dir + '/resources/zz_probe';
  mkdirSync(d);
  copyFileSync(root + '/resources/xel_core/sdk/xel.luau', d + '/xel.luau');
  writeFileSync(d + '/resource.toml', 'server_scripts = ["xel.luau", "probe.luau"]\n');
  writeFileSync(d + '/probe.luau', PROBE + probe);
  await s.start();
  await s.line(/XEL .* ready/);
  await sleep(300);
  // Other settings for a resource, while people play.
  s.change = async (name, fn) => {
    const file = `${s.dir}/resources/${name}/config.luau`;
    writeFileSync(file, fn(readFileSync(file, 'utf8')));
    const from = s.lines.length;
    await s.run(`restart ${name}`);
    await s.line(new RegExp(`${name}.*(started|running)`, 'i'), 8000, from).catch(() => {});
    await sleep(700);
  };
  return s;
}

export async function play(s, name, at) {
  const p = await s.join(name, at);
  await p.hello();
  return p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
}

// A new vehicle of theirs, parked: its number and plate.
export async function own(s, p) {
  const m = await s.run(`givevehicle ${p.id} tulip`, /plate (\S+ ?\S*) \(number (\d+)\)/);
  return { plate: m[1], id: Number(m[2]) };
}
export async function out(s, p, car) {
  car.object = Number((await s.run(`t_out ${p.id} ${car.id}`, /t_out: (\d+)/))[1]);
  return car.object;
}
export const sit = (p, car, seat = -1) => p.order({ do: 'seat', object: car.object, seat, model: '3d45e1e69ec09232' });
export const getOut = p => p.order({ do: 'seat', object: 0 });

// Uses an item from the pockets.
export async function useItem(p, name) {
  await sleep(550);
  p.emit('xel:inv:open');
  const item = await until(`${p.name} to carry ${name}`, () => p.inventory?.player.items.find(i => i.name === name));
  p.emit('xel:inv:use', item.slot);
  p.emit('xel:inv:close');
  p.inventory = null;
}
// The bar that came after `from`, filled; or stopped, or said to be full too early.
export async function bar(p, from, { early = false, answer = true } = {}) {
  const e = await p.next('xel:ui:progress', () => true, 5000, from);
  await sleep(early ? 50 : e.args[1].ms + 60);
  p.emit('xel:ui:result', e.args[0], answer);
}
// `at`: the one there, [x, y], when there are several of the type; the first otherwise.
export async function usePlace(p, type, at) {
  const place = await until(`${p.name} to know of a ${type}`, () => p.places?.find(x => x.type === type && (!at || (Math.abs(x.x - at[0]) < 1 && Math.abs(x.y - at[1]) < 1))));
  await sleep(750);
  p.ui = {};
  p.emit('xel:place:use', place.id);
}
export async function close(p) {
  const ui = await until(p.name + ' to have a menu', () => p.ui.id && p.ui);
  p.ui = {};
  p.emit('xel:ui:result', ui.id, false);
}
// What the server last told their game about the engine: 'xel_keys:hold' or 'xel_fuel:hold'.
export const held = (p, name, from = 0) => p.events.slice(from).filter(e => e.name === name).at(-1)?.args[0] ?? false;

// Runs client scripts of several resources against a stand-in for the platform's one hold on the
// engine: the last to ask has it, and only who has it can let go. `cases` is Luau.
export function engine(resources, cases) {
  const luau = process.env.LUAU;
  if (!luau) return console.log('      LUAU is not set: the client script was not run.');
  const host = `
XEL = { changeGameMenu = function() end }
Config = { doors = { enabled = false } }
local hold, driving = nil, true
local R = {}
local function load(name, run)
	local r = { net = {}, tick = {}, sent = {} }
	R[name] = r
	run({ engine = function(...)
		local want = ...
		if want == nil then if hold and hold.by == name then hold = nil end return true end
		if not driving then return false end
		hold = { by = name, on = want }
		return true
	end }, { on = function(e, fn) r.net[e] = fn end, emit = function(e) table.insert(r.sent, e) end },
	function(e, fn) if e == "tick" then table.insert(r.tick, fn) end end)
end
local function frame() for _, r in R do for _, fn in r.tick do fn() end end end
local function off() return hold ~= nil and hold.on == false end
local function seat(v) driving = v if not v then hold = nil end end
`;
  const scripts = resources.map(r => `load("${r}", function(car, net, on)\n${readFileSync(`${root}/resources/${r}/client.luau`, 'utf8')}\nend)`).join('\n');
  const file = `${process.env.TEMP || '/tmp'}/xelengine-${process.pid}.luau`;
  writeFileSync(file, host + scripts + '\n' + cases);
  const r = spawnSync(luau, [file], { encoding: 'utf8' });
  rmSync(file, { force: true });
  if (r.status || r.stderr) throw new Error(r.stdout + r.stderr);
}
