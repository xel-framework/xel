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

LOAD()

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
