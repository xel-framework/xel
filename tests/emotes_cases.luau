-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_emotes in the game: the end of a gesture is told, also on a platform build without anim.playing.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    emotes: " .. name) else failed += 1 HOST.print("FAIL  emotes: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end
function call(to, name) return to == "xel_core" and name == "isLoaded" end

if OLD then anim.playing = nil end
input.has_key = function() return true end
LOAD()
XEL.player = { name = "Ann" }
emit("resource_started", "xel_emotes")
HOST.server("xel_emotes:keys", { menu = "f7", stop = "x", hands = "g" })

case("a gesture plays", function()
	HOST.server("xel_emotes:play", "dance@club", "base")
	eq(HOST.anim and HOST.anim.clip, "base")
	HOST.wait(0.6)
end)

if OLD then
	case("without anim.playing nothing raises, and the end is told at once", function()
		HOST.wait(1)
		eq(HOST.count("xel_emotes:ended"), 1)
	end)
	case("without anim.playing the stop key still stops", function()
		HOST.server("xel_emotes:play", "dance@club", "base")
		HOST.press("x")
		eq(HOST.anim, nil)
	end)
else
	case("the end is told when the clip is over, not before", function()
		eq(HOST.count("xel_emotes:ended"), 0)
		HOST.anim = nil
		HOST.wait(0.6)
		eq(HOST.count("xel_emotes:ended"), 1)
	end)
end

case("the key of the hands asks the server, and not while something is written", function()
	HOST.press("g")
	eq(HOST.count("xel_emotes:hands"), 1)
	eq(HOST.count("xel_emotes:menu"), 0)
	local busy = input.overlay_busy
	input.overlay_busy = function() return true end
	HOST.press("g")
	input.overlay_busy = busy
	eq(HOST.count("xel_emotes:hands"), 1, "with the chat open")
end)

-- The hands up while walking. The first platform takes no notice of `upper`, the second one refuses what isn't true or false.
case("a platform without the upper body: walking ends the hands up, as ever", function()
	HOST.server("xel_emotes:play", "surrender@idle", "idle", nil, true)
	eq(HOST.anim.clip, "idle")
	eq(HOST.anim.how.cancel_on_move, true)
	eq(HOST.anim.how.upper, nil)
end)
local plays = anim.play
anim.play = function(dict, clip, how)
	if how.upper ~= nil and type(how.upper) ~= "boolean" then error("upper: true or false") end
	return plays(dict, clip, how)
end
local function hands()
	HOST.car = nil
	XEL.player.metadata = {}
	HOST.server("xel_emotes:play", "surrender@idle", "idle", nil, true)
	eq(HOST.anim and HOST.anim.how.upper, true, "upper")
	HOST.wait(0.6)
end
case("a platform with it: walking doesn't end the hands up", function()
	hands()
	eq(HOST.anim and HOST.anim.how.cancel_on_move, nil)
	HOST.press("x")
	eq(HOST.anim, nil, "after the stop key")
end)
case("the arms alone where the platform can, whatever it had before", function()
	local older = anim.play
	anim.play = function(dict, clip, how)
		if how.upper ~= nil and type(how.upper) ~= "boolean" and how.upper ~= "arms" then error('upper: true, false or "arms"') end
		return plays(dict, clip, how)
	end
	HOST.car = nil
	XEL.player.metadata = {}
	HOST.server("xel_emotes:play", "surrender@idle", "idle", nil, true)
	anim.play = older
	eq(HOST.anim and HOST.anim.how.upper, "arms")
	eq(HOST.anim.how.cancel_on_move, nil)
	HOST.press("x")
end)
case("a gesture of the whole body still ends with walking", function()
	HOST.server("xel_emotes:play", "dance@club", "base")
	eq(HOST.anim.how.cancel_on_move, true)
	eq(HOST.anim.how.upper, nil)
end)
if not OLD then
	case("a vehicle, handcuffs or going down brings the hands down", function()
		for name, what in {
			vehicle = function() HOST.car = { model = "0x1", body = 1000 } end,
			cuffs = function() XEL.player.metadata.cuffed = true end,
			down = function() XEL.player.metadata.isDead = true end,
		} do
			hands()
			local told = HOST.count("xel_emotes:ended")
			eq(HOST.anim ~= nil, true, "before the " .. name)
			what()
			HOST.wait(0.6)
			eq(HOST.anim, nil, "after the " .. name)
			eq(HOST.count("xel_emotes:ended"), told + 1, "told of the " .. name)
		end
	end)
end

HOST.print(`\n{passed} passed, {failed} failed`)
