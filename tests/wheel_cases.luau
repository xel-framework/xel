-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's half of xel_wheel, in a game of a few lines: its key, the key of the inventory, and the stick of a controller.
local clock, ticks, timers, routes, given = 0, {}, {}, {}, {}
local down, was, pad, was_pad = {}, {}, nil, {}
local sent, did, blocked, pointer, own = {}, {}, {}, false, 0

function now() return clock end
function set_timeout(ms, fn) table.insert(timers, { at = clock + ms / 1000, fn = fn }) end
function set_interval(ms, fn) table.insert(timers, { at = clock + ms / 1000, fn = fn, every = ms / 1000 }) end
function on(name, fn) if name == "tick" then table.insert(ticks, fn) end end
function provide(name, fn) given[name] = fn end
function SendNUIMessage(m) table.insert(sent, m) end
function SetNuiFocus(_, on_) pointer = on_ end
function SetNuiFocusKeepInput() end
function RegisterNUICallback(name, fn) routes[name] = fn end
json = { encode = function() return "{}" end }
input = {
	block = function(name, on_) blocked[name] = on_ or nil return true end,
	hide_pad = function() end,
	pressed = function(k) return down[k] == true and not was[k] end,
	down = function(k) return down[k] == true end,
	pad = function() return pad end,
	pad_pressed = function(b) return pad ~= nil and pad[b] == true and not was_pad[b] end,
}
-- XEL's side: `showing` is what it counts as open here.
local showing = false
function call(_, name, _, what, ...)
	if name == "inventoryScreen" or name == "glass" then return true end
	if name ~= "inventoryAct" then return nil end
	if what == "close" then local had = showing showing = false if had then table.insert(did, what) end return had end
	if showing and (what == "open" or what == "hand") then return false end
	table.insert(did, table.concat({ what, ... }, " "))
	return true
end
local function answer(message)
	local taken = given.showInventory(message)
	if taken then showing = true else own += 1 end
	return taken
end
local function wait(seconds)
	for _ = 1, math.floor(seconds * 50 + 0.5) do
		clock += 0.02
		for i = #timers, 1, -1 do
			local t = timers[i]
			if clock >= t.at then
				if t.every then t.at = clock + t.every else table.remove(timers, i) end
				t.fn()
			end
		end
		for _, fn in ticks do fn() end
		was, was_pad = table.clone(down), pad and table.clone(pad) or {}
	end
end
local function press(key, seconds) down[key] = true wait(seconds) down[key] = nil wait(0.04) end
local function last(field) for i = #sent, 1, -1 do if sent[i][field] ~= nil then return sent[i][field] end end return nil end
local function clean() sent, did, own = {}, {}, 0 end

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    the wheel: " .. name) else failed += 1 print("FAIL  the wheel: " .. name .. ": " .. tostring(why)) end
	if showing then given.closeInventory() showing = false end
	pad = nil down = {} wait(4) clean()
end
local function eq(a, b, what) if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end end
local function pockets(more)
	local m = { open = true, player = { items = { { slot = 2001, name = "pistol", weapon = "aa", weaponKind = "handguns" } } } }
	for k, v in more or {} do m[k] = v end
	return m
end

CLIENT()
wait(1.5)

case("a short press puts the weapon away or takes it out, once each time, however short", function()
	for i, long in { 0.02, 0.04, 0.1, 0.2, 0.4 } do
		press("tab", long)
		eq(#did, i, "after a press of " .. long) eq(did[i], "hand")
	end
	eq(last("open"), nil, "the wheel opened")
end)
case("so does the controller's button", function()
	for i = 1, 3 do
		pad = { lb = true, rx = 0, ry = 0 } wait(0.1) pad = { lb = false, rx = 0, ry = 0 } wait(0.06)
		eq(#did, i) eq(did[i], "hand")
	end
end)
case("the game's own way to put the weapon away on that key is off: it would undo it", function()
	assert(blocked.wheel and blocked.INPUT_TOGGLE_HOLSTER)
end)
case("held, the wheel; let go, what was aimed at", function()
	down.tab = true wait(0.6)
	eq(did[1], "open") eq(last("tab"), 1) eq(answer(pockets()), true)
	routes.aim({ slot = 2001 }, function() end) down.tab = nil wait(0.1)
	eq(did[2], "use 2001") eq(last("open"), false) eq(pointer, false)
end)
case("the inventory's key opens the items, and closes them", function()
	eq(answer(pockets()), true, "taken") eq(last("open"), true) eq(last("tab"), 2, "the items") eq(pointer, true, "the pointer")
	wait(5) eq(last("open"), true, "it stays")
	eq(given.inventoryKey(), false, "XEL closes it") given.closeInventory() eq(last("open"), false) eq(pointer, false)
end)
case("on the weapons, that key goes to the items", function()
	down.tab = true wait(0.6) answer(pockets())
	eq(given.inventoryKey(), true) eq(last("switch"), true)
	routes.tab({ tab = 2 }, function() end) down.tab = nil wait(0.5)
	eq(last("open"), true, "closed with the key up") eq(given.inventoryKey(), false)
end)
case("a boot, somebody's pockets, a bag: here too", function()
	eq(answer(pockets({ other = { items = {} } })), true) eq(last("tab"), 2) eq(pointer, true)
end)
case("closed before the answer came: it opens nothing", function()
	down.tab = true wait(0.52) down.tab = nil wait(0.1) sent = {}
	answer(pockets()) wait(0.5)
	eq(last("open"), nil) eq(showing, false, "XEL counts it as open")
	eq(answer(pockets()), true, "the next one") eq(last("open"), true)
end)
case("with a controller, XEL's own page: from its button, and from the wheel", function()
	eq(answer(pockets({ pad = true })), false, "its button")
	pad = { lb = true, rx = 0, ry = 0 } wait(0.6) eq(did[1], "open") answer(pockets())
	pad.rb = true wait(0.3)
	eq(did[#did], "open", "asked for") eq(answer(pockets()), false, "from the wheel")
	pad = nil wait(0.1) eq(answer(pockets()), true, "the keyboard after that")
end)
case("the stick: eight ways alike, and no flicker on a border", function()
	pad = { lb = true, rx = 0, ry = 0 } wait(0.6) answer(pockets())
	for way = 0, 7 do
		local a = math.rad(way * 45)
		pad.rx, pad.ry = 0.6 * math.sin(a), 0.6 * math.cos(a) wait(0.04)
		eq(last("place"), way)
	end
	pad.rx, pad.ry = 0, 0 wait(0.04) eq(last("place"), 7, "let go")
	sent = {}
	for i = 1, 40 do
		local a = math.rad(337.5 + (if i % 2 == 0 then 2 else -2))
		pad.rx, pad.ry = math.sin(a), math.cos(a) wait(0.02)
	end
	eq(#sent, 0, "changes")
end)
print(`{passed} passed, {failed} failed`)
