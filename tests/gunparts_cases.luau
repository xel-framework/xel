-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_gunparts in a player's game: what the server says is on a gun is put on it, in its place, and only once.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    parts of guns: " .. name) else failed += 1 HOST.print("FAIL  parts of guns: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local BARE, K17 = "5595784f", "5875b5dc"
local hand, rows, writes = BARE, {}, 0
weapon = { current = function() return hand end }
-- The game's own inventory: the locker, a K17 in it with its kit, and a cap on its muzzle.
local function reset()
	rows = {
		{ id = "L", item = "7a2bba25", slot = "0" },
		{ id = "G", item = K17, slot = "1", parent = "L", carried = true },
		{ id = "K", item = "8926a49b", slot = "2", parent = "G", worn = true },
		{ id = "D", item = "00000001", slot = "548c62f1", parent = "K", worn = true },
	}
end
reset()
local function row(id) for i, r in rows do if r.id == id then return r, i end end return nil end
if not OLD then
	items = {
		list = function() return table.clone(rows) end,
		add_to = function(item, parent, slot)
			assert(row(parent), "no such entry") writes += 1
			local id = "N" .. writes
			set_timeout(100, function() table.insert(rows, { id = id, item = item, slot = slot, parent = parent, worn = false }) end)
			return 1
		end,
		wear = function(id, on, slot)
			local r = row(id)
			if on then for _, other in rows do if other.parent == r.parent and other.slot == slot then other.worn = false end end end
			r.worn = on writes += 1
			return true
		end,
		remove = function(id) local _, i = row(id) table.remove(rows, i) writes += 1 return true end,
	}
end

LOAD()
emit("resource_started", "xel_gunparts")
HOST.server("xel:client:load", { source = 7, citizenid = "A1", job = { name = "unemployed", onDuty = false, grade = { level = 0 } }, items = {}, money = { bank = 0, cash = 0, dirty = 0 }, metadata = {} }, { config = { locale = "en" }, jobs = {}, gangs = {}, items = {}, groups = {} })
local function sent(name)
	local out = {}
	for _, s in HOST.sent do if s.name == name then table.insert(out, s.args) end end
	return out
end
local function answer(list) local all = sent("xel:cb:xel_gunparts") HOST.server("xel:cbr:xel_gunparts", all[#all][1], true, list) end
local function on()
	local out = {}
	for _, r in rows do if r.parent == "K" and r.worn then table.insert(out, r.item) end end
	table.sort(out)
	return table.concat(out, " ")
end
local gun = Config.guns.pistol_k17

if OLD then
	case("a platform that can't write in the game's inventory: nothing is said or asked", function()
		hand = K17
		HOST.wait(5)
		eq(#sent("xel_gunparts:able"), 0) eq(#sent("xel:cb:xel_gunparts"), 0)
	end)
	HOST.print(`\n{passed} passed, {failed} failed`)
	return
end

case("it says that it can, and asks nothing with empty hands", function()
	HOST.wait(3)
	eq(#sent("xel_gunparts:able"), 1) eq(#sent("xel:cb:xel_gunparts"), 0)
end)

case("a gun comes to the hand: its parts go in their places", function()
	hand = K17
	HOST.wait(0.6)
	eq(sent("xel:cb:xel_gunparts")[1][3], K17)
	answer({ gun.suppressor, gun.gunlight })
	HOST.wait(3)
	local want = { gun.suppressor[1], gun.gunlight[1] }
	table.sort(want)
	eq(on(), table.concat(want, " "))
	eq(#sent("xel:cb:xel_gunparts"), 1, "asked once")
end)

case("taken out again with everything on it: nothing is written", function()
	local before = writes
	hand = BARE HOST.wait(1) hand = K17 HOST.wait(0.6)
	answer({ gun.suppressor, gun.gunlight })
	HOST.wait(3)
	eq(writes, before)
end)

case("a part comes off: it leaves the gun, and what the game had there is back", function()
	HOST.server("xel_gunparts:again")
	HOST.wait(0.1)
	answer({ gun.gunlight })
	HOST.wait(3)
	local want = { "00000001", gun.gunlight[1] }
	table.sort(want)
	eq(on(), table.concat(want, " "))
end)

case("the gun isn't there yet: asked again a little later", function()
	hand = BARE HOST.wait(1) rows = {} hand = K17 HOST.wait(0.6)
	answer({ gun.suppressor })
	HOST.wait(1)
	reset()
	HOST.wait(1)
	answer({ gun.suppressor })
	HOST.wait(3)
	eq(on(), gun.suppressor[1])
end)

HOST.print(`\n{passed} passed, {failed} failed`)
