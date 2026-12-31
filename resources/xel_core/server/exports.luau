-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- For resources that don't carry the SDK: what the core knows, answered at once through
-- the platform's own calls between resources (the platform after build 192).
--
--     local p = call("xel_core", "getPlayer", source)   -- or, with an fxmanifest.lua: exports.xel_core:getPlayer(source)
--
-- They read, but for holdLooks, vehicleHud, gesture and placeOffers. What changes something can wait for the database, and such a
-- call can't wait: that is the SDK's work. The tables are copies.

if type(provide) ~= "function" then
	return
end

local function mirror(s)
	return s and s.character and Core.characters.mirror(s.character) or nil
end

provide("version", function()
	return Core.version
end)

provide("isReady", function()
	return Core.ready == true
end)

-- For xel_loading's server.luau: false once it is up, or can't be and has said why.
provide("starting", function()
	return not Core.started and not Core.broken
end)

provide("getPlayer", function(source)
	return mirror(Core.sessions[source])
end)

provide("getPlayerByCitizenId", function(citizenid)
	for _, s in Core.sessions do
		if s.character and s.character.citizenid == citizenid then
			return mirror(s)
		end
	end
	return nil
end)

-- The numbers of everyone who plays a character; with a job, only those who have it.
-- Numbers only: an answer is limited in size, and a full server's characters aren't.
provide("getSources", function(job, on_duty)
	local list = {}
	for source, s in Core.sessions do
		local c = s.character
		if c and (job == nil or c.job.name == job) and (not on_duty or c.job.onDuty) then
			table.insert(list, source)
		end
	end
	table.sort(list)
	return list
end)

-- Why they may not leave at will: "down", "cuffed" or "fight"; nil when they may, or play nobody.
provide("held", function(source)
	return Core.sessionsApi.held(Core.sessions[source])
end)

provide("getItemCount", function(source, name)
	local s = Core.sessions[source]
	return s and s.character and Core.inventory.counts(s.character.inventory)[name] or 0
end)

provide("hasPermission", function(source, permission)
	local p = type(permission) == "string" and XEL.getPlayer(source)
	return p ~= nil and p ~= false and p:can(permission)
end)

-- The weapons by their names here, with the numbers the platform has for them.
provide("weapons", function()
	local out = {}
	for name, w in Config.weaponHashes do
		out[name] = w.hash
	end
	return out
end)

-- Their game has lost weapons the core didn't take: the wheel is filled from the pockets again.
provide("fillWheel", function(source)
	if type(source) == "number" then
		Core.weapons.again(source)
	end
	return true
end)

provide("getPlaces", function(type_)
	return Core.places.list(type_)
end)

-- What a resource brings for places: map icons and decors, lists of {name, label}. See Places.offer.
provide("placeOffers", function(owner, icons, decors)
	return Core.places.offer(owner, icons, decors)
end)

-- For a script that tries colours and parts on an owned vehicle: see Vehicles.holdLooks.
provide("holdLooks", function(object, on)
	return Core.ready == true and Core.vehicles.holdLooks(object, on == true)
end)

-- Every vehicle of config/vehicles.luau: name -> {model, label}. For a script that lets staff choose one.
provide("vehicleModels", function()
	local list = {}
	for name, entry in Config.vehicleModels or {} do
		if type(entry) == "table" then
			list[name] = { model = entry.model, label = entry.label }
		end
	end
	return list
end)

-- How players reach actions: "native" (the game's own targeting and prompts, where the platform has them) or "menus"
-- (Config.interaction). A resource that puts prompts on its own objects follows it.
provide("interaction", function()
	return Core.interaction.native() and "native" or "menus"
end)

-- A gesture of config/anims.luau, such as "eat". False: there is none of that name.
provide("gesture", function(source, kind)
	return mirror(Core.sessions[source]) ~= nil and Core.anims.play(source, kind)
end)

-- What a script knows of the vehicle someone sits in, for the dashboard of their HUD: {fuel = 62},
-- {engine = false}. Their game takes what it knows of and leaves the rest (client/drive.luau).
provide("vehicleHud", function(source, values)
	if type(values) ~= "table" or not mirror(Core.sessions[source]) then
		return false
	end
	net.emit(source, "xel:client:vehicle", values)
	return true
end)
