-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_banking's page on the screen of the game's cash machines, in a game of a few lines: when it shows, who has the keys, how it ends.
local clock, looks, page, heard, started, answer = 0, {}, {}, {}, nil, nil
local held, theirs, busy, asked = false, false, false, 0
local MACHINE = { x = 10, y = 10, z = 1 }
local stood = { x = 10, y = 9, z = 1 }
local eye = { x = 10, y = 7.5, z = 1.5, heading = 0 }

function me() return { id = 1 } end
function player() return { pos = stood } end
function now() return clock end
function set_interval(ms, fn) table.insert(looks, { every = ms / 1000, at = 0, fn = fn }) end
function on() end
function SendNUIMessage(m) table.insert(page, (next(m))) end
function SetNuiFocus(keys) held, theirs = keys, false end
function IsNuiFocused() return held and not theirs end
function RegisterNUICallback(name, fn) heard[name] = fn end
atm = { near = function() return MACHINE end }
camera = { get = function() return { x = eye.x, y = eye.y, z = eye.z, heading = eye.heading } end }
input = { overlay_busy = function() return busy end }
Config = { screen = true }
XEL = {}
function XEL.isLoaded() return true end
function XEL.on() end
function XEL.onStart(fn) started = fn end
function XEL.callback(name, at, ...)
	assert(at.x == 10 and at.y == 10, "without the machine")
	asked += 1
	local fn = select(select("#", ...), ...)
	if answer ~= nil then fn(answer or nil) end
end

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    " .. name) else failed += 1 print("FAIL  " .. name .. ": " .. tostring(why)) end
end
local function wait(s)
	for _ = 1, math.floor(s / 0.05 + 0.5) do
		clock += 0.05
		for _, l in looks do
			if clock - l.at >= l.every - 0.001 then l.at = clock l.fn() end
		end
	end
end
local function is(a, b, what) if a ~= b then error(`{what}: {tostring(a)} instead of {tostring(b)}`, 2) end end
local function said() local all = table.concat(page, " ") table.clear(page) return all end
local function walk(y) eye.y = y wait(1) end

SCREEN()
answer = { bank = 5 }
started()
heard.ready(nil, function() end)
said()

case("behind the player, or on its way to the screen: the game's", function()
	wait(1)
	is(said(), "", "behind them")
	for _ = 1, 10 do eye.y = eye.y == 9.7 and 9.6 or 9.7 wait(0.15) end
	is(said(), "", "moving")
	is(held, false, "the keys")
end)
case("on the screen: ours, once, with the keys; gone with the camera", function()
	walk(9.7)
	is(said(), "wait open", "opened")
	is(held, true, "the keys")
	walk(7.5)
	is(said(), "close", "closed")
	is(held, false, "the keys after")
end)
case("the camera pushed against the machine by a wall, the player before it: the game's", function()
	stood.y = 11
	walk(9.7)
	is(said(), "", "the machine between the two")
	stood.y = 9 eye.heading = 180
	wait(1)
	is(said(), "", "its back to the machine")
	is(held, false, "the keys")
	eye.heading = 10
	wait(1)
	is(said(), "wait open", "on the screen")
	eye.heading = 0
	walk(7.5) said()
end)
case("they leave: the keys are the game's at once, and it doesn't open again under them", function()
	walk(9.7) said()
	heard.leave(nil, function() end)
	is(held, false, "the keys")
	wait(5)
	is(said(), "", "said")
	walk(7.5) is(said(), "close", "closed")
	walk(9.7) is(said(), "wait open", "the next time")
end)
case("the server half starts again meanwhile: filled anew, not left blank with the keys", function()
	started()
	is(held, false, "the keys")
	wait(1)
	is(said(), "close close wait open", "said")
	is(held, true, "the keys after")
end)
case("the platform takes the keys back: three times at most, then it is left alone", function()
	for _ = 1, 6 do theirs = true wait(2) end
	is(held, false, "still wanted")
	walk(7.5) said() walk(9.7)
	is(said(), "wait open", "the next time")
	theirs, busy = true, true wait(2) busy, theirs = false, false
	is(said(), "", "the console open over it")
end)
case("the server says no: the game's own screen, not asked at every look", function()
	walk(7.5) said()
	answer, asked = false, 0
	walk(9.7) wait(2)
	is(said(), "wait close", "said")
	is(asked, 1, "asked")
	is(held, false, "the keys")
end)
print(`{passed} passed, {failed} failed`)
