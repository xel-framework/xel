-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's button on the player in front of them (Config.interaction = "native"): it says who, and the server opens the game's list with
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

-- Someone who lies there. The game has its own two prompts on them: held, the button picks them up; tapped, it searches
-- them, a gesture that gives nothing. The first stays the game's. The second gets the word the server says (what can be
-- done to them, or "Interact" when there are several) and does that; it goes when there is nothing.
local SEARCH = "b5bf7048" -- the game's text of the second one
local CLOSE = 3 -- metres: before the game shows its own, from about 1.5
local AGAIN = 1 -- seconds: what can be done to them changes (on duty, up again)
local bodies = type(interaction) == "table" and type(interaction.body_search) == "function" and type(text) == "table"
	and type(text.set) == "function"
local near = nil -- {id, asked, down, word}: the one close by; down nil until the server says
local shown, hidden = nil, nil -- the word put on the prompt; whose prompt is hidden

local function word(value: string?)
	if value ~= shown then
		shown = value
		if value then
			text.set(SEARCH, value)
		else
			text.clear(SEARCH)
		end
	end
end

local function hide(id: number?)
	if id ~= hidden then
		if hidden then
			interaction.body_search(hidden, true)
		end
		hidden = id
		if id then
			interaction.body_search(id, false)
		end
	end
end

net.on("xel:near", function(id, down, what)
	if near and near.id == id then
		near.down, near.word = down == true, type(what) == "string" and what or nil
	end
end)

on("body_searched", function(id)
	if People.on() and near and near.id == id and near.word then
		press(id)
	end
end)

-- Whether they lie there; nil while the server hasn't said.
local function lies(p, able: boolean): boolean?
	if not bodies then
		return false
	elseif not p then
		near = nil
		word(nil)
		hide(nil)
		return false
	end
	if not near or near.id ~= p.id then
		near = { id = p.id, asked = 0 }
	end
	if now() - near.asked >= AGAIN then
		near.asked = now()
		net.emit("xel:near", p.id)
	end
	local what = able and near.down and near.word or nil
	word(what)
	hide(if what then nil else p.id) -- someone alive who is carried has it on them too
	return near.down
end

-- The nearest one within CLOSE, and whether they stand in front, near enough for our button.
local function nearest()
	local self = me()
	local mine = self and player(self.id)
	if not mine or not mine.pos or type(mine.car) == "table" then
		return nil, false
	end
	local h = math.rad(tonumber(mine.heading) or 0)
	local fx, fy = -math.sin(h), math.cos(h)
	local best, least, before = nil, CLOSE, false
	for _, other in players() do
		local p = other.id ~= self.id and player(other.id)
		if p and p.pos and type(p.car) ~= "table" then
			local d = XEL.distance(p.pos, mine.pos)
			local dx, dy = p.pos.x - mine.pos.x, p.pos.y - mine.pos.y
			local flat = math.sqrt(dx * dx + dy * dy)
			local ahead = d <= REACH and (mine.heading == nil or flat < 0.3 or (dx * fx + dy * fy) / flat >= AHEAD)
			-- One in front goes before a nearer one at the side.
			if d <= CLOSE and (if ahead == before then d <= least else ahead) then
				best, least, before = { id = other.id, pos = p.pos }, d, ahead
			end
		end
	end
	return best, before
end

set_interval(200, function()
	local able = not hangs and XEL.player ~= nil and not Body.down and not XEL.player.metadata.cuffed
	local p, ahead = nil, false
	if People.on() then
		p, ahead = nearest()
	end
	local down = lies(p, able)
	if not able or not ahead or down ~= false then
		p = nil
	end
	Places.spot("person", p and {
		id = p.id, x = p.pos.x, y = p.pos.y, z = p.pos.z, radius = REACH + 0.3, prompt = Page.word("person", "Interact"),
	} or nil, press)
end)
