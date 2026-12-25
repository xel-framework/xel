-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_robbery in the game: our prompt near a clerk with a weapon in hand, the game's own robberies passed on with the
-- cash the game gave there, at what can be worked, and the alarm on the police's map.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    robbery: " .. name) else failed += 1 HOST.print("FAIL  robbery: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local prompt, pressed, task = false, false, nil
function call(to, name, owner, value, ...)
	if to ~= "xel_core" then return nil end
	if name == "prompt" then
		prompt = value
		local p = pressed
		pressed = false
		return p
	elseif name == "task" then
		task = value
		return true
	elseif name == "freeAction" then
		local list = HOST.free or {}
		HOST.free = list
		list[value] = (...) or nil
		HOST.freed = if list.fcf9e410 and list.cbea2bf0 then "both" elseif next(list) then "one" else nil
		return true
	end
end
local hand = "5595784f"
weapon.current = function() return hand end
-- The game's own wallet, where the platform can set it (after p11.202): what was taken back.
local taken_back = {}
if ACTS then
	wallet = { add = function(bucket, delta) table.insert(taken_back, { bucket, delta }) return 0 end }
end

-- The shop's interior, the game's control behind its buttons, and what the game keeps on them.
local inside, shut, kept_items = nil, {}, {}
world = world or {}
world.interior = function() return inside and { id = inside } or nil end
input = input or {}
input.block = function(control, on_, claim) assert(claim == "bag", "claim") shut[control] = on_ or nil return true end
items = { list = function() return table.clone(kept_items) end, remove = function(id)
	for i, row in kept_items do if row.id == id then table.remove(kept_items, i) return true end end
	return false
end }

LOAD()
emit("resource_started", "xel_robbery")
HOST.server("xel:client:load", { source = 7, citizenid = "A", job = { name = "unemployed", onDuty = false }, items = {}, money = {}, metadata = {} },
	{ config = { interaction = MENUS and "menus" or "native", markers = { enabled = true, kind = "cylinder", scale = 1 } }, jobs = {}, gangs = {}, items = {}, groups = {} })
local function sent(name)
	local n = 0
	for _, s in HOST.sent do if s.name == name then n += 1 end end
	return n
end

-- This half started after the server sent the settings (a restart): it asks, or no prompt would ever show.
case("no settings yet: it asks the server, and stops once they come", function()
	HOST.wait(1.1)
	assert(sent("xel_robbery:hello") >= 1, "no hello")
end)
HOST.server("xel_robbery:config", { start = 8, reach = 2, holdUp = "Hold up", holdups = true, money = true, takeBack = true, grace = 20 })
HOST.server("xel_robbery:places", { { id = 3, x = 10, y = 0, z = 10, person = true, label = "Shop" }, { id = 4, x = 50, y = 0, z = 10, person = false, label = "Back door" } })
case("settings came: no more asking", function()
	local before = sent("xel_robbery:hello")
	HOST.wait(3.5)
	eq(sent("xel_robbery:hello"), before, "hellos")
end)

case("no gun in hand, no prompt", function()
	HOST.pos = { x = 10, y = 1, z = 10 }
	HOST.wait(0.5)
	eq(prompt, false)
end)

-- Our prompt near the clerk with a gun in hand, on every build: with peds.aimed (ACTS, as the platform after build 196) too,
-- where the clerk players aim at may be the game's own and not XEL's. Hidden there, nothing at all showed (build 197).
case((if ACTS then "aiming can do it too, " else "") .. "a gun in hand near the clerk: our prompt holds it up", function()
	hand = "362c337e"
	HOST.wait(0.5)
	eq(prompt, "Hold up", "near the clerk")
	local before = sent("xel_robbery:start")
	pressed = true
	HOST.wait(0.3)
	eq(sent("xel_robbery:start"), before + 1) eq(HOST.last("xel_robbery:start")[1], 3)
	HOST.pos = { x = 50, y = 1, z = 10 }
	HOST.wait(0.5)
	eq(prompt, "Hold up", "nobody to aim at")
	hand = "5595784f"
end)

