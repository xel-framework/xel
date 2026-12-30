-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Keeps the engine off while the server says so. Only the driver's own game can.
--
-- The platform has one hold on the engine for all resources: the last to ask has it, and
-- when that one lets go, nobody has. So it is asked for on every frame (that costs
-- nothing): whoever else lets go, ours is back at once. And we never ask for "on", which
-- would start an engine that another resource keeps off.

local able = type(car) == "table" and type(car.engine) == "function"
local held, again = false, false

local function let_go()
	if held then
		held = false
		car.engine() -- only our own hold: the engine stays off, but they may start it
	end
end

net.on("xel_keys:hold", function(on_)
	if not able then
		if on_ then
			net.emit("xel_keys:old")
		end
	elseif on_ == true then
		-- The platform switches it off once and doesn't look again, and the game may start it after
		-- that, as when the driver has just sat down. Letting go for a frame makes it a new order.
		held, again = true, held
	else
		let_go()
	end
end)

-- The key that locks and opens the doors: the server says which vehicle, and whether they may.
local doors = Config.doors
if doors.enabled and doors.key ~= "" and type(input) == "table" and type(input.pressed) == "function" and input.has_key(doors.key) then
	on("tick", function()
		if input.pressed(doors.key) and not input.overlay_busy() then
			net.emit("xel_keys:doors")
		end
	end)
end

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
