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
	if Decorating then
		asking = false
		return -- the key is for the furniture (decorate.luau)
	end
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

-- The signs of what is for sale, in this game only: its server's own objects are few, and are for all scripts together.
local signs = {} -- id of the property -> {id, look}
local can_place = type(world) == "table" and type(world.place) == "function" and type(world.remove) == "function"

net.on("xel_housing:signs", function(list)
	if not can_place or type(list) ~= "table" then
		return
	end
	local want = {}
	for _, s in list do
		want[s.id] = s
	end
	for id, sign in signs do
		local s = want[id]
		if s and sign.look == `{s.model} {s.x} {s.y} {s.z} {s.heading}` then
			want[id] = nil -- it stands there already
		else
			world.remove(sign.id)
			signs[id] = nil
		end
	end
	for id, s in want do
		-- A person's place is about a metre above the ground they stand on.
		local ground = type(world.ground) == "function" and world.ground(s.x, s.y, s.z + 0.5) or nil
		local z = if ground and math.abs(ground - (s.z - 1)) < 1.5 then ground else s.z - 1
		local ok, made, why = pcall(world.place, { model = s.model, x = s.x, y = s.y, z = z, heading = s.heading % 360 })
		if ok and made then
			signs[id] = { id = made, look = `{s.model} {s.x} {s.y} {s.z} {s.heading}` }
		else
			print(`the sign of property {id} isn't there: {tostring(if ok then why else made)}`)
		end
	end
end)

-- In the inside of a property. The real door of a ready-made one leads to a street that isn't theirs: out means at their own door.
local home, last, away = "", nil, 0

net.on("xel_housing:home", function(state)
	home, last, away = tostring(state), nil, 0
end)

set_interval(500, function()
	if home == "" then
		return
	end
	if type(peds) == "table" and type(peds.hold_area) == "function" then
		peds.hold_area(true) -- for a second and a half: nobody of the game's lives there
	end
	if home ~= "ready" or type(world) ~= "table" or type(world.interior) ~= "function" then
		return
	end
	local at = position()
	if world.interior() then
		last, away = at, 0
	elseif last and at then
		-- Taken far away, as to a hospital, isn't going out.
		away = if math.sqrt((at.x - last.x) ^ 2 + (at.y - last.y) ^ 2 + (at.z - last.z) ^ 2) < 15 then away + 1 else 0
		if away >= 2 then
			last, away = nil, 0
			net.emit("xel_housing:out")
		end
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
