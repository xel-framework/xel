-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What lies on the ground next to the player: the prompt of places. The object itself is the business of xel_ground. The
-- server says what is there; it looks again at who takes what.

local REACH = 1.8 -- metres

local list = {}

net.on("xel:client:drops", function(piles)
	list = type(piles) == "table" and piles or {}
end)

local function take(id)
	net.emit("xel:drop:take", id)
end

set_interval(250, function()
	-- On foot only: the server gives nothing to who sits in a vehicle.
	local self = #list > 0 and XEL.player and Body.onFoot() and me()
	local p = self and player(self.id)
	local best, least = nil, REACH
	for _, pile in p and p.pos and list or {} do
		-- `native`: the game's own prompt is on its object; XEL's would be a second one.
		local d = not pile.native and XEL.distance(pile, p.pos)
		if d and d <= least then
			best, least = pile, d
		end
	end
	Places.spot("ground", best and { id = best.id, x = best.x, y = best.y, z = best.z, radius = REACH, prompt = best.prompt } or nil, take)
end)

XEL.on("playerUnloaded", function()
	list = {}
end)
