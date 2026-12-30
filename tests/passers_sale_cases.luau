-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- "Sell" on a passer-by (xel_grow/passers.luau). Run by client.test.mjs, and with OLD on a platform without the button.

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    " .. name) else failed += 1 HOST.print("FAIL  " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local seen, held, word, pressed, sent, stopped = nil, "5595784f", nil, false, {}, 0
weapon = weapon or {}
weapon.current = function() return held end
peds = peds or {}
peds.focus = function() return seen end
peds.stop = function() stopped += 1 return true end
if not OLD then
	ui.aim_prompt = function(w) word = w return true end
	ui.aim_prompt_pressed = function() local p = pressed pressed = false return p end
end
local emit_was = net.emit
net.emit = function(name, ...) if name:sub(1, 9) == "xel_grow:" then table.insert(sent, { name, ... }) else emit_was(name, ...) end end
local time = 1000
local room = false
world = world or {}
world.interior = function() return room end
now = function() return time end
-- What the game's probe meets on a line down: `things(x, y, from)`, a thing's name or nil.
local things = function() return nil end
world.raycast = function(a, b) local e = things(a.x, a.y, a.z) return e and { x = a.x, y = a.y, z = b.z, entity = e } or nil end
local around = {}
peds.near = function() return around end
me = function() return { id = 7 } end
player = function() return { pos = { x = 0, y = 0, z = 10 } } end

local function person(x, more)
	local f = { kind = "person", model = "aa", x = x, y = 0, z = 10, dead = false }
	for k, v in more or {} do f[k] = v end
	return f
end
local function look(f) seen = f emit("tick") return word end

LOAD()
XEL.player = { items = { weed = 2 }, metadata = {}, job = { name = "none" } }
emit("tick")
if OLD then
	case("a platform without the button: nothing asked, nothing shown", function() eq(#sent, 0) end)
else
	case("the server is asked once what these people buy", function()
		eq(#sent, 1) eq(sent[1][1], "xel_grow:street")
		eq(look(person(1)), nil, "before it says")
		HOST.server("xel_grow:street", { items = { weed = true, coke = true }, word = "Sell", reach = 3, stay = 6 })
	end)
	case("on a passer-by within reach, and on nobody else", function()
		eq(look(person(1)), "Sell") eq(look(nil), nil, "nobody") eq(look(person(4)), nil, "too far")
		eq(look(person(1, { kind = "player" })), nil, "a player") eq(look(person(1, { kind = "placed" })), nil, "the server's") eq(look(person(1, { dead = true })), nil, "dead") eq(look(person(1, { kind = "animal" })), nil, "a pigeon")
		eq(look(person(1, { lying = true })), nil, "passed out")
		room = { id = 5 } time += 1 eq(look(person(1)), nil, "in a shop") room = false eq(look(person(1)), nil, "asked twice a second") time += 1 eq(look(person(1)), "Sell", "outside again")
	end)
	case("only with something to sell, empty hands, up and free", function()
		XEL.player.items = { water = 1 } eq(look(person(1)), nil, "nothing to sell") XEL.player.items = { coke = 1 }
		held = "362c337e" eq(look(person(1)), nil, "a gun") held = "5595784f"
		XEL.player.metadata.cuffed = true eq(look(person(1)), nil, "cuffed") XEL.player.metadata.cuffed = nil
		eq(look(person(1)), "Sell", "again")
	end)
	case("a press asks the server once, and not the same one again as they walk", function()
		sent = {} look(person(1)) pressed = true look(person(1))
		eq(#sent, 1) eq(sent[1][1], "xel_grow:sell") eq(sent[1][2].x, 1) eq(stopped, 1) eq(word, nil, "gone at once")
		time += 2 eq(look(person(2)), nil, "they walked on")
		eq(look(person(1, { model = "bb" })), "Sell", "somebody else")
		time += 901 eq(look(person(2)), "Sell", "much later")
	end)
	case("with an id from the server's people, by that id alone", function()
		pressed = false look(person(1, { model = "cc", object = 5 })) pressed = true look(person(1, { model = "cc", object = 5 }))
		eq(look(person(1, { model = "cc", object = 5 })), nil) eq(look(person(1, { model = "cc", object = 6 })), "Sell", "their twin")
	end)
	-- People heading north: in front and behind is along y. Heights are from their hips, at z = 10.
	local function car(x, y, from) return "car" end
	local function bike(x, y, from) return if math.abs(y) > 0.7 then nil elseif from < 10 or y ~= 0 then "bike" else "them" end
	local function beside(x, y, from) return if x > 1.3 then "car" elseif x == 1 and y == 0 then "them" else nil end
	local function backed(x, y, from) return if y < -0.3 then "car" elseif y == 0 then "them" else nil end
	local function crowd(x, y, from) return if y > 0.3 then "one" elseif y < -0.3 then "two" else "them" end
	local function q(x, more) local m = { model = "ee", heading = 0 } for k, v in more or {} do m[k] = v end return person(x, m) end
	case("in a car or a boat, or on a bike: no customer; against a car, or in a crowd: one", function()
		time += 901
		things = car eq(look(q(1)), nil, "in a car")
		things = bike eq(look(q(0)), nil, "on a bike")
		things = beside eq(look(q(1)), "Sell", "beside a car")
		things = backed eq(look(q(1)), "Sell", "their back to a car")
		things = crowd eq(look(q(1)), "Sell", "between two people")
		things = function() return nil end eq(look(q(1)), "Sell", "in the open")
	end)
	case("they get in during the bar: the server is told once, and they can be asked again", function()
		sent = {} look(q(1)) pressed = true look(q(1))
		eq(#sent, 1) eq(sent[1][1], "xel_grow:sell")
		time += 1 look(q(1)) eq(#sent, 1, "still on foot")
		things = car seen = nil around = { q(1.5) } emit("tick")
		eq(#sent, 2) eq(sent[2][1], "xel_grow:rides")
		emit("tick") eq(#sent, 2, "once")
		around = {} things = function() return nil end eq(look(q(1)), "Sell", "out again")
	end)
	case("after the bar, nobody is watched", function()
		sent = {} look(q(1, { model = "ff" })) pressed = true look(q(1, { model = "ff" }))
		time += 7 things = car look(q(1, { model = "ff" })) eq(#sent, 1)
		things = function() return nil end
	end)
	case("switched off by the server", function() HOST.server("xel_grow:street", false) eq(look(person(1, { model = "dd" })), nil) end)
end
HOST.print(`{passed} passed, {failed} failed`)
