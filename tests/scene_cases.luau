-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The scene of the characters: its camera by a wall, and somebody in clothes only one of the game's street people has.
-- NEWER: a platform that brings that person itself when it is told who they are.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	local head = "scene" .. (NEWER and ", newer: " or ": ")
	if ok then passed += 1 HOST.print("ok    " .. head .. name) else failed += 1 HOST.print("FAIL  " .. head .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local cam = { held = false }
camera = {
	set = function(at, look, fov) cam.at, cam.look, cam.fov, cam.held = at, look, fov, true return true end,
	clear = function() cam.held, cam.at = false, nil return true end,
	held = function() return cam.held end,
	get = function() return cam.at end,
}
ped = { hide = function() end, face = function(h) cam.faced = h return true end }
-- Walls: {x, y, dx, dy, d}, everything where x * dx + y * dy > d from the spot is behind one.
local SPOT = { x = 5000, y = 3000, z = 6 }
local walls = {}
local late, asked = 0, nil -- the walls are there this many seconds after they were first looked for
local stood = nil -- who is shown: a line that leaves from inside them meets them first
world = world or {}
world.raycast = function(from, to)
	asked = asked or now()
	if stood and math.sqrt((from.x - SPOT.x) ^ 2 + (from.y - SPOT.y) ^ 2) < 0.3 then
		local far = math.sqrt((to.x - from.x) ^ 2 + (to.y - from.y) ^ 2 + (to.z - from.z) ^ 2)
		return { x = from.x + (to.x - from.x) * 0.1 / far, y = from.y + (to.y - from.y) * 0.1 / far, z = from.z + (to.z - from.z) * 0.1 / far }
	end
	if now() - asked < late then return nil end
	local first
	for _, w in walls do
		local a = (from.x - SPOT.x) * w[1] + (from.y - SPOT.y) * w[2]
		local b = (to.x - SPOT.x) * w[1] + (to.y - SPOT.y) * w[2]
		if a < w[3] and b > w[3] then
			local k = (w[3] - a) / (b - a)
			first = math.min(first or 1, k)
		end
	end
	return first and { x = from.x + (to.x - from.x) * first, y = from.y + (to.y - from.y) * first, z = from.z + (to.z - from.z) * first } or nil
end
-- The people: `gone`: the donors who never come.
local gone = {}
peds.place = function(list)
	if NEWER and type(list[1].donors) == "string" then error("donors is a list of ped models (hex hashes)") end
	if #list[1].model ~= 16 then error("a ped model is 16 hex digits") end -- what the older one says to the question above
	assert(list[1].donors == nil or NEWER, "told who has them, to a platform that doesn't know that")
	stood = list[1]
	return true
end
peds.states = function()
	for _, d in stood and stood.donors or {} do if gone[d] then return { "failed" } end end
	return { stood and "here" or nil }
end
-- Their own body.
local made, state = {}, nil
skin.make = function(model, pieces, donors)
	table.insert(made, { model = model, pieces = pieces, donors = donors })
	state = "made"
	for _, d in donors or {} do if gone[d] then state = "failed" end end
	return true
end
skin.made = function() return state, state == "failed" and "nobody" or nil end

LOAD()
emit("resource_started", "xel_core")
HOST.server("xel:client:init", { locale = {}, currency = "$", keys = {}, pad = {}, theme = {}, blips = {} })
HOST.route("ready", {})

local function scene(turn: boolean?)
	HOST.server("xel:client:spawn", {})
	HOST.wait(3)
	asked = nil
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {},
		scene = { at = SPOT, heading = 0, turn = turn, camera = { distance = 4, side = 0, height = 0, fov = 40 } } })
	HOST.wait(12)
end
local function near(a, b, what) assert(math.abs(a - b) < 0.02, `{what}: {a} instead of {b}`) end

case("nothing in the way: the camera as it is asked for", function()
	scene(true)
	near(cam.at.x, 5000, "x") near(cam.at.y, 3004, "y") eq(cam.fov, 40)
end)
case("a wall two metres ahead: turned to the nearest side that is free", function()
	walls = { { 0, 1, 2 } }
	scene(true)
	-- 60 degrees: 4.4 m that way are 2.2 m ahead, still behind the wall; 90 is along it.
	near(cam.at.y, 3000, "y") near(math.abs(cam.at.x - 5000), 4, "x")
end)
case("the owner's own spot is left as it is, wall or not", function()
	scene(nil)
	near(cam.at.y, 3004, "y")
end)
case("shut in all round: as far as there is room, seeing as much", function()
	walls = { { 0, 1, 2 }, { 0, -1, 1.5 }, { 1, 0, 1.5 }, { -1, 0, 1.5 } }
	scene(true)
	local far = math.sqrt((cam.at.x - 5000) ^ 2 + (cam.at.y - 3000) ^ 2)
	assert(far < 2 and far > 1.1, `{far} m`)
	near(math.tan(math.rad(cam.fov / 2)) * far, math.tan(math.rad(20)) * 4, "how much of them is seen")
	walls = {}
end)

case("walls loaded only after the move: the camera leaves them all the same, before the screen opens or after", function()
	for _, seconds in { 0.5, 6 } do
		walls, late = { { 0, 1, 2 } }, seconds
		scene(true)
		near(cam.at.y, 3000, `y, walls after {seconds} s`)
		walls, late = {}, 0
	end
end)

local PIECES, WHOLE = { "0000000a", "0000000b" }, { pieces = { "0000000a", "0000000c" }, donors = { "00000000000000d1" } }
local function point()
	HOST.route("characterLook", { model = "f696e2e66386f821", pieces = PIECES, whole = WHOLE })
	HOST.wait(3)
end
local function play()
	table.clear(made)
	HOST.server("xel:client:spawn", { id = 4, model = "f696e2e66386f821", pieces = PIECES, whole = WHOLE, position = SPOT })
	HOST.wait(12)
	return HOST.last("xel:spawned")[3]
end
case("clothes only somebody else has: on at once where the platform brings them, else their own", function()
	scene(true) point()
	eq(stood.pieces[2], NEWER and "0000000c" or "0000000b", "shown") eq(stood.donors ~= nil, NEWER == true, "donors")
	eq(play(), NEWER and "whole" or true, "said") eq(#made, 1, "bodies made")
	eq(made[1].pieces[2], NEWER and "0000000c" or "0000000b", "worn") eq(made[1].donors ~= nil, NEWER == true, "donors")
end)
case("who has them never comes: their own clothes, not nobody", function()
	gone["00000000000000d1"] = true
	scene(true) point()
	eq(stood.pieces[2], "0000000b", "shown") eq(stood.donors, nil, "donors")
	eq(play(), true, "said") eq(made[#made].pieces[2], "0000000b", "worn") eq(#made, NEWER and 2 or 1, "bodies made")
end)

case("somebody shown there isn't taken for a wall, and turns with the camera when the walls come late", function()
	table.clear(gone)
	scene(true) point()
	HOST.wait(12)
	near(cam.at.y, 3004, "y, nothing in the way")
	walls, late = { { 0, 1, 2 } }, 6
	HOST.server("xel:client:spawn", {}) HOST.wait(3)
	asked = nil
	HOST.server("xel:client:characters", { open = true, max = 3, list = {}, models = {},
		scene = { at = SPOT, heading = 0, turn = true, camera = { distance = 4, side = 0, height = 0, fov = 40 } } })
	point()
	HOST.wait(14)
	near(cam.at.y, 3000, "y, a wall") near(math.abs(stood.heading), 90, "their heading")
	walls, late = {}, 0
end)

HOST.print(`\n{passed} passed, {failed} failed`)
