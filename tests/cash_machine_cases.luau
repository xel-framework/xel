-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- xel_banking's prompt at a cash machine, in a game of a few lines: shown only where the game's own doesn't do it.
local clock, look, tick, prompt = 0, nil, nil, nil
local machines, theirs = true, 500
local STOOD = { x = 1, y = 2, z = 3 }

function now() return clock end
function set_interval(_, fn) look = fn end
function on(_, fn) tick = fn end
function call(_, _, _, text) prompt = text return false end
net = { emit = function() end }
atm = { near = function() return STOOD end }
wallet = { get = function(what) assert(what == "bank") return theirs end }
world_system = { get = function(name) assert(name == "ATMs") return machines end }
Config = { gameAtms = true, text = { en = { atmPrompt = "Use the cash machine" } } }
XEL = { player = { money = { cash = 0, bank = 500 } }, shared = { config = { gameMoney = true } } }
function XEL.isLoaded() return XEL.player ~= nil end
function XEL.language() return "en" end

local passed, failed = 0, 0
local function case(name, fn)
	local ok, why = pcall(fn)
	if ok then passed += 1 print("ok    " .. name) else failed += 1 print("FAIL  " .. name .. ": " .. tostring(why)) end
end
local function shown(): boolean
	for _ = 1, 4 do
		clock += 0.25
		look()
		tick()
	end
	return prompt ~= nil and prompt ~= false
end
local function is(want: boolean, what: string) if shown() ~= want then error(what, 2) end end

CLIENT()

case("the game's machine moves the character's money: no prompt of ours over it", function()
	is(false, "shown")
	XEL.player.money.bank = 300 -- a movement on its way: the two differ for a moment
	is(false, "shown during a movement")
	theirs = 300
	is(false, "shown after it")
	XEL.player.money.bank, theirs = 0, 0
	is(false, "shown once the account was emptied")
	XEL.player.money.bank, theirs = 500, 500
end)
case("the bank of the game stays at 0, as on build 198: ours", function()
	theirs = 0
	for _ = 1, 6 do shown() end
	is(true, "not shown")
	XEL.player.money.bank = 0 -- the same number, but it says nothing
	is(true, "not shown with an empty account")
	XEL.player.money.bank, theirs = 500, 500
	is(false, "shown once the game has the account")
end)
case("the game's machines are off, or its money isn't the character's: ours", function()
	machines = false is(true, "machines off") machines = true is(false, "back on")
	XEL.shared.config.gameMoney = false is(true, "money.game off") XEL.shared.config.gameMoney = true
	local had = world_system world_system = nil is(true, "an older game") world_system = had
end)
case("gameAtms = false: never", function()
	Config.gameAtms, machines = false, false
	is(false, "shown")
end)
print(`{passed} passed, {failed} failed`)
