-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Shows the driver where to go, on the map and on the ground. Nothing is decided here: the
-- server looks where they are.

local can_map = type(map) == "table" and type(map.marks) == "function"
local can_mark = type(marker) == "table" and type(marker.set) == "function" and type(marker.clear) == "function"

local function show(spot)
	if can_mark then
		marker.clear("spot")
		if spot then
			-- Where someone stood: the ground is a metre lower.
			pcall(marker.set, "spot", { x = spot.x, y = spot.y, z = spot.z - 0.95, scale = 3 })
		end
	end
	if not can_map then
		return
	end
	local function marks(kind: string)
		if not spot then
			return {}
		end
		local cut = utf8.offset(spot.label, 33) -- 32 characters at most
		return { { x = spot.x, y = spot.y, z = spot.z, kind = kind, label = spot.label:sub(1, cut and cut - 1 or -1) } }
	end
	-- Build 192 has no kind "place", and raises.
	if not pcall(map.marks, marks("place")) then
		pcall(map.marks, marks("after"))
	end
end

net.on("xel_taxi:spot", function(spot)
	show(type(spot) == "table" and spot or nil)
end)

XEL.on("playerUnloaded", function()
	show(nil)
end)

XEL.onStart(function()
	net.emit("xel_taxi:hello", can_map or can_mark)
end)
