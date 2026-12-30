-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The bulletproof vest: the half in the game (armour.luau), with a small stand-in of it.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    armour: " .. name) else failed += 1 print("FAIL  armour: " .. name .. "\n      " .. tostring(why)) end
end
local clock, has, most, busy, tick, hear, sent = 0, 50, 50, false, nil, nil, {}
now = function() return clock end
armour = {
	get = function() return has, most end,
	set = function(n) if most <= 0 then return n == 0, 0 end has = math.min(n, most) return true, has end,
}
skin = { made = function() return busy and "making" or "yours" end }
set_interval = function(_, fn) tick = fn end
net = { on = function(_, fn) hear = fn end, emit = function(_, id, n) table.insert(sent, { id, n }) end }
XEL = { player = { metadata = {} } }
LOAD()
local function run(n) for _ = 1, n or 5 do clock += 0.2 tick() end end
local function start(id, n) has, most, busy = 50, 50, false XEL.player.metadata.isDead = nil table.clear(sent) hear(id, n) run() end

case("nothing heard yet: the game's armour is left alone", function()
	run()
	assert(has == 50)
end)
case("clothes that look like a vest stop nothing", function()
	start(nil, 0)
	assert(has == 0 and #sent == 0)
end)
case("a vest has what it had, whatever the game gives it", function()
	start("a", 31)
	assert(has == 31 and #sent == 0, has)
	has = 50 run() -- dressed again
	assert(has == 31 and #sent == 0)
end)
case("a hit is told, once, and it never goes up again", function()
	start("a", 50)
	has = 20 run()
	assert(#sent == 1 and sent[1][1] == "a" and sent[1][2] == 20, #sent)
	has = 50 run()
	assert(has == 20 and #sent == 1)
	has = 0 run()
	assert(sent[#sent][2] == 0)
end)
case("off, on again, and a new body: none of it is a hit", function()
	start("a", 40)
	Armour.busy = function() return true end
	has, most = 0, 0 run()
	has, most = 50, 50 run(1)
	assert(has == 40, "more while they dress")
	Armour.busy = function() return false end
	has, most = 50, 50 run()
	assert(has == 40 and #sent == 0)
	has, most = 0, 0 run(2)
	has, most = 40, 50 run()
	assert(#sent == 0, "gone for a moment")
	busy, has = true, 0 run()
	busy, has = false, 0 run()
	assert(has == 40 and #sent == 0, `{has} {#sent}`)
	has = 3 run(1) has = 40 run() -- a moment only
	assert(#sent == 0)
end)
case("down: nothing is a hit, and what was left is back with them", function()
	start("a", 40)
	XEL.player.metadata.isDead = true has = 0 run()
	XEL.player.metadata.isDead = nil run()
	assert(has == 40 and #sent == 0)
end)
case("shot to pieces, the game takes it off: it is worn out, for the dead too", function()
	start("a", 18)
	has, most = 0, 0 run()
	assert(#sent == 1 and sent[1][2] == 0, #sent)
	start("b", 18)
	XEL.player.metadata.isDead = true has, most = 0, 0 run()
	assert(#sent == 1 and sent[1][1] == "b" and sent[1][2] == 0)
	start(nil, 0)
	has, most = 0, 0 run()
	assert(#sent == 0)
end)
case("what a script adds goes first, and is on nothing without a vest", function()
	start("a", 20)
	hear(nil, 0, 10) run()
	assert(has == 30)
	has = 24 run()
	assert(#sent == 0, "the vest paid")
	has = 15 run()
	assert(sent[#sent][2] == 15, sent[#sent] and sent[#sent][2])
	start(nil, 0)
	hear(nil, 0, 10) run()
	assert(has == 0)
end)
print(`{passed} passed, {failed} failed`)
