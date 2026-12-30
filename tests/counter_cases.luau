-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The counter of the game's gun shops in the game (client/counter.luau). OLD: a platform that hides nothing, sets no price and
-- doesn't read the locker.
local passed, failed = 0, 0
local name_ = if OLD then "counter, older platform: " else "counter: "
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    " .. name_ .. name) else failed += 1 print("FAIL  " .. name_ .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local PISTOL, WCR1, M1922, BARE = "362c337e", "40c2bfb8", "63701876", "5595784f"
local function game()
	local g = { locker = {}, hidden = {}, prices = {}, sent = {} }
	local handlers, tick, last = {}, nil, 0
	net = { on = function(name, fn) handlers[name] = fn end, emit = function(name, ...) table.insert(g.sent, { name, ... }) end }
	items = not OLD and {
		list = function()
			local list = { { id = 0, item = BARE, slot = "7a78c04d" }, { id = 999, item = "aaaaaaaa", slot = "11111111" } }
			for id, gun in g.locker do table.insert(list, { id = id, item = gun, slot = "7a78c04d" }) end
			return list
		end,
		remove = function(id) g.locker[id] = nil end,
	} or nil
	shop = not OLD and { hide = function(list) g.hidden = list end, price = function(hash, price) g.prices[hash] = price return true end } or nil
	XEL = { int = function(n, low, high) return type(n) == "number" and n % 1 == 0 and n >= low and n <= high and n or nil end }
	set_interval = function(_, fn) tick = fn end
	COUNTER()
	g.buys = function(gun) last += 1 g.locker[last] = gun end
	g.has = function(gun) for _, one in g.locker do if one == gun then return true end end return false end
	g.server = function(name, ...) handlers[name](...) end
	g.tick = function() tick() end
	g.news = function() local n = 0 for _, e in g.sent do n += e[1] == "xel:counter:new" and 1 or 0 end return n end
	return g
end

if OLD then
	case("nothing to hide with: no error, and nothing said of a locker", function()
		local g = game()
		g.server("xel:counter", true, { M1922 }, { PISTOL }, { [PISTOL] = 2500 }) g.tick()
		g.server("xel:counter", true, {}, {}, {}) g.server("xel:counter:drop", tonumber(PISTOL, 16)) g.server("xel:counter", false, {}, {}, {})
		eq(#g.sent, 0)
	end)
else
	case("what the server says is hidden, follows it while they stand there, and shows again further off", function()
		local g = game()
		g.server("xel:counter", true, { M1922 }, { PISTOL, WCR1 }, { [PISTOL] = 2500 })
		eq(g.hidden[1], M1922) eq(g.prices[PISTOL], 2500)
		g.server("xel:counter", true, {}, { PISTOL }, { [PISTOL] = 2500, [M1922] = 2800 })
		eq(#g.hidden, 0) eq(g.prices[M1922], 2800)
		g.server("xel:counter", true, { M1922 }, { PISTOL, WCR1 }, { [PISTOL] = 2500 })
		eq(g.hidden[1], M1922)
		-- A page of the shop that is open already still sells it: at a price nobody has.
		eq(g.prices[M1922], 1000000000, "the price of what is hidden")
		g.server("xel:counter", false, {}, { PISTOL, WCR1 }, {})
		eq(#g.hidden, 0) eq(g.prices[PISTOL], nil) eq(g.prices[M1922], nil, "a price left behind")
	end)
	case("a gun they have and couldn't have twice shows only where the shop knows it is theirs", function()
		local g = game() g.buys(PISTOL)
		g.server("xel:counter", true, { M1922 }, { PISTOL, WCR1 }, { [PISTOL] = 2500, [WCR1] = 1700 }, { PISTOL, WCR1 })
		eq(table.concat(g.hidden, " "), M1922 .. " " .. WCR1) eq(g.prices[PISTOL], 2500) eq(g.prices[WCR1], 1000000000)
		g.server("xel:counter", true, {}, { PISTOL }, { [PISTOL] = 2500, [WCR1] = 1700 }, {})
		eq(#g.hidden, 0) eq(g.prices[WCR1], 1700)
		g.server("xel:counter", false, {}, { PISTOL }, {}, {}) eq(#g.hidden, 0) eq(g.prices[WCR1], nil)
	end)
	case("a gun dropped there leaves the locker, so it can be bought again, and is told as new then", function()
		local g = game() g.buys(PISTOL) g.buys(WCR1)
		g.server("xel:counter", true, { M1922 }, { PISTOL, WCR1 }, {}) g.tick() eq(g.news(), 0)
		g.server("xel:counter", true, {}, { PISTOL }, {})
		eq(g.has(WCR1), false, "the revolver in the locker") eq(g.has(PISTOL), true, "the pistol in the locker")
		g.buys(WCR1) g.tick() g.tick() eq(g.news(), 1)
	end)
	case("a gun just bought stays while the server looks at it, whatever else changes", function()
		local g = game() g.buys(PISTOL)
		g.server("xel:counter", true, {}, { PISTOL }, {})
		g.buys(M1922) g.tick() eq(g.news(), 1)
		g.server("xel:counter", true, { WCR1 }, { PISTOL }, {}) eq(g.has(M1922), true, "taken before it was settled")
		g.server("xel:counter", true, { WCR1 }, { PISTOL, M1922 }, {}) eq(g.has(M1922), true)
		g.buys(WCR1) g.tick() g.server("xel:counter:drop", tonumber(WCR1, 16)) eq(g.has(WCR1), false)
		g.server("xel:counter:drop", tonumber(M1922, 16)) eq(g.has(M1922), true, "one of theirs")
	end)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then error("counter cases failed") end
