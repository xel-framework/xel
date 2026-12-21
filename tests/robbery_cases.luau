-- xel_robbery in the game: our prompt where aiming can't hold a place up, at what can be worked, and the alarm on the
-- police's map.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    robbery: " .. name) else failed += 1 HOST.print("FAIL  robbery: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local prompt, pressed, task = false, false, nil
function call(to, name, owner, value)
	if to ~= "xel_core" then return nil end
	if name == "prompt" then
		prompt = value
		local p = pressed
		pressed = false
		return p
	elseif name == "task" then
		task = value
		return true
	end
end
local hand = "5595784f"
weapon.current = function() return hand end

LOAD()
emit("resource_started", "xel_robbery")
HOST.server("xel:client:load", { source = 7, citizenid = "A", job = { name = "unemployed", onDuty = false }, items = {}, money = {}, metadata = {} },
	{ config = { interaction = MENUS and "menus" or "native", markers = { enabled = true, kind = "cylinder", scale = 1 } }, jobs = {}, gangs = {}, items = {}, groups = {} })
HOST.server("xel_robbery:config", { weapons = { "362c337e" }, start = 8, reach = 2, holdUp = "Hold up" })
HOST.server("xel_robbery:places", { { id = 3, x = 10, y = 0, z = 10, person = true, label = "Shop" }, { id = 4, x = 50, y = 0, z = 10, person = false, label = "Back door" } })
local function sent(name)
	local n = 0
	for _, s in HOST.sent do if s.name == name then n += 1 end end
	return n
end

case("no gun in hand, no prompt", function()
	HOST.pos = { x = 10, y = 1, z = 10 }
	HOST.wait(0.5)
	eq(prompt, false)
end)

case(if MENUS then "menus: a gun in hand near the clerk, our prompt holds it up" else "native: aiming does it where someone stands; our prompt only where nobody does", function()
	hand = "362c337e"
	HOST.wait(0.5)
	if MENUS then
		eq(prompt, "Hold up")
		pressed = true
		HOST.wait(0.3)
		eq(sent("xel_robbery:start"), 1) eq(HOST.last("xel_robbery:start")[1], 3)
	else
		-- The stand-in has no peds.aimed: a game that can't say who is aimed at gets the prompt there too.
		eq(prompt, if type(peds) == "table" and peds.aimed then false else "Hold up")
	end
	HOST.pos = { x = 50, y = 1, z = 10 }
	HOST.wait(0.5)
	eq(prompt, "Hold up", "nobody to aim at")
	hand = "5595784f"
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

case("the alarm on the police's map, until it is over", function()
	HOST.server("xel_robbery:alerts", { { x = 10, y = 0, z = 10, label = "Hold-up", seconds = 5 } })
	HOST.wait(1.1)
	eq(#HOST.marks, 1) eq(HOST.marks[1].icon, "blip_cash_robbery")
	HOST.wait(5)
	eq(#HOST.marks, 0)
end)

HOST.print(`\n{passed} passed, {failed} failed`)
