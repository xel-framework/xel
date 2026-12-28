-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- What is bought at the racks of the game's own stores: the half in the game (racks.luau), with a small stand-in of it.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    racks: " .. name) else failed += 1 print("FAIL  racks: " .. name .. "\n      " .. tostring(why)) end
end
local hidden, bag, sent, heard, people, cleared, tick = nil, {}, {}, {}, {}, 0, nil
local room, at, whole = nil, { x = 0, y = 0, z = 10 }, false
shop = { hide = function(list) hidden = {} for _, item in list do hidden[item] = true end return true end }
skin = { make = function() end, states = function() return (whole or #people > 0) and {} or nil end }
items = { list = function() return bag end, remove = function(id) for i, row in bag do if row.id == id then table.remove(bag, i) return true end end return false end }
world = { interior = function() return room end }
peds = { place = function(list) people = list return true end, states = function() return {} end, clear = function() people = {} cleared += 1 end }
me = function() return { id = 1 } end
player = function() return { pos = at } end
set_interval = function(_, fn) assert(not tick, "twice") tick = fn end
net = { on = function(name, fn) heard[name] = fn end, emit = function(name, piece) table.insert(sent, { name, piece }) end }
Config = { street = false }
XEL = { distance = function(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end }
LOAD()
local function first(part, n) return Pieces.hash(Looks.m.parts[part][n or 1]) end
local who = { sex = "m", look = Pieces.first("m") }
local GLASSES, HAT, VEST = first("glasses"), first("hat"), first("vest")

case("nothing is sold until the server says so, and never a vest", function()
	assert(hidden[GLASSES] and hidden[HAT] and hidden[VEST] and not tick)
	heard["xel_character:racks"]({ [HAT] = true })
	assert(not hidden[GLASSES] and hidden[HAT] and hidden[VEST] and tick)
	heard["xel_character:racks"]({}) -- they come back to the city: no second round
	assert(not hidden[HAT] and hidden[VEST])
end)
case("nobody is asked for while their body changes, or outdoors", function()
	room = {} tick()
	assert(#people == 0 and #sent == 0)
	Racks.who = function() return who end
	room = nil tick()
	assert(#people == 0)
end)
case("indoors one of the game's own people stands under the floor, and goes when they leave", function()
	room = {} tick()
	assert(#people == 1 and people[1].model == Pieces.model("m") and people[1].z < at.z and not people[1].pieces)
	local one = people tick()
	assert(people == one, "asked for again")
	at = { x = 100, y = 0, z = 10 } tick()
	assert(#people == 1 and people[1].x == 100, "left behind")
	room, cleared = nil, 0 tick() tick()
	assert(#people == 0 and cleared == 1)
	whole, room = true, {} tick()
	assert(#people == 0, "their face is known: nobody is needed")
	whole = false
end)
case("somebody else had the list of people meanwhile: asked for again", function()
	tick() assert(#people == 1)
	Racks.who = function() return nil end tick()
	people = {} -- the character screen, say
	Racks.who = function() return who end tick()
	assert(#people == 1)
	Racks.who = function() return nil end tick()
	room = nil
	Racks.who = function() return who end tick()
	assert(#people == 0, "left under the street")
end)
case("what is new there is told once; what was there before isn't", function()
	room = {} bag = {} tick() table.clear(sent)
	table.insert(bag, { id = "a", item = GLASSES }) table.insert(bag, { id = "b", item = "0badf00d" })
	tick() tick()
	assert(#sent == 1 and sent[1][1] == "xel_character:bought" and sent[1][2] == GLASSES, #sent)
	heard["xel_character:kept"](GLASSES)
	assert(#bag == 1 and bag[1].id == "b")
	table.insert(bag, { id = "c", item = GLASSES }) tick()
	assert(#sent == 2, "bought again")
end)
print(`{passed} passed, {failed} failed`)
