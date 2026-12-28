-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The racks of the game's own stores: glasses, hats and the like, on a page of the game's. What is paid there comes to the
-- pockets as the thing (wardrobe.luau), and the game's own copy goes. Where that can't be, those stores don't show them: what is
-- bought isn't in the look kept here, and would be gone at the next change of clothes. The clothes themselves are left alone:
-- there are more of them than one resource may hide.

Racks = { who = function(): any return nil end } -- `who`: who they are, {sex, look}, while nothing of theirs changes (client.luau)

local PARTS = { "glasses", "hat", "mask", "neck", "piercing", "watch", "bracelet", "ring" }
local MOST = 4096
local UNDER = 6 -- metres under the floor
local FAR = 40 -- metres from there, at most

local hides = type(skin) == "table" and type(skin.make) == "function" and type(shop) == "table" and type(shop.hide) == "function"
local able = hides and type(skin.states) == "function" and type(items) == "table" and type(items.list) == "function"
	and type(items.remove) == "function" and type(world) == "table" and type(world.interior) == "function"
	and type(peds) == "table" and type(peds.place) == "function" and type(peds.states) == "function"

local ours = {} -- sex -> each piece of these parts -> true
local function each(sex: string, part: string, fn: (string) -> ())
	for _, option in Looks[sex].parts[part] or {} do
		for item in (type(option) == "table" and option[1] or option):gmatch("%x+") do
			if #item == 8 then
				fn(item)
			end
		end
	end
end
for _, sex in { "m", "f" } do
	ours[sex] = {}
	for _, part in { "gloves", table.unpack(PARTS) } do
		each(sex, part, function(item)
			ours[sex][item] = true
		end)
	end
end

-- Vests are never sold there: the game would give armour with them. `drop`: what nobody may have here. Nil: none of them is sold.
local function hide(drop: any)
	local list, seen = {}, {}
	for _, part in { "vest", table.unpack(PARTS) } do
		for _, sex in { "m", "f" } do
			each(sex, part, function(item)
				if not seen[item] and #list < MOST and (part == "vest" or not drop or drop[item]) then
					seen[item] = true
					table.insert(list, item)
				end
			end)
		end
	end
	pcall(shop.hide, list)
end
if hides then
	hide(nil)
end

-- A person made to measure keeps only the pieces they wear. The store's page makes them again, doesn't find their face any
-- more, and shows nobody above the neck. One of the game's own people of the same model has them all: that one stands
-- under the floor for as long as they are indoors.
local under = nil -- where
local stale = false -- somebody else had the list of people since
local function company(who, at)
	if (under or stale) and (stale or not at or XEL.distance(under, at) > FAR) then
		under, stale = nil, false
		peds.clear()
	end
	if at and not under and type(who.look.face) == "string" and skin.states(who.look.face) == nil then
		if peds.place({ { x = at.x, y = at.y, z = at.z - UNDER, heading = 0, model = Pieces.model(who.sex) } }) then
			under = at
		end
	end
end

local known = nil -- the things of the game's own inventory looked at already, by their id. Nil: not read yet
local selling = false
local function look()
	local who = Racks.who()
	if not who then
		stale = stale or under ~= nil
		return
	end
	local ok, room = pcall(world.interior)
	local self = me()
	local mine = self and player(self.id)
	local at = ok and type(room) == "table" and mine and mine.pos or nil
	company(who, at)
	if not at and known then
		return
	end
	local first = known == nil
	known = known or {}
	for _, row in items.list(0) or {} do
		if ours[who.sex][row.item] and not known[row.id] then
			known[row.id] = row.item
			if not first then
				net.emit("xel_character:bought", row.item)
			end
		end
	end
end

-- It is in the pockets, or the money is back.
net.on("xel_character:kept", function(piece)
	if not known then
		return
	end
	for _, row in items.list(0) or {} do
		if row.item == piece and known[row.id] then
			items.remove(row.id)
			return
		end
	end
end)

-- This server lets them sell: `drop` isn't, all the same.
net.on("xel_character:racks", function(drop)
	if not able or type(drop) ~= "table" then
		return
	end
	hide(drop)
	if not selling then
		selling = true
		set_interval(700, look)
	end
end)
