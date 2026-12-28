-- XEL framework (https://github.com/xel-framework/xel). Copyright (c) the XEL authors. LGPL-3.0-or-later: see LICENSE.
-- Who has a key for which owned vehicle. A key locks and opens its doors, which the platform keeps shut in every game, and
-- starts it: the game of a driver without one is told to keep the engine off.
--
-- A key belongs to one outing of a vehicle: it is kept with the car's shared number and
-- its owner. Stored, sold or brought out again, the vehicle no longer matches, and every
-- lent key is worth nothing.

local record = player -- the platform's player(id): below, `player` is a character
local english = Config.text.en

local function say(key: string, values): string
	local text = (Config.text[XEL.language(Config.locale)] or english)[key] or english[key]
	return (text:gsub("{(%w+)}", values or {}))
end

local cars = {} -- shared car number -> papers of the owned vehicle it is
local rings = {} -- vehicle id -> {object, owner, who = {citizen id -> {name, picked}}}
local seats = {} -- player number -> {object, held, sent}: who is at a wheel
local picking = {} -- player number -> true during a try
local fleet = {} -- shared car number -> {citizenid, job}: a service vehicle of xel_jobs, nobody's

-- xel_jobs lends a service vehicle for a shift: it starts for who took it and their colleagues on
-- duty. Without a citizen id, the vehicle went back.
provide("fleet", function(object, citizenid, job)
	if type(object) ~= "number" then
		return false
	end
	fleet[object] = type(citizenid) == "string" and type(job) == "string" and { citizenid = citizenid, job = job } or nil
	return true
end)

---------------------------------------------------------------------------
-- Which vehicles are out, and who may start them
---------------------------------------------------------------------------

local function learn(v)
	if v.state == "out" and v.object then
		cars[v.object] = v
	end
end

-- Waits. The papers as they are now; nil once the vehicle isn't that car any more.
local function refresh(object: number)
	local old = cars[object]
	if not old then
		return nil
	end
	local v, reason = XEL.vehicles.get(old.id)
	if not v and reason ~= "not_found" then
		return cars[object] -- no answer isn't a no
	end
	if not v or v.object ~= object then
		cars[object] = nil
		local ring = rings[old.id]
		if ring and ring.object == object then
			rings[old.id] = nil
		end
		return nil
	end
	cars[object] = v
	return v
end

-- The keys that are out for this outing of this owner's vehicle.
local function ring_of(v)
	local ring = rings[v.id]
	if not ring or ring.object ~= v.object or ring.owner ~= v.citizenid then
		ring = { object = v.object, owner = v.citizenid, who = {} }
		rings[v.id] = ring
	end
	return ring
end

local function has_key(player, v): boolean
	local job = player.job
	return v.citizenid == player.citizenid
		or ring_of(v).who[player.citizenid] ~= nil
		or (job.onDuty == true and job.type ~= nil and Config.jobs[job.type] == true)
end

-- The shared car they drive, or nil.
local function wheel(player): number?
	local p = player.source and record(player.source)
	return p and type(p.car) == "table" and p.car.driver == true and p.car.object or nil
end

-- The engine's light on their dashboard, while we keep it off.
local function light(source: number, hold: boolean)
	if type(call) == "function" then
		call("xel_core", "vehicleHud", source, { engine = not hold })
	end
end

-- Tells their game to keep the engine off, or to let go of it.
local function follow(player)
	local source = player.source
	local object = wheel(player)
	local seat = seats[source]
	if not seat or seat.object ~= object then
		if seat and seat.held then
			net.emit(source, "xel_keys:hold", false)
			light(source, false)
		end
		seat = object and { object = object, held = false, sent = 0 } or nil
		seats[source] = seat
	end
	if not seat then
		return
	end
	local v, lent = cars[object], fleet[object]
	local job = player.job
	local hold = if v ~= nil
		then not has_key(player, v)
		else lent ~= nil and lent.citizenid ~= player.citizenid and not (job.onDuty == true and (job.name == lent.job or (job.type ~= nil and Config.jobs[job.type] == true)))
	if hold and not seat.told then
		seat.told = true
		player:notify(say("noKey"), "warning")
	end
	if hold ~= seat.held then
		light(source, hold)
	end
	-- Again every second: a game that let go between two seats takes it up again.
	if hold ~= seat.held or (hold and now() - seat.sent >= 1) then
		seat.held, seat.sent = hold, now()
		net.emit(source, "xel_keys:hold", hold)
	end
end

-- For other resources (xel_trunk): whether player `source` has a key for shared car `object`, as the engine sees it but
-- without the jobs' rule: the owner, a lent or forced key, or a service vehicle of their own or of their job on duty.
-- Nil: a car this resource knows nothing of, no papers and no service vehicle.
local function own_key(player, object: number): boolean?
	local v, lent = cars[object], fleet[object]
	if v then
		local ring = rings[v.id]
		return v.citizenid == player.citizenid
			or (ring ~= nil and ring.object == object and ring.owner == v.citizenid and ring.who[player.citizenid] ~= nil)
	elseif lent then
		return lent.citizenid == player.citizenid or (player.job.onDuty == true and player.job.name == lent.job)
	end
	return nil
end
provide("hasKey", function(source, object)
	local player = type(source) == "number" and XEL.getPlayer(source)
	if not player or type(object) ~= "number" then
		return nil
	end
	return own_key(player, object)
end)

set_interval(500, function()
	for _, player in XEL.getPlayers() do
		follow(player)
	end
end)

-- The papers change without a word when a vehicle is sold or fetched: look again, often
-- at those somebody drives, now and then at the others.
local looking, round = false, 0
set_interval(3000, function()
	if looking then
		return
	end
	looking = true
	round += 1
	XEL.thread(function()
		local list = {}
		if round % 20 == 0 then
			for object in cars do
				list[object] = true
			end
		else
			for _, seat in seats do
				list[seat.object] = true
			end
		end
		for object in list do
			refresh(object)
		end
		looking = false
	end)
end)

XEL.on("vehicleEntered", function(player, v)
	learn(v)
	if player.source then
		follow(player)
	end
end)

-- Left in the street, or there again after a restart: whoever they belong to may not be here.
on("xel:vehicleParked", learn)

-- After a restart of this resource, those already out are known by their owners.
XEL.on("playerLoaded", function(player)
	for _, v in player:getVehicles() or {} do
		learn(v)
	end
end)

-- The core started again: every vehicle is back in its garage.
XEL.on("ready", function()
	table.clear(cars)
	table.clear(rings)
end)

XEL.on("playerUnloaded", function(_, _, source)
	local seat = seats[source]
	seats[source], picking[source] = nil, nil
	if seat and seat.held then
		net.emit(source, "xel_keys:hold", false)
	end
end)

net.on("xel_keys:old", function(source)
	local player = XEL.getPlayer(source)
	if player and XEL.cooldown(source, "old", 60) then
		player:notify(say("old"), "error", 10000)
	end
end)

---------------------------------------------------------------------------
-- /keys
---------------------------------------------------------------------------

local function able(player): boolean
	return player.source ~= nil
		and XEL.getPlayer(player.source) == player
		and not player.metadata.isDead
		and not player.metadata.cuffed
end

-- Waits. Their own vehicle, if it is still theirs and still out.
local function own(player, id: number)
	local v = XEL.vehicles.get(id)
	if not able(player) then
		player:notify(say("unable"), "error")
		return nil
	end
	if not v or v.citizenid ~= player.citizenid or v.state ~= "out" or not v.object then
		player:notify(say("notOut"), "warning")
		return nil
	end
	learn(v)
	return v
end

local function lend(player, id: number)
	local items = {}
	for _, p in XEL.nearbyPlayers(player.source, Config.reach) do
		table.insert(items, { label = p.fullname, right = `#{p.source}`, value = p })
	end
	if #items == 0 then
		items[1] = { label = say("nobodyNear"), disabled = true }
	end
	local target = player:menu({ title = say("lendTo"), items = items, game = true })
	if not target then
		return
	end
	local v = own(player, id)
	if not v then
		return
	end
	-- Nothing waits from here on.
	if not table.find(XEL.nearbyPlayers(player.source, Config.reach), target) then
		return player:notify(say("tooFar", { name = target.fullname }), "error")
	end
	local who = ring_of(v).who
	local have = who[target.citizenid]
	if have and not have.picked then
		return player:notify(say("hasOne", { name = target.fullname }), "info")
	end
	who[target.citizenid] = { name = target.fullname }
	player:notify(say("lent", { name = target.fullname, label = v.label }), "success")
	target:notify(say("borrowed", { name = player.fullname, label = v.label }), "success")
end

local function take_back(player, id: number, citizenid: string)
	local v = own(player, id)
	local who = v and ring_of(v).who
	local key = who and who[citizenid]
	if not key then
		return
	end
	who[citizenid] = nil
	player:notify(say("takenBack", { name = key.name }), "success")
	local them = XEL.getPlayerByCitizenId(citizenid)
	if them then
		them:notify(say("lost", { name = player.fullname, label = v.label }), "warning")
	end
end

local function one_vehicle(player, id: number)
	while able(player) do
		local v = own(player, id)
		if not v then
			return
		end
		local items = { { label = say("lend"), description = say("lendHelp"), value = "lend" } }
		for citizenid, key in ring_of(v).who do
			-- A forced ignition isn't a key the owner gave: nobody tells them.
			if not key.picked then
				table.insert(items, { label = say("takeBack", { name = key.name }), value = { back = citizenid } })
			end
		end
		local choice = player:menu({ title = v.label, subtitle = v.plate, items = items, game = true })
		if not choice then
			return
		elseif choice == "lend" then
			lend(player, id)
		else
			take_back(player, id, choice.back)
		end
	end
end

XEL.registerCommand(Config.command, { help = function() return say("help") end, playersOnly = true }, function(ctx)
	local player = ctx.player
	if not able(player) then
		return player:notify(say("unable"), "error")
	end
	while able(player) do
		local list = player:getVehicles()
		if not list then
			return player:notify(say("failed"), "error")
		end
		local items = {}
		for _, v in list do
			if v.state == "out" then
				table.insert(items, { label = v.label, right = v.plate, value = v.id })
			end
		end
		if #items == 0 then
			items[1] = { label = say("noneOut"), disabled = true }
		end
		local id = player:menu({ title = say("title"), subtitle = say("pickOne"), items = items, game = true })
		if not id then
			return
		end
		one_vehicle(player, id)
	end
end)

---------------------------------------------------------------------------
-- The doors
---------------------------------------------------------------------------

local BESIDE = 4 -- metres from the middle of a vehicle to someone at one of its doors
local doors = Config.doors.enabled and type(car_lock) == "function" and type(car_locked) == "function"

-- The nearest vehicle within `reach` that `fits`, or nil.
local function nearest(player, reach: number, fits): number?
	local p = record(player.source)
	if not p or not p.pos then
		return nil
	end
	local best, best_d = nil, reach
	for _, o in objects() do
		if o.kind == "vehicle" and type(o.pos) == "table" and (o.zone == nil or p.zone == nil or o.zone == p.zone) then
			local d = XEL.distance(p.pos, o.pos)
			if d <= best_d and fits(o.id) then
				best, best_d = o.id, d
			end
		end
	end
	return best
end

local function any_job(player): boolean
	local job = player.job
	return job.onDuty == true and job.type ~= nil and Config.jobs[job.type] == true
end

-- Never locked with somebody inside: the game then lets anybody in by its doors for as long as the vehicle is out, though it says
-- it is locked. Asked for from inside, it is locked once the last one is out.
local waiting = {} -- shared car number -> since when it is empty, or false
local function occupied(object: number): boolean
	for _, player in XEL.getPlayers() do
		local p = record(player.source)
		if p and type(p.car) == "table" and p.car.object == object then
			return true
		end
	end
	return false
end

if doors then
	set_interval(500, function()
		for object, since in waiting do
			if occupied(object) then
				waiting[object] = false
			elseif not since then
				waiting[object] = now()
			elseif now() - since >= 1.5 then -- the door shut behind them
				waiting[object] = nil
				car_lock(object, true)
			end
		end
	end)
end

-- Waits. The one they sit in, else the nearest: one they have a key for, or for the jobs that need none, any beside them.
local function turn(player)
	if not doors or not XEL.cooldown(player.source, "doors", 0.7) then
		return
	elseif not able(player) then
		return player:notify(say("unable"), "error")
	end
	-- Out of a garage and nobody has sat in it yet: it is among theirs.
	for _, v in player:getVehicles() or {} do
		learn(v)
	end
	if not able(player) then
		return
	end
	local function theirs(object): boolean
		return own_key(player, object) == true
	end
	local function known(object): boolean
		return cars[object] ~= nil or fleet[object] ~= nil
	end
	local p = record(player.source)
	local sat = p and type(p.car) == "table" and p.car.object or nil
	local object
	if sat then
		object = (theirs(sat) or (known(sat) and any_job(player))) and sat or nil
	else
		object = nearest(player, Config.doors.reach, theirs) or (any_job(player) and nearest(player, BESIDE, known)) or nil
	end
	-- The papers again: sold a moment ago, it isn't theirs.
	local v = object and refresh(object)
	if not object or not able(player) or not (theirs(object) or (known(object) and any_job(player))) then
		return player:notify(say("noneNear"), "warning")
	end
	local shut = not car_locked(object) and waiting[object] == nil
	local later = shut and occupied(object)
	waiting[object] = if later then false else nil
	if not later and not car_lock(object, shut) then
		return player:notify(say("failed"), "error")
	end
	player:notify(say(if later then "lockedLater" elseif shut then "locked" else "opened", { label = v and v.label or say("service") }), if shut then "success" else "info")
	emit("xel_keys:doors", player.source, object, shut)
end

if doors then
	XEL.registerCommand(Config.doors.command, { help = function() return say("lockHelp") end, playersOnly = true }, function(ctx)
		turn(ctx.player)
	end)
	XEL.registerAction("doors", {
		label = function() return say("lockAction") end,
		everyone = true,
		target = "self",
		icon = "lock",
		order = 59,
	}, turn)
	net.on("xel_keys:doors", function(source)
		local player = XEL.getPlayer(source)
		if player then
			XEL.thread(turn, player)
		end
	end)
end

---------------------------------------------------------------------------
-- Without a key
---------------------------------------------------------------------------

-- "240 m to the north-east" of someone.
local function where(from, at): string
	local a = record(from.source)
	local b = at.source and record(at.source)
	if not a or not b or not a.pos or not b.pos or a.zone ~= b.zone then
		return say("whereUnknown")
	end
	local list = (Config.text[XEL.language(Config.locale)] or english).directions or english.directions
	-- x grows to the east and y to the north. Clockwise from north, in eighths.
	local turn = math.deg(math.atan2(b.pos.x - a.pos.x, b.pos.y - a.pos.y))
	return say("whereKnown", {
		distance = math.floor(XEL.distance(a.pos, b.pos) / 10 + 0.5) * 10,
		direction = list[math.floor(turn / 45 + 0.5) % 8 + 1],
	})
end

local function alarm(thief, v)
	-- For other scripts: a dispatch, a camera, an insurance.
	emit("xel_keys:alarm", thief.source, { id = v.id, plate = v.plate, label = v.label, citizenid = v.citizenid })
	if Config.lockpick.tells == "" then
		return
	end
	for _, p in XEL.getPlayers() do
		if p ~= thief and p.job.onDuty and p.job.type == Config.lockpick.tells then
			local text = say("alarm", { label = v.label, plate = v.plate, where = where(p, thief) })
			p:notify(text, "warning", 12000)
			net.emit(p.source, "chat:add", { kind = "system", text = text })
		end
	end
end

local function chance(percent: number): boolean
	return math.random() * 100 < percent
end

-- The vehicle they could force now, or nil and what to tell them. On foot, one whose doors are locked; third, whether it is that.
local function target_of(player)
	local object = wheel(player)
	if not able(player) then
		return nil, "unable"
	elseif not object then
		local p = record(player.source)
		object = doors and p and type(p.car) ~= "table" and nearest(player, BESIDE, function(o)
			return cars[o] ~= nil and car_locked(o) and not has_key(player, cars[o])
		end)
		if object then
			return cars[object], nil, true
		end
		-- One beside them that is locked, but not for them: say so, or they look for another.
		if doors and p and type(p.car) ~= "table" and nearest(player, BESIDE, function(o)
			return cars[o] ~= nil and car_locked(o)
		end) then
			return nil, "haveKey"
		end
		return nil, if doors then "besideOrWheel" else "notAtWheel"
	end
	local v = cars[object]
	if not v or has_key(player, v) then
		return nil, "noNeed"
	end
	return v
end

XEL.registerUsableItem("lockpick", function(player)
	local source, rule = player.source, Config.lockpick
	if picking[source] then
		return
	end
	local v, no, door = target_of(player)
	if not v then
		return player:notify(say(no), "warning")
	end
	if not XEL.cooldown(source, "lockpick", rule.pause) then
		return player:notify(say("slowDown"), "warning")
	end
	if chance(rule.alarm) then
		alarm(player, v)
	end
	picking[source] = true
	local done = player:progress({ label = say(if door then "pickingDoor" else "picking"), ms = rule.ms })
	if player.source then
		picking[source] = nil
	end
	if not done then
		return player:notify(say("stopped"), "warning")
	end
	local object = v.object
	local still
	v, no, still = target_of(player)
	if not v or v.object ~= object or still ~= door then
		return player:notify(say(no or "notAtWheel"), "warning")
	end
	-- The lockpick first: handed to a friend meanwhile, it opens nothing.
	local broken = chance(rule.breaks)
	if broken then
		if not player:removeItem("lockpick", 1) then
			return player:notify(say("failed"), "error")
		end
		player:notify(say("broke"), "warning")
	elseif not player:hasItem("lockpick") then
		return player:notify(say("failed"), "error")
	end
	if not chance(rule.chance) then
		return player:notify(say("notPicked"), "error")
	end
	v = refresh(object)
	if not v or not player.source then
		return
	end
	if door then
		car_lock(object, false)
		return player:notify(say("doorPicked"), "success")
	end
	local who = ring_of(v).who
	who[player.citizenid] = who[player.citizenid] or { name = player.fullname, picked = true }
	player:notify(say("picked"), "success")
end)
