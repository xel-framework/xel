-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Starting and stopping.

-- The page's own words: every "ui." text of the language, over the English ones.
function Core.pageText()
	local out = {}
	for _, list in { Locales.en, Locales[Config.locale] or {} } do
		for key, text in list do
			local short = key:match("^ui%.(.+)$")
			if short then
				out[short] = text
			end
		end
	end
	return out
end

local function every(seconds: number, fn)
	set_interval(seconds * 1000, function()
		if Core.ready then
			fn()
		end
	end)
end

-- Without the database nobody has a character: rather than an empty town, who joins is told why at the door. Those who are in
-- already stay.
on("player_connecting", function()
	if Core.broken then
		return false, L("error.no_database")
	end
end)

local function start()
	Core.registry.load()
	Core.weapons.load()
	Core.places.register("hospital", { label = L("hospital"), hidden = true, group = "hospital", need = true }, "xel_core")
	-- What staff put on the map in /admin: a mark for everyone, or for one job, and nothing else.
	-- No group: /place's checklist leaves them out, they have their own menu.
	Core.places.register("blip", { label = L("blip.type"), mapOnly = true, group = "" }, "xel_core")
	if not Core.migrate() then
		Core.broken = true
		print("xel_core can't run without its database: nobody can play until this is fixed and it is restarted")
		return
	end
	Core.money.prune()
	Core.drops.load()
	Core.spawnPoint = Core.getSetting("spawn")
	Core.startSpot = Core.getSetting("startspot")
	Core.startWait = Core.getSetting("startwait")
	local resume = Core.getSetting("resume")
	if not Core.sessionsApi.load() or not Core.characters.load() or not Core.vehicles.load() or not Core.places.load() or not Core.zones.load() or not Core.society.load() then
		Core.broken = true
		print("xel_core couldn't read its database: nobody can play. See the lines above, then `restart xel_core`")
		return
	end
	-- Anyone already here: the resource was restarted while they played. They go
	-- on as they were. (After a restart of the whole server nobody is here yet.)
	local fresh = resume and os.time() - resume.at < 120
	for _, p in players() do
		if not Core.sessions[p.id] then
			Core.sessionsApi.join(p)
		end
		Core.sessions[p.id].resume = fresh and resume.characters[p.key] or nil
	end
	Core.sessionsApi.isolateJoins()
	Core.ready = true
	emit("xel:ready", Core.version)
	Core.vehicles.putBack()
	-- After a restart, games whose own scripts are the same go on running them: they say hello again when told.
	for _, p in players() do
		net.emit(p.id, "xel:client:again")
	end
	Core.started = true
	print(`XEL {Core.version} ready: {#Core.places.list()} places`)
end

on("resource_started", function()
	Banner(Core.version, Config.banner ~= "plain")
	Core.versions.start()
	Core.images.start()
	Platform.start()
end)

-- Not above: the platform stops all of that when it takes half a second by the clock, and a computer that stands still for a
-- moment is enough. The core starts all the same then. What stops `start` itself half way is for xel_loading's server.luau.
local opening
opening = set_interval(50, function()
	clear_timer(opening)
	db.thread(start)
end)

every(1, Core.vehicles.watch)
every(1, Core.inventory.look)
every(1, Core.drops.look)
every(5, Core.life.locate)
every(60, Core.life.minute)
every(60, function()
	Core.characters.sweep()
	Core.inventory.sweep()
end)
every(math.max(10, Config.saveSeconds), Core.life.saveAll)
every(86400, Core.money.prune)

on("resource_stopping", function()
	if not Core.ready then
		return
	end
	Core.life.locate()
	local characters = {}
	for _, s in Core.sessions do
		if s.character then
			characters[s.info.key] = s.character.citizenid
		end
	end
	Core.setSetting("resume", { at = os.time(), characters = characters })
	for source, s in Core.sessions do
		Core.sessionsApi.release(source, s, "left")
	end
	Core.db.close()
end)
