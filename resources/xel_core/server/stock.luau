-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The platform's own resources that fight with XEL. preparer.cmd and tools/install.mjs turn them off
-- on disk, but a hosting panel runs neither: there they start with the server, and `save` puts a
-- new player straight into the world, without making a character. With Config.stockOff, XEL stops
-- those that run, at every start (their resource.toml still starts them); without, it says so.

local STOCK = {
	{ name = "save", why = "it puts players back where they were with their look, so a new player skips making a character" },
	{ name = "car", why = "/car gives anyone a free car" },
	{ name = "peds", why = "F3 gives anyone cars and other looks" },
	-- Only beside xel_chat, which takes its place: without it, commands need this chat.
	{ name = "chat", why = "xel_chat takes its place, and both would read what players type", beside = "xel_chat" },
	{ name = "bug", why = "its /bug and /bugs come before those of xel_bug", beside = "xel_bug" },
}

-- No script can list the resources: a running one answers a call to a name it doesn't provide
-- with "<name> provides no ...", one that isn't with "<name> is not running".
local function running(name: string): boolean
	if type(call) ~= "function" then
		return false
	end
	local ok, _, why = pcall(call, name, "xel_running")
	return ok and type(why) == "string" and string.find(why, "provides no", 1, true) ~= nil
end

local said = {} -- with stockOff = false: each is named once a run

local function check()
	local on = {}
	for _, s in STOCK do
		if running(s.name) and (not s.beside or running(s.beside)) then
			table.insert(on, s)
		end
	end
	if #on == 0 then
		return
	end
	if Config.stockOff ~= false then
		local names, whys = {}, {}
		for _, s in on do
			execute("stop " .. s.name) -- a fixed name, never anything from a player
			table.insert(names, s.name)
			table.insert(whys, `{s.name}: {s.why}`)
		end
		print(`xel_core stopped the platform's {table.concat(names, ", ")} ({table.concat(whys, "; ")}). It does so at every start, as their resource.toml still starts them: add autostart = false to it, or turn them off in your panel's list of resources. To keep them running: Config.stockOff = false.`)
		return
	end
	for _, s in on do
		if not said[s.name] then
			said[s.name] = true
			print(`xel_core: WARNING, the platform's {s.name} is running and fights with XEL: {s.why}. Turn it off: autostart = false in resources/{s.name}/resource.toml, or in your panel's list of resources. Or set Config.stockOff = true and XEL stops it at each start.`)
		end
	end
end

on("resource_started", check)
-- One started after XEL, by the console or late at start.
set_interval(10000, check)

-- The other way round: the one `money.game` needs. A server with an empty world doesn't get the platform's own resources.
set_timeout(15000, function()
	if Config.money.game and type(call) == "function" and not running("wallet") then
		print("xel_core: the game's own shops and pumps don't use the characters' cash: the platform's `wallet` resource isn't running. It comes with platform build 198 and later, but a server with empty_world = true doesn't get it by itself: put its folder in resources/ (docs: money.game), or set Config.money.game = false.")
	end
end)
