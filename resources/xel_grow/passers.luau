-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- "Sell" on one of the game's own people, while the player aims at them with empty hands (Config.street). This game only says who
-- it is about and that the button was pressed: what is sold, for how much and whether they want it is the server's.

local able = type(peds) == "table" and type(peds.focus) == "function" and type(ui) == "table" and type(ui.aim_prompt) == "function"
	and type(ui.aim_prompt_pressed) == "function" and type(weapon) == "table" and type(weapon.current) == "function"
local can_look = type(world) == "table" and type(world.interior) == "function"
local BARE = "5595784f"
local FORGET = 900 -- seconds
local PACE, FAR = 1.5, 40 -- metres a second one of them may have walked on, and at most

local terms = nil -- {items = {name -> true}, word, reach, stay}: from the server, or false when it is off
local asked = {} -- those already asked: {model, object, x, y, z, at}
local shown = false

net.on("xel_grow:street", function(t)
	terms = type(t) == "table" and type(t.items) == "table" and type(t.word) == "string" and t or false
end)

local function show(word: string | false)
	if word ~= shown then
		shown = word
		ui.aim_prompt_pressed() -- a press from before
		ui.aim_prompt(word or nil)
	end
end

-- Something that these people buy, in the pockets or the bag they carry: the core counts both.
local function stocked(): boolean
	for name in terms.items do
		if (XEL.player.items[name] or 0) > 0 then
			return true
		end
	end
	return false
end

-- The one asked before, if this is them. The game gives its people no name: the same looks, no further than they can have walked.
local function known(f)
	for i = #asked, 1, -1 do
		local a = asked[i]
		local since = now() - a.at
		if since > FORGET then
			table.remove(asked, i)
		elseif f.object and a.object then
			if f.object == a.object then
				return a
			end
		elseif f.model == a.model and XEL.distance(f, a) <= math.min(FAR, 3 + PACE * since) then
			return a
		end
	end
	return nil
end

-- In a shop, a home: whoever works or lives there is no passer-by.
local inside, looked = false, -1
local function indoors(): boolean
	if can_look and now() - looked >= 0.5 then
		looked = now()
		local okay, room = pcall(world.interior)
		inside = okay and type(room) == "table"
	end
	return inside
end

local function customer()
	local p = XEL.player
	if not terms or not p or type(p.items) ~= "table" or p.metadata.isDead or p.metadata.cuffed or not stocked() or weapon.current() ~= BARE then
		return nil
	end
	local ok, f = pcall(peds.focus)
	if not ok or type(f) ~= "table" or f.kind ~= "person" or f.dead or f.lying or indoors() then
		return nil
	end
	local a = known(f)
	if a then
		a.x, a.y, a.z, a.at = f.x, f.y, f.z, now()
		return nil
	end
	local self = me()
	local mine = self and player(self.id)
	return mine and mine.pos and type(mine.car) ~= "table" and XEL.distance(mine.pos, f) <= terms.reach and f or nil
end

if able then
	local wait = 0
	on("tick", function()
		if terms == nil and XEL.player and now() >= wait then
			wait = now() + 5
			net.emit("xel_grow:street")
		end
		local f = customer()
		show(f and terms.word or false)
		if f and ui.aim_prompt_pressed() then
			table.insert(asked, { model = f.model, object = f.object, x = f.x, y = f.y, z = f.z, at = now() })
			show(false)
			if type(peds.stop) == "function" then
				pcall(peds.stop, { x = f.x, y = f.y, z = f.z }, f.model, terms.stay)
			end
			net.emit("xel_grow:sell", { x = f.x, y = f.y, z = f.z, object = f.object })
		end
	end)
end
