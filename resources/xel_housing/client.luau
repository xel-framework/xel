-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The prompt at the points of a property, and the marks on the map. What may be done there is the server's to say.

local near = {} -- the points around, as the server says: {id, point, x, y, z, reach, text}
local asking = false

local function position()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

net.on("xel_housing:near", function(list)
	near = type(list) == "table" and list or {}
end)

set_interval(100, function()
	local at = #near > 0 and position() or nil
	local best, least = nil, math.huge
	for _, d in at and near or {} do
		local far = math.sqrt((d.x - at.x) ^ 2 + (d.y - at.y) ^ 2 + (d.z - at.z) ^ 2)
		if far <= d.reach and far < least then
			best, least = d, far
		end
	end
	if not best then
		if asking then
			asking = false
			call("xel_core", "prompt", "xel_housing", false)
		end
		return
	end
	asking = true
	if call("xel_core", "prompt", "xel_housing", best.text, nil, best) == true then
		net.emit("xel_housing:use", best.id, best.point)
	end
end)

net.on("xel_housing:marks", function(list)
	if type(map) ~= "table" or type(map.marks) ~= "function" or type(list) ~= "table" then
		return
	end
	local ok, problem = pcall(map.marks, list)
	if not ok then
		print("the map's marks were refused: " .. tostring(problem))
	end
end)

net.emit("xel_housing:hello")
