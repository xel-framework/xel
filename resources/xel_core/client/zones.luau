-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The zone a member of the staff draws or looks at (/zone), in marks on the ground, where the page can't draw its walls
-- (client/walls.luau). The game draws 16 marks at once, so the nearest of these take 12 and leave the rest to the places
-- (client/world.luau), which have ids of their own.

Zones = { count = 0 } -- how many marks are taken now

local has_markers = type(marker) == "table" and type(marker.set) == "function" and type(marker.clear) == "function"
local MOST = 12
local REACH = 70 -- metres; the game draws none past 75
local STEP = 5 -- metres between two marks of a side, or less in a small zone: as close as they can be with all of them seen

local spots = {} -- all of the zone's: {id, x, y, z, corner}
local drawn = {} -- the ids on the ground
local timer = nil

-- Those of a side, corners left out.
local function along(list, id: string, a, b, step: number)
	local parts = math.clamp(XEL.distance(a, b) // step, 1, 200)
	for i = 1, parts - 1 do
		local t = i / parts
		table.insert(list, { id = id .. "_" .. i, x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = a.z + (b.z - a.z) * t })
	end
end

local function outline(shape)
	local list = {}
	if shape.radius then
		table.insert(list, { id = "zone0", x = shape.x, y = shape.y, z = shape.z, corner = true })
		local parts = math.clamp(math.pi * 2 * shape.radius // STEP, 8, 400)
		for i = 1, parts do
			local turn = math.pi * 2 * i / parts
			table.insert(list, { id = "zone" .. i, x = shape.x + shape.radius * math.cos(turn), y = shape.y + shape.radius * math.sin(turn), z = shape.z })
		end
		return list
	end
	local points, round = shape.points, 0
	for i, p in points do
		round += XEL.distance(p, points[i + 1] or points[1])
	end
	local step = math.clamp(round / MOST, 2, STEP)
	for i, p in points do
		table.insert(list, { id = "zone" .. i, x = p.x, y = p.y, z = p.z, corner = true })
		local after = points[i + 1] or (#points > 2 and points[1])
		if after then
			along(list, "zone" .. i, p, after, step)
		end
	end
	return list
end

local function draw()
	local self = me()
	local at = self and player(self.id)
	at = at and at.pos
	local near = {}
	for _, spot in at and spots or {} do
		local d = XEL.distance(spot, at)
		if d <= REACH then
			-- A corner says more than a mark beside it.
			table.insert(near, { spot = spot, far = if spot.corner then d - STEP else d })
		end
	end
	table.sort(near, function(a, b)
		return a.far < b.far
	end)
	local wanted = {}
	for i = 1, math.min(#near, MOST) do
		wanted[near[i].spot.id] = near[i].spot
	end
	for id in drawn do
		if not wanted[id] then
			marker.clear(id)
		end
	end
	drawn, Zones.count = {}, 0
	for id, spot in wanted do
		-- A corner is where someone stood: the ground is a metre lower.
		local ok = pcall(marker.set, id, {
			x = spot.x, y = spot.y, z = spot.z - 0.95,
			kind = "cylinder", colour = if spot.corner then "red" else "yellow", scale = if spot.corner then 0.7 else 0.5,
		})
		if ok then
			drawn[id] = true
			Zones.count += 1
		end
	end
end

local function show(shape)
	local walls = Walls.show(shape)
	if not has_markers then
		return
	end
	spots = not walls and type(shape) == "table" and outline(shape) or {}
	draw()
	if #spots > 0 and not timer then
		timer = set_interval(500, draw)
	elseif #spots == 0 and timer then
		clear_timer(timer)
		timer = nil
	end
end

net.on("xel:client:zone", show)
-- The server's side started again and knows of no zone shown here.
net.on("xel:client:again", function()
	show(nil)
end)
