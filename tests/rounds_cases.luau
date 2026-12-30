-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The rounds in the game (client/rounds.luau): filled up by platform p11.201, set exactly by the version after it.
Body = { down = false }
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    rounds: " .. name) else failed += 1 print("FAIL  rounds: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local ES9, BAT = "362c337e", "29e48687"
local GRENADE = "c24e18bf"
local function game(newer: boolean)
	local g = { hand = "5595784f", have = 30, most = 100, sent = {}, calls = 0 }
	local handlers, tick = {}, nil
	net = { on = function(name, fn) handlers[name] = fn end, emit = function(name, ...) table.insert(g.sent, { name, ... }) end }
	weapon = { current = function() return g.hand end }
	ammo = {
		count = function() if g.hand == ES9 then return g.have, g.most end return nil end,
		fill = function(n) g.calls += 1 if n > g.have then g.have = n return true end return false end,
		set = newer and function(n) g.calls += 1 g.have = n return true, n end or nil,
	}
	XEL = { thread = function(fn, ...) fn(...) end, wait = function() if g.onWait then g.onWait() end end }
	set_interval = function(_, fn) tick = fn end
	ROUNDS()
	g.server = function(name, ...) handlers[name](...) end
	g.tick = function() tick() end
	return g
end

case("p11.201: filled up, never down, and told as they go", function()
	local g = game(false) g.hand = ES9
	g.server("xel:rounds:count", ES9, 85) eq(g.have, 85)
	g.tick() eq(#g.sent, 1) eq(g.sent[1][1], "xel:rounds:left") eq(g.sent[1][2], ES9) eq(g.sent[1][3], 85)
	g.tick() eq(#g.sent, 1, "told again for nothing")
	g.have = 80 g.tick() eq(g.sent[2][3], 80)
	g.server("xel:rounds:count", ES9, 3) eq(g.have, 80, "it can't take any out")
	g.server("xel:rounds:count", ES9, 5000) eq(g.have, 100, "more than it takes")
end)
case("the next version: exactly as many", function()
	local g = game(true) g.hand = ES9
	g.server("xel:rounds:count", ES9, 2) eq(g.have, 2) g.tick() eq(g.sent[1][3], 2)
	g.server("xel:rounds:count", ES9, 0) eq(g.have, 0)
end)
case("the game adds some of its own just after: back to as many as said, never up again", function()
	local g = game(true) g.hand, g.have = ES9, 0
	g.onWait = function() g.onWait = nil g.have += 2 end
	g.server("xel:rounds:count", ES9, 2) eq(g.have, 2, "twice as many") g.tick() eq(g.sent[1][3], 2)
	g.onWait = function() g.onWait = nil g.have -= 1 end
	g.server("xel:rounds:count", ES9, 2) eq(g.have, 1, "one used meanwhile came back")
	local old = game(false) old.hand, old.have = ES9, 0
	old.onWait = function() old.onWait = nil old.have += 2 end
	old.server("xel:rounds:count", ES9, 2) eq(old.have, 4) eq(old.calls, 1, "it can't take any out")
	-- Told, asked for the right count again by the server, and not told again: no back and forth.
	old.tick() eq(#old.sent, 1) old.server("xel:rounds:count", ES9, 2) old.tick() old.tick() eq(#old.sent, 1, "told again and again")
end)
case("only counted: nothing is put in, and what isn't asked about isn't told", function()
	local g = game(true) g.hand = ES9 g.tick() eq(#g.sent, 0)
	g.server("xel:rounds:count", ES9, false) eq(g.calls, 0) g.tick() eq(g.sent[1][3], 30)
	g.server("xel:rounds:forget") g.have = 10 g.tick() eq(#g.sent, 1, "told after a new body")
end)
case("another weapon, empty hands or a gun that came late", function()
	local g = game(false) g.hand = BAT g.server("xel:rounds:count", ES9, 85) eq(g.have, 30) g.tick() eq(#g.sent, 0)
	g.server("xel:rounds:ask", "a") eq(g.sent[1][1], "xel:rounds:have") eq(g.sent[1][2], "a") eq(g.sent[1][3], false)
	local n = 0 g.onWait = function() n += 1 if n == 3 then g.hand = ES9 end end
	g.server("xel:rounds:count", ES9, 85) eq(g.have, 85) g.server("xel:rounds:ask", "b") eq(g.sent[2][3], 85) eq(g.sent[2][4], 100)
end)
case("a platform build without ammo functions", function()
	local g = game(false) ammo = nil net.on, g.hand = net.on, ES9 ROUNDS() g.server("xel:rounds:count", ES9, 85) g.tick() g.server("xel:rounds:ask", "c") eq(g.sent[#g.sent][3], false)
end)
-- Seen in the game on build 215: 2 in the pockets, 3 more picked up. "Back to 2" and "5 of them" were both still being
-- looked after, and the older one won: 3 grenades taken for thrown.
case("two requests at once: the last one wins", function()
	local g = game(true) g.hand, g.have = ES9, 5
	g.onWait = function() g.onWait = nil g.server("xel:rounds:count", ES9, 5) end
	g.server("xel:rounds:count", ES9, 2) eq(g.have, 5, "the older one had the last word")
end)
-- Seen in the game on build 215: the last grenade stayed in the pockets, to be thrown again and again.
case("the last throwable: told as it leaves, not when it is only put away, nor by an older platform", function()
	local g = game(true) g.hand, g.have = GRENADE, 1
	local there, carried = true, {}
	ammo.count = function(hash) if (hash == nil and g.hand == GRENADE) or (hash == GRENADE and there) then return g.have, 5 end return nil end
	weapon.carried = function() return carried end
	g.server("xel:rounds:count", GRENADE, 1, true) g.tick() eq(#g.sent, 1) eq(g.sent[1][3], 1)
	g.hand = "5595784f" g.tick() g.tick() g.tick() eq(#g.sent, 1, "put away")
	there, carried = false, { GRENADE } g.tick() g.tick() g.tick() eq(#g.sent, 1, "still carried")
	carried = {} Body.down = true g.tick() g.tick() g.tick() eq(#g.sent, 1, "down") Body.down = false
	g.tick() eq(#g.sent, 1, "one look is not enough") g.tick() eq(#g.sent, 2) eq(g.sent[2][2], GRENADE) eq(g.sent[2][3], 0)
	g.tick() g.tick() g.tick() eq(#g.sent, 2, "told again")
	local old = game(true) old.hand, old.have = GRENADE, 1 there = true
	ammo.count = function() if old.hand == GRENADE then return old.have, 5 end return nil end
	old.server("xel:rounds:count", GRENADE, 1, true) old.tick() old.hand = "5595784f" old.tick() old.tick() old.tick() eq(#old.sent, 1, "without weapon.carried")
end)
print(`\n{passed} passed, {failed} failed`)