-- A new place, sent while they play (an admin put it down): the prompt there at once, no restart.
case("a place put down while they play: the prompt there", function()
	hand = "362c337e"
	HOST.server("xel_robbery:places", { { id = 3, x = 10, y = 0, z = 10, person = true, label = "Shop" }, { id = 4, x = 50, y = 0, z = 10, person = false, label = "Back door" },
		{ id = 97, x = 200, y = 0, z = 10, person = true, label = "Corner store" } })
	HOST.pos = { x = 202, y = 0, z = 10 }
	HOST.wait(0.5)
	eq(prompt, "Hold up")
	pressed = true
	HOST.wait(0.3)
	eq(HOST.last("xel_robbery:start")[1], 97)
	hand = "5595784f"
	HOST.pos = { x = 50, y = 1, z = 10 }
	HOST.wait(0.3)
end)

-- The game's own shop robbery (the platform's robbery event): ours threatened its clerk, the server is asked to make it
-- one of XEL's. Not for someone else's robbery, not again every second, and again after a while.
case("threatening the game's own clerk: the server is asked, once for the site", function()
	local before = sent("xel_robbery:site")
	HOST.server("sixm:robbery", "site", 8, 200, 1, 10, {}, 5, {})
	eq(sent("xel_robbery:site"), before, "another player's robbery")
	HOST.server("sixm:robbery", "start", 7, 200, 1, 10)
	eq(sent("xel_robbery:site"), before, "not a site")
	HOST.server("sixm:robbery", "site", 7, 200.5, 1, 10, {}, 5, {})
	eq(sent("xel_robbery:site"), before + 1, "theirs")
	local args = HOST.last("xel_robbery:site")
	eq(args[1], 200.5) eq(args[2], 1) eq(args[3], 10)
	HOST.wait(1)
	HOST.server("sixm:robbery", "site", 7, 200.5, 1, 10, {}, 5, {})
	eq(sent("xel_robbery:site"), before + 1, "a second later")
	HOST.wait(15)
	HOST.server("sixm:robbery", "site", 7, 200.5, 1, 10, {}, 5, {})
	eq(sent("xel_robbery:site"), before + 2, "15 s later")
end)

