-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Decors and own icons on the server: what the core offers in /place and tells the games (server/places.luau), and the
-- objects xel_decor puts around places. The map files are the real ones.
local passed, failed = 0, 0
local real_print = print
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 real_print("ok    decor: " .. name) else failed += 1 real_print("FAIL  decor: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
local function near(a, b, what)
	if math.abs(a - b) > 1e-6 then error(`{what or "value"}: {a} instead of {b}`, 2) end
end
local nothing = function() end
local clock, said, sent, later = 0, {}, {}, {}
now = function() return clock end
print = function(text) table.insert(said, tostring(text)) end
on, emit, set_interval = nothing, nothing, nothing
set_timeout = function(_, fn) table.insert(later, fn) end
net = { on = nothing, emit = function(_, name, list) sent[name] = list end }
json = { decode = function(name) return FILES[name] or error("not a file") end, encode = function() return "{}" end }
maps = { read = function(path) return FILES[path] and path end }

-- The core's half.
Config = { peds = {}, people = {}, places = {} }
Core = { sessions = { [1] = { character = {}, user = { staff = "user" } } }, registry = { lowest = "user" }, db = { append = nothing, touch = nothing },
	point = function(p) return p end, cleanText = function(t, _, most) return type(t) == "string" and t ~= "" and #t <= most * 4 and t or nil end }
XEL = { distance = function() return 0 end }
BLIPS() PLACES()
local Places = Core.places
local function told()
	local run = later later = {}
	for _, fn in run do fn() end
	local by = {}
	for _, p in sent["xel:client:places"] or {} do by[p.label] = p end
	return by
end
Places.register("shop", { label = "Shop", icon = "blip_store_convenience", colour = "teal" }, "xel_shops")
Places.register("blip", { label = "Blip", mapOnly = true }, "xel_core")
Places.register("vet", { label = "Vet", icon = "paw" }, "my_vet")

case("a picture of one's own reaches the games by its name, with the game's icon of the type to fall back on", function()
	local a = Places.add({ type = "shop", name = "a", label = "Pets", x = 0, y = 0, z = 0, data = { icon = "Paw" } })
	Places.add({ type = "shop", name = "b", label = "Guns", x = 0, y = 0, z = 0, data = { icon = "blip_store_gun", colour = "red" } })
	Places.add({ type = "shop", name = "c", label = "Code", x = 0, y = 0, z = 0, data = { icon = "0x6BFA7A8B" } })
	Places.add({ type = "shop", name = "d", label = "Odd", x = 0, y = 0, z = 0, data = { icon = "my icon!" } })
	Places.add({ type = "vet", name = "e", label = "Vets", x = 0, y = 0, z = 0 })
	local by = told()
	eq(by.Pets.own, "paw") eq(by.Pets.icon, "blip_store_convenience") eq(by.Pets.pin, true) eq(by.Pets.colour, "teal") eq(by.Pets.ownColour, nil, "the type's colour is for its own icon")
	eq(by.Guns.own, nil) eq(by.Guns.icon, "blip_store_gun") eq(by.Guns.colour, "red") eq(by.Code.own, nil) eq(by.Code.icon, "0x6BFA7A8B")
	eq(by.Odd.own, nil) eq(by.Vets.own, "paw", "a script's type may have one too") eq(by.Vets.icon, nil)
	Places.setData(a.id, "colour", "Green") eq(told().Pets.ownColour, "green")
	eq(Places.onPin("paw"), false) eq(Places.onPin("blip_store_gun"), true) eq(Places.onPin("blip_nothing"), nil)
	for _, name in { "none", "default", "blip_x", "0x12", "a b", ("x"):rep(33) } do eq(Places.ownIcon(name), nil, name) end
end)
case("what is offered: by its label, only what makes sense, and gone when nobody says it any more", function()
	eq(#Places.offered("icons"), 0)
	eq(Places.offer("bad owner", {}, {}), nil) eq(#Places.offer("art", "x", "y"), 0)
	Places.offer("art", { { name = "zebra", label = "Animal" }, { name = "paw", label = "Paw" }, { name = "blip_own", label = "x" }, { name = "A B", label = "x" }, "x" }, { { name = "tent" } })
	local list = Places.offered("icons")
	eq(#list, 2) eq(list[1].name, "zebra") eq(list[2].name, "paw") eq(Places.offered("decors")[1].label, "tent")
	clock += 11
	eq(#Places.offered("icons"), 0) eq(#Places.offered("decors"), 0)
end)

-- xel_decor's half, asking the core as it does on a server.
local objects, last, refuse = {}, 0, nil
local function standing() local n = 0 for _ in objects do n += 1 end return n end
prop = {
	place = function(spec)
		if refuse then error(refuse) end
		for _, key in { "rx", "ry", "rz" } do assert(math.abs(spec[key]) <= 360, key) end
		last += 1 objects[last] = spec return last
	end,
	remove = function(id) local had = objects[id] ~= nil objects[id] = nil return had end,
}
call = function(to, name, ...)
	assert(to == "xel_core" and name == "placeOffers", name)
	return Places.offer(...)
end
resource = "xel_decor"
local ready
XEL = { isReady = true, language = function(own) return own or "fr" end, on = function(_, fn) ready = fn end }
DECOR()
local look = ready
local shop
case("the map files that come with it are read, without a warning", function()
	eq(table.concat(said, " / "), "") look()
	local n = 0 for _ in Config.decors do n += 1 end
	eq(#Places.offered("decors"), n) eq(#Places.offered("icons"), 2) eq(standing(), 0)
	for _, o in Places.offered("decors") do if o.name == "stall" then eq(o.label, "Étal de marché") end end
end)
case("a decor stands around its place as in the file, on the ground, in the main world", function()
	shop = Places.add({ type = "shop", name = "s", x = 100, y = 200, z = 10.95, heading = 0, data = { decor = "counter" } })
	look()
	eq(standing(), #FILES["maps/counter.map.json"].objects)
	local o = objects[1]
	near(o.x, 100) near(o.y, 201.1, "ahead of who stands there") near(o.z, 10, "the ground") near(math.abs(o.rz), 180) eq(o.zone, 0) eq(o.solid, true) eq(o.frozen, true) eq(o.distance, 100)
	local before = last look() eq(last, before, "put down again for nothing")
end)
case("it turns and moves with the place", function()
	Places.turn(shop.id, 90) look() -- to the west: ahead is -x
	local o = objects[last - standing() + 1]
	near(o.x, 98.9) near(o.y, 200) near(o.rz, -90)
	Places.change(shop.id, { x = 500, y = 0, z = 1 }, nil) look()
	near(objects[last - standing() + 1].x, 498.9) eq(standing(), #FILES["maps/counter.map.json"].objects, "the old ones stayed")
end)
case("another decor, none, no such decor, a place taken away, a blip", function()
	Places.setData(shop.id, "decor", "desk") look() eq(standing(), #FILES["maps/desk.map.json"].objects)
	Places.setData(shop.id, "decor", "nothing_like_it") look() eq(standing(), 0)
	Places.setData(shop.id, "decor", "stall") look() eq(standing(), 6)
	Places.setData(shop.id, "decor", nil) look() eq(standing(), 0)
	Places.setData(shop.id, "decor", "stall") look() Places.remove(shop.id) look() eq(standing(), 0)
	local blip = Places.add({ type = "blip", name = "x", x = 0, y = 0, z = 0, data = { decor = "stall" } }) look() eq(standing(), 0, "a mark on the map only")
	Places.remove(blip.id)
end)
case("the core away for a moment: what stands there stays", function()
	shop = Places.add({ type = "shop", name = "t", x = 0, y = 0, z = 0, data = { decor = "stall" } }) look() eq(standing(), 6)
	local ask = call call = function() return nil, "not running" end look() eq(standing(), 6)
	call = ask look() eq(standing(), 6)
end)
case("no more objects than most: the oldest places first, whole or not at all, said once", function()
	said, Config.most = {}, 11
	local two = Places.add({ type = "shop", name = "u", x = 50, y = 0, z = 0, data = { decor = "stall" } })
	look() look() eq(standing(), 6) eq(#said, 1) assert(said[1]:find("most = 11", 1, true), said[1])
	Places.remove(shop.id) look() eq(standing(), 6, "its room is free now") Config.most = 400
	Places.remove(two.id) look() eq(standing(), 0)
	refuse, said = "server prop: at most 512", {}
	local three = Places.add({ type = "shop", name = "v", x = 50, y = 0, z = 0, data = { decor = "desk" } }) look() look()
	eq(standing(), 0) eq(#said, 1, "a refusal is said once") refuse = nil Places.remove(three.id) look()
end)
case("a map file made in the city: measured from its own point, the way that faces", function()
	local file = { version = 1, objects = { { model = "0x1", pos = { 10, 22, 5 }, rotation = { 0, 0, 90 }, solid = false, frozen = false, distance = 50 }, { model = "0x1", pos = { 10, 23, 5 }, rotation = { 0, 0, 0 }, solid = true, frozen = true, distance = 50 } }, hide = { {} } }
	FILES["maps/own.map.json"], said = file, {}
	-- The point is at 10, 20, facing west: the first object is 2 m to its right.
	EXTRA = { own = { map = "maps/own.map.json", at = { x = 10, y = 20, z = 5.95, heading = 90 }, label = "Mine" }, gone = { map = "maps/gone.map.json" }, ["Bad Name"] = { map = "maps/own.map.json" } }
	DECOR()
	look = ready
	eq(#said, 4, table.concat(said, " / ")) -- too close, what it hides, one not in the list, a bad name
	local p = Places.add({ type = "shop", name = "w", x = 0, y = 0, z = 0.95, heading = 0, data = { decor = "own" } }) look()
	local o = objects[last - 1]
	near(o.x, 2) near(o.y, 0) near(o.z, 0) near(o.rz, 0) eq(o.solid, false)
	Places.remove(p.id)
end)
real_print(`\n{passed} passed, {failed} failed`)
