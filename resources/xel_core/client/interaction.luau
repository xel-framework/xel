-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- The native front end of the actions of jobs: on the game's own targeting (hold the target key, look at someone or
-- something, pick in the game's list), where the platform has it (`target`, after build 196) and the server asks for
-- it (Config.interaction = "native"). The actions this character's job may use are added, and taken away when the
-- job, its grade or duty change. A pick only says which action, on what: the server checks it all again.

local actions = {} -- what the server sent: {id, label, icon, kind, jobs, types, everyone, grade, reach, model?, zone?, npc?, car?}
local added = {} -- our id -> the platform's id
local ours = {} -- the platform's id -> our id

local function able(): boolean
	return Page.settings ~= nil
		and Page.settings.interaction == "native"
		and type(target) == "table"
		and type(target.add) == "function"
		and type(target.remove) == "function"
end

-- Whether the action is shown to this character now. The server asks again on each pick.
local function mine(a): boolean
	local p = XEL.player
	if not p or not p.job then
		return false
	elseif a.everyone then
		return true
	elseif not p.job.onDuty then
		return false
	end
	local job = p.job
	local level = type(job.grade) == "table" and tonumber(job.grade.level) or 0
	local of_job = table.find(a.jobs or {}, job.name) ~= nil or (job.type ~= nil and table.find(a.types or {}, job.type) ~= nil)
	return of_job and level >= (tonumber(a.grade) or 0)
end

local function remove(id: string)
	local given = added[id]
	if given ~= nil then
		pcall(target.remove, given)
		added[id], ours[given] = nil, nil
	end
end

local function add(a)
	local def = { kind = a.kind, label = a.label, icon = a.icon, distance = a.reach }
	if a.kind == "model" then
		def.model = a.model
	elseif a.kind == "zone" then
		def.zone = a.zone
	elseif a.kind == "npc" then
		def.npc = a.npc
	elseif a.kind == "car" then
		def.car = a.car
	end
	-- A field the platform doesn't take raises: that action goes without, the others still come.
	local ok, given = pcall(target.add, def)
	if ok and given ~= nil then
		added[a.id], ours[given] = given, a.id
	end
end

-- The mouse's right button with empty hands does as the targeting key (Config.aimToAct), on a build that can. A person has
-- one line there, which opens the list of the game's button on them (client/people.luau): the same rules, said once.
local PERSON = 3 -- metres, as the server's
local aimed = nil -- the platform's id of that line
local function aim(on_: boolean)
	if type(target) ~= "table" or type(target.with_aim) ~= "function" then
		return
	end
	target.with_aim(on_)
	local wants = on_ and People.on()
	if wants and aimed == nil then
		local ok, given = pcall(target.add, { kind = "player", label = Page.word("person", "Interact"), distance = PERSON })
		aimed = ok and given or nil
	elseif not wants and aimed ~= nil then
		pcall(target.remove, aimed)
		aimed = nil
	end
end

-- Puts on the game's targeting what this character may use, and takes away the rest.
local function follow()
	if not able() then
		return
	end
	aim(Page.settings.aim == true and XEL.player ~= nil)
	local wanted = {}
	for _, a in actions do
		if type(a) == "table" and type(a.id) == "string" and a.kind ~= "self" and not (a.kind == "player" and People.on()) and mine(a) then
			wanted[a.id] = a
		end
	end
	for id in table.clone(added) do
		if not wanted[id] then
			remove(id)
		end
	end
	for id, a in wanted do
		if added[id] == nil then
			add(a)
		end
	end
end

-- A new list: everything again, as a label or a reach may have changed.
net.on("xel:client:actions", function(list)
	if type(list) ~= "table" then
		return
	end
	if able() then
		for id in table.clone(added) do
			remove(id)
		end
	end
	actions = list
	follow()
end)
net.on("xel:client:init", follow)
XEL.on("playerLoaded", follow)
XEL.on("playerUpdated", function(key)
	if key == "job" then
		follow()
	end
end)
XEL.on("playerUnloaded", function()
	if able() then
		aim(false)
		for id in table.clone(added) do
			remove(id)
		end
	end
end)

-- Down or in handcuffs: nothing to pick. The server refuses it anyway.
on("target_check", function(id)
	if (ours[id] ~= nil or (aimed ~= nil and id == aimed)) and (Body.down or (XEL.player ~= nil and XEL.player.metadata.cuffed)) then
		return false
	end
	return nil
end)

on("target_selected", function(id, what)
	local action = ours[id]
	if type(what) ~= "table" then
		return
	elseif aimed ~= nil and id == aimed then
		net.emit("xel:person", what.player)
		return
	elseif action == nil then
		return
	end
	-- Only what the server may look at: it takes nothing else from here as true.
	net.emit("xel:target", action, {
		kind = what.kind,
		player = what.player,
		car = what.car,
		npc = what.npc,
		model = what.model,
		x = what.x,
		y = what.y,
		z = what.z,
	})
end)
