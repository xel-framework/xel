-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Keeps the engine off while the server says so. Only the driver's own game can.
--
-- The platform has one hold on the engine for all resources: the last to ask has it, and
-- when that one lets go, nobody has. So it is asked for on every frame (that costs
-- nothing): whoever else lets go, ours is back at once. And we never ask for "on", which
-- would start an engine that another resource keeps off.

-- It also reads a car's gauge once, after a pump of the game's was paid.

local able = type(car) == "table" and type(car.engine) == "function"
local held, again = false, false

local function let_go()
	if held then
		held = false
		car.engine() -- only our own hold: the engine stays off, but they may start it
	end
end

net.on("xel_fuel:hold", function(on_)
	if not able then
		if on_ then
			net.emit("xel_fuel:old")
		end
	elseif on_ == true then
		-- The platform switches it off once and doesn't look again, and the game may start it after
		-- that, as when the driver has just sat down. Letting go for a frame makes it a new order.
		held, again = true, held
	else
		let_go()
	end
end)

on("tick", function()
	if again then
		again = false
		car.engine()
		return
	end
	-- False: they left the seat. The next car may be anyone's, and the server says it
	-- again every second if it has to.
	if held and not car.engine(false) then
		let_go()
	end
end)

-- What the tank has once it stops rising. The game takes the money before it pours, so a level that hasn't moved yet says
-- nothing: it is watched until it rises. It never did: no answer, and the server goes by what was paid.
net.on("xel_fuel:read", function(object)
	if type(object) ~= "number" or type(car) ~= "table" or type(car.fuel) ~= "function" then
		return
	end
	local first, last, still, looks = nil, nil, 0, 0
	local function look()
		local share = car.fuel(object)
		first = first or share
		still = if share and share == last then still + 1 else 0
		last, looks = share or last, looks + 1
		local rose = first and last > first + 0.005
		if (rose and still >= 3) or looks >= 28 then
			return net.emit("xel_fuel:read", object, if rose then last else nil)
		end
		set_timeout(250, look)
	end
	look()
end)

-- The game's own menu at its pumps has "Refuel" and "Repair". Repairs are a mechanic's here, so that one is left out, by
-- its words in the player's language. Not by its place: the same script of the game opens the lists of a store's shelves.
-- The game has it back when this resource stops.
local STATION = "5b5eeffe" -- the game's script of that menu
local REPAIR = "c0381474" -- the game's text of that row
if type(ui) == "table" and type(ui.game_rows) == "function" and type(text) == "table" and type(text.get) == "function" then
	local function leave_out()
		local word = text.get(REPAIR)
		if type(word) ~= "string" or word == "" then
			return set_timeout(5000, leave_out) -- the game's texts aren't loaded yet
		end
		ui.game_rows({ { script = STATION, row = word, remove = true } })
	end
	leave_out()
end
