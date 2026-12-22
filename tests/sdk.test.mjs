/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The SDK's way to the core: the platform's calls between resources where they exist, events where they don't, and
// the same answers either way. `node tests/sdk.test.mjs [part of a name]`
import { mkdirSync, writeFileSync, copyFileSync } from 'node:fs';
import { Server, test, finish, until, sleep, root } from './harness.mjs';

// Methods for the tests alone, put at the end of the core's rpc.luau.
const METHODS = `
local ran = 0
Methods["test.big"] = function()
	ran += 1
	local list = {}
	for i = 1, 5000 do
		list[i] = i
	end
	return list
end
Methods["test.ran"] = function()
	return ran
end
Methods["test.wait"] = function(_, ms)
	XEL.wait(ms)
	return "waited", ms
end
Methods["test.boom"] = function()
	error("boom")
end
-- The core asks the probe, which asks the core again: n times.
Methods["test.nest"] = function(_, n)
	if n <= 0 then
		return "bottom"
	end
	return (call("zz_probe", "inner", n))
end
`;

// A resource of the test's own. `old`: as on a platform build without calls between resources.
const PROBE = `
local function out(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	print("probe " .. table.concat(parts, " "))
end
local updates = 0
XEL.on("playerUpdated", function(_, key)
	if key == "money" then
		updates += 1
	end
end)
local function cmd(name, fn)
	register_command(name, function(_, args)
		XEL.thread(fn, args)
	end)
end
cmd("t_money", function(args)
	local p = XEL.getPlayer(tonumber(args[1]))
	local before = p.money.cash
	updates = 0
	local a = p:addMoney("cash", 5, "test")
	local now1 = p.money.cash
	local b = p:addMoney("cash", 7, "test")
	local now2 = p.money.cash
	out("money", a, b, now1 - before, now2 - before)
	XEL.wait(800)
	out("later", p.money.cash - before, updates)
end)
cmd("t_refused", function(args)
	local p = XEL.getPlayer(tonumber(args[1]))
	out("refused", p:removeMoney("cash", 1e12, "test"))
	out("unknown", XEL.call("no.such"))
	out("nobody", XEL.call("character.get", "NOBODY"))
end)
cmd("t_boom", function()
	out("boom", XEL.call("test.boom"))
end)
cmd("t_wait", function()
	out("wait", XEL.call("test.wait", 300))
end)
cmd("t_big", function()
	local list = XEL.call("test.big")
	out("big", type(list) == "table" and #list or list, XEL.call("test.ran"))
end)
cmd("t_nest", function(args)
	out("nest", args[1], XEL.call("test.nest", tonumber(args[1])))
end)
cmd("t_callback", function(args)
	local p = XEL.getPlayer(tonumber(args[1]))
	local returned = false
	XEL.call("character.get", p.citizenid, function(data)
		out("callback", data.citizenid == p.citizenid, if returned then "later" else "at once")
	end)
	returned = true
end)
register_command("t_top", function()
	local ok, why = pcall(XEL.call, "character.get", "X")
	out("top", ok, tostring(why):match("this waits for an answer") ~= nil)
end)
cmd("t_burst", function(args)
	local p = XEL.getPlayer(tonumber(args[1]))
	local n = tonumber(args[2])
	local clock = if os and os.clock then os.clock else now
	local t = clock()
	for _ = 1, n do
		XEL.call("character.get", p.citizenid)
	end
	local reads = clock() - t
	t = clock()
	for _ = 1, n do
		p:addMoney("bank", 1, "burst")
	end
	local writes = clock() - t
	t = clock()
	for _ = 1, n do
		XEL.call("character.get", p.citizenid)
	end
	local again = clock() - t
	out("burst", n, string.format("%.1f", reads * 1000), string.format("%.1f", writes * 1000), string.format("%.1f", again * 1000))
end)
XEL.on("ready", function()
	out("ready")
end)
if provide then
	-- Asked by the core inside its own call: asks the core again, which can't wait here.
	provide("inner", function(n)
		local got = "by event"
		XEL.call("test.nest", n - 1, function(v)
			got = v
		end)
		return got
	end)
end
`;

async function boot({ old = false, files = {}, start = true } = {}) {
  const s = new Server({ ours: ['xel_core'], config: 'Config.debug = true\n', files: { 'xel_core/server/rpc.luau': t => t + METHODS, ...files } });
  const d = s.dir + '/resources/zz_probe';
  mkdirSync(d);
  copyFileSync(root + '/resources/xel_core/sdk/xel.luau', d + '/xel.luau');
  writeFileSync(d + '/nocall.luau', 'call = nil\nprovide = nil\n');
  writeFileSync(d + '/resource.toml', `server_scripts = [${old ? '"nocall.luau", ' : ''}"xel.luau", "probe.luau"]\n`);
  writeFileSync(d + '/probe.luau', PROBE);
  if (start) {
    await s.start();
    await s.line(/XEL .* ready/);
    await s.line(/probe ready/);
  }
  return s;
}
async function play(s, name) {
  const p = await s.join(name);
  await p.hello();
  await p.create(name[0].toUpperCase() + name.slice(1), 'Dale');
  return p;
}
const on = (options, fn) => async () => {
  const s = await boot(options);
  try { await fn(s); } finally { await s.remove(); }
};
const said = (s, cmd, pattern, ms) => s.run(cmd, pattern).then(m => m, e => { throw new Error(`${cmd}: ${e.message}`); });
const clean = s => { const e = s.errors().filter(l => !/boom|test\.boom/.test(l)); if (e.length) throw new Error(e.join('\n')); };

