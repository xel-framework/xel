-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The game's own cash machines (Config.gameAtms): XEL's prompt at the one the player stands at, and the key asks the
-- server for the cash machine menu. The server checks where they stand. Games without `atm.near` do nothing here.
-- Where the game's own machine moves this very account (money.game), it is the one: XEL's prompt isn't shown over it.

local able = type(atm) == "table" and type(atm.near) == "function"
local found = nil -- the machine their game sees within reach, {x, y, z}
local asking = false

local function text(): string
	local ok, lang = pcall(XEL.language, Config.locale) -- the server's language, once the core has answered
	local words = ok and Config.text[lang] or Config.text.en
	return words.atmPrompt or Config.text.en.atmPrompt
end

local function stop()
	found = nil
	if asking then
		asking = false
		call("xel_core", "prompt", "xel_banking", false)
	end
end

-- Whether the game's own machines do it: they are on (`block_atms` turns them off), and the bank they show is the
-- character's. On a platform where a XEL character has no account in the game it stays at 0 there, and XEL's menu is needed.
-- An empty account says nothing: what was seen before it counts.
local SETTLED = 5 -- seconds the two may differ, while a movement is on its way
local same = false
local differ = nil -- since when they do
local function game_does_it(): boolean
	if XEL.shared.config.gameMoney ~= true or type(wallet) ~= "table" or type(wallet.get) ~= "function"
		or type(world_system) ~= "table" or type(world_system.get) ~= "function" then
		return false
	end
	local on_now, on_state = pcall(world_system.get, "ATMs")
	local read, theirs = pcall(wallet.get, "bank")
	local ours = XEL.player.money.bank
	if not on_now or on_state ~= true or not read or type(theirs) ~= "number" then
		return false
	end
	if theirs == ours then
		same, differ = same or ours > 0, nil
	else
		differ = differ or now()
		if now() - differ > SETTLED then
			same = false
		end
	end
	return same
end

-- atm.near asks the game three times: a few times a second, not every frame.
set_interval(250, function()
	if not Config.gameAtms or not able or not XEL.isLoaded() or game_does_it() then
		return stop()
	end
	local ok, machine = pcall(atm.near, 1.5)
	if ok and type(machine) == "table" and tonumber(machine.x) then
		found = machine
	else
		stop()
	end
end)

-- The prompt is said again every frame while they stand there, and tells whether the key was pressed.
on("tick", function()
	if not found then
		return
	end
	asking = true
	if call("xel_core", "prompt", "xel_banking", text()) == true then
		net.emit("xel_banking:atm", found.x, found.y, found.z)
	end
end)
