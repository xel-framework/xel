-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Zones: their geometry, the same on both sides, who goes in and out in a player's game, and the marks of the one
-- a member of the staff draws.

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    " .. name) else failed += 1 HOST.print("FAIL  " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local function corners(list, z)
	local out = {}
	for i = 1, #list, 2 do table.insert(out, { x = list[i], y = list[i + 1], z = z or 10 }) end
	return out
end
local function at(x, y, z) return { x = x, y = y, z = z or 10 } end
local timers = 0
do
	local every, clear = set_interval, clear_timer
	function set_interval(ms, fn) timers += 1 return every(ms, fn) end
	function clear_timer(id) timers -= 1 return clear(id) end
end

LOAD()
emit("resource_started", "xel_core")

-- A U, open to the north.
local U = { 0, 0, 30, 0, 30, 30, 20, 30, 20, 10, 10, 10, 10, 30, 0, 30 }

case("a concave shape: its arms are in, the gap between them isn't", function()
	for _, list in { U, { 0, 30, 10, 30, 10, 10, 20, 10, 20, 30, 30, 30, 30, 0, 0, 0 } } do -- either way round
		local zone = assert(XEL.zones.poly({ points = corners(list) }))
		eq(zone:contains(at(5, 25)), true, "left arm") eq(zone:contains(at(25, 25)), true, "right arm")
		eq(zone:contains(at(15, 5)), true, "the bottom") eq(zone:contains(at(15, 20)), false, "the gap")
		eq(zone:contains(at(5, 10)), true, "level with two corners") eq(zone:contains(at(-5, 10)), false, "outside, level with them")
		eq(zone:contains(at(-5, 30)), false) eq(zone:contains(at(35, 0)), false)
	end
end)

case("a side and a corner are part of it, a step away isn't", function()
	local zone = assert(XEL.zones.poly({ points = corners(U) }))
	for _, p in { at(0, 15), at(15, 0), at(30, 30), at(0, 0), at(20, 20), at(15, 10), at(5, 30) } do
		eq(zone:contains(p), true, `{p.x}, {p.y}`)
	end
	for _, p in { at(-0.1, 15), at(15, -0.1), at(30.1, 30.1), at(19.9, 20), at(15, 10.1) } do
		eq(zone:contains(p), false, `{p.x}, {p.y}`)
	end
end)

case("height: from under the lowest corner to over the highest, or as asked", function()
	local points = corners({ 0, 0, 10, 0, 10, 10 }) points[3].z = 14
	local zone = assert(XEL.zones.poly({ points = points }))
	eq(zone.bottom, 8) eq(zone.top, 18)
	eq(zone:contains(at(8, 4, 8)), true) eq(zone:contains(at(8, 4, 18)), true)
	eq(zone:contains(at(8, 4, 7.9)), false) eq(zone:contains(at(8, 4, 18.1)), false)
	zone = assert(XEL.zones.poly({ points = { { x = 0, y = 0 }, { x = 10, y = 0 }, { x = 10, y = 10 } }, bottom = 0, top = 3 }))
	eq(zone:contains(at(8, 4, 3)), true) eq(zone:contains(at(8, 4, 4)), false)
end)

