-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The only one who can repair a car is the game of its driver. The server asks, this does
-- it and says how it went. The answer is a word the server knows.

local able = type(car) == "table" and type(car.repair) == "function" and type(car.health) == "function"

XEL.registerCallback("repair", function(action)
	local said = "cant"
	if not able then
		said = "old"
	else
		local state = car.health()
		if not state then
			said = "noCar" -- on foot, or it is a wreck
		elseif action == "look" then
			said = if state.body >= 0.999 and state.parts == 0 then "whole" else "ok"
		elseif action == "repair" then
			local ok, why = car.repair()
			if ok then
				said = "ok"
			elseif type(why) == "string" and why:find("not damaged", 1, true) then
				said = "whole"
			elseif type(why) == "string" and why:find("Stop the car", 1, true) then
				said = "moving"
			end
		end
	end
	local state = able and car.health()
	if said == "ok" and action == "repair" then
		set_timeout(1500, function()
			local now_ = car.health()
			if now_ then
				net.emit("xel_repair:glass", now_.parts)
			end
		end)
	end
	return said, state and state.body, state and state.parts
end)

-- Some models have no glass where others do, and the game says it is broken from the start. Told once for each vehicle
-- one gets into, the server knows which windows of a model were ever seen whole.
local told = nil
if able and type(car.model) == "function" then
	set_interval(2000, function()
		local model = car.model()
		if model ~= told then
			local state = model and car.health()
			if not model or state then
				told = model
			end
			if state then
				net.emit("xel_repair:glass", state.parts)
			end
		end
	end)
end
