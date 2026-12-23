-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_jobs in the game: which seat /putin asks for, in vehicles of every size.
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
}
function NetToVeh(object) return object == 102 and 55 or 0 end
function PlayerPedId() return 1 end
function GetSeatPedIsUsing() return HOST.car and HOST.seat or -2 end
function GetVehicleMaxNumberOfPassengers(v) return v == 55 and HOST.passengers or 0 end
function IsVehicleSeatFree(v, n) return v == 55 and n >= -1 and n < HOST.passengers end

LOAD()
emit("resource_started", "xel_jobs")

local ticket = 0
local function put_in(passengers: number?, object: number?)
	HOST.passengers, HOST.car, asked = passengers, nil, {}
	ticket += 1
	HOST.server("xel_jobs:putIn", ticket, 10, object or 102, { 1, 2, 3, 0 })
	HOST.wait(4)
	return asked, HOST.last("xel_jobs:seated")
end

case("a two-seat car: the seat next to the driver, never a back seat it lacks", function()
	local a, said = put_in(1)
	eq(a[1], 0, "first seat asked")
	eq(said[1], ticket) eq(said[2], 0, "seat said") eq(said[3], 1, "passenger seats said")
end)

case("two passenger seats: no back bench, the seat next to the driver first", function()
	local a = put_in(2)
	eq(a[1], 0, "first seat asked")
end)

case("a car with a back bench: the back first, as Config.seatOrder says", function()
	local a, said = put_in(3)
	eq(a[1], 1, "first seat asked")
	eq(said[2], 1, "seat said") eq(said[3], 3, "passenger seats said")
end)

case("a seat the car lacks is never asked for, even when the game can't say who sits where", function()
	local was = IsVehicleSeatFree
	IsVehicleSeatFree = nil
	local a = put_in(1)
	IsVehicleSeatFree = was
	eq(#a, 1, "seats asked") eq(a[1], 0, "first seat asked")
end)

case("a vehicle this game doesn't know: Config.seatOrder as it is", function()
	local a = put_in(1, 103)
	eq(a[1], 1, "first seat asked")
end)

case("the platform seats someone from the server: this game says which seats the vehicle beside us has, and asks for none", function()
	HOST.wait(12) -- the seats of the case before are asked for to the end
	local function seats(passengers: number?, object: number?)
		HOST.passengers, HOST.car, asked = passengers, nil, {}
		ticket += 1
		HOST.server("xel_jobs:seats", ticket, object or 102, { 1, 2, 3, 0 })
		HOST.wait(1)
		eq(#asked, 0, "seats asked for")
		local said = HOST.last("xel_jobs:seats")
		eq(said[1], ticket, "ticket")
		return table.concat(said[2], " "), said[3]
	end
	local order, most = seats(3)
	eq(order, "1 2 0", "a back bench") eq(most, 3, "passenger seats")
	eq((seats(1)), "0", "a two-seater")
	eq((seats(2)), "0 1", "no back bench")
	order, most = seats(1, 103)
	eq(order, "1 2 3 0", "a vehicle this game doesn't know") eq(most, nil)
	for _, junk in { "x", {}, false } do HOST.server("xel_jobs:seats", 1, junk, junk) end
end)

HOST.print(`\n{passed} passed, {failed} failed`)
