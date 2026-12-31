-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What the game takes after a death or an arrest, in the game (client/bill.luau): what it says, and when.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    bill: " .. name) else failed += 1 print("FAIL  bill: " .. name .. "\n      " .. tostring(why)) end
end
local function game()
	local g = { money = { cash = 400, stash = 100, bank = 20000 }, life = 200, sent = {}, clock = 0 }
	local handlers = {}
	on = function(name, fn) handlers[name] = fn end
	net = { on = on, emit = function(name, cash, bank) table.insert(g.sent, `{name:sub(10)} {cash} {bank}`) end }
	now = function() return g.clock end
	wallet = { get = function(which) return g.money[which] end }
	health = { get = function() return g.life end }
	BILL()
	g.tell = function(name) handlers[name]() end
	g.wait = function(seconds) for _ = 1, math.round(seconds / 0.05) do g.clock += 0.05 handlers.tick() end end
	g.are = function(...) local is, wanted = table.concat(g.sent, ", "), table.concat({ ... }, ", ") if is ~= wanted then error(`said "{is}", not "{wanted}"`, 2) end end
	return g
end

case("nothing while nothing happens", function() local g = game() g.wait(5) g.are() end)
case("a death: what there was, before the bill, and what is left just after the life", function()
	local g = game()
	g.life = 0 g.tell("own_died") g.wait(0.5) g.are()
	g.wait(0.2) g.are("fell 500 20000")
	g.wait(0.3) g.life = 200 g.wait(0.05) g.money = { cash = 0, stash = 0, bank = 5000 }
	g.wait(0.6) g.are("fell 500 20000", "back 0 5000")
	g.wait(5) g.are("fell 500 20000", "back 0 5000")
end)
case("helped up at once: said before the bill", function()
	local g = game()
	g.life = 0 g.tell("own_died") g.wait(0.1) g.tell("xel:body:revive") g.are("fell 500 20000")
	g.life = 200 g.wait(0.6) g.are("fell 500 20000", "back 500 20000")
	g.tell("xel:body:revive") g.are("fell 500 20000", "back 500 20000")
end)
case("an arrest, without a death", function()
	local g = game()
	g.tell("player_busted") g.wait(0.8) g.are("fell 500 20000")
	g.money = { cash = 0, stash = 0, bank = 5000 } g.wait(3) g.are("fell 500 20000", "back 0 5000")
end)
case("no money to read: nothing said, and no error", function()
	local g = game()
	g.money = {} g.life = 0 g.tell("own_died") g.wait(2) g.life = 200 g.wait(2) g.are()
	health = nil BILL()
end)
print(`{passed} passed, {failed} failed`)