case("sides that cross, touch or turn back are refused, and so is what isn't a shape", function()
	local function no(list, why, more)
		local def = more or {} def.points = type(list[1]) == "number" and corners(list) or list
		local zone, reason = XEL.zones.poly(def)
		eq(zone, nil) eq(reason, why)
	end
	no({ 0, 0, 10, 10, 10, 0, 0, 10 }, "crossing_sides") -- a bow tie
	no({ 0, 0, 10, 0, 10, 10, 5, 0 }, "crossing_sides") -- a corner on another side
	no({ 0, 0, 10, 0, 5, 0 }, "crossing_sides") -- all on one line
	no({ 0, 0, 10, 0, 10, 0, 10, 10 }, "crossing_sides") -- a corner twice
	no({ 0, 0, 10, 0, 10, 10, 10, 5, 0, 5 }, "crossing_sides") -- back along the same side
	no({ 0, 0, 10, 0 }, "invalid_zone")
	no({ 0, 0, 10, 0, 0 / 0, 10 }, "invalid_zone")
	no({ 0, 0, 10, 0, 10, 10 }, "invalid_zone", { bottom = 5, top = 5 })
	no({ { x = 0, y = 0 }, { x = 10, y = 0 }, { x = 10, y = 10 } }, "invalid_zone") -- no heights at all
	local many = {}
	for i = 1, 65 do many[i] = at(100 * math.cos(i / 65 * 2 * math.pi), 100 * math.sin(i / 65 * 2 * math.pi)) end
	no(many, "invalid_zone") table.remove(many) assert(XEL.zones.poly({ points = many }))
	-- A corner in the middle of a straight side is fine.
	assert(XEL.zones.poly({ points = corners({ 0, 0, 5, 0, 10, 0, 10, 10 }) }))
	eq(select(2, XEL.zones.poly(nil)), "invalid_zone") eq(select(2, XEL.zones.sphere({ x = 0, y = 0, z = 0 })), "invalid_zone")
	eq(select(2, XEL.zones.box({ from = at(0, 0), to = at(0, 5) })), "crossing_sides")
	-- While it is drawn, the last side isn't there yet.
	local line = corners({ 0, 0, 10, 0, 10, 10, 5, 5 })
	eq(XEL.zones.crosses(line, true), false) table.insert(line, at(5, -5)) eq(XEL.zones.crosses(line, true), true)
	eq(XEL.zones.crosses({ at(0, 0) }, true), false) eq(XEL.zones.crosses({ at(0, 0), at(0, 0) }, true), true)
end)

