-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Someone in a vehicle, before a platform that says where they sit: moved by the staff out of a sound car, a wreck and one of
-- the street, and /freeze at the wheel. As seen in the game: a move with a wreck or a street car is cancelled without a word.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    seated: " .. name) else failed += 1 HOST.print("FAIL  seated: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local at, whole, left = nil, true, 0 -- the seat; false: a wreck; how many times they got out
seat = {
	put = function() return true end,
	current = function() return at end,
	leave = function() left += 1 set_timeout(1500, function() at = nil end) return true end,
}
car.health = function() return at and whole and { body = 1, parts = 0 } or nil end
teleport.to = function(x, y, z)
	if at and (not at.object or not whole) then return end
	HOST.pos = { x = x, y = y, z = z }
end

LOAD()
emit("resource_started", "xel_core")
HOST.server("xel:client:init", { locale = {}, currency = "$", keys = {}, pad = {}, theme = {}, blips = {} })
HOST.route("ready", {})
HOST.server("xel:client:spawn", { id = 1, position = { x = 0, y = 0, z = 5 } })
HOST.wait(5)

local function move()
	left, HOST.pos = 0, { x = 0, y = 0, z = 5 }
	HOST.server("xel:body:teleport", { x = 300, y = 40, z = 6 })
	HOST.wait(4)
	return HOST.pos.x
end
case("moved: on foot at once, a sound car comes along", function()
	at = nil
	eq(move(), 300, "on foot") eq(left, 0, "got out of")
	at, whole = { object = 4, seat = -1 }, true
	eq(move(), 300, "in their car") eq(left, 0, "got out of") assert(at, "out of the seat")
end)
case("moved: out of a wreck, or of a car of the street, first", function()
	at, whole = { object = 4, seat = -1 }, false
	eq(move(), 300, "from a wreck") eq(left, 1, "got out of")
	at, whole = { seat = 0 }, true
	eq(move(), 300, "from a street car") eq(left, 1, "got out of")
end)
case("frozen at the wheel: the engine is held off on every frame, and let go of once", function()
	at, whole, HOST.wheel = { object = 4, seat = -1 }, true, true
	table.clear(HOST.engine)
	HOST.wait(1)
	eq(#HOST.engine, 0, "touched while free")
	HOST.server("xel:body:freeze", true)
	HOST.wait(1)
	assert(#HOST.engine > 5, "asked once only")
	for _, v in HOST.engine do eq(v, "false", "asked") end
	HOST.server("xel:body:freeze", false)
	table.clear(HOST.engine)
	HOST.wait(1)
	eq(table.concat(HOST.engine, " "), "nil", "let go of")
end)
case("frozen on foot: no engine is let go of that isn't ours", function()
	at, HOST.wheel = nil, false
	HOST.server("xel:body:freeze", true) HOST.wait(1)
	table.clear(HOST.engine)
	HOST.server("xel:body:freeze", false) HOST.wait(1)
	eq(#HOST.engine, 0, "let go of another's hold")
end)

case("a move asked for while the platform holds another: made as soon as it lets go, never refused", function()
	at, whole = nil, true
	local refused, held = 0, 0
	local busy = teleport.busy
	teleport.busy = function() return now() < held or busy() end
	teleport.to = function(x, y, z)
		if now() < held then refused += 1 return end
		HOST.pos = { x = x, y = y, z = z }
	end
	HOST.pos, held = { x = 0, y = 0, z = 5 }, now() + 2
	HOST.server("xel:client:spawn", { id = 2, position = { x = 5, y = 4, z = 5 } })
	HOST.wait(2.6)
	eq(refused, 0, "refused") eq(HOST.pos.x, 5, "there within half a second")
	-- The same when a script asks; of two, the last one.
	HOST.pos, held = { x = 0, y = 0, z = 5 }, now() + 2
	HOST.server("xel:body:teleport", { x = 100, y = 0, z = 5 }) HOST.server("xel:body:teleport", { x = 200, y = 0, z = 5 })
	HOST.wait(1) eq(HOST.pos.x, 0, "before its turn")
	HOST.wait(1.6) eq(refused, 0, "refused") eq(HOST.pos.x, 200, "the last one asked for")
	teleport.busy = busy
end)

HOST.print(`\n{passed} passed, {failed} failed`)
