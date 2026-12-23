-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_repair in the driver's game: what it answers to the server, and what it tells of the windows.
local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 HOST.print("ok    repair: " .. name) else failed += 1 HOST.print("FAIL  repair: " .. name .. "\n      " .. tostring(why)) end
end
local function eq(a, b, what)
	if a ~= b then error(`{what or "value"}: {tostring(a)} instead of {tostring(b)}`, 2) end
end

local state, repaired, why = nil, true, nil
if OLD then
	car = nil
else
	car = {
		health = function() return state end,
		repair = function() if repaired then state = { body = 1, parts = 0b10 } end return repaired, why end,
	}
end
LOAD()
local number = 0
local function ask(action)
	number += 1
	HOST.server("xel:ask:xel_repair", "r-" .. number, { name = "repair", data = action })
	local said = HOST.last("xel:ui:result")
	eq(said and said[1], "r-" .. number, "answered") eq(said[2], true)
	return said[3], said[4], said[5]
end

if OLD then
	case("a build that can't repair says so", function()
		eq(ask("look"), "old") eq(ask("repair"), "old")
	end)
	HOST.print(`\n{passed} passed, {failed} failed`)
	return
end

case("a look: nothing to sit in, nothing broken, something broken", function()
	eq(ask("look"), "noCar")
	state = { body = 1, parts = 0 }
	eq(ask("look"), "whole")
	state = { body = 1, parts = 0b11 }
	local said, body, parts = ask("look")
	eq(said, "ok") eq(body, 1) eq(parts, 0b11)
end)

case("a repair, how it went, and the windows told of a moment later", function()
	state = { body = 0.4, parts = 0b11 }
	local said, body, parts = ask("repair")
	eq(said, "ok") eq(body, 1, "the body after it") eq(parts, 0b10)
	eq(HOST.count("xel_repair:glass"), 0, "too early")
	HOST.wait(1.6)
	eq(HOST.last("xel_repair:glass")[1], 0b10)
	repaired = false
	for words, said_ in { ["it is not damaged"] = "whole", ["Stop the car first"] = "moving", ["no"] = "cant" } do
		why = words
		eq(ask("repair"), said_, words)
	end
	eq(ask("dance"), "cant", "an order it doesn't know")
	HOST.wait(1.6)
	eq(HOST.count("xel_repair:glass"), 1, "told for nothing")
end)

HOST.print(`\n{passed} passed, {failed} failed`)
