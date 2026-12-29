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

-- The car: at 0, 0, its nose to the north, its boot to the south.
local near, doors, prompts, blocked = nil, {}, {}, {}
if not OLD then
	car.nearest = function(r) return near end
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
	local function look(x, y, open_)
		HOST.pos, doors = { x = x, y = y, z = 10 }, open_ and { "boot" } or {}
		HOST.wait(0.5)
		if HOST.last("xel_trunk:faces") then
			HOST.server("xel_trunk:faces", 12, 0) -- what the server answers
			HOST.wait(0.5)
		end
		HOST.frame()
		return prompts.now
	end
	near = { id = 12, x = 0, y = 0, z = 10, driven = false }
	eq(look(0, -2.6, true), nil, "before the server's rules")
	eq(blocked.trunk, nil, "the game's own, before them")
	HOST.server("xel_trunk:rules", { words = "Open the trunk", reach = 4.5, behind = 0.8 })
	eq(blocked.trunk, true, "the game's own actions there")
	eq(look(0, -2.6, true), "Open the trunk", "at the back")
	eq(math.abs(prompts.at.x) < 0.01 and math.abs(prompts.at.y + 2) < 0.01, true, "in the boot")
	prompts.press = true
	HOST.frame()
	eq(HOST.last("xel_trunk:open")[1], 12, "pressed")
	eq(look(0, -2.6, false), nil, "a shut boot")
	eq(look(0, 2.6, true), nil, "at the nose")
	eq(look(2.2, -1, true), nil, "at the side")
	eq(look(0, -6, true), nil, "too far")
	near.driven = true
	eq(look(0, -2.6, true), nil, "somebody drives it")
	near.driven = false
	HOST.server("xel_trunk:rules", { words = "Open the trunk", reach = 4.5, behind = 0.8, button = false })
	eq(look(0, -2.6, true), nil, "a server of menus")
	near = nil
	eq(look(0, -2.6, true), nil, "no car")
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