case("a box from any two opposite corners, and a sphere", function()
	for _, pair in { { at(0, 0), at(20, 10) }, { at(20, 0), at(0, 10) }, { at(20, 10), at(0, 0) } } do
		local zone = assert(XEL.zones.box({ from = pair[1], to = pair[2] }))
		eq(#zone.points, 4) eq(zone:contains(at(10, 5)), true) eq(zone:contains(at(10, 11)), false) eq(zone:contains(at(21, 5)), false)
	end
	local ball = assert(XEL.zones.sphere({ x = 0, y = 0, z = 10, radius = 5 }))
	eq(ball:contains(at(3, 4)), true, "on its surface") eq(ball:contains(at(3, 4, 11)), false) eq(ball:contains(at(0, 0, 15)), true)
end)

HOST.server("xel:client:init", { locale = {}, currency = "$", keys = {}, pad = {}, theme = {}, death = true, blips = { enabled = true, max = 3 } })
HOST.route("ready", {})
local function load_player()
	HOST.server("xel:client:load", {
		source = 7, citizenid = "ABCD2345", fullname = "Ann Moss", group = "user",
		job = { name = "none", label = "", onDuty = true, grade = { level = 0, label = "" } },
		gang = { name = "none", label = "None", grade = { level = 0, label = "None" } },
		money = { cash = 0, bank = 0, dirty = 0 }, metadata = {}, items = {},
	}, { jobs = {}, gangs = {}, items = {}, groups = {}, config = { currency = "$" } })
end
load_player()

case("in and out once each; no timer while there is no zone to watch", function()
	local before, said = timers, {}
	assert(XEL.zones.sphere({ x = 0, y = 0, z = 10, radius = 5 }))
	eq(timers, before, "a zone without functions has no timer")
	local function zone(name)
		return assert(XEL.zones.sphere({ name = name, x = 0, y = 0, z = 10, radius = 5,
			onEnter = function(p, z) table.insert(said, `{z.name} in {p.fullname}`) end,
			onLeave = function(_, z, why) table.insert(said, `{z.name} out {why}`) end }))
	end
	HOST.pos = at(50, 0)
	local a, b = zone("a"), zone("b")
	eq(timers, before + 1, "one timer for two zones")
	HOST.wait(1) eq(#said, 0)
	HOST.pos = at(5, 0) HOST.wait(1) -- on its very edge
	table.sort(said) eq(table.concat(said, ","), "a in Ann Moss,b in Ann Moss") eq(a:contains(XEL.player), true)
	HOST.pos = at(6, 0) HOST.wait(1)
	eq(#said, 4) eq(a:contains(XEL.player), false)
	b:remove() b:remove()
	table.clear(said) HOST.pos = at(0, 0) HOST.wait(1)
	eq(table.concat(said, ","), "a in Ann Moss")
	HOST.server("xel:client:unload") HOST.wait(1)
	eq(table.concat(said, ","), "a in Ann Moss,a out left")
	load_player() HOST.wait(1)
	a:remove()
	eq(table.concat(said, ","), "a in Ann Moss,a out left,a in Ann Moss,a out removed")
	eq(a:contains(at(0, 0)), false, "a removed zone") eq(timers, before, "timers left")
	HOST.wait(1) eq(#said, 4)
end)

case("a function that removes its zone, or fails, stops nobody else's", function()
	local n = 0
	HOST.pos = at(0, 0)
	assert(XEL.zones.sphere({ x = 0, y = 0, z = 10, radius = 5, onEnter = function(_, z) z:remove() error("on purpose") end }))
	local other = assert(XEL.zones.sphere({ x = 0, y = 0, z = 10, radius = 5, onEnter = function() n += 1 end }))
	HOST.wait(1) eq(n, 1) other:remove()
end)

local function marks(start)
	local n = 0
	for id in HOST.marker do n += id:sub(1, #start) == start and 1 or 0 end
	return n
end

case("the marks of a zone: corners and sides, the nearest, beside those of places and never more than 16", function()
	local before = timers
	Page.settings.markers = { enabled = true, distance = 60, kind = "cylinder", colour = "blue", scale = 0.3 }
	HOST.pos = at(0, 0)
	local places = {}
	for i = 1, 20 do places[i] = { id = i, type = "bank", label = "Bank", prompt = "x", x = i, y = 5, z = 10, radius = 0.5 } end
	HOST.server("xel:client:places", places) HOST.wait(1.2)
	eq(marks("place"), 16, "places alone")
	HOST.server("xel:client:zone", { points = { at(0, 0) } })
	eq(marks("zone"), 1, "at once") eq(HOST.marker.zone1.colour, "red") eq(HOST.marker.zone1.z, 9.05)
	HOST.server("xel:client:zone", { points = corners({ 0, 0, 10, 0 }) })
	eq(marks("zone"), 6, "two corners and their side") eq(HOST.marker.zone1_1.x, 2) eq(HOST.marker.zone1_1.colour, "yellow")
	HOST.server("xel:client:zone", { points = corners({ 0, 0, 12, 0, 12, 12, 0, 12 }) })
	eq(marks("zone"), 12, "a small one whole: 4 corners and 2 marks a side") eq(HOST.marker.zone1_1.x, 4)
	HOST.server("xel:client:zone", { points = corners({ 0, 0, 100, 0, 100, 100, 0, 100 }) })
	HOST.wait(1.2)
	eq(marks("zone"), 12) eq(marks("place"), 4, "places keep some")
	assert(HOST.marker.zone1 and HOST.marker.place1 and not HOST.marker.zone3, "not the nearest")
	HOST.pos = at(100, 100) HOST.wait(1.2)
	assert(HOST.marker.zone3 and not HOST.marker.zone1, "they don't follow") eq(marks("zone"), 12)
	HOST.pos = at(0, 0)
	HOST.server("xel:client:zone", { x = 0, y = 0, z = 10, radius = 5 })
	eq(marks("zone"), 9, "a centre and a ring")
	HOST.server("xel:client:zone", false) HOST.wait(1.2)
	eq(marks("zone"), 0) eq(marks("place"), 16, "places have them all again") eq(timers, before, "a timer left")
end)

-- A camera ten metres south of the origin, looking north; at 90 degrees a metre is one tenth of the half-height there.
local CAM = { x = 0, y = -10, z = 10, heading = 0, pitch = 0, fov = 90 }

case("a wall as the camera sees it, cut where it leaves the picture or goes behind", function()
	local function wall(x1, y1, x2, y2) return { at(x1, y1, 8), at(x2, y2, 8), at(x2, y2, 12), at(x1, y1, 12) } end
	eq(table.concat(Walls.seen(CAM, wall(-5, 0, 5, 0), true), " "), "-0.5 -0.2 0.5 -0.2 0.5 0.2 -0.5 0.2", "ahead")
	eq(Walls.seen(CAM, wall(-5, -20, 5, -20), true), nil, "behind")
	eq(Walls.seen(CAM, wall(200, 0, 300, 0), true), nil, "far to the right")
	-- From ahead to far behind, a metre to the right.
	local flat = assert(Walls.seen(CAM, wall(1, 0, 1, -500), true), "beside")
	assert(#flat >= 6 and #flat % 2 == 0)
	local right = 0
	for i, n in flat do
		assert(math.abs(n) <= (if i % 2 == 1 then 4 else 1.2) + 0.001, `out of the picture: {n}`)
		right = if i % 2 == 1 then math.max(right, n) else right
	end
	assert(right > 0.7, "it stops short of the edge: " .. right)
	-- Turned to the west, what is west is ahead.
	eq(table.concat(Walls.seen({ x = 0, y = 0, z = 10, heading = 90, pitch = 0, fov = 90 }, { at(-10, -5), at(-10, 5) }, false), " "), "-0.5 0 0.5 0")
	-- Looking down, what is level is higher.
	assert(Walls.seen({ x = 0, y = -10, z = 10, heading = 0, pitch = -20, fov = 90 }, { at(-1, 0), at(1, 0) }, false)[2] > 0.3)
end)

case("with a camera to read: walls on the page instead of marks, and none once it is over", function()
	local function last()
		for i = #HOST.page, 1, -1 do if HOST.page[i].action == "zoneWalls" then return HOST.page[i] end end
	end
	local before, looks = timers, 0
	camera = { get = function() looks += 1 return CAM end }
	HOST.wait(1) eq(looks, 0, "the camera read for nothing")
	HOST.server("xel:client:zone", { points = { at(0, 0) } }) HOST.wait(0.2)
	eq(marks("zone"), 0) eq(#last().faces, 0) eq(#last().lines, 1, "a post at the first corner")
	HOST.server("xel:client:zone", { points = corners({ -2, 0, 2, 0 }) }) HOST.wait(0.2)
	eq(#last().faces, 1, "one side") eq(last().faces[1][2], -0.2, "two metres under") eq(last().faces[1][6], 0.4, "four over")
	HOST.server("xel:client:zone", { kind = "poly", points = corners({ -2, 0, 2, 0, 2, 4, -2, 4 }), bottom = 10, top = 11 }) HOST.wait(0.2)
	eq(#last().faces, 4) eq(#last().lines, 4) eq(last().faces[1][2], 0) eq(last().faces[1][6], 0.1)
	HOST.server("xel:client:zone", { kind = "sphere", x = 0, y = 0, z = 10, radius = 3 }) HOST.wait(0.2)
	eq(#last().faces, 96) eq(marks("zone"), 0) eq(timers, before, "a timer")
	HOST.server("xel:client:zone", false) HOST.wait(0.2)
	eq(#last().faces, 0) eq(#last().lines, 0)
	local count = #HOST.page looks = 0
	HOST.wait(2) eq(looks, 0, "still looked at")
	for i = count + 1, #HOST.page do assert(HOST.page[i].action ~= "zoneWalls", "still sent") end
	camera = nil
end)

HOST.print(`\n{passed} passed, {failed} failed`)
