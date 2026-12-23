-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The bag on the back of who wears its straps: the server half of xel_character, with a small stand-in of its own.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    back: " .. name) else failed += 1 print("FAIL  back: " .. name .. "\n      " .. tostring(why)) end
end
local nothing = function() end
local clock = 100
now = function() return clock end
local heard, ticks, on_player, hangs, said, next_prop, refuse = {}, {}, {}, {}, {}, 0, false
on, emit, provide = function(name, fn) on_player[name] = fn end, nothing, nothing
set_interval = function(_, fn) table.insert(ticks, fn) end
store = { get = nothing, set = nothing }
net = { on = function(name, fn) heard[name] = fn end, emit = nothing }
local bodies = { [7] = { pos = {}, car = false } }
player = function(id) return bodies[id] end
props = {
	attach = function(id, model, bone, offset, rotation)
		if refuse then return nil, "too many" end
		assert(type(model) == "string" and #model == 16 and bone == "chest" and offset.y < 0 and rotation.y, "not a bag")
		next_prop += 1
		hangs[next_prop] = model
		return next_prop
	end,
	detach = function(prop) assert(hangs[prop], "not there") hangs[prop] = nil return true end,
}
-- Objects of the world: where they are.
local objects, next_object = {}, 0
prop = {
	place = function(spec)
		assert(#spec.model == 18 and spec.solid == false and spec.distance <= 10 and spec.zone == 3, "not as it should be")
		next_object += 1
		objects[next_object] = spec
		return next_object
	end,
	remove = function(id) assert(objects[id], "no such object") objects[id] = nil return true end,
}
local meta = {}
local anna = { source = 7, citizenid = "A1", sex = "m", job = { onDuty = false, name = "none", grade = { level = 0 } }, items = {}, firstname = "A", lastname = "B", fullname = "A B" }
function anna:getMeta(key) return meta[key] end
function anna:setMeta(key, value) meta[key] = value return true end
function anna:hasItem(name) return self.items[name] ~= nil end
function anna:notify() end
local online = { anna }
XEL = { shared = { items = { duffel = { holds = 5 }, water = {} }, jobs = {} }, language = function() return "en" end, getPlayers = function() return online end,
	getPlayer = function(id) return id == 7 and online[1] or nil end, cooldown = function() return true end, thread = function(fn, ...) fn(...) end,
	on = function(name, fn) on_player[name] = fn end, removeAction = nothing, registerAction = nothing, registerPlaceType = nothing, registerCommand = nothing }
LOAD()
anna.model = Pieces.model("m")
local straps, other, tank = Kit.m.straps:sub(1, 8), Kit.m.straps:sub(10, 17), Looks.m.parts.bag[#Looks.m.parts.bag]
local function hanging()
	for _, fn in ticks do fn() end
	local n, model = 0, nil
	for _, m in hangs do n += 1 model = m end
	return n, model
end
local function object()
	for _, fn in ticks do fn() end
	local n, one = 0, nil
	for _, o in objects do n += 1 one = o end
	return n, one
end
local function near(a, b, what)
	assert(math.abs(a - b) < 0.02 or math.abs(math.abs(a - b) - 360) < 0.02, `{what}: {a} instead of {b}`)
end
local function wears(bag)
	local look = Pieces.first("m")
	look.bag = bag
	meta.look = look
	heard["xel_character:hello"](7, true)
	heard["xel_character:made"](7)
	return hanging()
end

case("the bag of the straps, once, and another one for other straps", function()
	local n, model = wears(straps)
	assert(n == 1, `{n} hang there`)
	local first = next_prop
	assert(hanging() == 1 and next_prop == first, "hung again")
	local m, second = wears(other)
	assert(m == 1 and second ~= model, "not the other one")
	assert(wears(nil) == 0, "still there")
end)

case("off while their game makes them another body, and a new one after: it falls off a body that goes", function()
	assert(wears(straps) == 1)
	local before = next_prop
	-- Other clothes, the same bag.
	heard["xel_character:hello"](7, true)
	assert(next(hangs) == nil, "still on the body that goes")
	assert(hanging() == 0, "back before they are made")
	heard["xel_character:made"](7)
	assert(next(hangs) == before + 1, "not at once, or the old one")
	heard["xel_character:made"](7)
	assert(hanging() == 1 and next_prop == before + 1, "their game has it hung again as it likes")
	-- A game that never says.
	heard["xel_character:hello"](7, true)
	clock += 29
	assert(hanging() == 0, "too early")
	clock += 2
	assert(hanging() == 1, "never back")
end)

case("once more for the games of who is near, which make their copy later", function()
	assert(wears(straps) == 1)
	local before = next_prop
	clock += 9
	assert(hanging() == 1 and next_prop == before, "with nobody there")
	local ben = { source = 8, model = "1", items = {}, getMeta = nothing }
	online, bodies[7].pos, bodies[8] = { anna, ben }, { x = 0, y = 0, z = 0 }, { pos = { x = 20, y = 0, z = 0 } }
	assert(wears(straps) == 1)
	before = next_prop
	assert(hanging() == 1 and next_prop == before, "too early")
	clock += 9
	assert(hanging() == 1 and next_prop == before + 1, "not for them")
	assert(hanging() == 1 and next_prop == before + 1, "over and over")
	online, bodies[7].pos, bodies[8] = { anna }, {}, nil
end)

case("a bag that is whole already hangs nothing", function()
	assert(wears(tank) == 0, "something hangs there")
end)

case("off in a car, with a bag from the inventory and in another body, and back after", function()
	assert(wears(straps) == 1)
	bodies[7].car = { id = 1 }
	assert(hanging() == 0, "through the seat")
	bodies[7].car = false
	assert(hanging() == 1, "not back after the car")
	anna.items.duffel = 1
	assert(hanging() == 0, "two bags in one place")
	anna.items.duffel, anna.items.water = nil, 3
	assert(hanging() == 1, "not back without it")
	anna.model = "1234"
	assert(hanging() == 0, "on somebody else's body")
	anna.model = Pieces.model("m")
	assert(hanging() == 1)
end)

case("refused by the platform: tried again, never an error", function()
	wears(nil)
	refuse = true
	assert(wears(straps) == 0)
	refuse = false
	assert(hanging() == 1, "given up")
end)

case("gone with who wore it", function()
	online = {}
	on_player.playerUnloaded(nil, nil, 7)
	assert(hanging() == 0, "left behind")
	online = { anna }
	assert(hanging() == 0, "on the next character")
	wears(straps)
	online, bodies[7], hangs = {}, nil, {} -- the platform takes it off who leaves
	on_player.player_left({ id = 7 })
	hanging()
end)

case("on the screen it is behind whoever stands in, turns with them, and goes with the screen", function()
	online, bodies[7] = { anna }, { pos = { x = 10, y = 20, z = 5 }, zone = 3, car = false }
	meta.look = nil
	heard["xel_character:bag"](7, straps, 0)
	assert(object() == 0, "without the screen")
	meta.lookAgain = true
	heard["xel_character:hello"](7, true)
	local grey = Kit.m.straps:sub(19, 26)
	heard["xel_character:bag"](7, grey, 0)
	local n, o = object()
	assert(n == 1, `{n} objects`)
	-- North: what is behind them is south.
	near(o.x, 10, "x") near(o.y, 19.83, "y") near(o.rz, 0, "turn") near(o.rx, 0, "tilt") assert(math.abs(o.ry) < 1 and o.z > 5.2 and o.z < 5.5, "not upright on their back")
	-- West: behind is east.
	heard["xel_character:bag"](7, grey, 90)
	n, o = object()
	assert(n == 1, `{n} objects`)
	near(o.x, 10.17, "x") near(o.y, 20, "y") near(o.rz, 90, "turn")
	-- One whose model faces the other way.
	heard["xel_character:bag"](7, straps, 0)
	n, o = object()
	assert(n == 1 and math.abs(math.abs(o.rz) - 179) < 2 and math.abs(o.rx) < 2 and math.abs(o.ry) < 2, `{o.rx} {o.ry} {o.rz}`)
	near(o.y, 19.86, "y")
	object()
	assert(next_object == 3, "placed again and again")
	for _, wrong in { { tank, 0 }, { {}, 0 }, { straps, "x" }, { straps, 0 / 0 }, { straps, 1e9 }, { false } } do
		heard["xel_character:bag"](7, straps, 0)
		assert(object() == 1)
		heard["xel_character:bag"](7, wrong[1], wrong[2])
		assert(object() == 0, "placed for " .. tostring(wrong[1]) .. " " .. tostring(wrong[2]))
	end
	heard["xel_character:bag"](7, straps, 0)
	assert(object() == 1)
	local look = Pieces.first("m")
	look.bag = straps
	heard["xel_character:done"](7, look)
	heard["xel_character:made"](7)
	assert(object() == 0 and hanging() == 1, "not on their own back")
	heard["xel_character:bag"](7, straps, 0)
	assert(object() == 0, "after the screen")
end)

case("every bag of the settings goes with a man's and a woman's straps, and every pair of straps has one", function()
	for _, sex in { "m", "f" } do
		for hash in Kit[sex].straps:gmatch("%x+") do
			local found = 0
			for _, bag in Config.bags do found += bag.straps:find(hash, 1, true) and 1 or 0 end
			assert(found == 1, `{sex} {hash}: {found}`)
		end
	end
end)
print(`{passed} passed, {failed} failed`)
