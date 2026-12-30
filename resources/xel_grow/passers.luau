-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- "Sell" on one of the game's own people, while the player aims at them with empty hands (Config.street). This game only says who
-- it is about and that the button was pressed: what is sold, for how much and whether they want it is the server's.

local able = type(peds) == "table" and type(peds.focus) == "function" and type(ui) == "table" and type(ui.aim_prompt) == "function"
	and type(ui.aim_prompt_pressed) == "function" and type(weapon) == "table" and type(weapon.current) == "function"
local can_look = type(world) == "table" and type(world.interior) == "function"
local can_probe = type(world) == "table" and type(world.raycast) == "function"
local BARE = "5595784f"
local FORGET = 900 -- seconds
local PACE, FAR = 1.5, 40 -- metres a second one of them may have walked on, and at most

local terms = nil -- {items = {name -> true}, word, reach, stay}: from the server, or false when it is off
local asked = {} -- those already asked: {model, object, x, y, z, at}
local shown = false
local deal = nil -- who is being sold to while the bar runs: their record in `asked`, and till when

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

-- Sitting in a vehicle. The platform doesn't say so of the game's people: what the game's probe meets around them does.
local function rides(f): boolean
	if not can_probe then
		return false
	end
	local a = math.rad(f.heading or 0)
	local fx, fy = -math.sin(a), math.cos(a)
	-- The car, bike, boat or person first met on a line down, never the ground or a wall.
	local function thing(x: number, y: number, from: number)
		local ok, hit = pcall(world.raycast, { x = x, y = y, z = from }, { x = x, y = y, z = f.z - 1.5 })
		return ok and hit and hit.entity or nil
	end
	-- In a car or a boat: one same thing in front of them and behind. Against a car, it is on one side only.
	for _, d in { 0.65, 1.2 } do
		local front = thing(f.x + fx * d, f.y + fy * d, f.z + 1.3)
		if front and front == thing(f.x - fx * d, f.y - fy * d, f.z + 1.3) then
			return true
		end
	end
	-- On a bike: what is under their hips is not themselves.
	local self, under = thing(f.x, f.y, f.z + 1.3), thing(f.x, f.y, f.z - 0.35)
	return self ~= nil and under ~= nil and under ~= self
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
	return mine and mine.pos and type(mine.car) ~= "table" and XEL.distance(mine.pos, f) <= terms.reach and not rides(f) and f or nil
end

-- The one being sold to, where they are now: the one aimed at, or one of those around.
local function again(a)
	local function same(f)
		if f.object and a.object then
			return f.object == a.object
		end
		return f.model == a.model and XEL.distance(f, a) <= 4
	end
	local ok, f = pcall(peds.focus)
	if ok and type(f) == "table" and same(f) then
		return f
	end
	if type(peds.near) == "function" then
		local listed, around = pcall(peds.near, 4, { x = a.x, y = a.y, z = a.z })
		if listed and type(around) == "table" then
			for _, one in around do
				if same(one) then
					return one
				end
			end
		end
	end
	return nil
end

-- They got into a vehicle while the bar ran: the server stops the sale, and they can be asked again.
local function watch()
	if not deal then
		return
	elseif now() > deal.till then
		deal = nil
		return
	end
	local f = again(deal.who)
	if not f then
		return
	end
	deal.who.x, deal.who.y, deal.who.z = f.x, f.y, f.z
	if rides(f) then
		local i = table.find(asked, deal.who)
		if i then
			table.remove(asked, i)
		end
		deal = nil
		net.emit("xel_grow:rides")
	end
end

if able then
	local wait = 0
	on("tick", function()
		if terms == nil and XEL.player and now() >= wait then
			wait = now() + 5
			net.emit("xel_grow:street")
		end
		watch()
		local f = customer()
		show(f and terms.word or false)
		if f and ui.aim_prompt_pressed() then
			local who = { model = f.model, object = f.object, x = f.x, y = f.y, z = f.z, at = now() }
			table.insert(asked, who)
			deal = { who = who, till = now() + terms.stay }
			show(false)
			if type(peds.stop) == "function" then
				pcall(peds.stop, { x = f.x, y = f.y, z = f.z }, f.model, terms.stay)
			end
			net.emit("xel_grow:sell", { x = f.x, y = f.y, z = f.z, object = f.object })
		end
	end)
end
