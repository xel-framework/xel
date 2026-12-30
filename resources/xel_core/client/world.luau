-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What XEL puts in the world around the player: a mark on the ground at places, and the
-- people who stand there. Both are new in the platform after build 192: without them nothing is
-- drawn here, and the prompt on the screen does its work as before.

World = {}

local has_markers = type(marker) == "table" and type(marker.set) == "function" and type(marker.clear) == "function"
local has_people = type(peds) == "table" and type(peds.place) == "function"
-- After build 196: a person can raise their hands or cower, and the game says who the player points a gun at.
local has_acts = has_people and type(peds.act) == "function"
local has_aim = has_people and type(peds.aimed) == "function"
local MARKS, PEOPLE = 16, 16 -- what the game draws at once; a zone being shown takes some of the marks (client/zones.luau)

local drawn = {} -- the ids of the marks on the ground
local standing = "" -- who stands where, as one text
local there = {} -- the same people: place id -> true
local order = {} -- the same people, in the order of the list the game has: place ids
local poses = {} -- place id -> what a script asked of its person ("hands_up", "cower"), from the server
local acted = {} -- place id -> what was asked of the game for them
local asked_at = -10
local alone = false -- a screen shows the player from near: nobody stands in the picture
net.on("xel:client:alone", function(on)
	alone = on == true
end)

-- The game has people of its own behind the counters of its shops, once the player is near. They stay: its robberies are
-- theirs. Ours then isn't shown at that counter, and the place's button is on theirs. Only at places of a type that says
-- so (`counter`), and only for someone who stands still there: people walk past, and customers stand further off. Until
-- the player has left: the game's may run away.
local BESIDE = 1.6 -- metres from where ours stands
local STILL = 1.5 -- seconds
local can_look = has_people and type(peds.near) == "function"
local theirs = {} -- place id -> {x, y, z} of the game's own person there
local looked = {} -- place id -> who was there at the last look: {x, y, z, since}

local function look_at(place, spot, away: number)
	if away > 60 then
		theirs[place.id], looked[place.id] = nil, nil
		return
	elseif theirs[place.id] or away > 35 then
		return
	end
	local called, list = pcall(peds.near, BESIDE, { x = spot.x, y = spot.y, z = spot.z })
	local one = nil
	for _, p in called and type(list) == "table" and list or {} do
		if not p.dead and math.abs(p.z - spot.z) < 1 then
			one = { x = p.x, y = p.y, z = p.z, since = now() }
			break -- the nearest
		end
	end
	local before = looked[place.id]
	if one and before and XEL.distance(one, before) < 0.3 then
		one = before
	end
	looked[place.id] = one
	if one and now() - one.since >= STILL then
		theirs[place.id] = one
	end
end

-- Where the game's own person of a place stands; nil when it is ours, or nobody.
function World.theirs(id)
	return theirs[id]
end

