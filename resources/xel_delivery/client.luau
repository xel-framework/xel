-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Shows the places of the round, on the map and on the ground, to this player only.
-- Nothing is decided here: the server looks where they stand.

local can_map = type(map) == "table" and type(map.marks) == "function"
local can_mark = type(marker) == "table" and type(marker.set) == "function" and type(marker.clear) == "function"
local drawn = 0 -- marks on the ground

local function show(stops)
	for i = 1, drawn do
		marker.clear(i)
	end
	drawn = 0
	if can_mark then
		for i, stop in stops do
			-- A place is where an admin stood: the ground is a metre lower. Wider than the
			-- mark the place may have of its own.
			if pcall(marker.set, i, { x = stop.x, y = stop.y, z = stop.z - 0.95, scale = 1.6 }) then
				drawn = i
			end
		end
	end
	if not can_map then
		return
	end
	local function marks(kind: string, plain: boolean?)
		local list = {}
		for i, stop in stops do
			local cut = utf8.offset(stop.label, 33)
			list[i] = { x = stop.x, y = stop.y, z = stop.z, kind = stop.first and not plain and "next" or kind, label = stop.label:sub(1, cut and cut - 1 or -1) }
		end
		return list
	end
	-- Build 192 has no kind "place", and raises.
	if not pcall(map.marks, marks("place")) then
		pcall(map.marks, marks("after", true))
	end
end

net.on("xel_delivery:stops", function(stops)
	show(type(stops) == "table" and stops or {})
end)

XEL.on("playerUnloaded", function()
	show({})
end)

XEL.onStart(function()
	net.emit("xel_delivery:hello", can_map or can_mark)
end)
