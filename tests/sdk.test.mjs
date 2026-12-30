/* XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE. */
// The SDK's way to the core: the platform's calls between resources where they exist, events where they don't, and
// the same answers either way. Then its helpers that need a server and players; the others are in sdk_cases.luau. `node tests/sdk.test.mjs [part of a name]`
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
-- The helpers. held: player objects kept through what happens to people, as over a menu.
local held = {}
cmd("t_hold", function(args)
	held[args[1]] = XEL.getPlayer(tonumber(args[1]))
	out("held", args[1])
end)
cmd("t_still", function(args) -- <id> <reach or -> <the place's own radius or -> <what the core says of it or ->
	local place = { x = 0, y = 0, z = 10, radius = tonumber(args[4]), data = { radius = tonumber(args[3]) } }
	out("still", held[args[1]]:isStillHere(), held[args[1]]:isStillAt(place, tonumber(args[2])))
end)
cmd("t_beside", function(args)
	out("beside", held[args[1]]:isStillAt(held[args[2]], 3), held[args[1]]:isStillAt({ x = 0, y = 0, z = 10 }), held[args[1]]:isStillAt(nil))
end)
cmd("t_ask", function(args) -- <id> <name> <seconds> [callback]
	local p, began = held[args[1]], now()
	if args[4] then
		local returned = false
		p:ask(args[2], tonumber(args[3]), { n = 2 }, function(a, b, c)
			out("called back", returned, a, b, c)
		end)
		returned = true
		return
	end
	local got = table.pack(p:ask(args[2], tonumber(args[3]), { n = 2 }))
	out("asked", math.floor(now() - began), got.n, table.unpack(got, 1, got.n))
end)
cmd("t_nobody", function()
	out("nobody there", XEL.ask(999, "look"))
end)
cmd("t_menu", function(args)
	out("menu", XEL.getPlayer(tonumber(args[1])):menu({ title = "Pick", items = { { label = "One", value = "one" } } }))
end)
cmd("t_once", function()
	local inside, ran = nil, 0
	XEL.thread(function()
		inside = XEL.once("pay", function() ran += 1 XEL.wait(300) end)
	end)
	local second, other = XEL.once("pay", function() ran += 1 end), XEL.once("other", function() ran += 1 end)
	XEL.wait(500)
	local ok, why = pcall(XEL.once, "pay", function() error("broke", 0) end)
	out("once", second, other, inside, ran, ok, why, XEL.once("pay", function() ran += 1 end), ran)
end)
cmd("t_nearest", function(args)
	local id = tonumber(args[1])
	local p, far = XEL.nearestPlayer(id, 10)
	local q = XEL.nearestPlayer(id, 10, function(o, d) return o ~= p and d > 3 end)
	local none, no = XEL.nearestPlayer(id, 1)
	out("nearest", p and p.source, far, q and q.source, none, no, XEL.nearestPlayer(999, 10))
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

const held = async (s, name, at = [0, 0, 10]) => {
  const p = await play(s, name);
  p.move(at);
  await sleep(300);
  await said(s, `t_hold ${p.id}`, /probe held/);
  return p;
};
const asked = (p, from) => p.next('xel:ask:zz_probe', () => true, 5000, from);

await test("ask: a player's game answers with all it has; another player's answer and a second one count for nothing", on({}, async s => {
  const ann = await held(s, 'ann'), bob = await held(s, 'bob');
  let from = ann.events.length, line = s.lines.length;
  await s.run(`t_ask ${ann.id} look 5`);
  const [id, question] = (await asked(ann, from)).args;
  if (question.name !== 'look' || question.data.n !== 2) throw new Error(JSON.stringify(question));
  bob.emit('xel:ui:result', id, true, 'a lie');
  await sleep(400);
  if (s.lines.slice(line).some(l => /probe asked/.test(l))) throw new Error("somebody else's answer was taken");
  ann.emit('xel:ui:result', id, true, 'ok', null, 7);
  await s.line(/probe asked 0 3 ok nil 7$/, 4000, line);
  line = s.lines.length;
  ann.emit('xel:ui:result', id, true, 'again');
  await sleep(300);
  if (s.lines.slice(line).some(l => /probe asked/.test(l))) throw new Error('answered twice');
  from = ann.events.length;
  await s.run(`t_ask ${ann.id} look 5 cb`);
  ann.emit('xel:ui:result', (await asked(ann, from)).args[0], true, 'ok', 1, 2);
  await s.line(/probe called back true ok 1 2/, 4000, line);
  clean(s);
}));

await test('ask: no answer gives nil and why', on({}, async s => {
  const ann = await held(s, 'ann');
  for (const [answer, why] of [[[false, 'unknown callback'], 'unknown callback'], [[false, 'failed'], 'failed'], [[false, { a: 1 }], 'failed'], [['yes'], 'failed'], [[true], '']]) {
    const from = ann.events.length, line = s.lines.length;
    await s.run(`t_ask ${ann.id} look 5`);
    ann.emit('xel:ui:result', (await asked(ann, from)).args[0], ...answer);
    await s.line(why ? new RegExp(`probe asked 0 2 nil ${why}$`) : /probe asked 0 0$/, 4000, line);
  }
  let from = ann.events.length, line = s.lines.length;
  await s.run(`t_ask ${ann.id} look 1`);
  await s.line(/probe asked [12] 2 nil timeout$/, 4000, line);
  if (ann.events.slice(from).some(e => e.name === 'xel:ui:close')) throw new Error('something was closed on their screen');
  await said(s, 't_nobody', /probe nobody there nil offline/);
  from = ann.events.length; line = s.lines.length;
  await s.run(`t_ask ${ann.id} look 30`);
  await asked(ann, from);
  await ann.leave();
  await s.line(/probe asked \d+ 2 nil offline$/, 25000, line);
  await said(s, `t_ask ${ann.id} look 5`, /probe asked 0 2 nil offline/); // the object of who has left
  clean(s);
}));

await test('ask: a menu stays open meanwhile, and one opened meanwhile takes nothing away', on({}, async s => {
  const ann = await held(s, 'ann');
  const line = s.lines.length, from = ann.events.length;
  await s.run(`t_menu ${ann.id}`);
  await until('the menu', () => ann.ui.kind === 'menu');
  await s.run(`t_ask ${ann.id} first 9`);
  await s.run(`t_ask ${ann.id} second 9`);
  const first = await ann.next('xel:ask:zz_probe', a => a[1].name === 'first', 5000, from), second = await ann.next('xel:ask:zz_probe', a => a[1].name === 'second', 5000, from);
  await sleep(300);
  if (s.lines.slice(line).some(l => /probe (menu|asked)/.test(l))) throw new Error('one ended another');
  await ann.choose('One');
  await s.line(/probe menu one/, 4000, line);
  await s.run(`t_menu ${ann.id}`);
  await until('the menu', () => ann.ui.kind === 'menu');
  ann.emit('xel:ui:result', second.args[0], true, 2);
  await s.line(/probe asked 0 1 2$/, 4000, line);
  ann.emit('xel:ui:result', first.args[0], true, 1);
  await s.line(/probe asked \d+ 1 1$/, 4000, line);
  await ann.choose('One');
  clean(s);
}));

await test('isStillAt: as far as the reach, further at a place made bigger, and never someone who left or plays another character', on({}, async s => {
  const ann = await held(s, 'ann'), bob = await held(s, 'bob', [2, 0, 10]);
  const still = async (args, wanted) => { const m = await said(s, `t_still ${ann.id} ${args}`, /probe still (\w+ \w+)/); if (m[1] !== wanted) throw new Error(`${args}: ${m[1]} instead of ${wanted}`); };
  await said(s, `t_beside ${ann.id} ${bob.id}`, /probe beside true true false/);
  ann.move([5.5, 0, 10]); await sleep(300);
  await said(s, `t_beside ${ann.id} ${bob.id}`, /probe beside false false false/); // 3.5 metres from bob, 5.5 from the spot
  await still('6 - -', 'true true');
  await still('5 - -', 'true false');
  await still('5 3 3', 'true true'); // made bigger: 3 metres past its circle
  await still('- - -', 'true false'); // without a reach: 5 metres
  await still('- - 3', 'true true'); // and 3 past the circle the core gives
  await still('5 - 3', 'true false'); // the reach of the script stands while no admin changed the place
  ann.move([0, 0, 10]); await sleep(300);
  await still('5 - -', 'true true');
  ann.say('/logout');
  await until('the list of characters', () => ann.characters && !ann.data);
  await still('5 - -', 'false false');
  await ann.select();
  ann.move([0, 0, 10]); await sleep(300);
  await still('5 - -', 'false false'); // the same person, in the object of before
  await said(s, `t_hold ${ann.id}`, /probe held/);
  await still('5 - -', 'true true');
  await ann.leave();
  await until('ann to be gone', async () => (await said(s, `t_still ${ann.id} 5 - -`, /probe still (\w+ \w+)/))[1] === 'false false', 25000);
  clean(s);
}));

await test('once: the second waits for nobody, another key is free, and an error lets go', on({}, async s => {
  await said(s, 't_once', /probe once false true true 2 false broke true 3/);
  clean(s);
}));

await test('nearestPlayer: the nearest other one, among those that fit, within reach', on({}, async s => {
  const ann = await held(s, 'ann'), bob = await held(s, 'bob', [4, 0, 10]), cy = await held(s, 'cy', [0, 2, 10]);
  await said(s, `t_nearest ${ann.id}`, new RegExp(`probe nearest ${cy.id} 2 ${bob.id} nil nil nil`));
  clean(s);
}));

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