-- The `most` nearest of `list` within `reach` metres.
local function nearest(list, at, reach: number, most: number)
	local near = {}
	for _, place in list do
		local d = XEL.distance(place, at)
		if d <= reach then
			table.insert(near, { place = place, distance = d })
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	local out = {}
	for i = 1, math.min(#near, most) do
		out[i] = near[i].place
	end
	return out
end

-- Where an admin put the person of a place, off its point: nil when they stand on it.
local function aside(place)
	local s = type(place.pedAt) == "table" and place.pedAt
	return s and type(s.x) == "number" and type(s.y) == "number" and type(s.z) == "number" and s or nil
end

-- Where the person of a place stands: on its point facing its way, or where an admin put them.
local function spot_of(place)
	local s = aside(place)
	if s then
		return { id = place.id, x = s.x, y = s.y, z = s.z, heading = tonumber(s.heading) or 0, ped = place.ped }
	end
	return { id = place.id, x = place.x, y = place.y, z = place.z, heading = place.heading or 0, ped = place.ped }
end

local function mark(list, at)
	local style = Page.settings.markers
	local wanted = {}
	if style and style.enabled then
		for _, place in nearest(list, at, style.distance, MARKS - Zones.count) do
			-- Where someone stands on the point, they are the mark. An admin may have turned this one's off, or made it its own.
			local own = place.marker
			if own ~= false and not (has_people and place.ped and not aside(place)) then
				local id = "place" .. place.id
				wanted[id] = true
				-- A place is where an admin stood: the ground is a metre lower.
				local ok = pcall(marker.set, id, {
					x = place.x,
					y = place.y,
					z = place.z - 0.95,
					kind = own and own.kind or style.kind,
					colour = own and own.colour or style.colour,
					scale = math.clamp((tonumber(style.scale) or 1) * (own and tonumber(own.size) or 1), 0.1, 10),
				})
				if not ok then
					wanted[id] = nil
				end
			end
		end
	end
	for id in drawn do
		if not wanted[id] then
			marker.clear(id)
		end
	end
	drawn = wanted
end

local next_look = 0
local function stand(list, at)
	local people = {}
	local look = can_look and now() >= next_look
	if look then
		next_look = now() + 0.5
	end
	for _, place in list do
		local spot = place.ped and spot_of(place)
		local d = spot and XEL.distance(spot, at)
		if d and look and place.counter then
			look_at(place, spot, d)
		end
		if theirs[place.id] then
			continue
		end
		-- Nobody appears in the spot where the player is: only once they have stepped aside.
		if d and not (alone and d < 5) and (there[place.id] or d > 1.2) then
			table.insert(people, spot)
		end
	end
	people = nearest(people, at, 150, PEOPLE)
	-- In the order of their ids: walking past must not change the list, the game makes
	-- everyone in it again when it does.
	table.sort(people, function(a, b)
		return a.id < b.id
	end)
	local out, key, ids = {}, "", {}
	for i, spot in people do
		ids[spot.id] = true
		out[i] = { x = spot.x, y = spot.y, z = spot.z, heading = spot.heading % 360, model = spot.ped }
		key ..= `{spot.x},{spot.y},{spot.z},{spot.heading},{spot.ped};`
	end
	if key == standing or now() - asked_at < 1.5 then
		return
	end
	asked_at = now()
	local called, ok = pcall(peds.place, out)
	if called and ok then
		standing, there, acted = key, ids, {}
		order = {}
		for i, spot in people do
			order[i] = spot.id
		end
	elseif not called then
		standing = key -- a bad value stays bad: don't ask again for it
		print("people at places: " .. tostring(ok))
	end
end

-- The character list shows its people with the same call, which replaces ours: once it is done,
-- those of the places are asked for again.
function World.again()
	standing, there, order, acted = "?", {}, {}, {}
end

-- What the people of places do: as asked, and "stand" once no longer asked. The game keeps an act until told
-- otherwise, and does it again for someone it makes again.
local function act()
	if not has_acts then
		return
	end
	for i, id in order do
		local want = poses[id] or "stand"
		if acted[id] ~= want and (poses[id] or acted[id]) then
			local called, ok = pcall(peds.act, i, want)
			if called and ok then
				acted[id] = want
			end
		end
	end
end

-- The person the player points a gun at, told to the server once, and again after a while if they keep at it.
local aimed, aimed_told = nil, -10
if has_aim then
	set_interval(200, function()
		local called, index = pcall(peds.aimed)
		local id = called and type(index) == "number" and order[index] or nil
		if id and (id ~= aimed or now() - aimed_told >= 3) then
			aimed_told = now()
			net.emit("xel:place:aimed", id)
		end
		aimed = id
	end)
end

-- Called with the places this player may use.
function World.draw(list, at)
	if not Page.settings then
		return
	end
	poses = {}
	for _, place in list do
		if place.pose then
			poses[place.id] = place.pose
		end
	end
	if has_markers then
		mark(at and list or {}, at)
	end
	if has_people and not Preview.on() then
		stand(at and list or {}, at)
		act()
	end
end
