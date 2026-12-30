-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_jobs in the game, where the platform doesn't seat people from the server: the seats /putin asks for, as the server says.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    seats: " .. name) else failed += 1 HOST.print("FAIL  seats: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

-- A vehicle of `HOST.passengers` passenger seats, nobody in them. The game seats the player in any seat it has.
local asked = {}
seat = {
	put = function(object, n)
		if object == nil then return true end
		table.insert(asked, n == nil and "any" or n)
		if n == nil or n < (HOST.passengers or 3) then
			HOST.car, HOST.seat = { model = "3d45e1e69ec09232" }, n or 0
		end
		return true
	end,
	leave = function() HOST.car = nil return true end,
	current = function() return HOST.car and { seat = HOST.seat } or nil end,
}
LOAD()
emit("resource_started", "xel_jobs")

local ticket = 0
local function put_in(passengers: number, order)
	HOST.passengers, HOST.car, asked = passengers, nil, {}
	ticket += 1
	HOST.server("xel_jobs:putIn", ticket, 10, 102, order)
	HOST.wait(9.5)
	return asked, HOST.last("xel_jobs:seated")
end

case("the first seat the server says, and which one it was is told", function()
	local a, said = put_in(3, { 1, 2, 3, 0 })
	eq(#a, 1, "seats asked") eq(a[1], 1, "first seat asked")
	eq(said[1], ticket) eq(said[2], 1, "seat said")
end)

case("the game doesn't take one: the next, for a while each", function()
	local a, said = put_in(1, { 2, 0 })
	eq(table.concat(a, " "), "2 0", "seats asked") eq(said[2], 0, "seat said")
end)

case("none of them: any free seat, with what is left of the time", function()
	local a = put_in(1, { 2, 3 })
	eq(table.concat(a, " "), "2 3 any", "seats asked")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
