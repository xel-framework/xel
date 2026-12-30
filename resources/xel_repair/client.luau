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

-- On foot, beside an empty vehicle, for a kit. The server says which one: a look at what is broken, then the repair.
-- Another player's game may run that vehicle; the platform hands it to this one first, and says no when somebody sits in it.
local outside = able and type(car.take) == "function"

local function no(why: any): string
	local text = type(why) == "string" and why:lower() or ""
	return if text:find("not damaged", 1, true) then "whole"
		elseif text:find("stop", 1, true) then "moving"
		elseif text:find("someone is in", 1, true) then "occupied"
		elseif text:find("too far", 1, true) then "walkedAway"
		else "cant"
end

XEL.registerCallback("lookBeside", function(id)
	local state = outside and type(id) == "number" and car.health(id)
	if not state then
		return "noCar" -- a wreck, or not in their game yet
	end
	return if state.body >= 0.999 and state.parts == 0 then "whole" else "ok", state.body, state.parts
end)

XEL.registerCallback("beside", function(id)
	if not outside or type(id) ~= "number" then
		return "noCar"
	end
	local mine, why
	for _ = 1, 15 do
		mine, why = car.take(id)
		if mine or why ~= "asked" then
			break
		end
		XEL.wait(200)
	end
	if not mine then
		return no(why)
	end
	local ok, problem = car.repair(id)
	return if ok then "ok" else no(problem)
end)

-- The gesture while they work on it; nothing: it ends.
net.on("xel_repair:work", function(dict, clip)
	if type(anim) ~= "table" or type(anim.play) ~= "function" then
		return
	elseif type(dict) == "string" and type(clip) == "string" then
		pcall(anim.play, dict, clip, { mode = "loop" })
	else
		pcall(anim.stop)
	end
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