for (const old of [false, true]) {
  const way = old ? 'by event' : 'by direct call';
  await test(`${way}: an answer, and the mirror already changed when it comes; one playerUpdated for each change`, on({ old }, async s => {
    const ann = await play(s, 'ann');
    await sleep(300);
    await said(s, `t_money ${ann.id}`, /probe money true true 5 12/);
    await s.line(/probe later 12 2/, 4000);
    clean(s);
  }));

  await test(`${way}: refusals, unknown methods and errors in the core give nil and the same reason`, on({ old }, async s => {
    const ann = await play(s, 'ann');
    await sleep(300);
    const from = s.lines.length;
    await said(s, `t_refused ${ann.id}`, /probe nobody nil not_found/);
    if (!s.lines.slice(from).some(l => /probe refused nil invalid_amount|probe refused nil not_enough_money/.test(l))) throw new Error(s.lines.slice(from).join('\n'));
    if (!s.lines.slice(from).some(l => /probe unknown nil unknown_method/.test(l))) throw new Error('unknown');
    await said(s, 't_boom', /probe boom nil failed/);
    await s.line(/error in test\.boom, asked by zz_probe/);
  }));

  await test(`${way}: a method that waits answers when it is done`, on({ old }, async s => {
    await said(s, 't_wait', /probe wait waited 300/);
    clean(s);
  }));

  await test(`${way}: a callback instead of waiting, and the same error outside a thread`, on({ old }, async s => {
    const ann = await play(s, 'ann');
    await sleep(300);
    await said(s, `t_callback ${ann.id}`, old ? /probe callback true later/ : /probe callback true at once/);
    await said(s, 't_top', /probe top false true/);
    clean(s);
  }));
}

await test('by direct call: an answer too big for a call comes by event, and the method ran once', on({}, async s => {
  await said(s, 't_big', /probe big 5000 1/);
  clean(s);
}));

await test('by direct call: the core asks a resource that asks the core, also past the limit of 8 calls', on({}, async s => {
  await said(s, 't_nest 3', /probe nest 3 bottom/);
  // Past 8 calls inside each other, the innermost goes by event: each level answers at once with what it has.
  await said(s, 't_nest 6', /probe nest 6 (bottom|by event)/);
  await sleep(500);
  clean(s);
}));

await test('a core without the direct way: the SDK goes by event', on({ files: { 'xel_core/server/rpc.luau': t => (t + METHODS).replace('provide("rpc", function', 'local _ = (function').replace('provide("rpc.resend", function', 'local _ = (function') } }, async s => {
  const ann = await play(s, 'ann');
  await sleep(300);
  await said(s, `t_money ${ann.id}`, /probe money true true 5 12/);
  await said(s, 't_big', /probe big 5000 1/);
  clean(s);
}));

await test('the probe started before the core, then the core restarted: calls work each time', async () => {
  const s = await boot({ start: false, files: { 'xel_core/resource.toml': t => t + '\nautostart = false\n' } });
  try {
    await s.start();
    await s.line(/zz_probe .*started/);
    await sleep(300);
    await s.run('start xel_core', /XEL .* ready/);
    await s.line(/probe ready/);
    const ann = await play(s, 'ann');
    await sleep(300);
    await said(s, `t_money ${ann.id}`, /probe money true true 5 12/);
    const from = s.lines.length;
    await s.run('restart xel_core', /XEL .* ready/);
    await s.line(/probe ready/, 10000, from);
    ann.data = null; ann.characters = null;
    ann.emit('xel:hello:player', false);
    await until('ann to go on', () => ann.data);
    await sleep(500);
    const again = s.lines.length;
    await s.run(`t_money ${ann.id}`);
    await s.line(/probe money true true 5 12/, 8000, again);
    clean(s);
  } finally {
    await s.remove();
  }
});

await test('a resource with an fxmanifest.lua reads the core with exports.xel_core:getPlayer', async () => {
  const s = await boot({ start: false });
  const d = s.dir + '/resources/zz_manifest';
  mkdirSync(d);
  writeFileSync(d + '/fxmanifest.lua', "fx_version 'cerulean'\nserver_script 'server.lua'\n");
  writeFileSync(d + '/server.lua', `RegisterCommand("t_manifest", function(src, args)
  local p = exports.xel_core:getPlayer(tonumber(args[1]))
  print("manifest " .. tostring(p and p.citizenid) .. " " .. tostring(p and p.money.cash))
end, true)
`);
  try {
    await s.start();
    await s.line(/XEL .* ready/);
    const ann = await play(s, 'ann');
    await said(s, `t_manifest ${ann.id}`, new RegExp(`manifest ${ann.data.citizenid} ${ann.data.money.cash}`));
    clean(s);
  } finally {
    await s.remove();
  }
});

// The numbers in the pull request: one thread, one call after the other.
const N = Number(process.env.XEL_BURST || 1000);
for (const old of [false, true]) {
  await test(`time: ${N} reads and ${N} payments ${old ? 'by event' : 'by direct call'}`, on({ old }, async s => {
    const ann = await play(s, 'ann');
    await sleep(300);
    const from = s.lines.length;
    await s.run(`t_burst ${ann.id} ${N}`);
    const m = await s.line(new RegExp(`probe burst ${N} (\\S+) (\\S+) (\\S+)`), 300000, from);
    console.log(`      ${old ? 'event ' : 'direct'}: ${N} character.get ${m[1]} ms, ${N} addMoney ${m[2]} ms, ${N} character.get again ${m[3]} ms`);
    clean(s);
  }));
}

finish();
