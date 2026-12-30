-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_trunk in the game: the boot opens and shuts when the server says so, and a platform build without car.door is left alone.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    trunk: " .. name) else failed += 1 HOST.print("FAIL  trunk: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local asked = {}
if OLD then
	car = { model = function() return nil end } -- a platform build from before car.door
else
	car = { door = function(object, door, open)
		assert(type(object) == "number" and (door == "boot" or door == 5) and type(open) == "boolean", "a bad door")
		table.insert(asked, `{object} {door} {open}`)
		if object == 13 then error("not yours") end -- a car the game no longer runs
		return true
	end }
end

local doors, prompts, blocked = {}, {}, {}
if not OLD then
	car.doors = function(id) assert(id == 12, "another car") return doors end
	interaction = { block = function(name, on_) blocked[name] = on_ return true end }
	local real = call
	function call(to, name, ...)
		if to == "xel_core" and name == "prompt" then
			local who, words, _, at = ...
			assert(who == "xel_trunk", "whose")
			prompts.now, prompts.at = words or nil, at
			local hit = prompts.press == true
			prompts.press = false
			return words and hit or false
		end
		return real(to, name, ...)
	end
end

LOAD()

case("the button in an open boot", function()
	if OLD then
		return
	end
	local function look(id, open_)
		doors = open_ and { "boot" } or {}
		HOST.server("xel_trunk:at", id, id and { x = 0, y = -2, z = 10 } or nil)
		HOST.wait(0.5)
		return prompts.now
	end
	eq(look(12, true), nil, "before the words")
	eq(blocked.trunk, nil, "the game's own, before them")
	HOST.server("xel_trunk:words", "Open the trunk")
	eq(blocked.trunk, true, "the game's own actions there")
	eq(look(12, true), "Open the trunk", "an open boot")
	eq(prompts.at.y, -2, "in the boot")
	prompts.press = true
	HOST.frame()
	eq(HOST.last("xel_trunk:open")[1], 12, "pressed")
	eq(look(12, false), nil, "a shut boot")
	eq(look(12, true), "Open the trunk", "open again")
	eq(look(false, true), nil, "they left")
end)

case("a boot in front: its lid may be the hood", function()
	if OLD then
		return
	end
	local function look(open_, front)
		doors = open_
		HOST.server("xel_trunk:at", 12, { x = 0, y = 2, z = 10 }, front)
		HOST.wait(0.5)
		return prompts.now
	end
	eq(look({ "hood" }, true), "Open the trunk", "called the hood")
	eq(prompts.at.y, 2, "in front")
	eq(look({ "front_left", "boot" }, true), "Open the trunk", "called the boot")
	eq(look({ "front_left" }, true), nil, "shut")
	eq(look({ "hood" }, false), nil, "the hood of a car with its boot at the back")
	eq(look({ "hood" }, "yes"), nil, "rubbish")
	HOST.server("xel_trunk:at", false)
	HOST.wait(0.5)
end)

case("the lid is the game's to shut, the inside is ours", function()
	if OLD then
		return
	end
	local SHUT, pitch = "3491773f", -40
	camera = { get = function() return { x = 0, y = -5, z = 12, pitch = pitch, heading = 0 } end }
	doors = { "boot" }
	HOST.server("xel_trunk:at", 12, { x = 0, y = -2, z = 10 })
	HOST.wait(0.5)
	eq(prompts.now, "Open the trunk", "looking in")
	eq(blocked[SHUT], true, "the game's, looking in")
	pitch = 0
	HOST.frame()
	eq(prompts.now, nil, "looking at the lid")
	eq(blocked[SHUT], false, "the game's, looking at the lid")
	pitch = -40
	HOST.frame()
	eq(blocked[SHUT], true, "in again")
	HOST.server("xel_trunk:at", false)
	HOST.wait(0.5)
	eq(blocked[SHUT], false, "they left")
	camera = nil
end)

case("open, then shut", function()
	HOST.server("xel_trunk:boot", 12, true)
	HOST.server("xel_trunk:boot", 12, false)
	eq(table.concat(asked, ", "), if OLD then "" else "12 boot true, 12 boot false", "asked")
end)

case("rubbish from the server asks nothing", function()
	asked = {}
	for _, args in { { nil, true }, { "12", true }, { 12, "yes" }, { 12 }, { {}, false } } do
		HOST.server("xel_trunk:boot", args[1], args[2])
	end
	eq(#asked, 0, "asked")
end)

case("a car.door that raises doesn't stop the script", function()
	asked = {}
	HOST.server("xel_trunk:boot", 13, true)
	HOST.server("xel_trunk:boot", 12, true)
	eq(#asked, if OLD then 0 else 2, "asked")
end)

HOST.print(`trunk{if OLD then " (old)" else ""}: {passed} passed, {failed} failed`)
