-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- A player's loading screen gave up waiting for xel_core (client.luau, `giveUp`): said in the
-- server's console, so that the staff learn of it without asking the player for their F9 console.
-- Nothing else is done with it: it comes from a player's game, which may say anything.

local CAUSES = {
	core = "xel_core doesn't run in their game. If it happens to them alone, their computer was too busy as it started: joining again is enough. If not, look above for its errors, here and in their F9 console",
	server = "xel_core never answered them: look above for its errors (did it start? its database?)",
	page = "xel_core's page never loaded for them: check that every file of resources/xel_core/ui is on the server, whole (a hosting panel may have cut one short)",
	list = "xel_core never sent them their characters: look above for its errors",
}

local said = {} -- player number -> when they were last heard, so that one game can't fill the console

net.on("xel_loading:gaveUp", function(source, cause, seconds)
	if type(source) ~= "number" or (said[source] and now() - said[source] < 60) then
		return
	end
	said[source] = now()
	local p = type(player) == "function" and player(source) or nil
	local name = p and type(p.name) == "string" and p.name:sub(1, 32) or "?"
	seconds = if type(seconds) == "number" and seconds == seconds then math.clamp(math.floor(seconds), 0, 3600) else "?"
	print(`xel_loading: #{source} {name} waited {seconds} s on the loading screen without the game getting ready, so it went. {CAUSES[cause] or CAUSES.list}.`)
end)

on("player_left", function(p)
	said[p.id] = nil
end)

-- The platform stops a script that takes half a second by the clock. A computer that stands still for a moment while the
-- server starts is enough to leave it without xel_core, or with one stopped half way, and nobody gets in. xel_core can't see
-- to that itself, so it is done here, a few times at most.
local TRIES = 3
local PATIENCE = 30 -- seconds a core that runs has to be ready: a big database takes its time
local watching, tries, waited = true, 0, 0

set_interval(5000, function()
	if not watching or type(call) ~= "function" then
		return
	end
	local _, starting, why = pcall(call, "xel_core", "starting")
	local gone = type(why) == "string" and string.find(why, "is not running", 1, true) ~= nil
	waited += 5
	if not gone and starting ~= true then
		watching, tries = false, 0
	elseif gone or waited >= PATIENCE then
		if tries == TRIES then
			watching, tries = false, 0
			print("xel_loading: xel_core still doesn't start: nobody can play. Look above for its errors, then `restart xel_core`.")
			return
		end
		tries += 1
		waited = 0
		print(`xel_loading: xel_core {if gone then "isn't running" else "didn't start"}: starting it again ({tries} of {TRIES}).`)
		execute("restart xel_core")
	end
end)

-- Stopped by hand, it stays stopped.
on("other_resource_stopping", function(name)
	if name == "xel_core" then
		watching = false
	end
end)
on("other_resource_started", function(name)
	if name == "xel_core" then
		watching, waited = true, 0
	end
end)
