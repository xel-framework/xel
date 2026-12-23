-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's button on the player in front of them (Config.people): it says who, and the server opens the game's list with
-- what can be done to them (server/jobmenu.luau).

People = {}

local REACH = 1.8 -- metres; the game shows its button from 1.5
local AHEAD = 0.5 -- the least cosine between the way they face and the other one

function People.on(): boolean
	return Page.settings ~= nil and Page.settings.people == true and Page.settings.gameMenus == true and type(ui.prompt) == "function"
end

-- Hung on someone, or the game's own carry has someone on our shoulders and shows its own keys: no button then.
local hangs = false
net.on("xel:hangs", function(on_)
	hangs = on_ == true
end)

local function press(id)
	net.emit("xel:person", id)
end

local function nearest()
	local self = me()
	local mine = self and player(self.id)
	if not mine or not mine.pos or type(mine.car) == "table" then
		return nil
	end
	local h = math.rad(tonumber(mine.heading) or 0)
	local fx, fy = -math.sin(h), math.cos(h)
	local best, least = nil, REACH
	for _, other in players() do
		local p = other.id ~= self.id and player(other.id)
		if p and p.pos and type(p.car) ~= "table" then
			local d = XEL.distance(p.pos, mine.pos)
			local dx, dy = p.pos.x - mine.pos.x, p.pos.y - mine.pos.y
			local flat = math.sqrt(dx * dx + dy * dy)
			if d <= least and (mine.heading == nil or flat < 0.3 or (dx * fx + dy * fy) / flat >= AHEAD) then
				best, least = { id = other.id, pos = p.pos }, d
			end
		end
	end
	return best
end

set_interval(200, function()
	local able = People.on() and not hangs and XEL.player ~= nil and not Body.down and not XEL.player.metadata.cuffed
	local p = able and nearest() or nil
	Places.spot("person", p and {
		id = p.id, x = p.pos.x, y = p.pos.y, z = p.pos.z, radius = REACH + 0.3, prompt = Page.word("person", "Interact"),
	} or nil, press)
end)
