-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The prompt in front of a door, and for the staff which doors stand here. What may be opened is the server's to say.

local near = {} -- what the server says of the doors around: {id, x, y, z, reach, text}
local asking = false

local function position()
	local self = me()
	local p = self and player(self.id)
	return p and p.pos
end

net.on("xel_doors:near", function(list)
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
			call("xel_core", "prompt", "xel_doors", false)
		end
		return
	end
	asking = true
	if call("xel_core", "prompt", "xel_doors", best.text) == true then
		net.emit("xel_doors:use", best.id)
	end
end)

-- `/door`: the doors the game has here. false: a platform build that can't tell.
net.on("xel_doors:look", function(ticket)
	local list = false
	if type(world) == "table" and type(world.doors) == "function" then
		local ok, found = pcall(world.doors, 5)
		if ok and type(found) == "table" then
			list = {}
			for i = 1, math.min(#found, 8) do
				local d = found[i]
				list[i] = { id = d.id, x = d.x, y = d.y, z = d.z }
			end
		end
	end
	net.emit("xel_doors:seen", ticket, list)
end)
