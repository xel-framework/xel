-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Service vehicles: a job's own, taken at a "fleet" place by people on duty, and always brought back.
-- Nobody owns them: the core never hears of them, so no garage, no sale, no insurance, no impound.
-- This file keeps who has which, and since when; nothing a player's game says decides it.

local say = Jobs.say
local record = player -- the platform's player(id): below, `player` is a character
local Fleet = Config.fleet or { jobs = {} }

local out = {} -- citizen id -> {{object, name, label, job, source, taken, seen}}
local models = nil -- name -> {model, label}, from xel_core

-- The vehicles of config/vehicles.luau, asked once.
local function catalogue()
	if not models and type(call) == "function" then
		local list = call("xel_core", "vehicleModels")
		if type(list) == "table" and next(list) then
			models = list
		end
	end
	return models or {}
end

local function fleet_of(job: string)
	return Fleet.jobs and Fleet.jobs[job] or {}
end

-- xel_keys lets them and their colleagues on duty start it; nil takes that back.
local function keys(object: number, citizenid: string?, job: string?)
	if type(call) == "function" then
		call("xel_keys", "fleet", object, citizenid, job)
	end
end

local function put_back(citizenid: string, car, why: string)
	local list = out[citizenid]
	local i = list and table.find(list, car)
	if not i then
		return
	end
	table.remove(list, i)
	if #list == 0 then
		out[citizenid] = nil
	end
	pcall(remove_object, car.object)
	keys(car.object, nil, nil)
	print(`[fleet] {citizenid} {car.name} (object {car.object}) back: {why}`)
end

-- Whether no vehicle stands there: on it, a second one would be made inside the first.
local function clear(spot): boolean
	if type(objects) == "function" then
		for _, o in objects() do
			if o.kind == "vehicle" and o.pos and XEL.distance(o.pos, spot) < 4 then
				return false
			end
		end
	end
	return true
end

-- Where its vehicles appear: the "vehiclespawn" place of the same name, or the next of them (`north`, `north-2`...), if
-- xel_garage runs. The second value is false when there are some and none is free.
local function spot_of(place)
	local taken = false
	local list = {}
	for _, p in XEL.getPlaces("vehiclespawn") or {} do
		local rank = p.name == place.name and 1
			or string.sub(p.name, 1, #place.name + 1) == place.name .. "-" and tonumber(string.sub(p.name, #place.name + 2))
		if rank then
			table.insert(list, { rank = rank, place = p })
		end
	end
	table.sort(list, function(a, b)
		return a.rank < b.rank
	end)
	for _, l in list do
		if clear(l.place) then
			return l.place, true
		end
		taken = true
	end
	return nil, not taken
end

local function take(player, place, line)
	local job = player.job
	local mine = out[player.citizenid] or {}
	local model = catalogue()[line.name]
	if not model then
		return
	elseif #mine >= (Fleet.most or 1) then
		return player:notify(say("fleetMost"), "error")
	end
	local spot, room = spot_of(place)
	if not room then
		return player:notify(say("fleetNoRoom"), "error")
	end
	local ok, object = pcall(spawn_car, player.source, model.model, {
		handoff = true,
		at = spot and { spot.x, spot.y, spot.z } or nil,
		heading = spot and (tonumber(spot.data.heading) or tonumber(spot.heading) or 0) or nil,
		version = type(line.version) == "string" and line.version or nil,
	})
	if not ok then
		print(`[fleet] {line.name}: {object}`) -- a version that isn't hex, for one
		object = nil
	end
	if not ok or not object then
		return player:notify(say("fleetNoRoom"), "error")
	end
	local car = { object = object, name = line.name, label = model.label or line.name, job = job.name, source = player.source, taken = os.time(), seen = now() }
	table.insert(mine, car)
	out[player.citizenid] = mine
	keys(object, player.citizenid, job.name)
	print(`[fleet] {player.citizenid} {player.fullname} took {line.name} (object {object}) for {job.name}`)
	player:notify(say("fleetOut", { label = car.label }), "success", 7000)
end

local function open(player, place)
	while player.source do
		local job = player.job
		local list = fleet_of(job.name)
		if #list == 0 or (place.data.job and place.data.job ~= job.name) then
			return player:notify(say("fleetNone"), "error")
		elseif not job.onDuty then
			return player:notify(say("fleetDuty"), "error")
		end
		local items = {}
		for i, car in out[player.citizenid] or {} do
			table.insert(items, { label = `{say("fleetBack")}: {car.label}`, icon = "car", value = -i })
		end
		for i, line in list do
			local model = catalogue()[line.name]
			if model then
				local grade = tonumber(line.grade) or 0
				table.insert(items, {
					label = model.label or line.name,
					right = grade > job.grade.level and say("fromGrade", { grade = grade }) or nil,
					disabled = grade > job.grade.level,
					value = i,
				})
			end
		end
		if #items == 0 then
			return player:notify(say("fleetNone"), "error")
		end
		local choice = player:menu({ title = place.label, subtitle = say("fleetHelp"), items = items, game = true })
		-- They may have walked off, or ended their shift, meanwhile.
		if type(choice) ~= "number" or not player.source or not player:isNear(place, 6) or player.metadata.isDead or player.metadata.cuffed then
			return
		end
		job = player.job
		if not job.onDuty or fleet_of(job.name) ~= list then
			return player:notify(say("fleetDuty"), "error")
		end
		if choice < 0 then
			local car = (out[player.citizenid] or {})[-choice]
			if car then
				put_back(player.citizenid, car, "brought back")
				player:notify(say("fleetGone"), "success")
			end
		else
			local line = list[choice]
			if line and (tonumber(line.grade) or 0) <= job.grade.level then
				take(player, place, line)
			end
			return
		end
	end
end

local fleet_jobs = {}
for job in Fleet.jobs or {} do
	table.insert(fleet_jobs, job)
end

XEL.registerPlaceType("fleet", {
	label = function() return say("fleet") end,
	prompt = function() return say("fleetPrompt") end,
	icon = "blip_garage",
	colour = "blue",
	radius = 3,
	jobs = fleet_jobs, -- each job with a fleet needs one, and where its vehicles appear
	next = "vehiclespawn",
	fields = { job = "only for people with this job" },
}, open)

-- Their shift is over, they left, or nobody sat in it for too long: it goes back.
set_interval(2000, function()
	local busy = {}
	for _, p in XEL.getPlayers() do
		local r = p.source and record(p.source)
		if r and type(r.car) == "table" and r.car.object then
			busy[r.car.object] = true
		end
	end
	for citizenid, list in out do
		for _, car in table.clone(list) do
			local p = XEL.getPlayer(car.source)
			if not p or p.citizenid ~= citizenid then
				put_back(citizenid, car, "they left")
			elseif p.job.name ~= car.job or not p.job.onDuty then
				put_back(citizenid, car, "off duty")
				p:notify(say("fleetGone"), "info")
			elseif busy[car.object] then
				car.seen = now()
			elseif now() - car.seen >= (tonumber(Fleet.alone) or 600) then
				put_back(citizenid, car, "left alone")
				p:notify(say("fleetGone"), "info")
			end
		end
	end
end)

XEL.on("playerUnloaded", function(player)
	for _, car in table.clone(out[player.citizenid] or {}) do
		put_back(player.citizenid, car, "they left")
	end
end)