-- The cash the game gives at the site of their robbery (the platform's `money_changed`): told to the server, and taken back
-- from the game's wallet where the platform can. A fall, someone else's robbery, or long after it: nothing.
case("the game's cash taken in their robbery: told, and taken back where the platform can", function()
	local before = sent("xel_robbery:took")
	emit("money_changed", { cash = 650, bank = 0, stash = 0 }, { cash = 400, bank = 0, stash = 0 })
	eq(sent("xel_robbery:took"), before + 1, "a rise of 250")
	local args = HOST.last("xel_robbery:took")
	eq(args[1], 250) eq(args[2], 200.5) eq(args[3], 1) eq(args[4], 10)
	if ACTS then
		eq(#taken_back, 1, "taken back") eq(taken_back[1][1], "cash") eq(taken_back[1][2], -250)
	else
		eq(#taken_back, 0, "no wallet.add on this build")
	end
	emit("money_changed", { cash = 400, bank = 0, stash = 0 }, { cash = 650, bank = 0, stash = 0 })
	eq(sent("xel_robbery:took"), before + 1, "a fall")
	emit("money_changed", { cash = 400, bank = 900, stash = 0 }, { cash = 400, bank = 0, stash = 0 })
	eq(sent("xel_robbery:took"), before + 1, "the bank")
	emit("money_changed", { cash = 500, bank = 0, stash = 0 }, nil)
	eq(sent("xel_robbery:took"), before + 1, "no before")
	HOST.wait(21)
	emit("money_changed", { cash = 700, bank = 0, stash = 0 }, { cash = 400, bank = 0, stash = 0 })
	eq(sent("xel_robbery:took"), before + 1, "long after the robbery")
	HOST.server("sixm:robbery", "site", 8, 300, 1, 10, {}, 5, {})
	emit("money_changed", { cash = 700, bank = 0, stash = 0 }, { cash = 400, bank = 0, stash = 0 })
	eq(sent("xel_robbery:took"), before + 1, "someone else's robbery")
end)

-- A robbery the server refused goes on in the game: the cash it gives is still taken back (the server pays nothing).
case("a refused robbery: the game's cash is still taken back", function()
	local before, back = sent("xel_robbery:took"), #taken_back
	HOST.server("sixm:robbery", "site", 7, 400, 1, 10, {}, 5, {})
	emit("money_changed", { cash = 520, bank = 0, stash = 0 }, { cash = 400, bank = 0, stash = 0 })
	eq(sent("xel_robbery:took"), before + 1, "told, for the server to refuse")
	if ACTS then
		eq(#taken_back, back + 1, "taken back") eq(taken_back[#taken_back][2], -120)
	end
end)

case("the owner turned the money off: nothing told", function()
	HOST.server("xel_robbery:config", { start = 8, reach = 2, holdUp = "Hold up", holdups = true, money = false, takeBack = true, grace = 20 })
	local before = sent("xel_robbery:took")
	HOST.server("sixm:robbery", "site", 7, 300, 1, 10, {}, 5, {})
	emit("money_changed", { cash = 700, bank = 0, stash = 0 }, { cash = 400, bank = 0, stash = 0 })
	eq(sent("xel_robbery:took"), before, "told")
	HOST.server("xel_robbery:config", { start = 8, reach = 2, holdUp = "Hold up", holdups = true, money = true, takeBack = true, grace = 20 })
end)

-- XEL's own hold-ups off (the default): no prompt of ours, even with a gun near a clerk.
case("XEL's own hold-ups off: no Hold up prompt", function()
	HOST.server("xel_robbery:config", { start = 8, reach = 2, holdUp = "Hold up", holdups = false, money = true, takeBack = true, grace = 20 })
	hand = "362c337e"
	HOST.pos = { x = 10, y = 1, z = 10 }
	HOST.wait(0.5)
	eq(prompt, false, "near the clerk")
	hand = "5595784f"
	HOST.server("xel_robbery:config", { start = 8, reach = 2, holdUp = "Hold up", holdups = true, money = true, takeBack = true, grace = 20 })
	HOST.pos = { x = 50, y = 1, z = 10 }
	HOST.wait(0.3)
end)

-- The server says why a knife or someone else's gun won't do: the prompt shows for anything in hand, and as far
-- from the clerk as the server lets a place be held up from (start), not only at the counter.
case("anything in hand, from across the shop: the prompt, so that the server can say why", function()
	hand = "6b992eee"
	HOST.pos = { x = 56, y = 0, z = 10 }
	HOST.wait(0.5)
	eq(prompt, "Hold up", "6 m away, a knife")
	HOST.pos = { x = 59, y = 0, z = 10 }
	HOST.wait(0.5)
	eq(prompt, false, "9 m away")
	hand = "5595784f"
	HOST.wait(0.3)
end)

case("in a robbery: the key at what can be worked now, a mark on the ground, the HUD", function()
	HOST.server("xel_robbery:state", { id = 3, label = "Shop", text = "1 left", left = 1, count = 2, spots = {
		{ id = 3, x = 10, y = 0, z = 10, what = "register", label = "Empty the register", state = "done" },
		{ id = 9, x = 14, y = 0, z = 10, what = "safe", label = "Crack the safe", state = "ready" },
	} })
	HOST.pos = { x = 10, y = 0.5, z = 10 }
	HOST.wait(1.1)
	eq(prompt, false, "a done one")
	assert(HOST.marker.spot9 and not HOST.marker.spot3, "the marks")
	eq(task.done, 1) eq(task.count, 2)
	HOST.pos = { x = 14, y = 0.5, z = 10 }
	HOST.wait(0.3)
	eq(prompt, "Crack the safe")
	local before = sent("xel_robbery:act")
	pressed = true
	HOST.wait(0.3)
	eq(sent("xel_robbery:act"), before + 1) eq(HOST.last("xel_robbery:act")[1], 9)
	HOST.server("xel_robbery:state", false)
	HOST.wait(1.1)
	eq(prompt, false) eq(task, false) eq(next(HOST.marker), nil)
end)

-- The word that it is over can be lost (the resource restarted meanwhile): the text stayed on the screen, far away.
case("a robbery the server says no more of, or left far behind: off the screen", function()
	local s = { id = -5, label = "Shop", text = "Take the money", left = 0, count = 0, spots = {}, zone = { x = 10, y = 0, z = 10, radius = 20 } }
	HOST.pos = { x = 10, y = 0, z = 10 }
	for _ = 1, 4 do -- as long as it is said again
		HOST.server("xel_robbery:state", s)
		HOST.wait(5)
		eq(task and task.title, "Shop", "while it lasts")
	end
	HOST.wait(9)
	eq(task, false, "nothing said for 14 s")
	HOST.server("xel_robbery:state", s)
	HOST.wait(1.1)
	eq(task and task.title, "Shop", "again")
	HOST.pos = { x = 40, y = 0, z = 10 }
	HOST.wait(1.1)
	eq(task and task.title, "Shop", "just out: the server's to say")
	HOST.pos = { x = 300, y = 0, z = 10 }
	HOST.wait(1.1)
	eq(task, false, "far away")
end)

case("the alarm on the police's map, until it is over", function()
	HOST.server("xel_robbery:alerts", { { x = 10, y = 0, z = 10, label = "Hold-up", seconds = 5 } })
	HOST.wait(1.1)
	eq(#HOST.marks, 1) eq(HOST.marks[1].icon, "blip_cash_robbery")
	HOST.wait(5)
	eq(#HOST.marks, 0)
end)

-- `bag`: no bag, no robbery.
local ROOM, INTERACT = 15105, 0xF2BB78BB
local function pockets(list)
	HOST.server("xel:client:load", { source = 7, citizenid = "A", job = { name = "unemployed", onDuty = false }, items = list, money = {}, metadata = {} },
		{ config = { interaction = MENUS and "menus" or "native", markers = { enabled = true, kind = "cylinder", scale = 1 } }, jobs = {}, gangs = {},
			items = { duffelbag = { name = "duffelbag", label = "Bag", holds = { slots = 40, maxWeight = 50000 } } }, groups = {} })
end
local function robbed_shop() HOST.server("sixm:robbery", "site", me().id, 10, 0, 10, 0, ROOM) end
local SHOP = { id = -5, label = "Shop", text = "Take it", left = 0, count = 0, spots = {}, zone = { x = 10, y = 0, z = 10, radius = 20 } }

case("without a bag: the game's button is off in the shop they rob, and the bag the game hangs on them goes", function()
	HOST.server("xel_robbery:config", { start = 8, reach = 2, holdUp = "Hold up", holdups = true, money = true, takeBack = true, grace = 20, bag = true })
	HOST.pos = { x = 10, y = 0, z = 10 }
	pockets({})
	inside = ROOM
	HOST.wait(1.1)
	eq(shut[INTERACT], nil, "nobody robs yet")
	robbed_shop()
	HOST.wait(1.1)
	eq(shut[INTERACT], true, "robbed, no bag") eq(HOST.freed, nil, "nothing to take")
	kept_items = { { id = 1, slot = "2a0de6f6" }, { id = 2, slot = "e2f17c38" } }
	HOST.wait(1.1)
	eq(#kept_items, 1, "the game's bag") eq(kept_items[1].id, 2, "and only that")
	inside = 99
	HOST.wait(1.1)
	eq(shut[INTERACT], nil, "another interior")
	inside = ROOM
	HOST.wait(1.1)
	eq(shut[INTERACT], true, "back in it")
	inside = nil
	HOST.wait(1.1)
	eq(shut[INTERACT], nil, "outside")
end)

case("with a bag: the button stays, and taking is given back only while the server has the robbery", function()
	pockets({ duffelbag = 1 })
	inside = ROOM
	robbed_shop()
	HOST.wait(1.1)
	eq(shut[INTERACT], nil, "the button") eq(HOST.freed, nil, "not taken by the server yet")
	HOST.server("xel_robbery:state", SHOP)
	HOST.wait(1.1)
	eq(HOST.freed, "both", "taking")
	kept_items = { { id = 3, slot = "42ed18b0" } }
	HOST.wait(1.1)
	eq(#kept_items, 0, "the game's own bag, beside ours")
	HOST.server("xel_robbery:state", false)
	HOST.wait(1.1)
	eq(HOST.freed, nil, "over")
end)

case("`bag = false`: no bag asked for, and the game's stays", function()
	HOST.server("xel_robbery:config", { start = 8, reach = 2, holdUp = "Hold up", holdups = true, money = true, takeBack = true, grace = 20, bag = false })
	pockets({})
	robbed_shop()
	kept_items = { { id = 4, slot = "2a0de6f6" } }
	HOST.server("xel_robbery:state", SHOP)
	HOST.wait(1.1)
	eq(shut[INTERACT], nil, "the button") eq(HOST.freed, "both", "taking") eq(#kept_items, 1, "the game's bag")
	HOST.server("xel_robbery:state", false)
	inside = nil
	HOST.wait(1.1)
	eq(HOST.freed, nil, "over")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
